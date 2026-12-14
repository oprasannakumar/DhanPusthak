import 'package:flutter/material.dart';
import '../models/transaction_model.dart';
import '../services/storage_service.dart';
import '../theme/app_theme_colors.dart';
import 'calculator_keyboard_sheet.dart';
import 'glass_surface.dart';
import 'other_input_dialog.dart';
import 'popup_select_field.dart';
import 'swipe_to_delete_wrapper.dart';

class PaymentBreakdownCard extends StatefulWidget {
  final int index;
  final PaymentBreakdown breakdown;
  final List<String> availableAccounts;
  final VoidCallback onChanged;
  final VoidCallback onDelete;
  final bool isOnlyMode;
  final List<String> customAccountSuggestions;

  const PaymentBreakdownCard({
    super.key,
    required this.index,
    required this.breakdown,
    required this.availableAccounts,
    required this.onChanged,
    required this.onDelete,
    this.isOnlyMode = false,
    this.customAccountSuggestions = const [],
  });

  @override
  State<PaymentBreakdownCard> createState() => _PaymentBreakdownCardState();
}

class _PaymentBreakdownCardState extends State<PaymentBreakdownCard> {
  late TextEditingController _amountController;
  late TextEditingController _otherAccountController;
  final Map<int, TextEditingController> _denomControllers = {};

  static const List<String> paymentTypes = [
    'Cash',
    'Charges',
    'Credit Card',
    'Debit Card',
    'Net',
    'Rewards',
    'UPI',
    'Wallets',
  ];

  static const List<String> upiApps = [
    'PhonePe',
    'GPay',
    'Paytm',
    'BHIM',
    'CRED',
    'Amazon Pay',
    'Super.money',
    'Navi',
    'Other',
  ];

  static const String _manageUpiAppsLabel = '⚙ Manage UPI Apps';
  List<String> _upiApps = List<String>.from(upiApps);

  @override
  void initState() {
    super.initState();
    _loadUpiApps();
    _amountController = TextEditingController(
      text: widget.breakdown.amount != 0
          ? (widget.breakdown.amount.truncateToDouble() == widget.breakdown.amount
              ? widget.breakdown.amount.toInt().toString()
              : widget.breakdown.amount.toStringAsFixed(2))
          : '',
    );
    _otherAccountController = TextEditingController(
      text: widget.breakdown.otherAccountText ?? '',
    );

    for (final denom in PaymentBreakdown.supportedDenominations) {
      final count = widget.breakdown.denominations[denom] ?? 0;
      _denomControllers[denom] = TextEditingController(
        text: count != 0 ? count.toString() : '',
      );
    }
  }

  Future<void> _loadUpiApps() async {
    final apps = await StorageService.instance.getUpiApps();
    if (mounted) {
      setState(() => _upiApps = apps);
    }
  }

  Future<String?> _showUpiAppPickerDialog() async {
    return showDialog<String>(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          titlePadding: const EdgeInsets.fromLTRB(8, 12, 16, 4),
          title: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                tooltip: 'Back to Payment Types',
                onPressed: () => Navigator.of(ctx).pop('__BACK__'),
              ),
              const Text('Select UPI App', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 320),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: _upiApps.map((app) {
                  final isSelected = (app == 'None' && (widget.breakdown.upiApp == null || widget.breakdown.upiApp!.isEmpty)) ||
                      (widget.breakdown.upiApp?.toLowerCase() == app.toLowerCase());
                  return ListTile(
                    dense: true,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    selected: isSelected,
                    selectedTileColor: const Color(0xFF0F766E).withValues(alpha: 0.12),
                    title: Text(
                      app,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    trailing: isSelected
                        ? const Icon(Icons.check_rounded, color: Color(0xFF0F766E), size: 18)
                        : null,
                    onTap: () => Navigator.of(ctx).pop(app),
                  );
                }).toList(),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showManageUpiAppsDialog() async {
    final addCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final editable = _upiApps.where((e) => e != 'Other').toList();
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: const Text('Manage UPI Apps', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: addCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Add UPI app (e.g. Slice)',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () async {
                          final name = addCtrl.text.trim();
                          if (name.isEmpty) return;
                          await StorageService.instance.addUpiApp(name);
                          addCtrl.clear();
                          final updated = await StorageService.instance.getUpiApps();
                          if (mounted) setState(() => _upiApps = updated);
                          setDialogState(() {});
                        },
                        child: const Text('Add'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 240),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: editable.length,
                      itemBuilder: (_, i) {
                        final app = editable[i];
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(app, style: const TextStyle(fontSize: 14)),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                            onPressed: () async {
                              await StorageService.instance.deleteUpiApp(app);
                              final updated = await StorageService.instance.getUpiApps();
                              if (mounted) setState(() => _upiApps = updated);
                              setDialogState(() {});
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Done'),
              ),
            ],
          );
        },
      ),
    );
    addCtrl.dispose();
  }

  @override
  void didUpdateWidget(covariant PaymentBreakdownCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.breakdown.paymentType == 'Cash') {
      final currentTotal = widget.breakdown.calculatedCashAmount;
      final expectedText = currentTotal.toStringAsFixed(2);
      if (_amountController.text != expectedText) {
        _amountController.text = expectedText;
      }
    } else {
      final currentVal = double.tryParse(_amountController.text) ?? 0.0;
      if ((currentVal - widget.breakdown.amount).abs() > 0.001) {
        if (widget.breakdown.amount != 0) {
          _amountController.text = widget.breakdown.amount.truncateToDouble() == widget.breakdown.amount
              ? widget.breakdown.amount.toInt().toString()
              : widget.breakdown.amount.toStringAsFixed(2);
        } else {
          _amountController.text = '';
        }
      }
    }
    if (_otherAccountController.text != (widget.breakdown.otherAccountText ?? '')) {
      _otherAccountController.text = widget.breakdown.otherAccountText ?? '';
    }
    for (final denom in PaymentBreakdown.supportedDenominations) {
      final count = widget.breakdown.denominations[denom] ?? 0;
      final currentText = _denomControllers[denom]?.text ?? '';
      if (currentText == '-' && count == 0) continue;
      final currentInt = int.tryParse(currentText) ?? 0;
      if (currentInt == count && currentText.isNotEmpty) continue;
      if (count == 0 && currentText.isEmpty) continue;
      final expectedStr = count != 0 ? count.toString() : '';
      if (currentText != expectedStr) {
        _denomControllers[denom]?.text = expectedStr;
      }
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _otherAccountController.dispose();
    for (final ctrl in _denomControllers.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  void _onDenominationChanged(int denom, int newCount) {
    setState(() {
      widget.breakdown.denominations[denom] = newCount;
      widget.breakdown.recalculateCashAmount();
      _amountController.text = widget.breakdown.amount.toStringAsFixed(2);
    });
    widget.onChanged();
  }

  Future<void> _openCalculator() async {
    FocusScope.of(context).unfocus();
    final result = await CalculatorKeyboardSheet.show(
      context,
      initialAmount: widget.breakdown.amount,
    );
    if (result != null) {
      setState(() {
        widget.breakdown.amount = result;
        _amountController.text = (result == result.roundToDouble())
            ? result.toInt().toString()
            : result.toStringAsFixed(2);
      });
      widget.onChanged();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final type = widget.breakdown.paymentType;
    final isCash = type == 'Cash';
    final isCharges = type == 'Charges';
    final hasType = type != null && type.isNotEmpty;
    final showAccount = hasType && !isCash && !isCharges;

    final themeColors = AppThemeColors.of(context);
    final Color amtFillColor = isDark
        ? (isCash ? const Color(0xCC112E2D) : themeColors.inputBg)
        : (isCash ? const Color(0xDCF0FDF4) : themeColors.inputBg);
    final Color amtBorderColor = themeColors.inputBorder;
    final Color amtTextColor = isDark
        ? (isCash ? const Color(0xFF00E5BE) : const Color(0xFFF1F5F9))
        : (isCash ? const Color(0xFF0F766E) : const Color(0xFF1E293B));

    return SwipeToDeleteWrapper(
      key: ValueKey(widget.breakdown.id),
      enabled: !widget.isOnlyMode,
      borderRadius: BorderRadius.circular(12),
      margin: const EdgeInsets.symmetric(vertical: 3),
      backgroundBorder: Border.all(color: amtBorderColor, width: 1.2),
      onDelete: widget.onDelete,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
              // Exact matching 46px height row for Type, Account, and Amount
              SizedBox(
                height: 46,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                  // Type Popup Selector (No default value, displays "Select" initially)
                  Expanded(
                    flex: showAccount ? 5 : (isCash ? 6 : 7),
                    child: PopupSelectField(
                      key: ValueKey('type_${widget.breakdown.id}_$type'),
                      label: 'Type',
                      placeholder: 'Select',
                      items: {
                        ...paymentTypes,
                        if (type?.toUpperCase() == 'UPI' &&
                            widget.breakdown.upiApp != null &&
                            widget.breakdown.upiApp!.trim().isNotEmpty)
                          'UPI (${widget.breakdown.upiApp!.trim()})',
                      }.toList(),
                      selectedValue: (type?.toUpperCase() == 'CREDIT' ||
                              type == 'Credit Card' ||
                              type?.toUpperCase() == 'CC')
                          ? 'Credit Card'
                          : ((type?.toUpperCase() == 'REWARDS')
                              ? 'Rewards'
                              : ((type == 'Debit' || type == 'DEBIT')
                                  ? 'Debit Card'
                                  : ((type?.toUpperCase() == 'UPI' &&
                                          widget.breakdown.upiApp != null &&
                                          widget.breakdown.upiApp!.trim().isNotEmpty)
                                      ? 'UPI (${widget.breakdown.upiApp!.trim()})'
                                      : type))),
                      validator: (val) => (val == null || val.isEmpty) ? 'Select Type' : null,
                      onSelected: (newType) async {
                        if (newType.startsWith('UPI (')) {
                          // Already a UPI(App) label; re-open picker
                          newType = 'UPI';
                        }
                        if (newType.toUpperCase() == 'UPI') {
                          final picked = await _showUpiAppPickerDialog();
                          if (picked == null || picked == '__BACK__') {
                            return;
                          }
                          String? chosenApp;
                          if (picked == 'Other') {
                            if (!mounted) return;
                            final custom = await showOtherInputDialog(
                              context,
                              title: 'Enter UPI App',
                              hint: 'e.g., Slice, WhatsApp Pay, Jupiter...',
                              initialValue: widget.breakdown.upiApp ?? '',
                              suggestions: _upiApps.where((e) => e != 'Other' && e != 'None').toList(),
                            );
                            if (custom == null || custom.trim().isEmpty) return;
                            await StorageService.instance.addUpiApp(custom.trim());
                            await _loadUpiApps();
                            chosenApp = custom.trim();
                          } else if (picked != 'None') {
                            chosenApp = picked;
                          }
                          if (!mounted) return;
                          setState(() {
                            widget.breakdown.paymentType = 'UPI';
                            widget.breakdown.upiApp = chosenApp;
                            widget.breakdown.account = null;
                            widget.breakdown.otherAccountText = null;
                          });
                          widget.onChanged();
                          return;
                        }
                        setState(() {
                          widget.breakdown.paymentType = newType;
                          if (!newType.toUpperCase().contains('CREDIT')) {
                            widget.breakdown.upiApp = null;
                          }
                          if (newType == 'Cash') {
                            widget.breakdown.account = null;
                            widget.breakdown.recalculateCashAmount();
                            _amountController.text = widget.breakdown.amount.toStringAsFixed(2);
                          } else {
                            // Reset account to null so user must explicitly select (or keep null for Charges)
                            widget.breakdown.account = null;
                            widget.breakdown.otherAccountText = null;
                          }
                        });
                        widget.onChanged();
                      },
                      onCleared: () {
                        setState(() {
                          widget.breakdown.paymentType = null;
                          widget.breakdown.upiApp = null;
                          widget.breakdown.account = null;
                          widget.breakdown.otherAccountText = null;
                        });
                        widget.onChanged();
                      },
                    ),
                  ),
                  const SizedBox(width: 6),

                  // Account Popup Selector (Shown for non-cash modes, displays "Select" initially)
                  if (showAccount) ...[
                    Expanded(
                      flex: 6,
                      child: PopupSelectField(
                        key: ValueKey('acc_${widget.breakdown.id}_${type}_${widget.breakdown.account}_${widget.breakdown.otherAccountText}'),
                        label: 'Account',
                        placeholder: 'Select',
                        items: widget.availableAccounts,
                        selectedValue: (widget.breakdown.account == 'Other' &&
                                (widget.breakdown.otherAccountText ?? '').trim().isNotEmpty)
                            ? widget.breakdown.otherAccountText!.trim()
                            : widget.breakdown.account,
                        validator: (val) => (val == null || val.isEmpty) ? 'Select Account' : null,
                        onSelected: (acc) async {
                          if (acc == 'Other') {
                            final custom = await showOtherInputDialog(
                              context,
                              title: 'Custom Account',
                              initialValue: widget.breakdown.otherAccountText,
                              hint: 'Enter account name',
                              suggestions: widget.customAccountSuggestions,
                            );
                            if (!mounted) return;
                            setState(() {
                              widget.breakdown.account = 'Other';
                              if (custom != null) {
                                widget.breakdown.otherAccountText = custom;
                                _otherAccountController.text = custom;
                              }
                            });
                          } else {
                            setState(() {
                              widget.breakdown.account = acc;
                              widget.breakdown.otherAccountText = null;
                            });
                          }
                          widget.onChanged();
                        },
                        onCleared: () {
                          setState(() {
                            widget.breakdown.account = null;
                            widget.breakdown.otherAccountText = null;
                            _otherAccountController.clear();
                          });
                          widget.onChanged();
                        },
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],

                  // Amount block (Matching exact 46px height, identical to Type and Account)
                  SizedBox(
                    width: isCash ? 100 : 92,
                    height: 46,
                    child: InkWell(
                      onTap: isCash ? null : _openCalculator,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        height: 46,
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: amtFillColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: amtBorderColor, width: 1.2),
                        ),
                        child: Text(
                          _amountController.text.isNotEmpty && _amountController.text != '0' && _amountController.text != '0.00'
                              ? (_amountController.text.startsWith('-')
                                  ? '-₹ ${_amountController.text.substring(1).trim()}'
                                  : '₹ ${_amountController.text}')
                              : (isCash ? '₹ 0.00' : 'Amt'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: amtTextColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (type != null &&
                type.toUpperCase().contains('CREDIT') &&
                widget.breakdown.upiApp != null) ...[
              const SizedBox(height: 6),
              SizedBox(
                height: 46,
                child: PopupSelectField(
                  key: ValueKey('upi_app_${widget.breakdown.id}_${widget.breakdown.upiApp}'),
                  label: 'UPI App',
                  placeholder: 'Select App',
                  items: {
                    ..._upiApps,
                    if (widget.breakdown.upiApp != null &&
                        widget.breakdown.upiApp!.trim().isNotEmpty &&
                        !_upiApps.contains(widget.breakdown.upiApp!.trim()))
                      widget.breakdown.upiApp!.trim(),
                  }.toList(),
                  selectedValue: widget.breakdown.upiApp?.trim().isNotEmpty == true
                      ? widget.breakdown.upiApp!.trim()
                      : null,
                  onSelected: (app) async {
                    if (app == 'Other') {
                      final custom = await showOtherInputDialog(
                        context,
                        title: 'Enter UPI App',
                        hint: 'e.g., Slice, WhatsApp Pay, Jupiter...',
                        initialValue: widget.breakdown.upiApp ?? '',
                        suggestions: _upiApps.where((e) => e != 'Other').toList(),
                      );
                      if (custom != null && custom.trim().isNotEmpty) {
                        await StorageService.instance.addUpiApp(custom.trim());
                        await _loadUpiApps();
                        setState(() {
                          widget.breakdown.upiApp = custom.trim();
                        });
                        widget.onChanged();
                      }
                    } else {
                      setState(() {
                        widget.breakdown.upiApp = app;
                      });
                      widget.onChanged();
                    }
                  },
                  onCleared: () {
                    setState(() {
                      widget.breakdown.upiApp = type.toUpperCase().contains('CREDIT') ? '' : null;
                    });
                    widget.onChanged();
                  },
                ),
              ),
            ],

            // Cash: EXACT 3x3 Grid design matching reference image
            if (isCash) ...[
              const SizedBox(height: 8),
              Builder(
                builder: (context) {
                  final totalNotesCount = widget.breakdown.denominations.values
                      .fold<int>(0, (sum, count) => sum + count.abs());

                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: glassTileDecoration(
                      context,
                      borderRadius: BorderRadius.circular(14),
                      borderColor: isDark
                          ? const Color(0xFF00D2B4).withValues(alpha: 0.28)
                          : const Color(0xFFE2D9C8).withValues(alpha: 0.9),
                      gradientColors: isDark
                          ? [const Color(0xCC11203B), const Color(0xA60E1832)]
                          : [const Color(0xDEFFFDF9), const Color(0xCCF0FDF9)],
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF00D2B4).withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Icon(
                                    Icons.payments_rounded,
                                    size: 14,
                                    color: Color(0xFF00D2B4),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'CASH DENOMINATIONS',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                    color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                                  ),
                                ),
                              ],
                            ),
                            if (totalNotesCount > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF00D2B4).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: const Color(0xFF00D2B4).withValues(alpha: 0.35),
                                    width: 1.0,
                                  ),
                                ),
                                child: Text(
                                  '$totalNotesCount ${totalNotesCount == 1 ? 'note' : 'notes'}',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF00D2B4),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),

                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 295),
                            child: GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                mainAxisSpacing: 8,
                                crossAxisSpacing: 8,
                                childAspectRatio: 1.95,
                              ),
                          itemCount: PaymentBreakdown.supportedDenominations.length,
                          itemBuilder: (context, idx) {
                            final denom = PaymentBreakdown.supportedDenominations[idx];
                            final count = widget.breakdown.denominations[denom] ?? 0;
                            final hasValue = count != 0;

                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: isDark
                                      ? (hasValue
                                          ? [const Color(0xDE163547), const Color(0xBF182746)]
                                          : [const Color(0xB81B2042), const Color(0x99141836)])
                                      : (hasValue
                                          ? [const Color(0xEDF0FDF4), const Color(0xDCE0F2FE)]
                                          : [const Color(0xDCFFFFFF), const Color(0xC2F8FAFC)]),
                                ),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: hasValue
                                      ? (isDark ? const Color(0xFF00D2B4) : const Color(0xFF10B981))
                                      : (isDark ? const Color(0xFF282F5A) : const Color(0xFFE2E8F0)),
                                  width: hasValue ? 1.3 : 0.9,
                                ),
                                boxShadow: hasValue
                                    ? [
                                        BoxShadow(
                                          color: (isDark ? const Color(0xFF00D2B4) : const Color(0xFF10B981))
                                              .withValues(alpha: isDark ? 0.20 : 0.10),
                                          blurRadius: 3,
                                          offset: const Offset(0, 1),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: hasValue
                                          ? (isDark
                                              ? const Color(0xFF00D2B4).withValues(alpha: 0.2)
                                              : const Color(0xFF10B981).withValues(alpha: 0.12))
                                          : (isDark
                                              ? Colors.white.withValues(alpha: 0.06)
                                              : const Color(0xFFF1F5F9)),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    child: Text(
                                      '₹$denom',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: hasValue
                                            ? (isDark ? const Color(0xFF00D2B4) : const Color(0xFF059669))
                                            : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569)),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  SizedBox(
                                    height: 18,
                                    child: Center(
                                      child: TextField(
                                        controller: _denomControllers[denom],
                                        keyboardType: const TextInputType.numberWithOptions(signed: true),
                                        textAlign: TextAlign.center,
                                        textAlignVertical: TextAlignVertical.center,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A),
                                        ),
                                        decoration: InputDecoration(
                                          hintText: '0',
                                          hintStyle: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                                          ),
                                          border: InputBorder.none,
                                          enabledBorder: InputBorder.none,
                                          focusedBorder: InputBorder.none,
                                          isCollapsed: true,
                                          constraints: const BoxConstraints(minHeight: 0),
                                          filled: false,
                                          contentPadding: EdgeInsets.zero,
                                        ),
                                      onChanged: (val) {
                                        final trimmed = val.trim();
                                        if (trimmed == '-' || trimmed.isEmpty) {
                                          widget.breakdown.denominations[denom] = 0;
                                          widget.breakdown.recalculateCashAmount();
                                          _amountController.text = widget.breakdown.amount.toStringAsFixed(2);
                                          widget.onChanged();
                                          return;
                                        }
                                        final parsed = int.tryParse(trimmed);
                                        if (parsed != null) {
                                          _onDenominationChanged(denom, parsed);
                                        }
                                      },
                                    ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
