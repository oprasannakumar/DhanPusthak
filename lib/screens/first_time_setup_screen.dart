import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/account_balance_model.dart';
import '../services/email_alert_service.dart';
import '../services/google_auth_service.dart';
import '../services/local_backup_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme_colors.dart';
import '../widgets/ai_settings_dialog.dart';
import '../widgets/app_feature_tour_sheet.dart';
import 'account_balances_screen.dart';
import 'investments_screen.dart';
import 'manage_details_screen.dart';

class FirstTimeSetupScreen extends StatefulWidget {
  const FirstTimeSetupScreen({super.key});

  static const String prefKeyCompleted = 'first_time_setup_completed_v1';

  static Future<void> markCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(prefKeyCompleted, true);
  }

  @override
  State<FirstTimeSetupScreen> createState() => _FirstTimeSetupScreenState();
}

class _FirstTimeSetupScreenState extends State<FirstTimeSetupScreen> {
  final StorageService _storage = StorageService.instance;

  int _bankCount = 0;
  int _ccCount = 0;
  int _walletCount = 0;
  int _rewardCount = 0;
  int _cashNotesCount = 0;
  int _mappingCount = 0;
  int _templateCount = 0;
  int _investmentCount = 0;
  int _sipSwpCount = 0;
  bool _hasAiKeys = false;
  bool _hasGoogle = false;
  bool _hasGmail = false;
  final bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _refreshStatus();
  }

  Future<T> _safe<T>(Future<T> future, T fallback) async {
    try {
      return await future.timeout(const Duration(seconds: 2));
    } catch (_) {
      return fallback;
    }
  }

  Future<void> _refreshStatus() async {
    try {
      final config = await _safe(
        _storage.getAccountBalanceConfig(),
        AccountBalanceConfig(),
      );
      if (!mounted) return;
      final mappings = await _safe(_storage.getAccountMappings(), const []);
      final templates = await _safe(_storage.getTemplates(), const []);
      final geminiKey = (await _safe<String?>(_storage.getGeminiApiKey(), null))?.trim() ?? '';
      final groqKey = (await _safe<String?>(_storage.getGrokApiKey(), null))?.trim() ?? '';
      final investments = await _safe(_storage.getInvestments(), const []);
      final sipSwps = await _safe(_storage.getSipSwpPlans(), const []);
      final hasGmail = await _safe(GoogleAuthService.instance.hasGmailPermission(), false);
      if (!mounted) return;

      setState(() {
        _bankCount = config.bankOpeningBalances.length;
        _ccCount = config.creditCardLimits.length;
        _walletCount = config.walletOpeningBalances.length;
        _rewardCount = config.rewardOpeningBalances.length;
        _cashNotesCount = config.cashOpeningDenominations.values
            .fold<int>(0, (s, v) => s + v);
        _mappingCount = mappings.length;
        _templateCount = templates.length;
        _investmentCount = investments.length;
        _sipSwpCount = sipSwps.length;
        _hasAiKeys = geminiKey.isNotEmpty || groqKey.isNotEmpty;
        _hasGoogle = GoogleAuthService.instance.isSignedIn;
        _hasGmail = hasGmail;
      });
    } catch (_) {}
  }

  Future<void> _finish({bool? showTour}) async {
    await FirstTimeSetupScreen.markCompleted();
    final prefs = await SharedPreferences.getInstance();
    final tourSeen = prefs.getBool('app_tour_seen_v1') == true;
    final shouldShowTour = showTour ?? !tourSeen;
    if (shouldShowTour && mounted) {
      await prefs.setBool('app_tour_seen_v1', true);
      if (!mounted) return;
      await showAppFeatureTour(context);
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  Future<void> _openAndRefresh(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    await _refreshStatus();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppThemeColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final cardBg = isDark ? const Color(0xFF151932) : Colors.white;
    final border = isDark ? const Color(0xFF282E4E) : const Color(0xFFE2E8F0);
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final textSecondary = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text(
          'Welcome to DhanPusthak',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          TextButton(
            onPressed: () => _finish(showTour: true),
            child: const Text('Skip & Tour'),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: colors.heroGradient,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Quick First-Time Setup',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Configure your accounts, mappings, templates, and AI keys now—or restore an existing backup.',
                        style: TextStyle(color: Colors.white70, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _buildTile(
                  icon: Icons.account_balance_rounded,
                  color: const Color(0xFF2563EB),
                  title: 'Bank Accounts & MAB Targets',
                  subtitle: _bankCount > 0 ? '$_bankCount configured' : 'Add opening balances & MAB',
                  done: _bankCount > 0,
                  cardBg: cardBg,
                  border: border,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                  onTap: () => _openAndRefresh(
                    const AccountBalancesScreen(isInitialSetup: true, initialTabIndex: 0),
                  ),
                ),
                _buildTile(
                  icon: Icons.credit_card_rounded,
                  color: const Color(0xFF7C3AED),
                  title: 'Credit Cards & Limits',
                  subtitle: _ccCount > 0 ? '$_ccCount configured' : 'Set card limits, billing & due dates',
                  done: _ccCount > 0,
                  cardBg: cardBg,
                  border: border,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                  onTap: () => _openAndRefresh(
                    const AccountBalancesScreen(isInitialSetup: true, initialTabIndex: 1),
                  ),
                ),
                _buildTile(
                  icon: Icons.payments_outlined,
                  color: const Color(0xFF059669),
                  title: 'Cash In Hand (Denominations)',
                  subtitle: _cashNotesCount > 0 ? '$_cashNotesCount notes/coins set' : 'Set opening cash denominations',
                  done: _cashNotesCount > 0,
                  cardBg: cardBg,
                  border: border,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                  onTap: () => _openAndRefresh(
                    const AccountBalancesScreen(isInitialSetup: true, initialTabIndex: 2),
                  ),
                ),
                _buildTile(
                  icon: Icons.account_balance_wallet_rounded,
                  color: const Color(0xFF0EA5E9),
                  title: 'Wallets & Rewards',
                  subtitle: (_walletCount + _rewardCount) > 0
                      ? '$_walletCount wallets · $_rewardCount rewards'
                      : 'Configure UPI wallets & reward points',
                  done: (_walletCount + _rewardCount) > 0,
                  cardBg: cardBg,
                  border: border,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                  onTap: () => _openAndRefresh(
                    const AccountBalancesScreen(isInitialSetup: true, initialTabIndex: 3),
                  ),
                ),
                _buildTile(
                  icon: Icons.trending_up_rounded,
                  color: const Color(0xFF047857),
                  title: 'Investments & SIP / SWP',
                  subtitle: (_investmentCount + _sipSwpCount) > 0
                      ? '$_investmentCount holdings · $_sipSwpCount SIP/SWP plans'
                      : 'Add FD, RD, Mutual Funds, Stocks, Gold, PPF/NPS',
                  done: (_investmentCount + _sipSwpCount) > 0,
                  cardBg: cardBg,
                  border: border,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                  onTap: () => _openAndRefresh(const InvestmentsScreen()),
                ),
                _buildTile(
                  icon: Icons.swap_horiz_rounded,
                  color: const Color(0xFFF59E0B),
                  title: 'Account Mappings (SMS / Email)',
                  subtitle: _mappingCount > 0
                      ? '$_mappingCount mapping rules'
                      : 'Map last 4 digits / VPA to accounts',
                  done: _mappingCount > 0,
                  cardBg: cardBg,
                  border: border,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                  onTap: () => _openAndRefresh(
                    const ManageDetailsScreen(initialCategory: 'A/c Mappings'),
                  ),
                ),
                _buildTile(
                  icon: Icons.bookmark_outline_rounded,
                  color: const Color(0xFFEC4899),
                  title: 'Transaction Templates',
                  subtitle: _templateCount > 0
                      ? '$_templateCount templates'
                      : 'Create quick templates for frequent spends',
                  done: _templateCount > 0,
                  cardBg: cardBg,
                  border: border,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                  onTap: () => _openAndRefresh(
                    const ManageDetailsScreen(initialCategory: 'Templates'),
                  ),
                ),
                _buildTile(
                  icon: Icons.auto_awesome_rounded,
                  color: primary,
                  title: 'AI API Keys (Gemini / Groq)',
                  subtitle: _hasAiKeys
                      ? 'API keys configured'
                      : 'Optional: enable Cloud AI parsing & voice assistant',
                  done: _hasAiKeys,
                  cardBg: cardBg,
                  border: border,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                  onTap: () async {
                    await showAiSettingsDialog(context);
                    await _refreshStatus();
                  },
                ),
                _buildTile(
                  icon: Icons.mail_outline_rounded,
                  color: const Color(0xFF06B6D4),
                  title: 'Google Sheets & Bank Email Alerts',
                  subtitle: _hasGmail
                      ? 'Google & Gmail connected'
                      : (_hasGoogle ? 'Google connected · Tap to connect Gmail' : 'Sign in for Sheets sync & sub-₹500 email alerts'),
                  done: _hasGmail,
                  cardBg: cardBg,
                  border: border,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                  onTap: () async {
                    if (!_hasGoogle) {
                      await GoogleAuthService.instance.signIn();
                    }
                    final ok = await GoogleAuthService.instance.requestGmailPermission();
                    if (ok) {
                      EmailAlertService.instance.emailAlertsNotifier.value++;
                    }
                    await _refreshStatus();
                  },
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    await LocalBackupService.instance.restoreBackupFromFile();
                    await _refreshStatus();
                  },
                  icon: const Icon(Icons.restore_rounded, size: 18),
                  label: const Text('Restore from Local Backup File (.json)'),
                ),
              ],
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton.icon(
            onPressed: _finish,
            icon: const Icon(Icons.check_rounded),
            label: const Text('Finish Setup & Open Dashboard'),
          ),
        ),
      ),
    );
  }

  Widget _buildTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required bool done,
    required Color cardBg,
    required Color border,
    required Color textPrimary,
    required Color textSecondary,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: done ? const Color(0xFF10B981).withValues(alpha: 0.45) : border),
      ),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.14),
          child: Icon(icon, color: color, size: 20),
        ),
        title: Text(
          title,
          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: textPrimary),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(fontSize: 11.5, color: textSecondary),
        ),
        trailing: done
            ? const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 20)
            : Icon(Icons.chevron_right_rounded, color: textSecondary),
      ),
    );
  }
}
