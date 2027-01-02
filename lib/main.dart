import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'screens/main_shell_screen.dart';
import 'services/finance_ai_service.dart';
import 'services/google_auth_service.dart';
import 'services/quick_actions_service.dart';
import 'services/quick_nav_controller.dart';
import 'services/shared_media_service.dart';
import 'services/sms_listener_service.dart';
import 'services/storage_service.dart';
import 'theme/app_theme_colors.dart';
import 'widgets/app_feature_tour_sheet.dart';
import 'widgets/app_lock_gate.dart';
import 'widgets/finance_ai_chat_sheet.dart';
import 'widgets/global_speed_dial_fab.dart';
import 'widgets/quick_switch_overlay.dart';

@pragma('vm:entry-point')
Future<void> aiVoiceMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.dhanpusthak.finance/ai_voice');
  channel.setMethodCallHandler((call) async {
    if (call.method == 'ask') {
      final query = call.arguments?.toString() ?? '';
      final resp = await FinanceAiService.instance.ask(query);
      return resp.answer;
    }
    return null;
  });
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await StorageService.instance.initTheme();
  unawaited(GoogleAuthService.instance.init());
  // Warm up local cache so app renders instantly with zero loading delay
  await StorageService.instance.getTransactions();
  runApp(const DailyFinanceApp());
  QuickActionsService.instance.initialize();
  SharedMediaService.instance.initialize();
}

class DailyFinanceApp extends StatelessWidget {
  const DailyFinanceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: StorageService.instance.isDarkModeNotifier,
      builder: (context, isDark, child) {
        final overlayStyle = (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        );
        SystemChrome.setSystemUIOverlayStyle(overlayStyle);
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle,
          child: MaterialApp(
          navigatorKey: QuickActionsService.instance.navigatorKey,
          navigatorObservers: [QuickNavController.instance.observer],
          title: 'DhanPusthak',
          debugShowCheckedModeBanner: false,
          themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
          themeAnimationDuration: const Duration(milliseconds: 750),
          themeAnimationCurve: Curves.easeInOutCubic,
          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.light,
            extensions: const [AppThemeColors.light],
            scaffoldBackgroundColor: const Color(0xFFF6F2FF),
            colorScheme: const ColorScheme(
              brightness: Brightness.light,
              primary: Color(0xFFFF5C38),
              onPrimary: Colors.white,
              secondary: Color(0xFF00C9A7),
              onSecondary: Colors.white,
              error: Color(0xFFEF4444),
              onError: Colors.white,
              surface: Color(0xF0FFFFFF),
              onSurface: Color(0xFF0F172A),
              surfaceContainerHighest: Color(0xFFF3EEFF),
            ),
            appBarTheme: AppBarTheme(
              systemOverlayStyle: overlayStyle,
              centerTitle: false,
              elevation: 0,
              scrolledUnderElevation: 0,
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              foregroundColor: Color(0xFF0F172A),
              titleTextStyle: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            cardTheme: CardThemeData(
              color: const Color(0xDBFFFFFF),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: const BorderSide(color: Color(0xE6FFFFFF), width: 1.2),
              ),
            ),
            dialogTheme: DialogThemeData(
              backgroundColor: const Color(0xF5FFFFFF),
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: const BorderSide(color: Color(0xFFE5DDF6), width: 1.2),
              ),
            ),
            inputDecorationTheme: InputDecorationTheme(
              filled: true,
              fillColor: const Color(0xC2FFFFFF),
              isDense: true,
              constraints: const BoxConstraints(minHeight: 46),
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              suffixIconConstraints: const BoxConstraints(minWidth: 28, minHeight: 28, maxWidth: 28, maxHeight: 28),
              labelStyle: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFD8DDF0), width: 1.2),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFD8DDF0), width: 1.2),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFFF5C38), width: 1.8),
              ),
            ),
            navigationBarTheme: NavigationBarThemeData(
              backgroundColor: const Color(0xE6FFFFFF),
              elevation: 0,
              indicatorColor: const Color(0xFFFF5C38).withValues(alpha: 0.16),
              labelTextStyle: WidgetStateProperty.all(
                const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
            ),
            snackBarTheme: SnackBarThemeData(
              behavior: SnackBarBehavior.floating,
              insetPadding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            extensions: const [AppThemeColors.dark],
            scaffoldBackgroundColor: const Color(0xFF070A19),
            colorScheme: const ColorScheme(
              brightness: Brightness.dark,
              primary: Color(0xFFA78BFA),
              onPrimary: Color(0xFF070A19),
              secondary: Color(0xFF00E5BE),
              onSecondary: Colors.white,
              error: Color(0xFFF43F5E),
              onError: Colors.white,
              surface: Color(0xEB151B3B),
              onSurface: Color(0xFFF8FAFC),
              surfaceContainerHighest: Color(0xFF1E254D),
            ),
            appBarTheme: AppBarTheme(
              systemOverlayStyle: overlayStyle,
              centerTitle: false,
              elevation: 0,
              scrolledUnderElevation: 0,
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              foregroundColor: Color(0xFFF8FAFC),
              titleTextStyle: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFFF8FAFC),
              ),
            ),
            cardTheme: CardThemeData(
              color: const Color(0xBD182046),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.14), width: 1.2),
              ),
            ),
            dialogTheme: DialogThemeData(
              backgroundColor: const Color(0xF0151C3D),
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.15), width: 1.2),
              ),
            ),
            inputDecorationTheme: InputDecorationTheme(
              filled: true,
              fillColor: const Color(0xBF1A2146),
              isDense: true,
              constraints: const BoxConstraints(minHeight: 46),
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              suffixIconConstraints: const BoxConstraints(minWidth: 28, minHeight: 28, maxWidth: 28, maxHeight: 28),
              labelStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xCC3B4882), width: 1.2),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xCC3B4882), width: 1.2),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFA78BFA), width: 1.8),
              ),
            ),
            navigationBarTheme: NavigationBarThemeData(
              backgroundColor: const Color(0xD9121836),
              elevation: 0,
              indicatorColor: const Color(0xFFA78BFA).withValues(alpha: 0.25),
              labelTextStyle: WidgetStateProperty.all(
                const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFF8FAFC)),
              ),
            ),
            snackBarTheme: SnackBarThemeData(
              behavior: SnackBarBehavior.floating,
              insetPadding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
          ),
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            final visibleHeight = (mq.size.height - mq.viewInsets.bottom).clamp(240.0, 2000.0);
            final centerBottomInset = (visibleHeight * 0.48).clamp(130.0, 540.0);
            final isDarkTheme = Theme.of(context).brightness == Brightness.dark;

            return Theme(
              data: Theme.of(context).copyWith(
                snackBarTheme: Theme.of(context).snackBarTheme.copyWith(
                  behavior: SnackBarBehavior.floating,
                  backgroundColor: isDarkTheme ? const Color(0xFF1E2547) : const Color(0xFF1E293B),
                  contentTextStyle: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  insetPadding: EdgeInsets.fromLTRB(20, 16, 20, centerBottomInset),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                ),
              ),
              child: _DynamicSnackBarMessenger(
                centerBottomInset: centerBottomInset,
                isDark: isDarkTheme,
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () {
                    final currentFocus = FocusManager.instance.primaryFocus;
                    if (currentFocus != null && currentFocus.hasFocus) {
                      currentFocus.unfocus();
                    }
                  },
                  child: _DhanPusthakLaunchOverlay(
                    child: AppLockGate(
                      child: Stack(
                        children: [
                          QuickSwitchOverlay(child: child ?? const SizedBox.shrink()),
                          const GlobalSpeedDialFab(),
                          const AiAssistantFloatingButton(),
                          const InteractiveTourOverlay(),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
          home: const MainShellScreen(),
          ),
        );
      },
    );
  }
}

class _DynamicSnackBarMessenger extends ScaffoldMessenger {
  final double centerBottomInset;
  final bool isDark;

  const _DynamicSnackBarMessenger({
    required this.centerBottomInset,
    required this.isDark,
    required super.child,
  });

  @override
  ScaffoldMessengerState createState() => _DynamicSnackBarMessengerState();
}

class _DynamicSnackBarMessengerState extends ScaffoldMessengerState {
  @override
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showSnackBar(
    SnackBar snackBar, {
    AnimationStyle? snackBarAnimationStyle,
  }) {
    final parent = widget as _DynamicSnackBarMessenger;
    final hasExplicitColor = snackBar.backgroundColor != null;
    final baseColor = snackBar.backgroundColor ??
        (parent.isDark ? const Color(0xFF19224D) : const Color(0xFF1E293B));

    final wrappedSnackBar = SnackBar(
      key: snackBar.key,
      backgroundColor: Colors.transparent,
      elevation: 0,
      behavior: SnackBarBehavior.floating,
      padding: EdgeInsets.zero,
      margin: EdgeInsets.only(bottom: parent.centerBottomInset, left: 20, right: 20),
      duration: snackBar.duration,
      dismissDirection: snackBar.dismissDirection,
      onVisible: snackBar.onVisible,
      clipBehavior: Clip.none,
      content: IgnorePointer(
        ignoring: snackBar.action == null,
        child: Center(
          child: IntrinsicWidth(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: hasExplicitColor
                          ? [baseColor.withValues(alpha: 0.92), baseColor.withValues(alpha: 0.78)]
                          : (parent.isDark
                              ? [const Color(0xDE222B5C), const Color(0xCC13193B)]
                              : [const Color(0xDE1E293B), const Color(0xCC312E81)]),
                    ),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.24),
                      width: 1.1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: (hasExplicitColor ? baseColor : const Color(0xFF4F46E5)).withValues(alpha: 0.30),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: DefaultTextStyle(
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            height: 1.3,
                          ),
                          textAlign: TextAlign.center,
                          child: snackBar.content,
                        ),
                      ),
                      if (snackBar.action != null) ...[
                        const SizedBox(width: 10),
                        snackBar.action!,
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return super.showSnackBar(
      wrappedSnackBar,
      snackBarAnimationStyle: snackBarAnimationStyle,
    );
  }
}

class _DhanPusthakLaunchOverlay extends StatefulWidget {
  final Widget child;
  const _DhanPusthakLaunchOverlay({required this.child});

  @override
  State<_DhanPusthakLaunchOverlay> createState() => _DhanPusthakLaunchOverlayState();
}

class _DhanPusthakLaunchOverlayState extends State<_DhanPusthakLaunchOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5200),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() => _done = true);
          if (!WidgetsBinding.instance.runtimeType.toString().contains('Test')) {
            SmsListenerService.instance
                .requestStartupPermissionsIfNeeded()
                .timeout(const Duration(seconds: 25), onTimeout: () {})
                .whenComplete(() {
              AppLockGate.launchOverlayComplete.value = true;
            });
          } else {
            AppLockGate.launchOverlayComplete.value = true;
          }
        }
      });
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return widget.child;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF031427) : const Color(0xFFF8F9FF);
    final mutedText = isDark ? const Color(0xFFDBC2B0) : const Color(0xFF554336);
    final trackColor = isDark ? const Color(0xFF1B2B3F) : const Color(0xFFDCE9FF);
    final baselineColor = isDark ? const Color(0xFF554336) : const Color(0xFFDBC2B0);

    return Stack(
      children: [
        widget.child,
        AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) {
            final t = _ctrl.value;
            final elapsedMs = t * 5200.0;
            final overlayOpacity = elapsedMs < 4800.0
                ? 1.0
                : (1.0 - ((elapsedMs - 4800.0) / 400.0)).clamp(0.0, 1.0);
            if (overlayOpacity <= 0.0) return const SizedBox.shrink();

            final rawProgress = (elapsedMs / 4300.0).clamp(0.0, 1.0);
            final drawProgress = Curves.easeOutCubic.transform(rawProgress);
            final settled = rawProgress >= 1.0;
            final settleOpacity = settled
                ? Curves.easeOutCubic.transform(((elapsedMs - 4300.0) / 450.0).clamp(0.0, 1.0))
                : 0.0;

            return IgnorePointer(
              ignoring: overlayOpacity < 0.2,
              child: Opacity(
                opacity: overlayOpacity,
                child: Material(
                  type: MaterialType.transparency,
                  child: Container(
                    width: double.infinity,
                    height: double.infinity,
                    color: bgColor,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                    child: SafeArea(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const SizedBox(height: 24),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 128,
                                height: 96,
                                child: CustomPaint(
                                  painter: _DhanPusthakBookPainter(
                                    elapsedMs: elapsedMs,
                                    isDark: isDark,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: SizedBox(
                                  width: 342,
                                  height: 96,
                                  child: CustomPaint(
                                    painter: _DhanPusthakThreadPainter(
                                      progress: drawProgress,
                                      baselineColor: baselineColor,
                                      isDark: isDark,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Opacity(
                                opacity: settleOpacity,
                                child: Transform.translate(
                                  offset: Offset(0, 8 * (1.0 - settleOpacity)),
                                  child: Text(
                                    'Every rupee recorded with clarity',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w400,
                                      letterSpacing: 0.1,
                                      decoration: TextDecoration.none,
                                      color: mutedText,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 144,
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: trackColor,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  alignment: Alignment.centerLeft,
                                  child: FractionallySizedBox(
                                    widthFactor: drawProgress.clamp(0.0, 1.0),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFD97707),
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  settled ? 'Ledger ready' : 'Opening your ledger…',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    letterSpacing: 0.3,
                                    decoration: TextDecoration.none,
                                    color: mutedText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _DhanPusthakBookPainter extends CustomPainter {
  final double elapsedMs;
  final bool isDark;

  _DhanPusthakBookPainter({
    required this.elapsedMs,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final scaleX = size.width / 128.0;
    final scaleY = size.height / 96.0;
    canvas.save();
    canvas.scale(scaleX, scaleY);

    // 0ms -> 2400ms book opening transition in lockstep with thread animation
    final openT = (elapsedMs / 2400.0).clamp(0.0, 1.0);
    final easedOpen = 1.0 - math.pow(1.0 - openT, 1.35).toDouble();
    final wrapperShiftX = -28.0 * (1.0 - easedOpen);
    canvas.translate(wrapperShiftX, 0);

    // 1. Right Half Base (revealed as cover opens)
    _drawRightBase(canvas);

    // 2. Hinged Two-Sided Front Cover (pivot at x = 64)
    final flipAngle = easedOpen * math.pi;
    final cosA = math.cos(flipAngle);
    canvas.save();
    canvas.translate(64.0, 0.0);
    if (flipAngle < math.pi / 2.0) {
      canvas.scale(cosA.clamp(0.001, 1.0), 1.0);
      _drawClosedFrontCover(canvas);
    } else {
      canvas.scale((-cosA).clamp(0.001, 1.0), 1.0);
      _drawLeftOpenPage(canvas);
    }
    canvas.restore();

    canvas.restore();
  }

  void _drawCoin(Canvas canvas, Offset center, double radius, double fontSize, {bool innerRing = false}) {
    final coinPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFCD34D), Color(0xFFF59E0B), Color(0xFFD97707)],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, coinPaint);
    if (innerRing) {
      canvas.drawCircle(
        center,
        radius * 0.8,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.75
          ..color = const Color(0xFFFEF3C7).withValues(alpha: 0.8),
      );
    }
    final tp = TextPainter(
      text: TextSpan(
        text: '₹',
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF78350F),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
  }

  void _drawRightBase(Canvas canvas) {
    // Bookmark ribbon peeking at bottom of spine
    final ribbon = Path()
      ..moveTo(64, 80)
      ..lineTo(71, 80)
      ..lineTo(71, 91)
      ..lineTo(67.5, 87.5)
      ..lineTo(64, 91)
      ..close();
    canvas.drawPath(ribbon, Paint()..color = const Color(0xFFD97707));

    // Right-side saffron-gold back binding
    final rightBinding = RRect.fromLTRBAndCorners(
      64,
      12,
      120,
      84,
      topRight: const Radius.circular(6),
      bottomRight: const Radius.circular(6),
    );
    canvas.drawRRect(rightBinding, Paint()..color = const Color(0xFFD97707));

    // Center Spine Gutter
    canvas.drawRect(
      const Rect.fromLTWH(64, 15, 2, 65),
      Paint()..color = const Color(0xFFEDE4DA).withValues(alpha: 0.85),
    );

    // Right Open Page
    final pageRRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(65, 15, 51, 65),
      const Radius.circular(3),
    );
    canvas.drawRRect(pageRRect, Paint()..color = Colors.white);
    canvas.drawRRect(
      pageRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = const Color(0xFFDBC2B0),
    );

    // Ruled ledger lines
    final rulePaint = Paint()
      ..strokeWidth = 0.6
      ..color = const Color(0xFFDBC2B0).withValues(alpha: 0.5);
    for (final y in [32.0, 44.0, 56.0]) {
      canvas.drawLine(Offset(70, y), Offset(111, y), rulePaint);
    }
    canvas.drawLine(
      const Offset(70, 68),
      const Offset(111, 68),
      Paint()
        ..strokeWidth = 0.8
        ..color = const Color(0xFFD97707).withValues(alpha: 0.45),
    );

    // Sequential expense logging rows right after 2.4s book opening completes
    final rows = [
      (delay: 2400.0, y: 26.5, x2: 95.0, dot: const Color(0xFFD97707), amount: '₹120', isTotal: false),
      (delay: 2800.0, y: 38.5, x2: 92.0, dot: const Color(0xFF944A23), amount: '₹450', isTotal: false),
      (delay: 3200.0, y: 50.5, x2: 96.0, dot: const Color(0xFF006096), amount: '₹85', isTotal: false),
      (delay: 3600.0, y: 63.0, x2: 88.0, dot: const Color(0xFF78350F), amount: '₹655', isTotal: true),
    ];

    Offset? penPos;
    for (final r in rows) {
      final rowT = ((elapsedMs - r.delay) / 380.0).clamp(0.0, 1.0);
      if (rowT <= 0.0) continue;
      final eased = Curves.easeOutCubic.transform(rowT);
      if (elapsedMs >= r.delay && elapsedMs <= 3950.0) {
        penPos = Offset(r.isTotal ? 111.0 : r.x2, r.y);
      }

      if (!r.isTotal) {
        canvas.drawCircle(
          Offset(72.5, r.y),
          2.0,
          Paint()..color = r.dot.withValues(alpha: eased),
        );
        canvas.drawLine(
          Offset(77, r.y),
          Offset(77 + (r.x2 - 77) * eased, r.y),
          Paint()
            ..color = const Color(0xFF0B1C30).withValues(alpha: eased)
            ..strokeWidth = 2.0
            ..strokeCap = StrokeCap.round,
        );
      } else {
        canvas.drawLine(
          Offset(71, r.y),
          Offset(71 + (r.x2 - 71) * eased, r.y),
          Paint()
            ..color = const Color(0xFF78350F).withValues(alpha: 0.7 * eased)
            ..strokeWidth = 1.8
            ..strokeCap = StrokeCap.round,
        );
      }

      final tp = TextPainter(
        text: TextSpan(
          text: r.amount,
          style: TextStyle(
            fontSize: r.isTotal ? 7.0 : 6.5,
            fontWeight: r.isTotal ? FontWeight.w700 : FontWeight.w600,
            color: (r.isTotal ? const Color(0xFF0B1C30) : const Color(0xFF8D4B00))
                .withValues(alpha: eased),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(111.0 - tp.width, r.y - tp.height / 2));
    }

    if (penPos != null && elapsedMs < 3950.0) {
      canvas.drawCircle(
        penPos,
        4.0,
        Paint()
          ..color = const Color(0xFFF59E0B).withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
      );
      canvas.drawCircle(penPos, 2.2, Paint()..color = const Color(0xFFF59E0B));
    }
  }

  void _drawClosedFrontCover(Canvas canvas) {
    // Cover base (0..56 in local flap space where 0 is the spine edge at x=64)
    final coverRRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0, 12, 56, 72),
      const Radius.circular(6),
    );
    canvas.drawRRect(coverRRect, Paint()..color = const Color(0xFFF8F9FF));
    canvas.drawRRect(
      coverRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = const Color(0xFFDBC2B0),
    );

    // Saffron-gold spine on left edge
    final spine = RRect.fromLTRBAndCorners(
      0,
      12,
      12,
      84,
      topLeft: const Radius.circular(6),
      bottomLeft: const Radius.circular(6),
    );
    canvas.drawRRect(spine, Paint()..color = const Color(0xFFD97707));

    // Page clasp tab on right edge
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(55, 42, 3.5, 10),
        const Radius.circular(1.5),
      ),
      Paint()..color = const Color(0xFFD97707),
    );

    // Gold coin emblem on cover
    _drawCoin(canvas, const Offset(33, 37), 10.5, 11.5);

    // Subtle cover lines
    final linePaint = Paint()
      ..color = const Color(0xFFDBC2B0)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(21, 57), const Offset(45, 57), linePaint);
    canvas.drawLine(
      const Offset(24, 64),
      const Offset(42, 64),
      Paint()
        ..color = const Color(0xFFDBC2B0).withValues(alpha: 0.65)
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawLeftOpenPage(Canvas canvas) {
    // Drawn in mirrored flap space (0 = spine at x=64, extending left to -56)
    final leftBinding = RRect.fromLTRBAndCorners(
      -56,
      12,
      0,
      84,
      topLeft: const Radius.circular(6),
      bottomLeft: const Radius.circular(6),
    );
    canvas.drawRRect(leftBinding, Paint()..color = const Color(0xFFD97707));

    final pageRRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-52, 15, 51, 65),
      const Radius.circular(3),
    );
    canvas.drawRRect(pageRRect, Paint()..color = Colors.white);
    canvas.drawRRect(
      pageRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = const Color(0xFFDBC2B0),
    );

    // Spine gutter shadow
    canvas.drawRect(
      const Rect.fromLTWH(-3, 15, 3, 65),
      Paint()..color = const Color(0xFFEDE4DA).withValues(alpha: 0.85),
    );
    canvas.drawLine(
      const Offset(0, 15),
      const Offset(0, 80),
      Paint()
        ..strokeWidth = 0.75
        ..color = const Color(0xFFC5B09E),
    );

    // Gold Rupee Coin Seal on Left Page
    _drawCoin(canvas, const Offset(-26.5, 33), 10.0, 11.0, innerRing: true);

    // Left page ledger summary lines
    for (final spec in [
      (x1: -42.0, x2: -11.0, y: 51.0, a: 0.70),
      (x1: -38.0, x2: -15.0, y: 58.0, a: 0.45),
      (x1: -35.0, x2: -18.0, y: 65.0, a: 0.35),
    ]) {
      canvas.drawLine(
        Offset(spec.x1, spec.y),
        Offset(spec.x2, spec.y),
        Paint()
          ..color = const Color(0xFFDBC2B0).withValues(alpha: spec.a)
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DhanPusthakBookPainter oldDelegate) =>
      oldDelegate.elapsedMs != elapsedMs || oldDelegate.isDark != isDark;
}

class _DhanPusthakThreadPainter extends CustomPainter {
  final double progress;
  final Color baselineColor;
  final bool isDark;

  _DhanPusthakThreadPainter({
    required this.progress,
    required this.baselineColor,
    required this.isDark,
  });

  static const String _svgPathData =
      'M 42 24 L 42 66 L 42 24 C 58 24, 65 33, 65 45 C 65 57, 57 66, 42 66 '
      'C 54 66, 66 64, 72 56 C 75 42, 76 24, 73 24 C 70 24, 71 44, 72 66 '
      'C 74 52, 80 44, 86 44 C 91 44, 92 50, 92 58 L 92 64 C 92 66, 95 66, 98 63 '
      'C 102 55, 108 44, 114 44 C 106 44, 101 50, 101 56 C 101 62, 106 66, 112 66 '
      'C 116 66, 118 60, 118 44 L 118 64 C 118 66, 121 66, 124 62 '
      'C 126 52, 127 44, 127 44 L 127 66 C 129 52, 134 44, 140 44 '
      'C 145 44, 146 50, 146 58 L 146 64 C 146 66, 150 66, 154 60 '
      'C 157 44, 159 24, 159 24 L 159 66 L 159 24 C 172 24, 178 30, 178 37 '
      'C 178 44, 171 49, 159 49 L 159 66 C 166 66, 174 66, 179 62 L 182 44 '
      'C 182 56, 184 66, 190 66 C 195 66, 198 58, 198 44 L 198 64 '
      'C 198 66, 202 66, 206 60 C 210 50, 215 44, 221 44 '
      'C 215 44, 211 47, 211 50 C 211 54, 222 55, 222 61 '
      'C 222 65, 216 66, 210 64 C 216 66, 222 65, 228 60 '
      'C 232 46, 234 28, 234 28 L 234 42 L 228 42 L 241 42 L 234 42 L 234 62 '
      'C 234 66, 238 66, 243 62 C 246 46, 248 24, 245 24 '
      'C 242 24, 244 44, 244 66 C 246 52, 252 44, 258 44 '
      'C 263 44, 264 50, 264 58 L 264 64 C 264 66, 267 66, 270 63 '
      'C 274 55, 280 44, 286 44 C 278 44, 273 50, 273 56 '
      'C 273 62, 278 66, 284 66 C 288 66, 290 60, 290 44 L 290 64 '
      'C 290 66, 293 66, 296 62 C 298 46, 299 24, 299 24 L 299 66 L 299 54 '
      'L 312 44 L 301 53 L 314 66 L 318 65';

  static Path? _cachedPath;
  static Path _getThreadPath() {
    if (_cachedPath != null) return _cachedPath!;
    final p = Path();
    final tokens = _svgPathData
        .replaceAll(',', ' ')
        .trim()
        .split(RegExp(r'\s+'));
    int i = 0;
    String cmd = '';
    while (i < tokens.length) {
      final tok = tokens[i];
      if (tok == 'M' || tok == 'L' || tok == 'C') {
        cmd = tok;
        i++;
        continue;
      }
      if (cmd == 'M') {
        p.moveTo(double.parse(tokens[i]), double.parse(tokens[i + 1]));
        i += 2;
      } else if (cmd == 'L') {
        p.lineTo(double.parse(tokens[i]), double.parse(tokens[i + 1]));
        i += 2;
      } else if (cmd == 'C') {
        p.cubicTo(
          double.parse(tokens[i]),
          double.parse(tokens[i + 1]),
          double.parse(tokens[i + 2]),
          double.parse(tokens[i + 3]),
          double.parse(tokens[i + 4]),
          double.parse(tokens[i + 5]),
        );
        i += 6;
      } else {
        i++;
      }
    }
    _cachedPath = p;
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 342.0;
    final sy = size.height / 96.0;
    canvas.save();
    canvas.scale(sx, sy);

    // Faint dashed ruled ledger baseline
    final basePaint = Paint()
      ..color = baselineColor.withValues(alpha: 0.65)
      ..strokeWidth = 1.0;
    for (double x = 26.0; x < 322.0; x += 7.0) {
      canvas.drawLine(
        Offset(x, 66.0),
        Offset((x + 3.0).clamp(26.0, 322.0), 66.0),
        basePaint,
      );
    }

    final fullPath = _getThreadPath();
    final metrics = fullPath.computeMetrics().toList();
    if (metrics.isEmpty) {
      canvas.restore();
      return;
    }
    final metric = metrics.first;
    final drawLen = metric.length * progress.clamp(0.0, 1.0);
    final partial = metric.extractPath(0.0, drawLen);

    // Paper shadow
    canvas.save();
    canvas.translate(0, 2);
    canvas.drawPath(
      partial,
      Paint()
        ..color = const Color(0xFF78350F).withValues(alpha: isDark ? 0.35 : 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();

    // Main golden thread gradient
    final threadPaint = Paint()
      ..shader = const LinearGradient(
        colors: [
          Color(0xFFB45309),
          Color(0xFFD97707),
          Color(0xFFF59E0B),
          Color(0xFFD97707),
        ],
        stops: [0.0, 0.4, 0.75, 1.0],
      ).createShader(const Rect.fromLTWH(26, 20, 296, 52))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(partial, threadPaint);

    // Start knot
    canvas.drawCircle(
      const Offset(42, 24),
      2.8,
      Paint()..color = const Color(0xFFB45309),
    );

    if (progress >= 0.99) {
      // End knot
      canvas.drawCircle(
        const Offset(318, 65),
        2.8,
        Paint()..color = const Color(0xFFD97707),
      );
    } else if (progress > 0.0) {
      // Glowing thread tip
      final tangent = metric.getTangentForOffset(drawLen);
      if (tangent != null) {
        canvas.drawCircle(
          tangent.position,
          6.5,
          Paint()
            ..color = const Color(0xFFF59E0B).withValues(alpha: 0.35)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0),
        );
        canvas.drawCircle(
          tangent.position,
          4.0,
          Paint()..color = const Color(0xFFF59E0B),
        );
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DhanPusthakThreadPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.baselineColor != baselineColor ||
      oldDelegate.isDark != isDark;
}
