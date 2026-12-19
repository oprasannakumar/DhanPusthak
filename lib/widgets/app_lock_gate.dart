import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import '../services/storage_service.dart';
import '../theme/app_theme_colors.dart';
import 'glass_surface.dart';

class AppLockGate extends StatefulWidget {
  static final ValueNotifier<bool> launchOverlayComplete = ValueNotifier<bool>(false);
  final Widget child;

  const AppLockGate({super.key, required this.child});

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  final LocalAuthentication _localAuth = LocalAuthentication();
  bool _isLocked = false;
  bool _checkedInitial = false;
  String? _configuredPin;
  bool _biometricEnabled = false;
  String _enteredPin = '';
  bool _hasError = false;
  bool _showPinDigits = false;
  bool _isAuthenticatingBio = false;
  int _failedAttempts = 0;
  DateTime? _lockoutUntil;
  int _lockoutRemainingSeconds = 0;
  Timer? _lockoutTimer;
  DateTime? _pausedAt;
  static const Duration _relockGracePeriod = Duration(seconds: 60);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkLockOnStart();
  }

  @override
  void dispose() {
    _lockoutTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _checkLockOnStart() async {
    final isTesting = WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (isTesting) {
      if (mounted) setState(() => _checkedInitial = true);
      return;
    }
    final pin = await StorageService.instance.getAppLockPin();
    final bio = await StorageService.instance.getBiometricLockEnabled();
    if (!mounted) return;
    final hasPin = pin != null && pin.length == 4;
    setState(() {
      _configuredPin = pin;
      _biometricEnabled = bio;
      _isLocked = hasPin || bio;
      _checkedInitial = true;
    });
    if (bio && _isLocked) {
      if (AppLockGate.launchOverlayComplete.value) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _isLocked && _biometricEnabled && !_isAuthenticatingBio) {
            _triggerBiometricAuth();
          }
        });
      } else {
        void onOverlayDone() {
          if (!AppLockGate.launchOverlayComplete.value) return;
          AppLockGate.launchOverlayComplete.removeListener(onOverlayDone);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _isLocked && _biometricEnabled && !_isAuthenticatingBio) {
              _triggerBiometricAuth();
            }
          });
        }
        AppLockGate.launchOverlayComplete.addListener(onOverlayDone);
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _pausedAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final pausedAt = _pausedAt;
      _pausedAt = null;
      if (pausedAt != null &&
          DateTime.now().difference(pausedAt) >= _relockGracePeriod) {
        _lockIfConfigured();
      } else {
        _refreshLockState();
      }
    }
  }

  Future<void> _lockIfConfigured() async {
    final pin = await StorageService.instance.getAppLockPin();
    final bio = await StorageService.instance.getBiometricLockEnabled();
    if (!mounted) return;
    final hasPin = pin != null && pin.length == 4;
    if (hasPin || bio) {
      setState(() {
        _configuredPin = pin;
        _biometricEnabled = bio;
        _isLocked = true;
        _enteredPin = '';
        _hasError = false;
      });
    }
  }

  Future<void> _refreshLockState() async {
    final pin = await StorageService.instance.getAppLockPin();
    final bio = await StorageService.instance.getBiometricLockEnabled();
    if (!mounted) return;
    final hasPin = pin != null && pin.length == 4;
    setState(() {
      _configuredPin = pin;
      _biometricEnabled = bio;
      if (!hasPin && !bio) {
        _isLocked = false;
        _enteredPin = '';
      }
    });
  }

  Future<void> _triggerBiometricAuth() async {
    if (_isAuthenticatingBio) return;
    _isAuthenticatingBio = true;
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final isSupported = await _localAuth.isDeviceSupported();
      if (!canCheck && !isSupported) {
        _isAuthenticatingBio = false;
        return;
      }
      final didAuthenticate = await _localAuth.authenticate(
        localizedReason: 'Unlock DhanPusthak with biometrics',
        options: const AuthenticationOptions(
          biometricOnly: true, // Strictly biometrics, NO device password fallback
          stickyAuth: true,
        ),
      );
      if (didAuthenticate && mounted) {
        setState(() {
          _isLocked = false;
          _enteredPin = '';
          _hasError = false;
        });
      }
    } catch (_) {
    } finally {
      _isAuthenticatingBio = false;
    }
  }

  Future<void> _onDigit(String digit) async {
    if (_configuredPin == null || _enteredPin.length >= 4) return;
    if (_lockoutUntil != null && DateTime.now().isBefore(_lockoutUntil!)) {
      HapticFeedback.heavyImpact();
      setState(() => _hasError = true);
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _hasError = false;
      _enteredPin += digit;
    });
    if (_enteredPin.length == 4) {
      final candidate = _enteredPin;
      final ok = await StorageService.instance.verifyAppLockPin(candidate);
      if (!mounted) return;
      if (ok) {
        HapticFeedback.lightImpact();
        setState(() {
          _isLocked = false;
          _enteredPin = '';
          _hasError = false;
          _failedAttempts = 0;
          _lockoutUntil = null;
        });
      } else {
        HapticFeedback.heavyImpact();
        setState(() {
          _hasError = true;
          _enteredPin = '';
          _failedAttempts++;
          if (_failedAttempts >= 5) {
            _lockoutUntil = DateTime.now().add(const Duration(seconds: 30));
            _lockoutRemainingSeconds = 30;
            _failedAttempts = 0;
            _lockoutTimer?.cancel();
            _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (t) {
              if (!mounted) {
                t.cancel();
                return;
              }
              final rem = _lockoutUntil?.difference(DateTime.now()).inSeconds ?? 0;
              if (rem <= 0) {
                t.cancel();
                setState(() {
                  _lockoutRemainingSeconds = 0;
                  _lockoutUntil = null;
                  _hasError = false;
                });
              } else {
                setState(() => _lockoutRemainingSeconds = rem);
              }
            });
          }
        });
      }
    }
  }

  void _onBackspace() {
    if (_enteredPin.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _hasError = false;
      _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_checkedInitial || !_isLocked) {
      return widget.child;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = AppThemeColors.of(context);
    final accent = isDark ? const Color(0xFFA78BFA) : const Color(0xFF4338CA);
    final textPrimary = colors.textPrimary;
    final hasPin = _configuredPin != null && _configuredPin!.length == 4;

    return GlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GlassContainer(
                  blurSigma: 18,
                  borderRadius: BorderRadius.circular(24),
                  padding: const EdgeInsets.all(18),
                  gradientColors: [
                    accent.withValues(alpha: 0.22),
                    colors.secondaryGradStart.withValues(alpha: 0.14),
                  ],
                  child: Icon(Icons.lock_rounded, size: 38, color: accent),
                ),
                const SizedBox(height: 16),
                Text(
                  'Daily Finance Locked',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold, color: textPrimary),
                ),
              const SizedBox(height: 6),
              Text(
                _lockoutRemainingSeconds > 0
                    ? 'Too many wrong attempts. Try again in ${_lockoutRemainingSeconds}s'
                    : (_hasError
                        ? 'Incorrect PIN (${5 - _failedAttempts} attempts remaining)'
                        : (hasPin ? 'Enter your 4-digit PIN' : 'Use biometrics to unlock')),
                style: TextStyle(
                  fontSize: 13,
                  color: _hasError ? const Color(0xFFEF4444) : Colors.grey,
                  fontWeight: _hasError ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
              if (hasPin) ...[
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(width: 36),
                    ...List.generate(4, (idx) {
                      final filled = idx < _enteredPin.length;
                      if (_showPinDigits && filled) {
                        return Container(
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          width: 22,
                          height: 24,
                          alignment: Alignment.center,
                          child: Text(
                            _enteredPin[idx],
                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: accent),
                          ),
                        );
                      }
                      return Container(
                        margin: const EdgeInsets.symmetric(horizontal: 8),
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: filled ? accent : Colors.transparent,
                          border: Border.all(
                            color: _hasError ? const Color(0xFFEF4444) : accent,
                            width: 1.8,
                          ),
                        ),
                      );
                    }),
                    IconButton(
                      icon: Icon(
                        _showPinDigits ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        size: 20,
                        color: Colors.grey,
                      ),
                      tooltip: _showPinDigits ? 'Hide PIN' : 'Show PIN',
                      onPressed: () => setState(() => _showPinDigits = !_showPinDigits),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                for (final row in [
                  ['1', '2', '3'],
                  ['4', '5', '6'],
                  ['7', '8', '9'],
                  [_biometricEnabled ? 'bio' : '', '0', 'del'],
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: row.map((key) {
                        if (key.isEmpty) {
                          return const SizedBox(width: 84, height: 60);
                        }
                        if (key == 'bio') {
                          return SizedBox(
                            width: 84,
                            height: 60,
                            child: IconButton(
                              onPressed: _triggerBiometricAuth,
                              icon: Icon(Icons.fingerprint_rounded, size: 30, color: accent),
                              tooltip: 'Biometric Unlock',
                            ),
                          );
                        }
                        if (key == 'del') {
                          return SizedBox(
                            width: 84,
                            height: 60,
                            child: IconButton(
                              onPressed: _onBackspace,
                              icon: Icon(Icons.backspace_outlined, color: textPrimary),
                            ),
                          );
                        }
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(32),
                            onTap: () => _onDigit(key),
                            child: GlassContainer(
                              blurSigma: 12,
                              borderRadius: BorderRadius.circular(32),
                              child: SizedBox(
                                width: 64,
                                height: 64,
                                child: Center(
                                  child: Text(
                                    key,
                                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: textPrimary),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
              ] else if (_biometricEnabled) ...[
                const SizedBox(height: 32),
                FilledButton.icon(
                  onPressed: _triggerBiometricAuth,
                  icon: const Icon(Icons.fingerprint_rounded, size: 22),
                  label: const Text('Unlock with Biometrics'),
                ),
              ],
            ],
          ),
        ),
      ),
      ),
    );
  }
}
