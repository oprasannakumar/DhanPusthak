import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/investment_model.dart';
import '../models/portfolio_model.dart';
import '../models/sip_swp_model.dart';
import '../services/market_price_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme_colors.dart';
import '../utils/currency_formatter.dart';
import '../widgets/calculator_keyboard_sheet.dart';

class InvestmentFormScreen extends StatefulWidget {
  final InvestmentEntry? existing;
  final InvestmentType? initialType;
  final String? initialName;
  final String? initialSymbol;
  final int initialFormMode; // 0 = Holding, 1 = SIP, 2 = SWP

  const InvestmentFormScreen({
    super.key,
    this.existing,
    this.initialType,
    this.initialName,
    this.initialSymbol,
    this.initialFormMode = 0,
  });

  @override
  State<InvestmentFormScreen> createState() => _InvestmentFormScreenState();
}

class _InvestmentFormScreenState extends State<InvestmentFormScreen>
    with SingleTickerProviderStateMixin {
  final StorageService _storage = StorageService.instance;
  TabController? _modeTabController;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _investedCtrl;
  late final TextEditingController _currentCtrl;
  late final TextEditingController _rateCtrl;
  late final TextEditingController _customIntervalCtrl;
  late final TextEditingController _customPayoutAmountCtrl;
  late final TextEditingController _symbolCtrl;
  late final TextEditingController _unitsCtrl;
  late final TextEditingController _platformOrBankCtrl;
  late final TextEditingController _accountNumberCtrl;
  late final TextEditingController _notesCtrl;
  late InvestmentType _selectedType;
  late int _formMode; // 0 = Holding, 1 = SIP, 2 = SWP
  SipSwpFrequency _sipFrequency = SipSwpFrequency.monthly;
  bool _sipHasStepUp = false;
  StepUpType _sipStepUpType = StepUpType.percentage;
  StepUpFrequency _sipStepUpFrequency = StepUpFrequency.yearly;
  String? _sipSelectedBank;
  DateTime? _sipEndDate;
  late final TextEditingController _sipAmcCtrl;
  late final TextEditingController _sipFolioCtrl;
  late final TextEditingController _sipDayCtrl;
  late final TextEditingController _sipTotalInstallmentsCtrl;
  late final TextEditingController _sipMandateCtrl;
  late final TextEditingController _sipStepUpValueCtrl;
  late PortfolioSubType _subType;
  PortfolioHoldingStatus _holdingStatus = PortfolioHoldingStatus.active;
  bool _autoRenew = false;
  late final TextEditingController _nomineeCtrl;
  late final TextEditingController _isinOrPranCtrl;
  late final TextEditingController _extraMetaCtrl;
  late InterestPayoutFrequency _payoutFrequency;
  late bool _autoCalculate;
  DateTime? _startDate;
  DateTime? _maturityDate;
  double? _liveUnitPrice;
  double? _previousClosePrice;
  DateTime? _lastPriceUpdatedAt;
  bool _isFetchingQuote = false;
  bool _isSaving = false;
  Timer? _symbolSearchTimer;
  List<MarketSearchResult> _inlineSuggestions = [];
  bool _isSearchingInline = false;
  List<String> _bankAccounts = [];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? widget.initialName ?? '');
    _investedCtrl = TextEditingController(
      text: e != null && e.investedAmount > 0 ? e.investedAmount.toStringAsFixed(2) : '',
    );
    _currentCtrl = TextEditingController(
      text: e != null && e.currentValue > 0 ? e.currentValue.toStringAsFixed(2) : '',
    );
    _rateCtrl = TextEditingController(
      text: e?.interestRate != null ? e!.interestRate!.toStringAsFixed(2) : '',
    );
    _symbolCtrl = TextEditingController(text: e?.marketSymbol ?? widget.initialSymbol ?? '');
    _unitsCtrl = TextEditingController(
      text: e?.units != null && e!.units! > 0 ? e.units!.toString() : '',
    );
    _liveUnitPrice = e?.liveUnitPrice;
    _previousClosePrice = e?.previousClosePrice;
    _lastPriceUpdatedAt = e?.lastPriceUpdatedAt;
    _platformOrBankCtrl = TextEditingController(text: e?.platformOrBank ?? '');
    _accountNumberCtrl = TextEditingController(text: e?.accountNumber ?? '');
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
    _nomineeCtrl = TextEditingController();
    _isinOrPranCtrl = TextEditingController();
    _extraMetaCtrl = TextEditingController();
    _sipAmcCtrl = TextEditingController();
    _sipFolioCtrl = TextEditingController();
    _sipDayCtrl = TextEditingController(text: DateTime.now().day.toString());
    _sipTotalInstallmentsCtrl = TextEditingController();
    _sipMandateCtrl = TextEditingController();
    _sipStepUpValueCtrl = TextEditingController(text: '10');
    _formMode = e != null ? 0 : widget.initialFormMode;
    if (e == null) {
      _modeTabController = TabController(
        length: 3,
        vsync: this,
        initialIndex: _formMode.clamp(0, 2),
      )..addListener(() {
          if (_modeTabController == null) return;
          if (_formMode != _modeTabController!.index) {
            setState(() {
              _formMode = _modeTabController!.index;
              if (_formMode != 0) {
                _selectedType = InvestmentType.mutualFund;
              }
            });
          }
        });
    }
    _loadBankAccounts();
    _selectedType = e?.type ?? widget.initialType ?? InvestmentType.fd;
    _subType = PortfolioSubType.forAssetClass(
      PortfolioAssetClass.fromInvestmentType(_selectedType),
    ).first;
    if (e != null) _loadExistingHoldingMeta(e.id);
    _payoutFrequency = e?.interestPayoutFrequency ?? InterestPayoutFrequency.reinvested;
    _customIntervalCtrl = TextEditingController(
      text: e?.customPayoutInterval != null && e!.customPayoutInterval! > 0
          ? e.customPayoutInterval.toString()
          : (_payoutFrequency == InterestPayoutFrequency.customDays ? '45' : '2'),
    );
    _customPayoutAmountCtrl = TextEditingController(
      text: e?.customPayoutAmount != null && e!.customPayoutAmount! > 0
          ? e.customPayoutAmount!.toStringAsFixed(2)
          : '',
    );
    _autoCalculate = e?.autoCalculateValue ?? (_selectedType == InvestmentType.fd || _selectedType == InvestmentType.rd || _selectedType == InvestmentType.ppfNps);
    _startDate = e?.startDate ?? DateTime.now();
    _maturityDate = e?.maturityDate;
    if (_autoCalculate) {
      _syncAutoCurrentValue();
    }
    if (e == null && _symbolCtrl.text.trim().isNotEmpty) {
      _fetchLivePriceForSymbol();
    }
  }

  Future<void> _loadExistingHoldingMeta(String legacyId) async {
    final holdings = await _storage.getPortfolioHoldings();
    final match = holdings
        .where((h) => h.legacyInvestmentId == legacyId || h.holdingId == 'hold_$legacyId')
        .firstOrNull;
    if (match == null || !mounted) return;
    setState(() {
      _subType = match.subType;
      _holdingStatus = match.status;
      _nomineeCtrl.text = match.nomineeName ?? '';
      _autoRenew = match.metadata['auto_renew'] == true;
      _isinOrPranCtrl.text = match.metadata['isin']?.toString() ??
          match.metadata['pran_number']?.toString() ??
          match.metadata['purity']?.toString() ??
          '';
      _extraMetaCtrl.text = match.metadata['sector']?.toString() ??
          match.metadata['rta']?.toString() ??
          match.metadata['net_weight_grams']?.toString() ??
          match.metadata['pfm_name']?.toString() ??
          '';
    });
  }

  Future<void> _loadBankAccounts() async {
    try {
      final cats = await _storage.getCategoryAccounts();
      final banks = List<String>.from(cats['Bank Accounts'] ?? const <String>[]);
      if (mounted && banks.isNotEmpty) {
        setState(() {
          _bankAccounts = banks;
          _sipSelectedBank ??= banks.first;
        });
      }
    } catch (_) {}
  }

  void _syncAutoCurrentValue() {
    final units = double.tryParse(_unitsCtrl.text.trim());
    if (_symbolCtrl.text.trim().isNotEmpty &&
        units != null &&
        units > 0 &&
        _liveUnitPrice != null &&
        _liveUnitPrice! > 0) {
      _currentCtrl.text = (units * _liveUnitPrice!).toStringAsFixed(2);
      return;
    }
    if (!_autoCalculate) return;
    final val = _buildPreviewEntry().effectiveCurrentValue();
    if (val > 0) {
      _currentCtrl.text = val.toStringAsFixed(2);
    } else {
      _currentCtrl.text = '';
    }
  }

  Future<void> _fetchLivePriceForSymbol() async {
    final sym = _symbolCtrl.text.trim();
    if (sym.isEmpty) return;
    setState(() => _isFetchingQuote = true);
    final quote = await MarketPriceService.instance.fetchQuote(
      sym,
      isMutualFund: _selectedType == InvestmentType.mutualFund,
    );
    if (!mounted) return;
    setState(() {
      _isFetchingQuote = false;
      if (quote != null) {
        _liveUnitPrice = quote.price;
        _previousClosePrice = quote.previousClose;
        _lastPriceUpdatedAt = quote.fetchedAt;
        _syncAutoCurrentValue();
      }
    });
    if (quote == null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not fetch live price for "$sym"')),
      );
    }
  }

  Future<void> _openMarketSearchSheet() async {
    final searchCtrl = TextEditingController(text: _nameCtrl.text.trim());
    List<MarketSearchResult> results = [];
    bool searching = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          Future<void> runSearch() async {
            final q = searchCtrl.text.trim();
            if (q.length < 2) return;
            setSheetState(() => searching = true);
            final found = await MarketPriceService.instance.searchMarket(q, type: _selectedType);
            if (ctx.mounted) {
              setSheetState(() {
                results = found;
                searching = false;
              });
            }
          }

          final availHeight = (MediaQuery.of(ctx).size.height -
                  MediaQuery.of(ctx).viewInsets.bottom -
                  MediaQuery.of(ctx).padding.top -
                  32)
              .clamp(220.0, MediaQuery.of(ctx).size.height * 0.62);

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
              child: SizedBox(
                height: availHeight,
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _selectedType == InvestmentType.mutualFund
                        ? 'Search Indian Mutual Fund'
                        : 'Search Stock / ETF (NSE/BSE)',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: searchCtrl,
                          autofocus: true,
                          onSubmitted: (_) => runSearch(),
                          decoration: InputDecoration(
                            hintText: _selectedType == InvestmentType.mutualFund
                                ? 'e.g. Parag Parikh Flexi Cap'
                                : 'e.g. RELIANCE, TCS, NIFTYBEES',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: searching ? null : runSearch,
                        child: const Text('Search'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (searching)
                    const Expanded(child: Center(child: CircularProgressIndicator()))
                  else if (results.isEmpty)
                    const Expanded(
                      child: Center(
                        child: Text(
                          'Enter at least 2 characters and tap Search.\nTip: For NSE stocks, pick ".NS" (e.g. RELIANCE.NS).',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: ListView.separated(
                        itemCount: results.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final item = results[i];
                          return ListTile(
                            title: Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis),
                            subtitle: Text('${item.symbol} · ${item.exchange}'),
                            onTap: () {
                              Navigator.of(ctx).pop();
                              setState(() {
                                _symbolCtrl.text = item.symbol;
                                if (_nameCtrl.text.trim().isEmpty) {
                                  _nameCtrl.text = item.name;
                                }
                              });
                              _fetchLivePriceForSymbol();
                            },
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _symbolSearchTimer?.cancel();
    _nameCtrl.dispose();
    _investedCtrl.dispose();
    _currentCtrl.dispose();
    _rateCtrl.dispose();
    _customIntervalCtrl.dispose();
    _customPayoutAmountCtrl.dispose();
    _symbolCtrl.dispose();
    _unitsCtrl.dispose();
    _platformOrBankCtrl.dispose();
    _accountNumberCtrl.dispose();
    _notesCtrl.dispose();
    _nomineeCtrl.dispose();
    _isinOrPranCtrl.dispose();
    _extraMetaCtrl.dispose();
    _sipAmcCtrl.dispose();
    _sipFolioCtrl.dispose();
    _sipDayCtrl.dispose();
    _sipTotalInstallmentsCtrl.dispose();
    _sipMandateCtrl.dispose();
    _sipStepUpValueCtrl.dispose();
    _modeTabController?.dispose();
    super.dispose();
  }

  InvestmentEntry _buildPreviewEntry() {
    final invested = double.tryParse(_investedCtrl.text.trim()) ?? 0.0;
    final current = double.tryParse(_currentCtrl.text.trim()) ?? invested;
    final rate = double.tryParse(_rateCtrl.text.trim());
    final customInterval = _payoutFrequency.isCustom
        ? int.tryParse(_customIntervalCtrl.text.trim())
        : null;
    final customPayoutAmt = double.tryParse(_customPayoutAmountCtrl.text.trim());
    final symbol = _symbolCtrl.text.trim();
    final units = double.tryParse(_unitsCtrl.text.trim());
    final platformOrBank = _platformOrBankCtrl.text.trim();
    final accountNum = _accountNumberCtrl.text.trim();
    return InvestmentEntry(
      id: widget.existing?.id ?? 'preview',
      name: _nameCtrl.text.trim(),
      type: _selectedType,
      investedAmount: invested,
      currentValue: current,
      interestRate: rate,
      startDate: _startDate,
      maturityDate: _maturityDate,
      interestPayoutFrequency: _payoutFrequency,
      customPayoutInterval: customInterval,
      customPayoutAmount: (customPayoutAmt != null && customPayoutAmt > 0) ? customPayoutAmt : null,
      acknowledgedPayoutKeys: widget.existing?.acknowledgedPayoutKeys ?? const [],
      autoCalculateValue: _autoCalculate,
      marketSymbol: symbol.isEmpty ? null : symbol,
      units: units,
      liveUnitPrice: _liveUnitPrice,
      previousClosePrice: _previousClosePrice,
      lastPriceUpdatedAt: _lastPriceUpdatedAt,
      platformOrBank: platformOrBank.isEmpty ? null : platformOrBank,
      accountNumber: accountNum.isEmpty ? null : accountNum,
      notes: _notesCtrl.text.trim(),
    );
  }

  void _onSymbolTextChanged(String text) {
    setState(() {});
    _symbolSearchTimer?.cancel();
    final q = text.trim();
    if (q.length < 2) {
      if (_inlineSuggestions.isNotEmpty || _isSearchingInline) {
        setState(() {
          _inlineSuggestions = [];
          _isSearchingInline = false;
        });
      }
      return;
    }
    _symbolSearchTimer = Timer(const Duration(milliseconds: 350), () async {
      if (!mounted) return;
      setState(() => _isSearchingInline = true);
      final found = await MarketPriceService.instance.searchMarket(q, type: _selectedType);
      if (!mounted) return;
      setState(() {
        _inlineSuggestions = found;
        _isSearchingInline = false;
      });
    });
  }

  void _selectMarketResult(MarketSearchResult item) {
    setState(() {
      _symbolCtrl.text = item.symbol;
      _inlineSuggestions = [];
      if (_selectedType == InvestmentType.stocks || _nameCtrl.text.trim().isEmpty) {
        _nameCtrl.text = item.name;
      }
    });
    _fetchLivePriceForSymbol();
  }

  Future<void> _saveSipSwp() async {
    final schemeName = _nameCtrl.text.trim();
    final schemeCode = _symbolCtrl.text.trim();
    final amount = double.tryParse(_investedCtrl.text.trim()) ?? 0;
    final start = _startDate ?? DateTime.now();
    final day = int.tryParse(_sipDayCtrl.text.trim()) ?? start.day;

    if (schemeName.isEmpty || schemeCode.isEmpty || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter Scheme Name, AMFI Code, and valid Amount.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    final now = DateTime.now();
    final clampedDay = day.clamp(1, 28);
    final nextExec = DateTime(start.year, start.month, clampedDay);
    final plan = SipSwpPlan(
      planId: 'plan_${now.microsecondsSinceEpoch}',
      userId: 'default_user',
      folioNumber: _sipFolioCtrl.text.trim(),
      schemeCode: schemeCode,
      schemeName: schemeName,
      amcName: _sipAmcCtrl.text.trim(),
      planType: _formMode == 2 ? SipSwpPlanType.swp : SipSwpPlanType.sip,
      amount: amount,
      frequency: _sipFrequency,
      executionDay: day.clamp(1, 31),
      startDate: start,
      endDate: _sipEndDate,
      totalInstallments: int.tryParse(_sipTotalInstallmentsCtrl.text.trim()),
      nextExecutionDate: nextExec,
      bankAccountId: _sipSelectedBank ?? '',
      mandateId: _sipMandateCtrl.text.trim().isEmpty ? null : _sipMandateCtrl.text.trim(),
      platform: _platformOrBankCtrl.text.trim().isEmpty ? null : _platformOrBankCtrl.text.trim(),
      hasStepUp: _sipHasStepUp,
      stepUpType: _sipHasStepUp ? _sipStepUpType : null,
      stepUpValue: _sipHasStepUp ? double.tryParse(_sipStepUpValueCtrl.text.trim()) : null,
      stepUpFrequency: _sipHasStepUp ? _sipStepUpFrequency : null,
      status: SipSwpStatus.active,
      createdAt: now,
      updatedAt: now,
    );
    await _storage.upsertSipSwpPlan(plan);
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _save() async {
    if (_formMode != 0) {
      await _saveSipSwp();
      return;
    }
    var name = _nameCtrl.text.trim();
    if (name.isEmpty && _selectedType == InvestmentType.stocks) {
      name = _symbolCtrl.text.trim();
    }
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter an investment name or select a ticker'),
        ),
      );
      return;
    }
    setState(() => _isSaving = true);
    final preview = _buildPreviewEntry().copyWith(
      name: name,
      interestPayoutFrequency: _selectedType == InvestmentType.rd
          ? InterestPayoutFrequency.reinvested
          : _payoutFrequency,
    );
    final computedCurrent = (_autoCalculate ||
            (_symbolCtrl.text.trim().isNotEmpty &&
                (preview.units ?? 0) > 0 &&
                (_liveUnitPrice ?? 0) > 0))
        ? preview.effectiveCurrentValue()
        : preview.currentValue;

    final entry = preview.copyWith(
      id: widget.existing?.id ?? 'inv_${DateTime.now().millisecondsSinceEpoch}',
      currentValue: computedCurrent,
    );

    await _storage.upsertInvestment(entry);

    final ac = _subType == PortfolioSubType.npsTier1 || _subType == PortfolioSubType.npsTier2
        ? PortfolioAssetClass.nps
        : PortfolioAssetClass.fromInvestmentType(_selectedType);
    final now = DateTime.now();
    final meta = <String, dynamic>{};
    if (ac == PortfolioAssetClass.fd) {
      meta['principal_amount'] = entry.investedAmount;
      meta['interest_rate'] = entry.interestRate;
      meta['payout_type'] = _payoutFrequency == InterestPayoutFrequency.reinvested
          ? 'CUMULATIVE'
          : 'NON_CUMULATIVE';
      meta['compounding_frequency'] = 'QUARTERLY';
      meta['auto_renew'] = _autoRenew;
      meta['is_tax_saver'] = _subType == PortfolioSubType.taxSaverFd;
      if (_startDate != null) meta['start_date'] = _startDate!.toIso8601String();
      if (_maturityDate != null) meta['maturity_date'] = _maturityDate!.toIso8601String();
    } else if (ac == PortfolioAssetClass.rd) {
      meta['installment_amount'] = entry.investedAmount;
      meta['interest_rate'] = entry.interestRate;
      meta['compounding_frequency'] = 'QUARTERLY';
      if (_startDate != null) meta['start_date'] = _startDate!.toIso8601String();
      if (_maturityDate != null) meta['maturity_date'] = _maturityDate!.toIso8601String();
    } else if (ac == PortfolioAssetClass.mutualFund) {
      if (_symbolCtrl.text.trim().isNotEmpty) meta['amfi_scheme_code'] = _symbolCtrl.text.trim();
      if (_isinOrPranCtrl.text.trim().isNotEmpty) meta['isin'] = _isinOrPranCtrl.text.trim();
      if (_extraMetaCtrl.text.trim().isNotEmpty) meta['rta'] = _extraMetaCtrl.text.trim();
    } else if (ac == PortfolioAssetClass.stock) {
      if (_symbolCtrl.text.trim().isNotEmpty) meta['ticker_symbol'] = _symbolCtrl.text.trim();
      if (_isinOrPranCtrl.text.trim().isNotEmpty) meta['isin'] = _isinOrPranCtrl.text.trim();
      if (_extraMetaCtrl.text.trim().isNotEmpty) meta['sector'] = _extraMetaCtrl.text.trim();
    } else if (ac == PortfolioAssetClass.gold) {
      if (_isinOrPranCtrl.text.trim().isNotEmpty) meta['purity'] = _isinOrPranCtrl.text.trim();
      final w = double.tryParse(_extraMetaCtrl.text.trim());
      if (w != null) meta['net_weight_grams'] = w;
    } else if (ac == PortfolioAssetClass.nps) {
      if (_isinOrPranCtrl.text.trim().isNotEmpty) meta['pran_number'] = _isinOrPranCtrl.text.trim();
      if (_extraMetaCtrl.text.trim().isNotEmpty) meta['pfm_name'] = _extraMetaCtrl.text.trim();
      meta['tier'] = _subType == PortfolioSubType.npsTier2 ? 'TIER_2' : 'TIER_1';
    } else if (ac == PortfolioAssetClass.ppf) {
      if (_startDate != null) meta['opening_date'] = _startDate!.toIso8601String();
      if (_maturityDate != null) meta['maturity_date'] = _maturityDate!.toIso8601String();
      meta['current_interest_rate'] = entry.interestRate ?? 7.1;
    }

    final holding = PortfolioHolding(
      holdingId: 'hold_${entry.id}',
      assetClass: ac,
      subType: _subType,
      institutionName: entry.platformOrBank ?? '',
      accountOrFolioNo: entry.accountNumber ?? '',
      assetName: entry.name,
      nomineeName: _nomineeCtrl.text.trim().isEmpty ? null : _nomineeCtrl.text.trim(),
      status: _holdingStatus,
      metadata: meta,
      legacyInvestmentId: entry.id,
      createdAt: _startDate ?? now,
      updatedAt: now,
    );
    await _storage.upsertPortfolioHolding(holding);
    if (widget.existing == null && entry.investedAmount > 0) {
      await _storage.recordPortfolioTransaction(
        holding: holding,
        txnType: PortfolioTxnType.buyDepositSipContribution,
        txnDate: _startDate ?? now,
        quantityOrUnits: entry.units,
        pricePerUnit: entry.liveUnitPrice,
        grossAmount: entry.investedAmount,
        notesOrRefId: 'Initial investment',
      );
    }

    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    if (widget.existing == null) return;
    await _storage.deleteInvestment(widget.existing!.id);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;
    final cardBg = isDark ? const Color(0xFF151932) : Colors.white;
    final borderColor = isDark ? const Color(0xFF282E4E) : const Color(0xFFE2E8F0);
    final textPrimary = isDark ? Colors.white : const Color(0xFF1E293B);
    final textSecondary = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final preview = _buildPreviewEntry();
    final computedVal = preview.effectiveCurrentValue();
    final payoutPerCycle = preview.payoutAmountPerCycle;
    final nextPayout = preview.nextPayoutDate();
    final projectedMat = preview.projectedMaturityValue;

    final showNameField = _selectedType != InvestmentType.stocks;
    final showTickerAndUnits = _selectedType == InvestmentType.stocks ||
        _selectedType == InvestmentType.mutualFund;
    final showUnitsOnly = _selectedType == InvestmentType.gold;
    final showMaturityDate = _selectedType == InvestmentType.fd ||
        _selectedType == InvestmentType.rd ||
        _selectedType == InvestmentType.ppfNps ||
        _selectedType == InvestmentType.other;
    final showInterestRate = _selectedType == InvestmentType.fd ||
        _selectedType == InvestmentType.rd ||
        _selectedType == InvestmentType.ppfNps ||
        _selectedType == InvestmentType.other;
    final showInterestPayout = _selectedType == InvestmentType.fd ||
        _selectedType == InvestmentType.other;
    final showAutoCalculateSwitch = _selectedType == InvestmentType.fd ||
        _selectedType == InvestmentType.rd ||
        _selectedType == InvestmentType.ppfNps ||
        _selectedType == InvestmentType.other;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0A0D1C) : const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          widget.existing == null ? 'Add Investment' : 'Edit Investment',
          style: TextStyle(fontWeight: FontWeight.bold, color: textPrimary),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: textPrimary),
        actions: [
          if (widget.existing != null)
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444)),
              tooltip: 'Delete Investment',
              onPressed: _delete,
            ),
        ],
        bottom: widget.existing == null && _modeTabController != null
            ? PreferredSize(
                preferredSize: const Size.fromHeight(50),
                child: Container(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                    ),
                  ),
                  child: TabBar(
                    controller: _modeTabController,
                    dividerColor: Colors.transparent,
                    indicatorSize: TabBarIndicatorSize.tab,
                    indicator: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppThemeColors.of(context).primaryGradStart,
                          AppThemeColors.of(context).secondaryGradStart,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    labelColor: Colors.white,
                    labelStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                    unselectedLabelColor: textSecondary,
                    tabs: const [
                      Tab(height: 34, text: 'Holding'),
                      Tab(height: 34, text: 'SIP'),
                      Tab(height: 34, text: 'SWP'),
                    ],
                  ),
                ),
              )
            : null,
      ),
      body: Builder(builder: (context) {
        Widget buildSipSwpBody({required bool isSwp}) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                  TextField(
                    controller: _nameCtrl,
                    onChanged: (v) {
                      _symbolSearchTimer?.cancel();
                      if (v.trim().length < 2) {
                        setState(() => _inlineSuggestions = []);
                        return;
                      }
                      setState(() => _isSearchingInline = true);
                      _symbolSearchTimer = Timer(const Duration(milliseconds: 350), () async {
                        final res = await MarketPriceService.instance.searchMarket(
                          v.trim(),
                          type: InvestmentType.mutualFund,
                        );
                        if (!mounted) return;
                        setState(() {
                          _inlineSuggestions = res.take(6).toList();
                          _isSearchingInline = false;
                        });
                      });
                    },
                    decoration: InputDecoration(
                      labelText: 'Mutual Fund Scheme Name',
                      hintText: 'Search AMFI scheme...',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      suffixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                      suffixIcon: _isSearchingInline
                          ? const Padding(
                              padding: EdgeInsets.all(10),
                              child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                            )
                          : IconButton(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                              icon: const Icon(Icons.search_rounded, size: 20),
                              onPressed: _openMarketSearchSheet,
                            ),
                    ),
                  ),
                  if (_inlineSuggestions.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(top: 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        children: _inlineSuggestions.map((s) {
                          return ListTile(
                            dense: true,
                            title: Text(s.name, maxLines: 2, overflow: TextOverflow.ellipsis),
                            subtitle: Text('Code: ${s.symbol}'),
                            onTap: () => setState(() {
                              _nameCtrl.text = s.name;
                              _symbolCtrl.text = s.symbol;
                              if (_sipAmcCtrl.text.trim().isEmpty && s.name.contains(' ')) {
                                _sipAmcCtrl.text = s.name.split(' ').first;
                              }
                              _inlineSuggestions = [];
                            }),
                          );
                        }).toList(),
                      ),
                    ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _symbolCtrl,
                          decoration: InputDecoration(
                            labelText: 'AMFI Code / ISIN',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _sipFolioCtrl,
                          decoration: InputDecoration(
                            labelText: 'Folio Number',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _sipAmcCtrl,
                    decoration: InputDecoration(
                      labelText: 'AMC Name (e.g. PPFAS, HDFC, SBI)',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _investedCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(
                            labelText: isSwp ? 'SWP Amount (₹)' : 'SIP Amount (₹)',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _sipDayCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Day (1-31)',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text('Frequency', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textSecondary)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: SipSwpFrequency.values.map((f) {
                      return ChoiceChip(
                        label: Text(f.label, style: const TextStyle(fontSize: 11.5)),
                        selected: _sipFrequency == f,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() => _sipFrequency = f),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _startDate ?? DateTime.now(),
                              firstDate: DateTime(2000),
                              lastDate: DateTime(2100),
                            );
                            if (picked != null) setState(() => _startDate = picked);
                          },
                          icon: const Icon(Icons.calendar_today_rounded, size: 16),
                          label: Text('Start: ${DateFormat('dd MMM yy').format(_startDate ?? DateTime.now())}'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _sipEndDate ?? (_startDate ?? DateTime.now()),
                              firstDate: DateTime(2000),
                              lastDate: DateTime(2100),
                            );
                            if (picked != null) setState(() => _sipEndDate = picked);
                          },
                          icon: const Icon(Icons.event_rounded, size: 16),
                          label: Text(_sipEndDate == null ? 'End: Perpetual' : 'End: ${DateFormat('dd MMM yy').format(_sipEndDate!)}'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _sipTotalInstallmentsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Total Installments (Optional)',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  if (_bankAccounts.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text('Linked Bank Account', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textSecondary)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _bankAccounts.map((bank) {
                        return ChoiceChip(
                          label: Text(bank, style: const TextStyle(fontSize: 11.5)),
                          selected: _sipSelectedBank == bank,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) => setState(() => _sipSelectedBank = bank),
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _sipMandateCtrl,
                          decoration: InputDecoration(
                            labelText: 'UMRN / Mandate ID',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _platformOrBankCtrl,
                          decoration: InputDecoration(
                            labelText: 'Platform (Coin/Groww)',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Enable Step-Up / Top-Up', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                    value: _sipHasStepUp,
                    onChanged: (v) => setState(() => _sipHasStepUp = v),
                  ),
                  if (_sipHasStepUp) ...[
                    Text('Step-Up Type', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textSecondary)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: StepUpType.values.map((t) {
                        return ChoiceChip(
                          label: Text(t.label, style: const TextStyle(fontSize: 11.5)),
                          selected: _sipStepUpType == t,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) => setState(() => _sipStepUpType = t),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _sipStepUpValueCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: _sipStepUpType == StepUpType.percentage ? 'Step-Up %' : 'Step-Up ₹',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text('Step-Up Frequency', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textSecondary)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: StepUpFrequency.values.map((f) {
                        return ChoiceChip(
                          label: Text(f.label, style: const TextStyle(fontSize: 11.5)),
                          selected: _sipStepUpFrequency == f,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) => setState(() => _sipStepUpFrequency = f),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 48,
              child: ElevatedButton.icon(
                onPressed: _isSaving ? null : _save,
                icon: const Icon(Icons.check_rounded),
                label: Text(
                  isSwp ? 'Save SWP Plan' : 'Save SIP Plan',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
            ],
          );
        }

        final holdingBody = ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Investment Type',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: textSecondary),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: InvestmentType.values.map((t) {
                    final selected = t == _selectedType;
                    return InkWell(
                      onTap: () => setState(() {
                        _selectedType = t;
                        _inlineSuggestions = [];
                        if (t == InvestmentType.rd) {
                          _payoutFrequency = InterestPayoutFrequency.reinvested;
                        }
                        if (widget.existing == null) {
                          _autoCalculate = t == InvestmentType.fd ||
                              t == InvestmentType.rd ||
                              t == InvestmentType.ppfNps;
                        }
                        _syncAutoCurrentValue();
                      }),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: selected
                              ? primaryColor.withValues(alpha: isDark ? 0.25 : 0.12)
                              : (isDark ? const Color(0xFF1E2444) : const Color(0xFFF1F5F9)),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: selected ? primaryColor : borderColor,
                            width: selected ? 1.4 : 1.0,
                          ),
                        ),
                        child: Text(
                          t.shortLabel,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                            color: selected ? primaryColor : textPrimary,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                if (showNameField) ...[
                  TextField(
                    controller: _nameCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Investment Name',
                      hintText: _selectedType == InvestmentType.rd
                          ? 'e.g. SBI RD, Post Office RD'
                          : 'e.g. SBI FD, Nifty 50 SIP, Sovereign Gold',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      prefixIcon: const Icon(Icons.trending_up_rounded, size: 20),
                    ),
                  ),
                ],
                if (showTickerAndUnits) ...[
                  if (showNameField) const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _symbolCtrl,
                          onChanged: _onSymbolTextChanged,
                          decoration: InputDecoration(
                            labelText: _selectedType == InvestmentType.mutualFund
                                ? 'MF Scheme / Name'
                                : 'Stock Ticker (e.g. SBIN.NS)',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            suffixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                            suffixIcon: _isSearchingInline
                                ? const Padding(
                                    padding: EdgeInsets.all(10),
                                    child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                                  )
                                : IconButton(
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                                    icon: const Icon(Icons.search_rounded, size: 20),
                                    tooltip: 'Search Symbol / Scheme',
                                    onPressed: _openMarketSearchSheet,
                                  ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _unitsCtrl,
                          onChanged: (_) => setState(() => _syncAutoCurrentValue()),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(
                            labelText: 'Units / Qty',
                            hintText: '0',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_inlineSuggestions.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 200),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1B2040) : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor),
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: _inlineSuggestions.length,
                        separatorBuilder: (_, __) => Divider(height: 1, color: borderColor),
                        itemBuilder: (_, i) {
                          final item = _inlineSuggestions[i];
                          return ListTile(
                            dense: true,
                            visualDensity: VisualDensity.compact,
                            title: Text(
                              item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: textPrimary),
                            ),
                            subtitle: Text(
                              '${item.symbol} · ${item.exchange}',
                              style: TextStyle(fontSize: 11, color: textSecondary),
                            ),
                            onTap: () => _selectMarketResult(item),
                          );
                        },
                      ),
                    ),
                  ],
                  if (_symbolCtrl.text.trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _liveUnitPrice != null
                              ? 'Live Price: ₹${IndianCurrency.format(_liveUnitPrice!)}'
                              : 'Tap Fetch to get live price',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: primaryColor),
                        ),
                        TextButton.icon(
                          onPressed: _isFetchingQuote ? null : _fetchLivePriceForSymbol,
                          icon: _isFetchingQuote
                              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.sync_rounded, size: 16),
                          label: const Text('Fetch Price', style: TextStyle(fontSize: 12)),
                          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                        ),
                      ],
                    ),
                  ],
                ] else if (showUnitsOnly) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _unitsCtrl,
                    onChanged: (_) => setState(() {}),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Weight / Units (grams) - Optional',
                      hintText: '0',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _investedCtrl,
                        readOnly: true,
                        onTap: () => CalculatorKeyboardSheet.openForController(
                          context,
                          _investedCtrl,
                          onApplied: () => setState(() => _syncAutoCurrentValue()),
                        ),
                        decoration: InputDecoration(
                          labelText: _selectedType == InvestmentType.rd
                              ? 'Monthly Deposit (₹)'
                              : 'Invested (₹)',
                          hintText: '0.00',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          prefixIcon: const Icon(Icons.currency_rupee_rounded, size: 18),
                          suffixIcon: const Icon(Icons.calculate_outlined, size: 18),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _currentCtrl,
                        readOnly: true,
                        enabled: !(showAutoCalculateSwitch && _autoCalculate),
                        onTap: (showAutoCalculateSwitch && _autoCalculate)
                            ? null
                            : () => CalculatorKeyboardSheet.openForController(
                                  context,
                                  _currentCtrl,
                                  onApplied: () => setState(() {}),
                                ),
                        decoration: InputDecoration(
                          labelText: (showAutoCalculateSwitch && _autoCalculate) ? 'Auto Value (₹)' : 'Current Value (₹)',
                          hintText: (showAutoCalculateSwitch && _autoCalculate) ? IndianCurrency.format(computedVal) : '0.00',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          prefixIcon: const Icon(Icons.currency_rupee_rounded, size: 18),
                          suffixIcon: (showAutoCalculateSwitch && _autoCalculate)
                              ? const Icon(Icons.auto_awesome_rounded, size: 18)
                              : const Icon(Icons.calculate_outlined, size: 18),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _startDate ?? DateTime.now(),
                            firstDate: DateTime(1990),
                            lastDate: DateTime(2100),
                          );
                          if (picked != null) setState(() {
                            _startDate = picked;
                            _syncAutoCurrentValue();
                          });
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: _selectedType == InvestmentType.stocks ? 'Buy Date' : 'Start Date',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            prefixIcon: const Icon(Icons.event_available_rounded, size: 18),
                          ),
                          child: Text(
                            _startDate == null
                                ? 'Pick Date'
                                : DateFormat('dd MMM yyyy').format(_startDate!),
                            style: TextStyle(fontSize: 13.5, color: textPrimary),
                          ),
                        ),
                      ),
                    ),
                    if (showMaturityDate) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _maturityDate ?? DateTime.now().add(const Duration(days: 365)),
                              firstDate: DateTime(2000),
                              lastDate: DateTime(2100),
                            );
                            if (picked != null) setState(() {
                              _maturityDate = picked;
                              _syncAutoCurrentValue();
                            });
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: InputDecorator(
                            decoration: InputDecoration(
                              labelText: 'Maturity Date',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              prefixIcon: const Icon(Icons.calendar_today_rounded, size: 18),
                              suffixIcon: _maturityDate != null
                                  ? IconButton(
                                      icon: const Icon(Icons.clear, size: 18),
                                      onPressed: () => setState(() {
                                        _maturityDate = null;
                                        _syncAutoCurrentValue();
                                      }),
                                    )
                                  : null,
                            ),
                            child: Text(
                              _maturityDate == null
                                  ? 'Optional'
                                  : DateFormat('dd MMM yyyy').format(_maturityDate!),
                              style: TextStyle(
                                fontSize: 13.5,
                                color: _maturityDate == null ? textSecondary : textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (showInterestRate) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _rateCtrl,
                    onChanged: (_) => setState(() => _syncAutoCurrentValue()),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Interest Rate % p.a. (Optional)',
                      hintText: 'e.g. 7.10',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      prefixIcon: const Icon(Icons.percent_rounded, size: 18),
                    ),
                  ),
                ],
                if (showInterestPayout) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Interest Payout',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: textSecondary),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: InterestPayoutFrequency.values.map((freq) {
                      final selected = freq == _payoutFrequency;
                      return InkWell(
                        onTap: () => setState(() {
                          _payoutFrequency = freq;
                          if (freq == InterestPayoutFrequency.customDays &&
                              _customIntervalCtrl.text.trim().isEmpty) {
                            _customIntervalCtrl.text = '45';
                          } else if (freq == InterestPayoutFrequency.customMonths &&
                              _customIntervalCtrl.text.trim().isEmpty) {
                            _customIntervalCtrl.text = '2';
                          }
                          _syncAutoCurrentValue();
                        }),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                          decoration: BoxDecoration(
                            color: selected
                                ? primaryColor.withValues(alpha: isDark ? 0.25 : 0.12)
                                : (isDark ? const Color(0xFF1E2444) : const Color(0xFFF1F5F9)),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: selected ? primaryColor : borderColor,
                              width: selected ? 1.4 : 1.0,
                            ),
                          ),
                          child: Text(
                            freq.shortLabel,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                              color: selected ? primaryColor : textPrimary,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  if (_payoutFrequency.isCustom) ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: _customIntervalCtrl,
                      onChanged: (_) => setState(() => _syncAutoCurrentValue()),
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: _payoutFrequency == InterestPayoutFrequency.customDays
                            ? 'Payout Every (Days)'
                            : 'Payout Every (Months)',
                        hintText: _payoutFrequency == InterestPayoutFrequency.customDays ? 'e.g. 45' : 'e.g. 2',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Icon(Icons.repeat_rounded, size: 18),
                      ),
                    ),
                  ],
                  if (_payoutFrequency != InterestPayoutFrequency.reinvested) ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: _customPayoutAmountCtrl,
                      onChanged: (_) => setState(() {}),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Actual Payout Amount (₹) - Optional',
                        hintText: 'Override calculated payout (e.g. 259.00)',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Icon(Icons.currency_rupee_rounded, size: 18),
                      ),
                    ),
                  ],
                ],
                if (showAutoCalculateSwitch) ...[
                  const SizedBox(height: 10),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Auto-calculate current value from Start Date & Rate',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textPrimary),
                    ),
                    subtitle: Text(
                      _selectedType == InvestmentType.rd
                          ? 'Adds monthly deposits from Start Date & compounds interest up to maturity'
                          : (_payoutFrequency == InterestPayoutFrequency.reinvested
                              ? 'Compounds interest up to today/maturity'
                              : 'Keeps principal as value while tracking payouts separately'),
                      style: TextStyle(fontSize: 11.5, color: textSecondary),
                    ),
                    value: _autoCalculate,
                    onChanged: (v) => setState(() {
                      _autoCalculate = v;
                      if (v) _syncAutoCurrentValue();
                    }),
                  ),
                ],
                if (showAutoCalculateSwitch && preview.investedAmount > 0 && (preview.interestRate ?? 0) > 0) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: primaryColor.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: primaryColor.withValues(alpha: 0.25)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Estimated Value Today: ₹${IndianCurrency.format(computedVal)}',
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: primaryColor),
                        ),
                        if (_selectedType == InvestmentType.rd)
                          Text(
                            'Deposited (${preview.rdInstallmentsCount()} months): ₹${IndianCurrency.format(preview.totalInvestedAmount())}',
                            style: TextStyle(fontSize: 11.5, color: textPrimary),
                          ),
                        if (showInterestPayout && payoutPerCycle != null)
                          Text(
                            'Payout: ₹${IndianCurrency.format(payoutPerCycle)} / ${preview.payoutCycleDisplayLabel}'
                            '${nextPayout != null ? " · Next: ${DateFormat('dd MMM yyyy').format(nextPayout)}" : ""}',
                            style: TextStyle(fontSize: 11.5, color: textPrimary),
                          ),
                        if (projectedMat != null && (_selectedType == InvestmentType.rd || _payoutFrequency == InterestPayoutFrequency.reinvested))
                          Text(
                            'Projected Maturity Value: ₹${IndianCurrency.format(projectedMat)}',
                            style: TextStyle(fontSize: 11.5, color: textSecondary),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: _platformOrBankCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: (_selectedType == InvestmentType.fd || _selectedType == InvestmentType.rd)
                        ? 'Bank Name'
                        : 'Platform / Broker (e.g. Zerodha, Groww, Upstox)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    prefixIcon: Icon(
                      (_selectedType == InvestmentType.fd || _selectedType == InvestmentType.rd)
                          ? Icons.account_balance_rounded
                          : Icons.apps_rounded,
                      size: 18,
                    ),
                  ),
                ),
                if ((_selectedType == InvestmentType.fd || _selectedType == InvestmentType.rd) &&
                    _bankAccounts.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _bankAccounts.map((bank) {
                      final selected = _platformOrBankCtrl.text.trim().toLowerCase() == bank.toLowerCase();
                      return ChoiceChip(
                        label: Text(bank, style: const TextStyle(fontSize: 11.5)),
                        selected: selected,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() => _platformOrBankCtrl.text = bank),
                      );
                    }).toList(),
                  ),
                ] else if (_selectedType != InvestmentType.fd && _selectedType != InvestmentType.rd) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: const ['Zerodha', 'Groww', 'Upstox', 'Angel One', 'INDmoney', 'Dhan', 'EPFO'].map((p) {
                      return p;
                    }).map((plat) {
                      final selected = _platformOrBankCtrl.text.trim().toLowerCase() == plat.toLowerCase();
                      return ChoiceChip(
                        label: Text(plat, style: const TextStyle(fontSize: 11.5)),
                        selected: selected,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() => _platformOrBankCtrl.text = plat),
                      );
                    }).toList(),
                  ),
                ],
                if (_selectedType == InvestmentType.fd || _selectedType == InvestmentType.rd) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _accountNumberCtrl,
                    decoration: InputDecoration(
                      labelText: '${_selectedType.shortLabel} Account Number (Optional)',
                      hintText: 'e.g. 40123456789',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      prefixIcon: const Icon(Icons.numbers_rounded, size: 18),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                // Unified Portfolio Sub-Type, Status, Nominee & Metadata
                Builder(builder: (_) {
                  final subTypes = _selectedType == InvestmentType.ppfNps
                      ? [PortfolioSubType.ppf, PortfolioSubType.npsTier1, PortfolioSubType.npsTier2]
                      : PortfolioSubType.forAssetClass(
                          PortfolioAssetClass.fromInvestmentType(_selectedType),
                        );
                  if (!subTypes.contains(_subType)) {
                    _subType = subTypes.first;
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (subTypes.length > 1) ...[
                        Text('Sub-Type', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textSecondary)),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: subTypes.map((st) {
                            return ChoiceChip(
                              label: Text(st.label, style: const TextStyle(fontSize: 11.5)),
                              selected: _subType == st,
                              visualDensity: VisualDensity.compact,
                              onSelected: (_) => setState(() => _subType = st),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Text('Status', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textSecondary)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: PortfolioHoldingStatus.values.map((s) {
                          return ChoiceChip(
                            label: Text(s.label, style: const TextStyle(fontSize: 11.5)),
                            selected: _holdingStatus == s,
                            visualDensity: VisualDensity.compact,
                            onSelected: (_) => setState(() => _holdingStatus = s),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _nomineeCtrl,
                        decoration: InputDecoration(
                          labelText: 'Nominee (Optional)',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _isinOrPranCtrl,
                              decoration: InputDecoration(
                                labelText: _selectedType == InvestmentType.gold
                                    ? 'Purity (24K / 22K)'
                                    : (_subType == PortfolioSubType.npsTier1 || _subType == PortfolioSubType.npsTier2)
                                        ? 'PRAN Number'
                                        : 'ISIN (Optional)',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _extraMetaCtrl,
                              decoration: InputDecoration(
                                labelText: _selectedType == InvestmentType.gold
                                    ? 'Weight (grams)'
                                    : _selectedType == InvestmentType.mutualFund
                                        ? 'RTA (CAMS/KFintech)'
                                        : _selectedType == InvestmentType.stocks
                                            ? 'Sector (Optional)'
                                            : 'PFM / Extra Info',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_selectedType == InvestmentType.fd)
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Auto-Renew on Maturity', style: TextStyle(fontSize: 13)),
                          value: _autoRenew,
                          onChanged: (v) => setState(() => _autoRenew = v),
                        ),
                    ],
                  );
                }),
                const SizedBox(height: 12),
                TextField(
                  controller: _notesCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: 'Notes (Optional)',
                    hintText: 'Account number, folio, nominee...',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _isSaving ? null : _save,
              icon: const Icon(Icons.check_rounded),
              label: Text(
                widget.existing == null ? 'Save Investment' : 'Update Investment',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
        ],
        );

        if (widget.existing == null && _modeTabController != null) {
          return TabBarView(
            controller: _modeTabController,
            children: [
              holdingBody,
              buildSipSwpBody(isSwp: false),
              buildSipSwpBody(isSwp: true),
            ],
          );
        }
        return holdingBody;
      }),
    );
  }
}
