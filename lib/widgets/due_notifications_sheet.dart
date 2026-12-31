import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/account_balance_model.dart';
import '../models/jar_model.dart';
import '../models/transaction_model.dart';
import '../models/vault_rule_model.dart';
import '../screens/vault_screen.dart';
import '../services/quick_nav_controller.dart';
import '../services/sms_listener_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme_colors.dart';
import '../utils/currency_formatter.dart';
import 'swipe_to_delete_wrapper.dart';
import 'top_island_toast.dart';

/// Shared purple-pink gradient Bell Notification pill (Form & Hub)
/// showing Credit Card Bills Due + Due Recurring Transactions.
class DueNotificationsBellButton extends StatefulWidget {
  final ValueChanged<CreditCardDueBill>? onPayBill;
  final void Function(RecurringTransaction r, bool isEdit)? onLoadRecurring;

  const DueNotificationsBellButton({
    super.key,
    this.onPayBill,
    this.onLoadRecurring,
  });

  @override
  State<DueNotificationsBellButton> createState() => _DueNotificationsBellButtonState();
}

class _DueNotificationsBellButtonState extends State<DueNotificationsBellButton> with WidgetsBindingObserver {
  final StorageService _storage = StorageService.instance;
  LiveAccountBalanceSummary? _liveSummary;
  List<RecurringTransaction> _recurrings = [];
  List<LiveJarSummary> _jarAlerts = [];
  List<({String formTitle, String entryTitle, ({bool isOverdue, int daysLeft, String label}) alert})> _vaultAlerts = [];
  List<UnloggedSmsTransaction> _unloggedSms = [];

  static const String _dismissedSmsPrefKey = 'sms_dismissed_keys_v1';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadData();
    _storage.transactionsNotifier.addListener(_loadData);
    _storage.balanceConfigNotifier.addListener(_loadData);
    _storage.emiPlansNotifier.addListener(_loadData);
    _storage.recurringNotifier.addListener(_loadData);
    SmsListenerService.instance.latestIncomingSms.addListener(_loadData);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadData();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _storage.transactionsNotifier.removeListener(_loadData);
    _storage.balanceConfigNotifier.removeListener(_loadData);
    _storage.emiPlansNotifier.removeListener(_loadData);
    _storage.recurringNotifier.removeListener(_loadData);
    SmsListenerService.instance.latestIncomingSms.removeListener(_loadData);
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      final results = await Future.wait<dynamic>([
        _storage.getLiveAccountBalances(),
        _storage.getRecurringTransactions(),
        _storage.getJars(),
        _storage.getTransactions(),
        SharedPreferences.getInstance(),
      ]);
      final jars = results[2] as List<JarDefinition>;
      final txs = results[3] as List<FinanceTransaction>;
      final prefs = results[4] as SharedPreferences;

      final jarSummaries = LiveJarSummary.calculateAll(
        jars: jars.where((j) => !j.isArchived).toList(),
        transactions: txs,
      );
      final jarAlerts = jarSummaries
          .where((s) => (s.monthlyUsageRatio ?? 0.0) >= 0.8)
          .toList();

      final List<({String formTitle, String entryTitle, ({bool isOverdue, int daysLeft, String label}) alert})> vaultAlerts = [];
      try {
        final tRaw = prefs.getString('vault_templates_v1');
        final rRaw = prefs.getString('vault_records_v1');
        if (tRaw != null && rRaw != null) {
          final templates = (jsonDecode(tRaw) as List<dynamic>)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          final records = (jsonDecode(rRaw) as List<dynamic>)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          for (final tmpl in templates) {
            final rawRules = (tmpl['rules'] as List<dynamic>?) ?? const [];
            if (rawRules.isEmpty) continue;
            final rules = rawRules
                .map((e) => VaultFormRule.fromJson(Map<String, dynamic>.from(e as Map)))
                .toList();
            final tmplId = tmpl['id'] as String? ?? '';
            final tmplTitle = tmpl['title'] as String? ?? 'Vault Form';
            final rawFields = (tmpl['fields'] as List<dynamic>?) ?? const [];
            final firstFieldId = rawFields.isNotEmpty
                ? Map<String, dynamic>.from(rawFields.first as Map)['id'] as String?
                : null;
            final matching = records.where((r) => (r['templateId'] as String?) == tmplId);
            for (final rec in matching) {
              final rawValues = (rec['values'] as Map?) ?? const {};
              final values = rawValues.map((k, v) => MapEntry(k.toString(), v?.toString() ?? ''));
              final alert = VaultRuleEngine.evaluateDueAlert(rules, values);
              if (alert != null) {
                final entryTitle = (firstFieldId != null &&
                        (values[firstFieldId] ?? '').isNotEmpty)
                    ? values[firstFieldId]!
                    : tmplTitle;
                vaultAlerts.add((
                  formTitle: tmplTitle,
                  entryTitle: entryTitle,
                  alert: alert,
                ));
              }
            }
          }
        }
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _liveSummary = results[0] as LiveAccountBalanceSummary;
        _recurrings = results[1] as List<RecurringTransaction>;
        _jarAlerts = jarAlerts;
        _vaultAlerts = vaultAlerts;
      });

      try {
        if (SmsListenerService.instance.isSupportedPlatform &&
            await SmsListenerService.instance.hasSmsPermission()) {
          final recentSms = await SmsListenerService.instance.getRecentBankSms();
          final dismissed = (prefs.getStringList(_dismissedSmsPrefKey) ?? const []).toSet();
          final manualOverrides = await SmsListenerService.instance.getManualStatusOverrides();
          final unloggedSms = SmsListenerService.findUnloggedSms(
            smsList: recentSms,
            transactions: txs,
            dismissedKeys: dismissed,
            manualOverrides: manualOverrides,
          );
          if (mounted) {
            setState(() => _unloggedSms = unloggedSms);
          }
        }
      } catch (_) {}
    } catch (_) {}
  }

  int get _dueRecurringCount {
    final now = DateTime.now();
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);
    return _recurrings.where((r) => !r.isPaused && !r.nextDueDate.isAfter(endOfToday)).length;
  }

  Future<void> _openSheet() async {
    _loadData();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final now = DateTime.now();
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF151932) : const Color(0xFFFFFBF8),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final isDarkInner = Theme.of(ctx).brightness == Brightness.dark;
            final currentDue = _recurrings
                .where((r) => !r.isPaused && !r.nextDueDate.isAfter(endOfToday))
                .toList();
            final dueBills = _liveSummary?.dueBills ?? [];
            final totalCount = currentDue.length +
                dueBills.length +
                _jarAlerts.length +
                _vaultAlerts.length +
                _unloggedSms.length;

            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.82,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              const Text('🔔', style: TextStyle(fontSize: 20)),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'Alerts & Reminders',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                    color: isDarkInner ? Colors.white : const Color(0xFF1E293B),
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (totalCount > 0) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEF4444),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '$totalCount',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 20),
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (totalCount == 0)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 36),
                        child: Center(
                          child: Column(
                            children: [
                              const Text('🎉', style: TextStyle(fontSize: 32)),
                              const SizedBox(height: 8),
                              Text(
                                'All caught up!\nNo pending credit card bills or recurring transactions.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: isDarkInner ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      Flexible(
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (dueBills.isNotEmpty) ...[
                                Row(
                                  children: [
                                    const Text('💳', style: TextStyle(fontSize: 16)),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Credit Card Bills Due (${dueBills.length})',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: isDarkInner ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                ...dueBills.map((bill) {
                                  final isOverdue = bill.isOverdue;
                                  final isDueToday = bill.isDueToday;

                                  final statusBgColor = isOverdue
                                      ? const Color(0xFFEF4444).withValues(alpha: 0.15)
                                      : (isDueToday
                                          ? const Color(0xFFF59E0B).withValues(alpha: 0.15)
                                          : const Color(0xFF3B82F6).withValues(alpha: 0.12));

                                  final statusTextColor = isOverdue
                                      ? const Color(0xFFEF4444)
                                      : (isDueToday ? const Color(0xFFF59E0B) : const Color(0xFF3B82F6));

                                  final statusLabel = isOverdue
                                      ? 'Overdue'
                                      : (isDueToday ? 'Due Today' : 'Due in ${bill.daysUntilDue}d');

                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 12),
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: isDarkInner ? const Color(0xFF1E2342) : Colors.white,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: isOverdue
                                            ? const Color(0xFFEF4444).withValues(alpha: 0.6)
                                            : (isDarkInner ? const Color(0xFF2E365E) : const Color(0xFFE2E8F0)),
                                        width: isOverdue ? 1.5 : 1.0,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: isDarkInner ? 0.3 : 0.05),
                                          blurRadius: 6,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Row(
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      bill.cardName,
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 15,
                                                        fontWeight: FontWeight.bold,
                                                        color: isDarkInner ? Colors.white : const Color(0xFF1E293B),
                                                      ),
                                                    ),
                                                  ),
                                                  if (bill.sharedGroupName != null && bill.sharedGroupName!.isNotEmpty) ...[
                                                    const SizedBox(width: 6),
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: isDarkInner ? const Color(0xFF312E81) : const Color(0xFFEEF2FF),
                                                        borderRadius: BorderRadius.circular(6),
                                                      ),
                                                      child: Text(
                                                        bill.sharedGroupName!,
                                                        style: const TextStyle(
                                                          fontSize: 10,
                                                          fontWeight: FontWeight.bold,
                                                          color: Color(0xFF4F46E5),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                              decoration: BoxDecoration(
                                                color: statusBgColor,
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                statusLabel,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                  color: statusTextColor,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: isDarkInner ? const Color(0xFF151932) : const Color(0xFFF8FAFC),
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'Billed Amount',
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      color: isDarkInner ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    '₹${IndianCurrency.format(bill.billedAmount)}',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight: FontWeight.w600,
                                                      color: isDarkInner ? Colors.white70 : const Color(0xFF334155),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              if (bill.paidAmount > 0)
                                                Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      'Paid So Far',
                                                      style: TextStyle(
                                                        fontSize: 10,
                                                        color: isDarkInner ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      '₹${IndianCurrency.format(bill.paidAmount)}',
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        fontWeight: FontWeight.w600,
                                                        color: Color(0xFF10B981),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              Column(
                                                crossAxisAlignment: CrossAxisAlignment.end,
                                                children: [
                                                  const Text(
                                                    'Remaining Due',
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      fontWeight: FontWeight.bold,
                                                      color: Color(0xFFEF4444),
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    '₹${IndianCurrency.format(bill.remainingDue)}',
                                                    style: const TextStyle(
                                                      fontSize: 14,
                                                      fontWeight: FontWeight.bold,
                                                      color: Color(0xFFEF4444),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          'Due Date: ${FinanceTransaction.formatDate(bill.dueDate)}',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: isDarkInner ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.end,
                                          children: [
                                            OutlinedButton.icon(
                                              style: OutlinedButton.styleFrom(
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                                visualDensity: VisualDensity.compact,
                                                side: BorderSide(
                                                  color: isDarkInner ? const Color(0xFF475569) : const Color(0xFFCBD5E1),
                                                ),
                                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                              ),
                                              icon: const Icon(Icons.check_circle_outline_rounded, size: 15, color: Color(0xFF10B981)),
                                              label: Text(
                                                'Mark Paid',
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: isDarkInner ? Colors.white70 : const Color(0xFF334155),
                                                ),
                                              ),
                                              onPressed: () async {
                                                await _storage.markCreditCardBillPaid(bill.cardName, bill.cycleKey);
                                                await _loadData();
                                                setSheetState(() {});
                                                if (mounted) {
                                                  TopIslandToast.show(
                                                    context,
                                                    message: 'Marked ${bill.cardName} bill as paid',
                                                    backgroundColor: const Color(0xFF10B981),
                                                    icon: Icons.check_circle_outline_rounded,
                                                    duration: const Duration(seconds: 4),
                                                    actionLabel: 'Undo',
                                                    onAction: () async {
                                                      await _storage.markCreditCardBillUnpaid(bill.cardName);
                                                      await _loadData();
                                                    },
                                                  );
                                                }
                                                if ((_liveSummary?.totalDueBillsCount ?? 0) + currentDue.length == 0) {
                                                  if (ctx.mounted) Navigator.of(ctx).pop();
                                                }
                                              },
                                            ),
                                            const SizedBox(width: 8),
                                            ElevatedButton.icon(
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: const Color(0xFF3730A3),
                                                foregroundColor: Colors.white,
                                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                                visualDensity: VisualDensity.compact,
                                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                              ),
                                              icon: const Icon(Icons.flash_on_rounded, size: 15, color: Colors.amber),
                                              label: const Text(
                                                'Pay Bill',
                                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                              ),
                                              onPressed: () async {
                                                Navigator.of(ctx).pop();
                                                if (widget.onPayBill != null) {
                                                  widget.onPayBill!(bill);
                                                } else {
                                                  String? bestAccount;
                                                  double bestBalance = double.negativeInfinity;
                                                  try {
                                                    final summary = await StorageService.instance.getLiveAccountBalances();
                                                    for (final entry in summary.bankBalances.entries) {
                                                      if (entry.value > bestBalance) {
                                                        bestBalance = entry.value;
                                                        bestAccount = entry.key;
                                                      }
                                                    }
                                                  } catch (_) {}
                                                  if (bestAccount != null && mounted) {
                                                    TopIslandToast.show(
                                                      context,
                                                      message: 'Suggested: $bestAccount (₹${IndianCurrency.format(bestBalance)}) for ${bill.cardName}',
                                                      backgroundColor: const Color(0xFF3730A3),
                                                      icon: Icons.auto_awesome_rounded,
                                                    );
                                                  }
                                                  QuickNavController.instance.openEntryWithDraft(
                                                    EntryDraft(
                                                      flow: 'Transfer',
                                                      purpose: 'Self Transfer',
                                                      narration: 'Cleared Card Bill',
                                                      amount: bill.remainingDue,
                                                      isSelfTransfer: true,
                                                      fromAccount: bestAccount,
                                                      fromPaymentType: bestAccount != null ? 'Net' : null,
                                                      toPaymentType: 'Credit',
                                                      toAccount: bill.cardName,
                                                    ),
                                                  );
                                                }
                                              },
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                              ],
                              if (currentDue.isNotEmpty) ...[
                                if (dueBills.isNotEmpty) const SizedBox(height: 12),
                                Row(
                                  children: [
                                    const Text('⏰', style: TextStyle(fontSize: 16)),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Recurring Transactions (${currentDue.length})',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: isDarkInner ? const Color(0xFF38BDF8) : const Color(0xFF4338CA),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                ListView.separated(
                                  physics: const NeverScrollableScrollPhysics(),
                                  shrinkWrap: true,
                                  itemCount: currentDue.length,
                                  separatorBuilder: (_, _) => Divider(
                                    color: isDarkInner ? const Color(0xFF262C54) : const Color(0xFFF1E5DC),
                                  ),
                                  itemBuilder: (_, idx) {
                                    final r = currentDue[idx];
                                    final isDue = !r.nextDueDate.isAfter(endOfToday);
                                    final recBorder = Border.all(
                                      color: isDue
                                          ? (isDarkInner ? const Color(0xFFF59E0B) : const Color(0xFFFCD34D))
                                          : (isDarkInner ? const Color(0xFF2C3360) : const Color(0xFFE2E8F0)),
                                      width: isDue ? 1.5 : 1.0,
                                    );
                                    return SwipeToDeleteWrapper(
                                      key: ValueKey('recurring_${r.id}'),
                                      borderRadius: BorderRadius.circular(12),
                                      margin: const EdgeInsets.symmetric(vertical: 4),
                                      backgroundBorder: recBorder,
                                      rightLabel: 'EDIT',
                                      onSwipeRight: () {
                                        Navigator.of(ctx).pop();
                                        if (widget.onLoadRecurring != null) {
                                          widget.onLoadRecurring!(r, true);
                                        } else {
                                          QuickNavController.instance.pendingRecurring.value = (recurring: r, isForEdit: true);
                                          QuickNavController.instance.navigateTo('Entry');
                                        }
                                      },
                                      onDelete: () async {
                                        await _storage.deleteRecurringTransaction(r.id);
                                        await _loadData();
                                        setSheetState(() {});
                                        if (mounted) {
                                          TopIslandToast.show(
                                            context,
                                            message: 'Deleted recurrence: "${r.narration}"',
                                            backgroundColor: const Color(0xFFEF4444),
                                            icon: Icons.delete_outline_rounded,
                                          );
                                        }
                                      },
                                      child: InkWell(
                                        onTap: () {
                                          Navigator.of(ctx).pop();
                                          if (widget.onLoadRecurring != null) {
                                            widget.onLoadRecurring!(r, false);
                                          } else {
                                            QuickNavController.instance.pendingRecurring.value = (recurring: r, isForEdit: false);
                                            QuickNavController.instance.navigateTo('Entry');
                                          }
                                        },
                                        borderRadius: BorderRadius.circular(12),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                          decoration: BoxDecoration(
                                            color: isDarkInner
                                                ? (isDue ? const Color(0xFF262C54) : const Color(0xFF1E2442))
                                                : (isDue ? const Color(0xFFFEF3C7) : Colors.white),
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: Row(
                                            children: [
                                              CircleAvatar(
                                                radius: 16,
                                                backgroundColor: isDue
                                                    ? const Color(0xFFF59E0B).withValues(alpha: 0.15)
                                                    : const Color(0xFF64748B).withValues(alpha: 0.15),
                                                child: Text(
                                                  isDue ? '⏰' : '⏳',
                                                  style: const TextStyle(fontSize: 16),
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      r.narration.isNotEmpty ? r.narration : 'Recurring Payment',
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontWeight: FontWeight.bold,
                                                        fontSize: 14,
                                                        color: isDarkInner ? Colors.white : const Color(0xFF1E293B),
                                                      ),
                                                    ),
                                                    const SizedBox(height: 3),
                                                    Row(
                                                      children: [
                                                        Text(
                                                          FinanceTransaction.formatDate(r.nextDueDate),
                                                          style: TextStyle(
                                                            fontSize: 12,
                                                            fontWeight: FontWeight.w600,
                                                            color: isDue
                                                                ? (isDarkInner ? const Color(0xFFFCD34D) : const Color(0xFFB45309))
                                                                : (isDarkInner ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
                                                          ),
                                                        ),
                                                        if (isDue) ...[
                                                          const SizedBox(width: 6),
                                                          Container(
                                                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                                            decoration: BoxDecoration(
                                                              color: const Color(0xFFEF4444),
                                                              borderRadius: BorderRadius.circular(4),
                                                            ),
                                                            child: const Text(
                                                              'DUE',
                                                              style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                                                            ),
                                                          ),
                                                        ],
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Text(
                                                '₹${IndianCurrency.formatSmart(r.totalAmount)}',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 15,
                                                  color: isDarkInner ? const Color(0xFF34D399) : const Color(0xFF059669),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                              if (_vaultAlerts.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    const Text('🔐', style: TextStyle(fontSize: 16)),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Vault Form Alerts (${_vaultAlerts.length})',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: isDarkInner ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                ..._vaultAlerts.map((va) {
                                  final isOverdue = va.alert.isOverdue;
                                  final badgeColor = isOverdue
                                      ? const Color(0xFFEF4444)
                                      : const Color(0xFFF59E0B);
                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: isDarkInner ? const Color(0xFF1E2342) : Colors.white,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: badgeColor.withValues(alpha: 0.5),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '${va.formTitle} • ${va.entryTitle}',
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700,
                                                  color: isDarkInner ? Colors.white : const Color(0xFF0F172A),
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                va.alert.label,
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: badgeColor,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        TextButton(
                                          onPressed: () {
                                            Navigator.of(ctx).pop();
                                            Navigator.of(context).push(
                                              MaterialPageRoute(
                                                builder: (_) => const VaultScreen(),
                                              ),
                                            );
                                          },
                                          child: const Text('Open Vault'),
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                              ],
                              if (_jarAlerts.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    const Text('🏺', style: TextStyle(fontSize: 16)),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Jar Monthly Targets (${_jarAlerts.length})',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: isDarkInner ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                ..._jarAlerts.map((js) {
                                  final ratio = js.monthlyUsageRatio ?? 0.0;
                                  final pct = (ratio * 100).round();
                                  final isExceeded = ratio >= 1.0;
                                  final badgeColor = isExceeded
                                      ? const Color(0xFFEF4444)
                                      : const Color(0xFFF59E0B);
                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: isDarkInner ? const Color(0xFF1E2342) : Colors.white,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: badgeColor.withValues(alpha: 0.5),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                js.jar.name,
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700,
                                                  color: isDarkInner ? Colors.white : const Color(0xFF0F172A),
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                'Used ₹${IndianCurrency.formatSmart(js.currentMonthOut)} of ₹${IndianCurrency.formatSmart(js.jar.monthlyTarget!)} ($pct%)',
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: badgeColor,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: badgeColor.withValues(alpha: 0.15),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            isExceeded ? 'Exceeded' : '80%+ Cap',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: badgeColor,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                              ],
                              if (_unloggedSms.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    const Text('📩', style: TextStyle(fontSize: 16)),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Unlogged Bank SMS (${_unloggedSms.length})',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: isDarkInner ? const Color(0xFF93C5FD) : const Color(0xFF2563EB),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                ..._unloggedSms.map((item) {
                                  final isDeposit = item.flow == 'Deposit';
                                  final amtColor = isDeposit
                                      ? const Color(0xFF10B981)
                                      : const Color(0xFFEF4444);
                                  return GestureDetector(
                                    onLongPress: () => _showFullSmsDialog(item, isDarkInner),
                                    child: Container(
                                      margin: const EdgeInsets.only(bottom: 10),
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: isDarkInner ? const Color(0xFF1E2342) : Colors.white,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: const Color(0xFF3B82F6).withValues(alpha: 0.4),
                                        ),
                                      ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                '${item.sms.sender} • ${DateFormat('dd MMM, hh:mm a').format(item.date)}',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  color: isDarkInner ? Colors.white : const Color(0xFF0F172A),
                                                ),
                                              ),
                                            ),
                                            Text(
                                              '${isDeposit ? '+' : '-'}₹${IndianCurrency.formatSmart(item.amount)}',
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w800,
                                                color: amtColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          item.sms.body,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: isDarkInner ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.end,
                                          children: [
                                            TextButton(
                                              onPressed: () async {
                                                final prefs = await SharedPreferences.getInstance();
                                                final list = List<String>.from(
                                                  prefs.getStringList(_dismissedSmsPrefKey) ?? const [],
                                                );
                                                if (!list.contains(item.key)) {
                                                  list.add(item.key);
                                                  await prefs.setStringList(_dismissedSmsPrefKey, list);
                                                }
                                                if (mounted) {
                                                  setState(() {
                                                    _unloggedSms = _unloggedSms
                                                        .where((e) => e.key != item.key)
                                                        .toList();
                                                  });
                                                  setSheetState(() {});
                                                }
                                              },
                                              child: const Text('Dismiss'),
                                            ),
                                            const SizedBox(width: 6),
                                            FilledButton.icon(
                                              style: FilledButton.styleFrom(
                                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                                visualDensity: VisualDensity.compact,
                                              ),
                                              icon: const Icon(Icons.add_rounded, size: 16),
                                              label: const Text('Log Now', style: TextStyle(fontSize: 12)),
                                              onPressed: () {
                                                Navigator.of(ctx).pop();
                                                QuickNavController.instance.openEntryWithDraft(
                                                  EntryDraft(autoFillSms: item.sms.body),
                                                );
                                              },
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                                }),
                              ],
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalDueCount = (_liveSummary?.totalDueBillsCount ?? 0) +
        _dueRecurringCount +
        _jarAlerts.length +
        _vaultAlerts.length +
        _unloggedSms.length;
    if (totalDueCount <= 0) return const SizedBox.shrink();

    final colors = AppThemeColors.of(context);
    return InkWell(
      onTap: _openSheet,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          gradient: colors.heroGradient,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: colors.heroGradStart.withValues(alpha: 0.30),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            const Text('🔔', style: TextStyle(fontSize: 15)),
            Positioned(
              top: 2,
              right: 2,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0.5),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$totalDueCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 8.5,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showFullSmsDialog(UnloggedSmsTransaction item, bool isDark) async {
    await showDialog<void>(
      context: context,
      builder: (dCtx) => Dialog(
        backgroundColor: isDark ? const Color(0xFF151932) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: const Color(0xFF4F46E5).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.sms_rounded, color: Color(0xFF4F46E5), size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.sms.sender,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          DateFormat('dd MMM yyyy, hh:mm a').format(item.date),
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => Navigator.of(dCtx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxHeight: 240),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E2448) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.withValues(alpha: 0.18)),
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    item.sms.body,
                    style: const TextStyle(fontSize: 13.5, height: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        side: BorderSide(color: const Color(0xFF059669).withValues(alpha: 0.45)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.check_circle_outline_rounded, size: 17, color: Color(0xFF059669)),
                      label: const Text(
                        'Mark Logged',
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF059669)),
                      ),
                      onPressed: () async {
                        await SmsListenerService.instance.setManualStatusOverride(item.sms.uniqueKey, true);
                        if (dCtx.mounted) Navigator.of(dCtx).pop();
                        if (mounted) {
                          setState(() {
                            _unloggedSms = _unloggedSms.where((x) => x.key != item.key).toList();
                          });
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF4F46E5),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.bolt_rounded, size: 17),
                      label: const Text('Log Now', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                      onPressed: () {
                        Navigator.of(dCtx).pop();
                        Navigator.of(context).pop();
                        QuickNavController.instance.openEntryWithDraft(
                          EntryDraft(autoFillSms: item.sms.body),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
