import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/quick_nav_controller.dart';
import '../theme/app_theme_colors.dart';

class WalkthroughStep {
  final String screenLabel;
  final String? navigateTo;
  final IconData icon;
  final List<Color> gradient;
  final String gestureBadge;
  final String title;
  final String instruction;
  final String tip;

  const WalkthroughStep({
    required this.screenLabel,
    this.navigateTo,
    required this.icon,
    required this.gradient,
    required this.gestureBadge,
    required this.title,
    required this.instruction,
    required this.tip,
  });
}

class InteractiveTourController {
  InteractiveTourController._();
  static final InteractiveTourController instance = InteractiveTourController._();

  final ValueNotifier<bool> isActive = ValueNotifier<bool>(false);
  final ValueNotifier<int> currentStep = ValueNotifier<int>(0);
  final ValueNotifier<bool> dockAtTop = ValueNotifier<bool>(false);

  static const List<WalkthroughStep> steps = [
    WalkthroughStep(
      screenLabel: 'Dashboard',
      navigateTo: 'Dashboard',
      icon: Icons.analytics_rounded,
      gradient: [Color(0xFF4F46E5), Color(0xFF3B82F6)],
      gestureBadge: '👆 Tap Cards',
      title: 'Net Liquidity & Net Worth',
      instruction:
          'Your hero card calculates live Assets (Banks + Cash + Wallets) minus Credit Card dues, plus Investments & Net Worth.',
      tip: 'Tap the Investments / Net Worth line anytime to jump straight to your portfolio.',
    ),
    WalkthroughStep(
      screenLabel: 'Dashboard',
      navigateTo: 'Dashboard',
      icon: Icons.swap_horiz_rounded,
      gradient: [Color(0xFF4F46E5), Color(0xFF06B6D4)],
      gestureBadge: '👆 Tap Toggle',
      title: 'Full Statement vs Monthly Sheet',
      instruction:
          'Tap the "Passbook | Personal Transactions" / sheet switcher to toggle gauges, burn rate, and breakdowns.',
      tip: 'Net Liquidity always stays anchored to your Full Statement.',
    ),
    WalkthroughStep(
      screenLabel: 'Dashboard',
      navigateTo: 'Dashboard',
      icon: Icons.show_chart_rounded,
      gradient: [Color(0xFF2563EB), Color(0xFF10B981)],
      gestureBadge: '👈👉 Swipe Chart',
      title: '6-Month Cash Flow & Obligations',
      instruction:
          'Swipe left or right on the 6-Month Cash Flow chart to inspect older months, or tap Month | Year to switch views.',
      tip: 'Scroll down to see Top Purposes, Monthly Budgets, and Next 30 Days Obligations.',
    ),
    WalkthroughStep(
      screenLabel: 'Top Bar',
      navigateTo: 'Dashboard',
      icon: Icons.account_circle_rounded,
      gradient: [Color(0xFF0EA5E9), Color(0xFF6366F1)],
      gestureBadge: '👆 Tap Avatar',
      title: 'Google Sheets, Gmail & Backup',
      instruction:
          'Tap your Profile Avatar (top-left) to connect Google Sheets, enable sub-₹500 Gmail bank alerts, PIN Lock, or Local JSON Backup.',
      tip: 'You can also replay this Interactive Tour from the Profile sheet anytime.',
    ),
    WalkthroughStep(
      screenLabel: 'Top Bar',
      navigateTo: 'Dashboard',
      icon: Icons.notifications_active_rounded,
      gradient: [Color(0xFF7C3AED), Color(0xFFEC4899)],
      gestureBadge: '👆 Tap Bell',
      title: 'Alerts & Reminders Bell',
      instruction:
          'When due items exist, tap the purple Bell icon to review Unlogged Bank SMS, Gmail alerts, Due CC Bills, Budgets, and Due SIP/SWPs.',
      tip: 'Tap "Log Now" on any SMS or Email alert to auto-fill Smart Entry.',
    ),
    WalkthroughStep(
      screenLabel: 'Global FAB',
      navigateTo: 'Dashboard',
      icon: Icons.add_circle_rounded,
      gradient: [Color(0xFFFF5C38), Color(0xFFEC4899)],
      gestureBadge: '👆 Tap +  •  ✋ Drag',
      title: 'Speed-Dial + FAB & AI Button',
      instruction:
          'Tap the orange + button on any screen to add a Transaction, Investment, Invoice, or EMI. Drag the + or ✨ AI button to move them.',
      tip: 'Try tapping + right now to see all quick actions!',
    ),
    WalkthroughStep(
      screenLabel: 'Smart Entry',
      navigateTo: 'Entry',
      icon: Icons.edit_note_rounded,
      gradient: [Color(0xFF4F46E5), Color(0xFFEC4899)],
      gestureBadge: '👆 Tap Modes',
      title: 'Withdraw, Deposit, Split & Recurring',
      instruction:
          'Switch between Withdraw, Deposit, and Self Transfer. Use 🔖 for Templates, ⌛ for Recurring/EMIs, and ⚖️ for Split Mode.',
      tip: 'Swipe or tap chips to tag Purposes, Spent For, and Jars.',
    ),
    WalkthroughStep(
      screenLabel: 'Smart Entry',
      navigateTo: 'Entry',
      icon: Icons.document_scanner_rounded,
      gradient: [Color(0xFF00C9A7), Color(0xFF0EA5E9)],
      gestureBadge: '🎙️ Voice  •  📤 Share',
      title: 'AI Auto-Fill & UPI Screenshot Share',
      instruction:
          'Share payment screenshots directly to DhanPusthak from PhonePe, GPay, BHIM, etc. to auto-fill the form using AI—or use Voice/SMS paste.',
      tip: 'Configure Gemini or Groq API keys in Hub → API Keys for AI extraction.',
    ),
    WalkthroughStep(
      screenLabel: 'Smart Entry',
      navigateTo: 'Entry',
      icon: Icons.payments_rounded,
      gradient: [Color(0xFF2563EB), Color(0xFF06B6D4)],
      gestureBadge: '👆 Select Mode',
      title: 'Payment Modes & Denominations',
      instruction:
          'Pick UPI (with inline UPI app), Credit, Debit Card, Account (NEFT / IMPS / RTGS), Cash (3×3 note grid), Wallets, Rewards, or Charges.',
      tip: 'Use "+ Add Payment Mode" to split a single bill across multiple accounts.',
    ),
    WalkthroughStep(
      screenLabel: 'Balances & Limits',
      navigateTo: 'Balances',
      icon: Icons.account_balance_rounded,
      gradient: [Color(0xFF2563EB), Color(0xFF06B6D4)],
      gestureBadge: '🔄 Pull to Refresh',
      title: 'Bank Accounts & Monthly Avg Balance',
      instruction:
          'Track live bank balances and Monthly Average Balance (MAB) with daily target hints so you never miss minimum balance rules.',
      tip: 'Pull down to refresh balances or use the search bar to filter accounts.',
    ),
    WalkthroughStep(
      screenLabel: 'Balances & Limits',
      navigateTo: 'Balances',
      icon: Icons.credit_card_rounded,
      gradient: [Color(0xFF4338CA), Color(0xFFEC4899)],
      gestureBadge: '👈👉 Swipe Tabs  •  ✏️ Edit',
      title: 'Swipe Cards, Cash Audit & Wallets',
      instruction:
          'Swipe left/right across Bank Accounts, Credit Cards (Shared Limits & Mark Paid), Cash In Hand (3×3 audit), Wallets, and Rewards.',
      tip: 'Tap "Edit" in the top-right to update opening balances, card limits, or MAB targets.',
    ),
    WalkthroughStep(
      screenLabel: 'Investments',
      navigateTo: 'Investments',
      icon: Icons.trending_up_rounded,
      gradient: [Color(0xFF047857), Color(0xFF10B981)],
      gestureBadge: '👆 Tap Holding',
      title: 'Unified Portfolio, Live Quotes & XIRR',
      instruction:
          'Track FD, RD, Mutual Funds, Stocks, Gold/SGB, PPF, and NPS with live NSE/BSE & AMFI quotes, Day P&L, and Portfolio XIRR.',
      tip: 'Tap any holding card to view Lot Breakdown, Unified Ledger, and Record Txn.',
    ),
    WalkthroughStep(
      screenLabel: 'Investments',
      navigateTo: 'Investments',
      icon: Icons.repeat_rounded,
      gradient: [Color(0xFF059669), Color(0xFF0EA5E9)],
      gestureBadge: '👈👉 Swipe Tabs',
      title: 'SIP & SWP Mandates (Swipeable)',
      instruction:
          'Swipe left on Investments to switch to SIP & SWP. Tap Execute, Skip, or Pause, and tap a plan for FIFO STCG/LTCG & XIRR.',
      tip: 'Tap "+ New SIP / SWP" (or + FAB → Investment) to swipe between Holding | SIP | SWP.',
    ),
    WalkthroughStep(
      screenLabel: 'History',
      navigateTo: 'History',
      icon: Icons.receipt_long_rounded,
      gradient: [Color(0xFFEC4899), Color(0xFFF43F5E)],
      gestureBadge: '👈👉 Swipe Tabs',
      title: 'Passbook & Personal Transactions',
      instruction:
          'Swipe left/right between Passbook and Personal Transactions. Use the search bar and filter chips to slice by date, account, or purpose.',
      tip: 'Tap the filter icon to narrow down by flow, payment mode, or amount.',
    ),
    WalkthroughStep(
      screenLabel: 'History',
      navigateTo: 'History',
      icon: Icons.checklist_rounded,
      gradient: [Color(0xFF7C3AED), Color(0xFFF43F5E)],
      gestureBadge: '👇 Long Press  •  👉 Swipe Row',
      title: 'Bulk Edit, Equal Split & Swipe Actions',
      instruction:
          'Long-press any transaction to select multiple items for Bulk Edit or Equal Share Split. Swipe a row to edit/load or delete.',
      tip: 'Multi-mode split transactions are automatically protected during Bulk Edit.',
    ),
    WalkthroughStep(
      screenLabel: 'Command Hub',
      navigateTo: 'Hub',
      icon: Icons.grid_view_rounded,
      gradient: [Color(0xFF6366F1), Color(0xFFEC4899)],
      gestureBadge: '👆 Tap Grid',
      title: 'Command Hub & Replay Tour',
      instruction:
          'The Command Hub groups every workspace in one Bento grid. Tap the 🧭 compass icon in the top-right anytime to rerun this tour.',
      tip: 'Every module—including Investments, Vault, Jars, and API Keys—is one tap away.',
    ),
    WalkthroughStep(
      screenLabel: 'Side Pill',
      navigateTo: 'Hub',
      icon: Icons.swipe_rounded,
      gradient: [Color(0xFF4F46E5), Color(0xFF00C9A7)],
      gestureBadge: '✋ Hold & Slide  •  👈 Swipe Inward',
      title: '4-Edge Floating Side Pill',
      instruction:
          'Tap or swipe inward on the edge pill to open the quick dock, or Hold & Slide to jump to any screen. Customize edge & drag-reorder items!',
      tip: 'Drag the pill to any of the 4 screen edges to suit your thumb reach.',
    ),
    WalkthroughStep(
      screenLabel: 'Borrowers & EMIs',
      navigateTo: 'Borrowers',
      icon: Icons.people_alt_rounded,
      gradient: [Color(0xFF3730A3), Color(0xFF6366F1)],
      gestureBadge: '👈👉 Swipe Tabs',
      title: 'Borrowers Ledger & EMIs',
      instruction:
          'Swipe between Dashboard, Entries, and Events. Tap Settle Up to record repayments or export date-filtered PDF statements.',
      tip: 'Open EMIs from Hub or + FAB → EMI to convert card spends or track Recurring tenures.',
    ),
    WalkthroughStep(
      screenLabel: 'Invoice Studio',
      navigateTo: 'Invoices',
      icon: Icons.document_scanner_rounded,
      gradient: [Color(0xFFFF5C38), Color(0xFFF59E0B)],
      gestureBadge: '📷 Scan / Upload',
      title: 'Invoice Studio & Itemized Bills',
      instruction:
          'Scan or upload paper receipts with OCR & AI extraction to track item prices, taxes, discounts, and dealer history.',
      tip: 'Link scanned invoices directly to transactions from the + FAB.',
    ),
    WalkthroughStep(
      screenLabel: 'Jars, Vault & AI',
      navigateTo: 'Jars',
      icon: Icons.savings_rounded,
      gradient: [Color(0xFF10B981), Color(0xFF06B6D4)],
      gestureBadge: '✨ Tap AI  •  🔐 Vault',
      title: 'Jars, Encrypted Vault & Voice AI',
      instruction:
          'Track pooled Jars here, store sensitive docs in the AES-256 Encrypted Vault (in Hub), and tap ✨ anytime for DhanPusthak Voice AI (EN/TE).',
      tip: 'You\'re all set! Tap Finish to start using DhanPusthak.',
    ),
  ];

  void start({int stepIndex = 0}) {
    final idx = stepIndex.clamp(0, steps.length - 1);
    currentStep.value = idx;
    isActive.value = true;
    final target = steps[idx].navigateTo;
    if (target != null) {
      QuickNavController.instance.navigateTo(target);
    }
  }

  void goToStep(int index) {
    if (index < 0 || index >= steps.length) return;
    HapticFeedback.selectionClick();
    currentStep.value = index;
    final target = steps[index].navigateTo;
    if (target != null) {
      QuickNavController.instance.navigateTo(target);
    }
  }

  void next() {
    if (currentStep.value >= steps.length - 1) {
      stop();
    } else {
      goToStep(currentStep.value + 1);
    }
  }

  void previous() {
    if (currentStep.value > 0) {
      goToStep(currentStep.value - 1);
    }
  }

  void toggleDockPosition() {
    dockAtTop.value = !dockAtTop.value;
  }

  void stop() {
    isActive.value = false;
  }
}

Future<void> showAppFeatureTour(BuildContext context) async {
  InteractiveTourController.instance.start();
}

class InteractiveTourOverlay extends StatelessWidget {
  const InteractiveTourOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = InteractiveTourController.instance;
    return ValueListenableBuilder<bool>(
      valueListenable: ctrl.isActive,
      builder: (_, active, _) {
        if (!active) return const SizedBox.shrink();
        return ValueListenableBuilder<int>(
          valueListenable: ctrl.currentStep,
          builder: (_, stepIdx, _) {
            return ValueListenableBuilder<bool>(
              valueListenable: ctrl.dockAtTop,
              builder: (ctx, atTop, _) {
                final step = InteractiveTourController.steps[stepIdx];
                final isDark = Theme.of(ctx).brightness == Brightness.dark;
                final colors = AppThemeColors.of(ctx);
                final cardBg = isDark ? const Color(0xF2151932) : const Color(0xFAFFFFFF);
                final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
                final textSecondary = isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);
                final isLast = stepIdx == InteractiveTourController.steps.length - 1;

                return Positioned(
                  left: 12,
                  right: 12,
                  top: atTop ? MediaQuery.of(ctx).padding.top + 58 : null,
                  bottom: atTop ? null : MediaQuery.of(ctx).padding.bottom + 14,
                  child: Material(
                    color: Colors.transparent,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: step.gradient.first.withValues(alpha: 0.45),
                          width: 1.4,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.22),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(colors: step.gradient),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${step.screenLabel} · ${stepIdx + 1}/${InteractiveTourController.steps.length}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: step.gradient.first.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    step.gestureBadge,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: step.gradient.first,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: atTop ? 'Move card to bottom' : 'Move card to top',
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                icon: Icon(
                                  atTop ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                                  size: 16,
                                  color: textSecondary,
                                ),
                                onPressed: ctrl.toggleDockPosition,
                              ),
                              IconButton(
                                tooltip: 'End Tour',
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                icon: Icon(Icons.close_rounded, size: 18, color: textSecondary),
                                onPressed: ctrl.stop,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 15,
                                backgroundColor: step.gradient.first.withValues(alpha: 0.14),
                                child: Icon(step.icon, size: 17, color: step.gradient.first),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  step.title,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    color: textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            step.instruction,
                            style: TextStyle(fontSize: 12.5, height: 1.35, color: textPrimary),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '💡 ${step.tip}',
                            style: TextStyle(fontSize: 11.5, color: textSecondary),
                          ),
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              value: (stepIdx + 1) / InteractiveTourController.steps.length,
                              minHeight: 4,
                              backgroundColor: textSecondary.withValues(alpha: 0.15),
                              valueColor: AlwaysStoppedAnimation<Color>(colors.primaryGradStart),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              if (stepIdx > 0)
                                OutlinedButton(
                                  onPressed: ctrl.previous,
                                  style: OutlinedButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(horizontal: 12),
                                  ),
                                  child: const Text('Back', style: TextStyle(fontSize: 12)),
                                )
                              else
                                TextButton(
                                  onPressed: ctrl.stop,
                                  style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                  ),
                                  child: const Text('Skip Tour', style: TextStyle(fontSize: 12)),
                                ),
                              const Spacer(),
                              FilledButton(
                                onPressed: ctrl.next,
                                style: FilledButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                ),
                                child: Text(
                                  isLast ? 'Finish' : 'Next',
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}
