import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/quick_nav_controller.dart';
import '../services/storage_service.dart';
import '../widgets/ai_settings_dialog.dart';
import '../widgets/app_lock_gate.dart';
import '../widgets/app_top_bar_controls.dart';
import 'account_balances_screen.dart';
import 'borrowers_ledger_screen.dart';
import 'emi_manager_screen.dart';
import 'financial_health_dashboard_screen.dart';
import 'first_time_setup_screen.dart';
import 'investment_form_screen.dart';
import 'investments_screen.dart';
import 'invoice_manager_screen.dart';
import 'jars_screen.dart';
import 'manage_details_screen.dart';
import 'transaction_form_screen.dart';
import 'transaction_history_screen.dart';
import 'vault_screen.dart';
import 'workspace_hub_screen.dart';
import '../widgets/top_island_toast.dart';

/// Root application shell hosting [FinancialHealthDashboardScreen] as the main
/// landing screen (Items #20, #22) with centralized [QuickNavController] routing.
class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  final ValueNotifier<int> _historyRefreshNotifier = ValueNotifier<int>(0);
  DateTime? _lastBackPressAt;

  @override
  void initState() {
    super.initState();
    QuickNavController.instance.registerRootHandler(_handleRootNavigation);
    QuickNavController.instance.registerShellTabHandler(_handleShellTabRequest);
    QuickNavController.instance.pendingEditTransactions.addListener(_onPendingEdit);
    QuickNavController.instance.pendingSharedUpiImages.addListener(_onPendingSharedImages);
    QuickNavController.instance.pendingSharedText.addListener(_onPendingSharedText);
    QuickNavController.instance.syncShellScreen('Dashboard');
    _scheduleFirstTimeSetupIfNeeded();
  }

  Future<void> _scheduleFirstTimeSetupIfNeeded() async {
    if (WidgetsBinding.instance.runtimeType.toString().contains('Test')) return;
    Future<void> runCheck() async {
      try {
        final prefs = await SharedPreferences.getInstance();
        if (prefs.getBool(FirstTimeSetupScreen.prefKeyCompleted) == true) return;
        final config = await StorageService.instance
            .getAccountBalanceConfig()
            .timeout(const Duration(seconds: 3));
        final txs = await StorageService.instance
            .getTransactions()
            .timeout(const Duration(seconds: 3));
        if (!mounted) return;
        if (config.isConfigured || txs.isNotEmpty) {
          await FirstTimeSetupScreen.markCompleted();
          return;
        }
        Navigator.of(context).push(
          MaterialPageRoute(
            settings: const RouteSettings(name: 'FirstTimeSetup'),
            builder: (_) => const FirstTimeSetupScreen(),
          ),
        );
      } catch (_) {}
    }

    if (AppLockGate.launchOverlayComplete.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) => runCheck());
    } else {
      void listener() {
        if (!AppLockGate.launchOverlayComplete.value) return;
        AppLockGate.launchOverlayComplete.removeListener(listener);
        WidgetsBinding.instance.addPostFrameCallback((_) => runCheck());
      }
      AppLockGate.launchOverlayComplete.addListener(listener);
    }
  }

  @override
  void dispose() {
    QuickNavController.instance.unregisterRootHandler(_handleRootNavigation);
    QuickNavController.instance.unregisterShellTabHandler(_handleShellTabRequest);
    QuickNavController.instance.pendingEditTransactions.removeListener(_onPendingEdit);
    QuickNavController.instance.pendingSharedUpiImages.removeListener(_onPendingSharedImages);
    QuickNavController.instance.pendingSharedText.removeListener(_onPendingSharedText);
    _historyRefreshNotifier.dispose();
    super.dispose();
  }

  void _onPendingSharedImages() {
    if (!mounted) return;
    final imgs = QuickNavController.instance.pendingSharedUpiImages.value;
    if (imgs != null && imgs.isNotEmpty && QuickNavController.instance.currentScreen != 'Entry') {
      _openEntryForm();
    }
  }

  void _onPendingSharedText() {
    if (!mounted) return;
    final txt = QuickNavController.instance.pendingSharedText.value;
    if (txt != null && txt.trim().isNotEmpty && QuickNavController.instance.currentScreen != 'Entry') {
      _openEntryForm();
    }
  }

  void _onPendingEdit() {
    if (!mounted) return;
    if (QuickNavController.instance.pendingEditTransactions.value != null) {
      _openEntryForm();
    }
  }

  bool _handleShellTabRequest(String label) {
    if (label == 'Dashboard' || label == 'Financial Health') {
      if (mounted) {
        Navigator.of(context).popUntil((r) => r.isFirst);
        QuickNavController.instance.syncShellScreen('Dashboard');
      }
      return true;
    }
    return false;
  }

  void _openEntryForm() {
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: 'Entry'),
        builder: (_) => TransactionFormScreen(
          onTransactionSaved: () => _historyRefreshNotifier.value++,
        ),
      ),
    );
  }

  void _handleRootNavigation(String label) {
    if (!mounted) return;
    switch (label) {
      case 'Dashboard':
      case 'Financial Health':
        Navigator.of(context).popUntil((r) => r.isFirst);
        QuickNavController.instance.syncShellScreen('Dashboard');
        break;
      case 'Entry':
        _openEntryForm();
        break;
      case 'Hub':
        Navigator.of(context).push(
          MaterialPageRoute(
            settings: const RouteSettings(name: 'Hub'),
            builder: (_) => const WorkspaceHubScreen(),
          ),
        );
        break;
      case 'History':
        Navigator.of(context).push(
          MaterialPageRoute(
            settings: const RouteSettings(name: 'History'),
            builder: (_) => TransactionHistoryScreen(
              refreshListenable: _historyRefreshNotifier,
            ),
          ),
        );
        break;
      case 'Balances':
        Navigator.of(context).push(
          MaterialPageRoute(
            settings: const RouteSettings(name: 'Balances'),
            builder: (_) => const AccountBalancesScreen(),
          ),
        );
        break;
      case 'Investments':
        Navigator.of(context).push(
          MaterialPageRoute(
            settings: const RouteSettings(name: 'Investments'),
            builder: (_) => const InvestmentsScreen(),
          ),
        );
        break;
      case 'AddInvestment':
        Navigator.of(context).push(
          MaterialPageRoute(
            settings: const RouteSettings(name: 'AddInvestment'),
            builder: (_) => const InvestmentFormScreen(),
          ),
        );
        break;
      case 'Borrowers':
        Navigator.of(context).push(
          MaterialPageRoute(
            settings: const RouteSettings(name: 'Borrowers'),
            builder: (_) => const BorrowersLedgerScreen(),
          ),
        );
        break;
      case 'Jars':
        Navigator.of(context).push(
          MaterialPageRoute(
            settings: const RouteSettings(name: 'Jars'),
            builder: (_) => const JarsScreen(),
          ),
        );
        break;
      case 'Invoices':
      case 'Invoice Manager':
        Navigator.of(context).push(
          MaterialPageRoute(
            settings: const RouteSettings(name: 'Invoices'),
            builder: (_) => const InvoiceManagerScreen(),
          ),
        );
        break;
      case 'EMIs':
      case 'Credit Card EMIs':
        Navigator.of(context).push(
          MaterialPageRoute(
            settings: const RouteSettings(name: 'EMIs'),
            builder: (_) => const EmiManagerScreen(),
          ),
        );
        break;
      case 'Masters':
      case 'Parameters':
        Navigator.of(context).push(
          MaterialPageRoute(
            settings: const RouteSettings(name: 'Parameters'),
            builder: (_) => const ManageDetailsScreen(),
          ),
        );
        break;
      case 'Templates':
        Navigator.of(context).push(
          MaterialPageRoute(
            settings: const RouteSettings(name: 'Templates'),
            builder: (_) => const ManageDetailsScreen(initialCategory: 'Templates'),
          ),
        );
        break;
      case 'Recurring':
        Navigator.of(context).push(
          MaterialPageRoute(
            settings: const RouteSettings(name: 'Recurring'),
            builder: (_) => const EmiManagerScreen(initialTabIndex: 1),
          ),
        );
        break;
      case 'API Keys':
        showAiSettingsDialog(context);
        break;
      case 'Vault':
        Navigator.of(context).push(
          MaterialPageRoute(
            settings: const RouteSettings(name: 'Vault'),
            builder: (_) => const VaultScreen(),
          ),
        );
        break;
      case 'Google Sheets':
        showProfileAccountSheet(context);
        break;
      default:
        TopIslandToast.showSnack(context, 
          SnackBar(
            content: Text('$label: Coming soon!', textAlign: TextAlign.center),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            duration: const Duration(seconds: 1),
          ),
        );
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final now = DateTime.now();
        if (_lastBackPressAt == null ||
            now.difference(_lastBackPressAt!) > const Duration(seconds: 2)) {
          _lastBackPressAt = now;
          TopIslandToast.show(
            context,
            message: 'Swipe or press back again to close the app',
            icon: Icons.exit_to_app_rounded,
            duration: const Duration(seconds: 2),
          );
        } else {
          SystemNavigator.pop();
        }
      },
      child: const FinancialHealthDashboardScreen(),
    );
  }
}
