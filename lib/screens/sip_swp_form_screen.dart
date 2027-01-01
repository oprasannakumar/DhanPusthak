import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/investment_model.dart';
import '../models/sip_swp_model.dart';
import '../services/market_price_service.dart';
import '../services/storage_service.dart';

class SipSwpFormScreen extends StatefulWidget {
  final SipSwpPlan? existing;
  final SipSwpPlanType? initialPlanType;

  const SipSwpFormScreen({
    super.key,
    this.existing,
    this.initialPlanType,
  });

  @override
  State<SipSwpFormScreen> createState() => _SipSwpFormScreenState();
}

class _SipSwpFormScreenState extends State<SipSwpFormScreen> {
  final StorageService _storage = StorageService.instance;

  late SipSwpPlanType _planType;
  late SipSwpFrequency _frequency;
  late SipSwpStatus _status;
  late bool _hasStepUp;
  late StepUpType _stepUpType;
  late StepUpFrequency _stepUpFrequency;

  late final TextEditingController _schemeNameCtrl;
  late final TextEditingController _schemeCodeCtrl;
  late final TextEditingController _amcCtrl;
  late final TextEditingController _folioCtrl;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _dayCtrl;
  late final TextEditingController _totalInstallmentsCtrl;
  late final TextEditingController _mandateCtrl;
  late final TextEditingController _platformCtrl;
  late final TextEditingController _stepUpValueCtrl;

  DateTime _startDate = DateTime.now();
  DateTime? _endDate;
  String? _selectedBank;
  List<String> _bankAccounts = [];

  Timer? _searchTimer;
  List<MarketSearchResult> _suggestions = [];
  bool _isSearching = false;
  bool _isSaving = false;

  static const List<String> _platforms = [
    'Zerodha Coin',
    'Groww',
    'Kuvera',
    'MFCentral',
    'AMC Direct',
    'Paytm Money',
  ];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _planType = e?.planType ?? widget.initialPlanType ?? SipSwpPlanType.sip;
    _frequency = e?.frequency ?? SipSwpFrequency.monthly;
    _status = e?.status ?? SipSwpStatus.active;
    _hasStepUp = e?.hasStepUp ?? false;
    _stepUpType = e?.stepUpType ?? StepUpType.percentage;
    _stepUpFrequency = e?.stepUpFrequency ?? StepUpFrequency.yearly;

    _schemeNameCtrl = TextEditingController(text: e?.schemeName ?? '');
    _schemeCodeCtrl = TextEditingController(text: e?.schemeCode ?? '');
    _amcCtrl = TextEditingController(text: e?.amcName ?? '');
    _folioCtrl = TextEditingController(text: e?.folioNumber ?? '');
    _amountCtrl = TextEditingController(
      text: e != null && e.amount > 0 ? e.amount.toStringAsFixed(0) : '',
    );
    _dayCtrl = TextEditingController(
      text: (e?.executionDay ?? DateTime.now().day).toString(),
    );
    _totalInstallmentsCtrl = TextEditingController(
      text: e?.totalInstallments != null ? e!.totalInstallments.toString() : '',
    );
    _mandateCtrl = TextEditingController(text: e?.mandateId ?? '');
    _platformCtrl = TextEditingController(text: e?.platform ?? '');
    _stepUpValueCtrl = TextEditingController(
      text: e?.stepUpValue != null ? e!.stepUpValue.toString() : '10',
    );

    _startDate = e?.startDate ?? DateTime.now();
    _endDate = e?.endDate;
    _selectedBank = e?.bankAccountId;
    _loadBanks();
  }

  Future<void> _loadBanks() async {
    final map = await _storage.getCategoryAccounts();
    final banks = map['Bank Accounts'] ?? [];
    if (!mounted) return;
    setState(() {
      _bankAccounts = banks;
      if ((_selectedBank == null || _selectedBank!.isEmpty) &&
          banks.isNotEmpty) {
        _selectedBank = banks.first;
      }
    });
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _schemeNameCtrl.dispose();
    _schemeCodeCtrl.dispose();
    _amcCtrl.dispose();
    _folioCtrl.dispose();
    _amountCtrl.dispose();
    _dayCtrl.dispose();
    _totalInstallmentsCtrl.dispose();
    _mandateCtrl.dispose();
    _platformCtrl.dispose();
    _stepUpValueCtrl.dispose();
    super.dispose();
  }

  void _onSchemeQueryChanged(String value) {
    _searchTimer?.cancel();
    final q = value.trim();
    if (q.length < 2) {
      setState(() {
        _suggestions = [];
        _isSearching = false;
      });
      return;
    }
    setState(() => _isSearching = true);
    _searchTimer = Timer(const Duration(milliseconds: 350), () async {
      final results = await MarketPriceService.instance.searchMarket(
        q,
        type: InvestmentType.mutualFund,
      );
      if (!mounted) return;
      setState(() {
        _suggestions = results.take(8).toList();
        _isSearching = false;
      });
    });
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? _startDate : (_endDate ?? _startDate);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
        if (_dayCtrl.text.trim().isEmpty) {
          _dayCtrl.text = picked.day.toString();
        }
      } else {
        _endDate = picked;
      }
    });
  }

  Future<void> _save() async {
    final schemeName = _schemeNameCtrl.text.trim();
    final schemeCode = _schemeCodeCtrl.text.trim();
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    final day = int.tryParse(_dayCtrl.text.trim()) ?? _startDate.day;

    if (schemeName.isEmpty || schemeCode.isEmpty || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter Scheme Name, Scheme Code/ISIN, and valid Amount.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    final now = DateTime.now();
    final existing = widget.existing;
    final totalInst = int.tryParse(_totalInstallmentsCtrl.text.trim());
    final stepUpVal = double.tryParse(_stepUpValueCtrl.text.trim());

    final nextExec = existing?.nextExecutionDate ??
        DateTime(_startDate.year, _startDate.month, day.clamp(1, 28));

    final plan = SipSwpPlan(
      planId: existing?.planId ?? 'plan_${now.microsecondsSinceEpoch}',
      userId: existing?.userId ?? 'default_user',
      folioNumber: _folioCtrl.text.trim(),
      schemeCode: schemeCode,
      schemeName: schemeName,
      amcName: _amcCtrl.text.trim(),
      planType: _planType,
      amount: amount,
      frequency: _frequency,
      executionDay: day.clamp(1, 31),
      startDate: _startDate,
      endDate: _endDate,
      totalInstallments: totalInst,
      nextExecutionDate: nextExec,
      bankAccountId: _selectedBank ?? '',
      mandateId: _mandateCtrl.text.trim().isEmpty ? null : _mandateCtrl.text.trim(),
      platform: _platformCtrl.text.trim().isEmpty ? null : _platformCtrl.text.trim(),
      hasStepUp: _hasStepUp,
      stepUpType: _hasStepUp ? _stepUpType : null,
      stepUpValue: _hasStepUp ? stepUpVal : null,
      stepUpFrequency: _hasStepUp ? _stepUpFrequency : null,
      status: _status,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    await _storage.upsertSipSwpPlan(plan);
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    final existing = widget.existing;
    if (existing == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete SIP/SWP Plan?'),
        content: Text('Delete "${existing.schemeName}" mandate? Executed MF ledger entries are kept.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await _storage.deleteSipSwpPlan(existing.planId);
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isEdit = widget.existing != null;
    final df = DateFormat('dd MMM yyyy');

    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Edit SIP / SWP Plan' : 'New SIP / SWP Plan'),
        actions: [
          if (isEdit)
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded, color: Colors.red),
              onPressed: _delete,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        children: [
          SegmentedButton<SipSwpPlanType>(
            segments: const [
              ButtonSegment(
                value: SipSwpPlanType.sip,
                label: Text('SIP (Invest)'),
                icon: Icon(Icons.trending_up_rounded),
              ),
              ButtonSegment(
                value: SipSwpPlanType.swp,
                label: Text('SWP (Withdraw)'),
                icon: Icon(Icons.account_balance_wallet_outlined),
              ),
            ],
            selected: {_planType},
            onSelectionChanged: (v) => setState(() => _planType = v.first),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _schemeNameCtrl,
            onChanged: _onSchemeQueryChanged,
            decoration: InputDecoration(
              labelText: 'Mutual Fund Scheme Name',
              hintText: 'Search AMFI scheme (e.g. Parag Parikh Flexi Cap)',
              border: const OutlineInputBorder(),
              suffixIcon: _isSearching
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : const Icon(Icons.search_rounded),
            ),
          ),
          if (_suggestions.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 6),
              decoration: BoxDecoration(
                color: cs.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: cs.outlineVariant),
              ),
              child: Column(
                children: _suggestions.map((s) {
                  return ListTile(
                    dense: true,
                    title: Text(s.name, maxLines: 2, overflow: TextOverflow.ellipsis),
                    subtitle: Text('Code: ${s.symbol}'),
                    onTap: () {
                      setState(() {
                        _schemeNameCtrl.text = s.name;
                        _schemeCodeCtrl.text = s.symbol;
                        if (_amcCtrl.text.trim().isEmpty && s.name.contains(' ')) {
                          _amcCtrl.text = s.name.split(' ').first;
                        }
                        _suggestions = [];
                      });
                    },
                  );
                }).toList(),
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _schemeCodeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'AMFI Code / ISIN',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _folioCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Folio Number',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amcCtrl,
            decoration: const InputDecoration(
              labelText: 'AMC Name (e.g. PPFAS, HDFC, SBI)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: _planType == SipSwpPlanType.sip
                        ? 'SIP Installment (₹)'
                        : 'SWP Withdrawal (₹)',
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _dayCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Day (1-31)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<SipSwpFrequency>(
            value: _frequency,
            decoration: const InputDecoration(
              labelText: 'Frequency',
              border: OutlineInputBorder(),
            ),
            items: SipSwpFrequency.values
                .map((f) => DropdownMenuItem(value: f, child: Text(f.label)))
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _frequency = v);
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickDate(isStart: true),
                  icon: const Icon(Icons.calendar_today_rounded, size: 16),
                  label: Text('Start: ${df.format(_startDate)}'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickDate(isStart: false),
                  icon: const Icon(Icons.event_rounded, size: 16),
                  label: Text(_endDate == null ? 'End: Perpetual' : 'End: ${df.format(_endDate!)}'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _totalInstallmentsCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Total Installments (Optional, e.g. 60)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          if (_bankAccounts.isNotEmpty) ...[
            Text('Linked Bank Account', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _bankAccounts.map((bank) {
                final selected = _selectedBank == bank;
                return ChoiceChip(
                  label: Text(bank),
                  selected: selected,
                  onSelected: (_) => setState(() => _selectedBank = bank),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _mandateCtrl,
            decoration: const InputDecoration(
              labelText: 'Mandate / UMRN ID (Optional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Text('Platform / Broker', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: _platforms.map((p) {
              final selected = _platformCtrl.text.trim() == p;
              return ChoiceChip(
                label: Text(p),
                selected: selected,
                onSelected: (_) => setState(() => _platformCtrl.text = p),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _platformCtrl,
            decoration: const InputDecoration(
              labelText: 'Platform / Broker Name',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Enable Step-Up / Top-Up'),
            subtitle: const Text('Automatically increase installment periodically'),
            value: _hasStepUp,
            onChanged: (v) => setState(() => _hasStepUp = v),
          ),
          if (_hasStepUp) ...[
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<StepUpType>(
                    value: _stepUpType,
                    decoration: const InputDecoration(
                      labelText: 'Step-Up Type',
                      border: OutlineInputBorder(),
                    ),
                    items: StepUpType.values
                        .map((t) => DropdownMenuItem(value: t, child: Text(t.label)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _stepUpType = v);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _stepUpValueCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: _stepUpType == StepUpType.percentage
                          ? 'Step-Up %'
                          : 'Step-Up ₹',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<StepUpFrequency>(
              value: _stepUpFrequency,
              decoration: const InputDecoration(
                labelText: 'Step-Up Frequency',
                border: OutlineInputBorder(),
              ),
              items: StepUpFrequency.values
                  .map((f) => DropdownMenuItem(value: f, child: Text(f.label)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _stepUpFrequency = v);
              },
            ),
          ],
          if (isEdit) ...[
            const SizedBox(height: 16),
            DropdownButtonFormField<SipSwpStatus>(
              value: _status,
              decoration: const InputDecoration(
                labelText: 'Plan Status',
                border: OutlineInputBorder(),
              ),
              items: SipSwpStatus.values
                  .map((s) => DropdownMenuItem(value: s, child: Text(s.label)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _status = v);
              },
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton.icon(
            onPressed: _isSaving ? null : _save,
            icon: const Icon(Icons.check_rounded),
            label: Text(_isSaving
                ? 'Saving...'
                : (isEdit ? 'Update Plan' : 'Save SIP / SWP Plan')),
          ),
        ),
      ),
    );
  }
}
