import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/account_balance_model.dart';
import '../models/investment_model.dart';
import '../models/portfolio_model.dart';
import '../models/sip_swp_model.dart';
import '../services/market_price_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme_colors.dart';
import '../utils/currency_formatter.dart';
import 'investment_form_screen.dart';
import 'sip_swp_form_screen.dart';

class InvestmentsScreen extends StatefulWidget {
  const InvestmentsScreen({super.key});

  @override
  State<InvestmentsScreen> createState() => _InvestmentsScreenState();
}

class _InvestmentsScreenState extends State<InvestmentsScreen>
    with SingleTickerProviderStateMixin {
  final StorageService _storage = StorageService.instance;
  final TextEditingController _searchController = TextEditingController();
  late final TabController _tabController;

  List<InvestmentEntry> _investments = [];
  List<PortfolioHolding> _portfolioHoldings = [];
  List<PortfolioTransaction> _portfolioTransactions = [];
  List<SipSwpPlan> _sipSwpPlans = [];
  List<MfTransaction> _mfTransactions = [];
  int _activeSection = 0; // 0 = Holdings, 1 = SIP & SWP
  LiveAccountBalanceSummary? _liveSummary;
  InvestmentType? _selectedFilter;
  String _searchQuery = '';
  bool _isLoading = true;
  Timer? _liveMarketTimer;
  bool _isRefreshingMarket = false;
  bool _liveMarketAutoRefresh = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _storage.investmentsNotifier.addListener(_loadData);
    _storage.portfolioHoldingsNotifier.addListener(_loadData);
    _storage.portfolioTransactionsNotifier.addListener(_loadData);
    _storage.sipSwpPlansNotifier.addListener(_loadData);
    _storage.mfTransactionsNotifier.addListener(_loadData);
    _storage.balanceConfigNotifier.addListener(_loadData);
    _loadData();
  }

  @override
  void dispose() {
    _liveMarketTimer?.cancel();
    _storage.investmentsNotifier.removeListener(_loadData);
    _storage.portfolioHoldingsNotifier.removeListener(_loadData);
    _storage.portfolioTransactionsNotifier.removeListener(_loadData);
    _storage.sipSwpPlansNotifier.removeListener(_loadData);
    _storage.mfTransactionsNotifier.removeListener(_loadData);
    _storage.balanceConfigNotifier.removeListener(_loadData);
    _searchController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final results = await Future.wait<dynamic>([
      _storage.getInvestments(),
      _storage.getLiveAccountBalances(),
      _storage.getSipSwpPlans(),
      _storage.getMfTransactions(),
      _storage.getPortfolioHoldings(),
      _storage.getPortfolioTransactions(),
    ]);
    if (!mounted) return;
    setState(() {
      _investments = results[0] as List<InvestmentEntry>;
      _liveSummary = results[1] as LiveAccountBalanceSummary;
      _sipSwpPlans = results[2] as List<SipSwpPlan>;
      _mfTransactions = results[3] as List<MfTransaction>;
      _portfolioHoldings = results[4] as List<PortfolioHolding>;
      _portfolioTransactions = results[5] as List<PortfolioTransaction>;
      _isLoading = false;
    });
    _syncLiveMarketTimer();
  }

  void _syncLiveMarketTimer() {
    _liveMarketTimer?.cancel();
    _liveMarketTimer = null;
    final hasLive = _investments.any((e) => e.hasLiveMarketLink);
    if (!mounted || !hasLive || !_liveMarketAutoRefresh) return;
    if (!MarketPriceService.isIndianMarketOpen()) return;
    _liveMarketTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && MarketPriceService.isIndianMarketOpen()) {
        _refreshLiveMarketPrices(includeMutualFunds: false, silent: true);
      }
    });
  }

  Future<void> _refreshLiveMarketPrices({
    bool includeMutualFunds = true,
    bool silent = false,
  }) async {
    if (_isRefreshingMarket || !_investments.any((e) => e.hasLiveMarketLink)) return;
    if (!silent && mounted) setState(() => _isRefreshingMarket = true);
    try {
      final result = await MarketPriceService.instance.refreshPortfolio(
        _investments,
        includeMutualFunds: includeMutualFunds,
      );
      if (result.refreshedCount > 0 && mounted) {
        await _storage.saveInvestments(result.updated);
        if (mounted) {
          setState(() => _investments = result.updated);
        }
      }
    } finally {
      if (mounted) setState(() => _isRefreshingMarket = false);
    }
  }

  Future<void> _openForm([InvestmentEntry? existing]) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => InvestmentFormScreen(existing: existing),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppThemeColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;
    final cardBg = isDark ? const Color(0xFF151932) : Colors.white;
    final borderColor = isDark ? const Color(0xFF282E4E) : const Color(0xFFE2E8F0);
    final textPrimary = isDark ? Colors.white : const Color(0xFF1E293B);
    final textSecondary = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final q = _searchQuery.trim().toLowerCase();
    final filteredLots = _investments.where((e) {
      if (_selectedFilter != null && e.type != _selectedFilter) return false;
      if (q.isEmpty) return true;
      return e.name.toLowerCase().contains(q) ||
          (e.marketSymbol ?? '').toLowerCase().contains(q) ||
          (e.platformOrBank ?? '').toLowerCase().contains(q) ||
          e.type.label.toLowerCase().contains(q);
    }).toList();

    final Map<String, List<InvestmentEntry>> groupedMap = {};
    for (final lot in filteredLots) {
      final sym = lot.marketSymbol?.trim().toUpperCase();
      final key = (sym != null && sym.isNotEmpty)
          ? '${lot.type.name}::$sym'
          : '${lot.type.name}::${lot.name.trim().toLowerCase()}';
      groupedMap.putIfAbsent(key, () => []).add(lot);
    }

    final groupedHoldings = groupedMap.values.map((lots) {
      final sortedLots = List<InvestmentEntry>.from(lots)
        ..sort((a, b) => (b.startDate ?? DateTime(1900)).compareTo(a.startDate ?? DateTime(1900)));
      final rep = sortedLots.first;
      final totalInv = sortedLots.fold<double>(0.0, (s, e) => s + e.totalInvestedAmount());
      final totalCur = sortedLots.fold<double>(0.0, (s, e) => s + e.effectiveCurrentValue());
      final totalUnits = sortedLots.fold<double>(0.0, (s, e) => s + (e.units ?? 0.0));
      final hasUnits = sortedLots.any((e) => e.units != null && e.units! > 0);
      final dayChange = sortedLots.fold<double>(0.0, (s, e) => s + (e.dayChangeAmount ?? 0.0));
      final hasDayChange = sortedLots.any((e) => e.dayChangeAmount != null);
      return (
        representative: rep,
        lots: sortedLots,
        totalInvested: totalInv,
        totalCurrent: totalCur,
        totalUnits: totalUnits,
        hasUnits: hasUnits,
        dayChange: dayChange,
        hasDayChange: hasDayChange,
      );
    }).toList()
      ..sort((a, b) => a.representative.name.toLowerCase().compareTo(b.representative.name.toLowerCase()));

    final totalCurrent = _investments.fold<double>(0.0, (s, e) => s + e.effectiveCurrentValue());
    final totalInvested = _investments.fold<double>(0.0, (s, e) => s + e.totalInvestedAmount());
    final totalGain = totalCurrent - totalInvested;
    final totalGainPct = totalInvested > 0 ? (totalGain / totalInvested) * 100.0 : 0.0;
    final totalDayPnl = _investments.fold<double>(0.0, (s, e) => s + (e.dayChangeAmount ?? 0.0));
    final portfolioXirr = UnifiedPortfolioEngine.computeUnifiedXirr(
      txns: _portfolioTransactions,
      currentTotalValue: totalCurrent,
    );
    final hasAnyDayPnl = _investments.any((e) => e.dayChangeAmount != null);
    final totalNetWorth = (_liveSummary?.totalBankBalance ?? 0.0) +
        (_liveSummary?.totalCashBalance ?? 0.0) +
        (_liveSummary?.totalWalletBalance ?? 0.0) +
        totalCurrent -
        (_liveSummary?.totalCreditCardUsed ?? 0.0);

    final Map<InvestmentType, double> allocationByType = {};
    for (final inv in _investments) {
      final v = inv.effectiveCurrentValue();
      if (v > 0) {
        allocationByType[inv.type] = (allocationByType[inv.type] ?? 0.0) + v;
      }
    }
    Color typeColor(InvestmentType t) {
      switch (t) {
        case InvestmentType.fd:
          return const Color(0xFF38BDF8);
        case InvestmentType.rd:
          return const Color(0xFF818CF8);
        case InvestmentType.mutualFund:
          return const Color(0xFFA78BFA);
        case InvestmentType.stocks:
          return const Color(0xFF34D399);
        case InvestmentType.gold:
          return const Color(0xFFFBBF24);
        case InvestmentType.ppfNps:
          return const Color(0xFFF472B6);
        case InvestmentType.other:
          return const Color(0xFF94A3B8);
      }
    }

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0A0D1C) : const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 0,
        iconTheme: IconThemeData(color: textPrimary),
        title: Text(
          'Investments & Portfolio',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: textPrimary),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: textPrimary),
            tooltip: 'Refresh',
            onPressed: _loadData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 2, 14, 0),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (val) => setState(() => _searchQuery = val),
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'Search holdings, ticker, bank or broker...',
                      hintStyle: const TextStyle(fontSize: 13),
                      prefixIcon: Icon(Icons.search_rounded, size: 18, color: textSecondary),
                      prefixIconConstraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: Icon(Icons.close_rounded, size: 16, color: textSecondary),
                              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                              padding: EdgeInsets.zero,
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: isDark
                          ? Colors.white.withValues(alpha: 0.06)
                          : Colors.white.withValues(alpha: 0.78),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: borderColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: borderColor),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: primaryColor, width: 1.4),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: isDark
                            ? [const Color(0xFF0F172A), const Color(0xFF1E293B)]
                            : [const Color(0xFF047857), const Color(0xFF059669)],
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'TOTAL INVESTMENTS',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.7,
                              ),
                            ),
                            Text(
                              'Net Worth: ₹${IndianCurrency.format(totalNetWorth)}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              '₹${IndianCurrency.format(totalCurrent)}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${totalGain >= 0 ? "+" : "-"}₹${IndianCurrency.format(totalGain.abs())} (${totalGainPct.toStringAsFixed(1)}%)'
                                '${hasAnyDayPnl ? " · Today: ${totalDayPnl >= 0 ? "+" : "-"}₹${IndianCurrency.format(totalDayPnl.abs())}" : ""}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Invested: ₹${IndianCurrency.format(totalInvested)}'
                          '${portfolioXirr != null ? " · XIRR: ${portfolioXirr.toStringAsFixed(1)}%" : ""}',
                          style: const TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                        if (totalCurrent > 0 && allocationByType.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(5),
                            child: SizedBox(
                              height: 6,
                              child: Row(
                                children: allocationByType.entries.map((entry) {
                                  final flex = ((entry.value / totalCurrent) * 100).round().clamp(1, 100);
                                  return Expanded(
                                    flex: flex,
                                    child: Container(color: typeColor(entry.key)),
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 10,
                            runSpacing: 2,
                            children: allocationByType.entries.map((entry) {
                              final pct = (entry.value / totalCurrent) * 100.0;
                              return Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(color: typeColor(entry.key), shape: BoxShape.circle),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${entry.key.shortLabel} ${pct.toStringAsFixed(0)}%',
                                    style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              );
                            }).toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Container(
                  margin: const EdgeInsets.fromLTRB(14, 4, 14, 6),
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08),
                    ),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    dividerColor: Colors.transparent,
                    indicatorSize: TabBarIndicatorSize.tab,
                    indicator: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [colors.primaryGradStart, colors.secondaryGradStart],
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    labelColor: Colors.white,
                    labelStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                    unselectedLabelColor: colors.textSecondary,
                    tabs: [
                      Tab(height: 34, text: 'Holdings (${groupedHoldings.length})'),
                      Tab(height: 34, text: 'SIP & SWP (${_sipSwpPlans.length})'),
                    ],
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      RefreshIndicator(
                        onRefresh: _loadData,
                        child: ListView(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 96),
                      children: [
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  label: const Text('All', style: TextStyle(fontSize: 11.5)),
                                  selected: _selectedFilter == null,
                                  onSelected: (_) => setState(() => _selectedFilter = null),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ),
                              ...InvestmentType.values.map((t) {
                                return Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ChoiceChip(
                                    label: Text(t.shortLabel, style: const TextStyle(fontSize: 11.5)),
                                    selected: _selectedFilter == t,
                                    onSelected: (_) => setState(() => _selectedFilter = t),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Text(
                                    'Holdings (${groupedHoldings.length})',
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: textPrimary),
                                  ),
                                  if (_investments.any((e) => e.hasLiveMarketLink)) ...[
                                    const SizedBox(width: 8),
                                    InkWell(
                                      onTap: () {
                                        setState(() => _liveMarketAutoRefresh = !_liveMarketAutoRefresh);
                                        _syncLiveMarketTimer();
                                      },
                                      borderRadius: BorderRadius.circular(10),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: (_liveMarketAutoRefresh && MarketPriceService.isIndianMarketOpen()
                                                  ? const Color(0xFF10B981)
                                                  : textSecondary)
                                              .withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          _liveMarketAutoRefresh
                                              ? (MarketPriceService.isIndianMarketOpen() ? '● LIVE 15s' : 'Market Closed')
                                              : 'Auto Off',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: _liveMarketAutoRefresh && MarketPriceService.isIndianMarketOpen()
                                                ? const Color(0xFF059669)
                                                : textSecondary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (_investments.any((e) => e.hasLiveMarketLink))
                              IconButton(
                                onPressed: _isRefreshingMarket ? null : () => _refreshLiveMarketPrices(),
                                icon: _isRefreshingMarket
                                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                    : const Icon(Icons.sync_rounded, size: 19),
                                tooltip: 'Refresh Live Prices',
                                visualDensity: VisualDensity.compact,
                              ),
                            TextButton.icon(
                              onPressed: () => _openForm(),
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: const Text('Add Investment', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        if (groupedHoldings.isEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: borderColor),
                            ),
                            child: Column(
                              children: [
                                Icon(Icons.trending_up_rounded, size: 34, color: textSecondary),
                                const SizedBox(height: 8),
                                Text(
                                  _investments.isEmpty
                                      ? 'No investments tracked yet (FDs, RDs, Mutual Funds, Stocks, Gold).'
                                      : 'No matching investments found.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: textSecondary, fontSize: 13),
                                ),
                              ],
                            ),
                          )
                        else
                          ...groupedHoldings.map((group) {
                            final item = group.representative;
                            final curVal = group.totalCurrent;
                            final totalInv = group.totalInvested;
                            final gain = curVal - totalInv;
                            final gainPct = totalInv > 0 ? (gain / totalInv) * 100.0 : 0.0;
                            final isFdOrRd = item.type == InvestmentType.fd || item.type == InvestmentType.rd;
                            final daysToMaturity = item.maturityDate != null
                                ? DateTime(item.maturityDate!.year, item.maturityDate!.month, item.maturityDate!.day)
                                    .difference(DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day))
                                    .inDays
                                : null;
                            return GestureDetector(
                              onTap: () => _openDetailsSheet(
                                representative: item,
                                lots: group.lots,
                                totalInvested: totalInv,
                                totalCurrent: curVal,
                                totalUnits: group.totalUnits,
                                hasUnits: group.hasUnits,
                              ),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                                decoration: BoxDecoration(
                                  color: cardBg,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: borderColor, width: 1.1),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: primaryColor.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Icon(Icons.trending_up_rounded, color: primaryColor, size: 18),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  item.name,
                                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textPrimary),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                                decoration: BoxDecoration(
                                                  color: primaryColor.withValues(alpha: 0.1),
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  item.type.shortLabel,
                                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: primaryColor),
                                                ),
                                              ),
                                              if (group.lots.length > 1) ...[
                                                const SizedBox(width: 4),
                                                Text(
                                                  '(${group.lots.length})',
                                                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: textSecondary),
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          if (isFdOrRd) ...[
                                            Text(
                                              'Invested: ₹${IndianCurrency.format(totalInv)}'
                                              '${item.interestRate != null ? " · ${item.interestRate!.toStringAsFixed(2)}% p.a." : ""}',
                                              style: TextStyle(fontSize: 11.5, color: textSecondary),
                                            ),
                                            if (item.maturityDate != null) ...[
                                              const SizedBox(height: 2),
                                              Text(
                                                daysToMaturity != null && daysToMaturity < 0
                                                    ? 'Matured (${DateFormat('dd MMM yyyy').format(item.maturityDate!)})'
                                                    : 'Maturity: ${DateFormat('dd MMM yyyy').format(item.maturityDate!)}',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: (daysToMaturity != null && daysToMaturity <= 30)
                                                      ? const Color(0xFFD97706)
                                                      : textSecondary,
                                                ),
                                              ),
                                            ],
                                          ] else ...[
                                            Text(
                                              item.hasLiveMarketLink && group.hasUnits && item.liveUnitPrice != null
                                                  ? '${group.totalUnits.toStringAsFixed(group.totalUnits % 1 == 0 ? 0 : 2)} × ₹${IndianCurrency.format(item.liveUnitPrice!)} (${item.marketSymbol})'
                                                  : 'Invested: ₹${IndianCurrency.format(totalInv)}'
                                                      '${item.interestRate != null ? " · ${item.interestRate!.toStringAsFixed(1)}% p.a." : ""}',
                                              style: TextStyle(fontSize: 11.5, color: textSecondary),
                                            ),
                                            if (group.hasDayChange && item.dayChangePct != null) ...[
                                              const SizedBox(height: 2),
                                              Text(
                                                'Day: ${group.dayChange >= 0 ? "+" : "-"}₹${IndianCurrency.format(group.dayChange.abs())} (${item.dayChangePct! >= 0 ? "+" : ""}${item.dayChangePct!.toStringAsFixed(2)}%)',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: group.dayChange >= 0 ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ],
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          '₹${IndianCurrency.format(curVal)}',
                                          style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: textPrimary),
                                        ),
                                        if (!isFdOrRd) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            '${gain >= 0 ? "+" : "-"}₹${IndianCurrency.format(gain.abs())} (${gainPct.toStringAsFixed(1)}%)',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: gain >= 0 ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
                  RefreshIndicator(
                    onRefresh: _loadData,
                    child: _buildSipSwpSection(
                      isDark: isDark,
                      primaryColor: primaryColor,
                      cardBg: cardBg,
                      borderColor: borderColor,
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                    ),
                  ),
                ],
              ),
            ),
              ],
            ),
    );
  }

  Future<void> _openDetailsSheet({
    required InvestmentEntry representative,
    required List<InvestmentEntry> lots,
    required double totalInvested,
    required double totalCurrent,
    required double totalUnits,
    required bool hasUnits,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;
    final totalGain = totalCurrent - totalInvested;
    final totalGainPct = totalInvested > 0 ? (totalGain / totalInvested) * 100.0 : 0.0;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF151932) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          representative.name,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '${representative.type.label}'
                          '${representative.platformOrBank != null ? " · ${representative.platformOrBank}" : ""}'
                          '${representative.marketSymbol != null ? " · ${representative.marketSymbol}" : ""}'
                          '${hasUnits ? " · ${totalUnits.toStringAsFixed(totalUnits % 1 == 0 ? 0 : 2)} units" : ""}',
                          style: TextStyle(fontSize: 12, color: isDark ? Colors.white70 : const Color(0xFF64748B)),
                        ),
                        if (representative.accountNumber != null && representative.accountNumber!.isNotEmpty)
                          Text(
                            'A/C: ${representative.accountNumber}',
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: primaryColor),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: primaryColor.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Total Invested', style: TextStyle(fontSize: 11)),
                        Text(
                          '₹${IndianCurrency.format(totalInvested)}',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text('Current Value', style: TextStyle(fontSize: 11)),
                        Text(
                          '₹${IndianCurrency.format(totalCurrent)} (${totalGain >= 0 ? "+" : "-"}${totalGainPct.abs().toStringAsFixed(1)}%)',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: totalGain >= 0 ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Builder(builder: (context) {
                final lotIds = lots.map((l) => 'hold_${l.id}').toSet();
                final matchingHoldings = _portfolioHoldings
                    .where((h) => lotIds.contains(h.holdingId) || lotIds.contains('hold_${h.legacyInvestmentId}'))
                    .toList();
                final hIds = matchingHoldings.map((h) => h.holdingId).toSet();
                final holdingTxns = _portfolioTransactions
                    .where((t) => hIds.contains(t.holdingId))
                    .toList()
                  ..sort((a, b) => b.txnDate.compareTo(a.txnDate));
                final holdingXirr = UnifiedPortfolioEngine.computeUnifiedXirr(
                  txns: holdingTxns,
                  currentTotalValue: totalCurrent,
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Unified Ledger (${holdingTxns.length})'
                          '${holdingXirr != null ? " · XIRR: ${holdingXirr.toStringAsFixed(2)}%" : ""}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: primaryColor,
                          ),
                        ),
                        if (matchingHoldings.isNotEmpty)
                          TextButton.icon(
                            onPressed: () {
                              Navigator.of(ctx).pop();
                              _showRecordPortfolioTxnDialog(matchingHoldings.first);
                            },
                            icon: const Icon(Icons.add_rounded, size: 16),
                            label: const Text('Record Txn', style: TextStyle(fontSize: 12)),
                          ),
                      ],
                    ),
                    if (holdingTxns.isNotEmpty)
                      ...holdingTxns.take(4).map((t) {
                        final df = DateFormat('dd MMM yy');
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${df.format(t.txnDate)} · ${t.txnType.label}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                              ),
                              Text(
                                '${t.netCashFlow >= 0 ? "+" : "-"}₹${IndianCurrency.format(t.netCashFlow.abs())}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: t.netCashFlow >= 0
                                      ? const Color(0xFF10B981)
                                      : const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                  ],
                );
              }),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    lots.length > 1 ? 'Purchase Lots (${lots.length})' : 'Holding Details',
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                  ),
                  if (representative.type == InvestmentType.stocks ||
                      representative.type == InvestmentType.mutualFund)
                    TextButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => InvestmentFormScreen(
                              initialType: representative.type,
                              initialName: representative.name,
                              initialSymbol: representative.marketSymbol,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text('Add Lot', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: lots.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final lot = lots[i];
                    final lotInv = lot.totalInvestedAmount();
                    final lotCur = lot.effectiveCurrentValue();
                    final lotGain = lotCur - lotInv;
                    final lotGainPct = lotInv > 0 ? (lotGain / lotInv) * 100.0 : 0.0;
                    final avgBuy = (lot.units != null && lot.units! > 0) ? (lotInv / lot.units!) : null;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        lot.startDate != null
                            ? DateFormat('dd MMM yyyy').format(lot.startDate!)
                            : 'Purchase #${i + 1}',
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            lot.units != null && lot.units! > 0
                                ? '${lot.units!.toStringAsFixed(lot.units! % 1 == 0 ? 0 : 2)} units · Buy ₹${IndianCurrency.format(avgBuy ?? 0)} · Inv ₹${IndianCurrency.format(lotInv)}'
                                : 'Invested: ₹${IndianCurrency.format(lotInv)}'
                                    '${lot.interestRate != null ? " · ${lot.interestRate!.toStringAsFixed(2)}% p.a." : ""}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          Text(
                            'Value: ₹${IndianCurrency.format(lotCur)} (${lotGain >= 0 ? "+" : "-"}₹${IndianCurrency.format(lotGain.abs())} · ${lotGainPct.toStringAsFixed(1)}%)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: lotGain >= 0 ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                            ),
                          ),
                          if (lot.platformOrBank != null || (lot.accountNumber != null && lot.accountNumber!.isNotEmpty))
                            Text(
                              [
                                if (lot.platformOrBank != null) lot.platformOrBank!,
                                if (lot.accountNumber != null && lot.accountNumber!.isNotEmpty) 'A/C: ${lot.accountNumber}',
                              ].join(' · '),
                              style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white70 : const Color(0xFF475569)),
                            ),
                          if (lot.payoutAmountPerCycle != null)
                            Text(
                              'Payout: ₹${IndianCurrency.format(lot.payoutAmountPerCycle!)} / ${lot.payoutCycleDisplayLabel}',
                              style: TextStyle(fontSize: 11.5, color: primaryColor),
                            ),
                        ],
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, size: 19),
                            onPressed: () {
                              Navigator.of(ctx).pop();
                              _openForm(lot);
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline_rounded, size: 19, color: Color(0xFFEF4444)),
                            onPressed: () async {
                              await _storage.deleteInvestment(lot.id);
                              if (ctx.mounted) Navigator.of(ctx).pop();
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSipSwpSection({
    required bool isDark,
    required Color primaryColor,
    required Color cardBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    final q = _searchQuery.trim().toLowerCase();
    final plans = _sipSwpPlans.where((p) {
      if (q.isEmpty) return true;
      return p.schemeName.toLowerCase().contains(q) ||
          p.schemeCode.toLowerCase().contains(q) ||
          p.folioNumber.toLowerCase().contains(q) ||
          p.amcName.toLowerCase().contains(q) ||
          (p.platform ?? '').toLowerCase().contains(q);
    }).toList()
      ..sort((a, b) => a.nextExecutionDate.compareTo(b.nextExecutionDate));

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 96),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'SIP & SWP Plans (${plans.length})',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: textPrimary),
            ),
            TextButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const InvestmentFormScreen(initialFormMode: 1)),
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('New SIP / SWP'),
            ),
          ],
        ),
        if (plans.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              children: [
                Icon(Icons.repeat_rounded, size: 36, color: textSecondary),
                const SizedBox(height: 8),
                Text(
                  'No SIP or SWP plans yet',
                  style: TextStyle(fontWeight: FontWeight.w700, color: textPrimary),
                ),
                const SizedBox(height: 4),
                Text(
                  'Track mutual fund SIPs & SWPs with Step-Up rules, FIFO STCG/LTCG, and XIRR.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: textSecondary),
                ),
              ],
            ),
          )
        else
          ...plans.map((plan) {
            final isSip = plan.planType == SipSwpPlanType.sip;
            final typeColor = isSip ? const Color(0xFF059669) : const Color(0xFFD97706);
            final effectiveAmt = plan.effectiveAmountOn(DateTime.now());
            final df = DateFormat('dd MMM yyyy');
            final executedCount = _mfTransactions
                .where(
                  (t) =>
                      t.planId == plan.planId &&
                      t.transactionStatus == MfTransactionStatus.success,
                )
                .length;

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _showSipSwpLedgerSheet(plan),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: typeColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              isSip ? 'SIP' : 'SWP',
                              style: TextStyle(
                                color: typeColor,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: primaryColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              plan.status.label,
                              style: TextStyle(
                                color: primaryColor,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '₹${IndianCurrency.format(effectiveAmt)}',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        plan.schemeName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: textPrimary),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        [
                          if (plan.folioNumber.isNotEmpty) 'Folio: ${plan.folioNumber}',
                          '${plan.frequency.label} · Day ${plan.executionDay}',
                          if (plan.platform != null && plan.platform!.isNotEmpty) plan.platform!,
                        ].join(' · '),
                        style: TextStyle(fontSize: 11.5, color: textSecondary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Next: ${df.format(plan.nextExecutionDate)}'
                        '${plan.totalInstallments != null ? " · $executedCount/${plan.totalInstallments}" : " · $executedCount executed"}'
                        '${plan.hasStepUp ? " · Step-Up" : ""}',
                        style: TextStyle(fontSize: 11.5, color: textSecondary),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          if (plan.status == SipSwpStatus.active) ...[
                            FilledButton.tonalIcon(
                              onPressed: () => _showExecuteSipSwpDialog(plan),
                              icon: const Icon(Icons.play_arrow_rounded, size: 16),
                              label: const Text('Execute', style: TextStyle(fontSize: 12)),
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                              ),
                            ),
                            const SizedBox(width: 6),
                            OutlinedButton(
                              onPressed: () async {
                                await _storage.executeSipSwpInstallment(
                                  plan: plan,
                                  executionDate: plan.nextExecutionDate,
                                  navPrice: 0,
                                  status: MfTransactionStatus.skipped,
                                );
                              },
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                              ),
                              child: const Text('Skip', style: TextStyle(fontSize: 12)),
                            ),
                          ],
                          const Spacer(),
                          IconButton(
                            tooltip: plan.status == SipSwpStatus.paused ? 'Resume' : 'Pause',
                            icon: Icon(
                              plan.status == SipSwpStatus.paused
                                  ? Icons.play_circle_outline_rounded
                                  : Icons.pause_circle_outline_rounded,
                              size: 20,
                            ),
                            onPressed: () async {
                              final nextStatus = plan.status == SipSwpStatus.paused
                                  ? SipSwpStatus.active
                                  : SipSwpStatus.paused;
                              await _storage.upsertSipSwpPlan(
                                plan.copyWith(status: nextStatus, updatedAt: DateTime.now()),
                              );
                            },
                          ),
                          IconButton(
                            tooltip: 'Edit Plan',
                            icon: const Icon(Icons.edit_outlined, size: 19),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => SipSwpFormScreen(existing: plan)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }

  Future<void> _showExecuteSipSwpDialog(SipSwpPlan plan) async {
    final amountCtrl = TextEditingController(
      text: plan.effectiveAmountOn(plan.nextExecutionDate).toStringAsFixed(2),
    );
    final navCtrl = TextEditingController();
    final exitLoadCtrl = TextEditingController(text: '0');
    DateTime execDate = plan.nextExecutionDate;
    bool fetchingNav = true;

    // Fetch latest NAV in background
    MarketPriceService.instance
        .fetchQuote(plan.schemeCode, isMutualFund: true)
        .then((q) {
      if (q != null && navCtrl.text.isEmpty) {
        navCtrl.text = q.price.toStringAsFixed(4);
      }
      fetchingNav = false;
    });

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text('Execute ${plan.planType == SipSwpPlanType.sip ? "SIP" : "SWP"}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(plan.schemeName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              const SizedBox(height: 12),
              TextField(
                controller: amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Gross Amount (₹)', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: navCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Applicable NAV (₹)',
                  hintText: fetchingNav ? 'Fetching live NAV...' : 'Enter NAV',
                  border: const OutlineInputBorder(),
                ),
              ),
              if (plan.planType == SipSwpPlanType.swp) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: exitLoadCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'STT / Exit Load (₹)', border: OutlineInputBorder()),
                ),
              ],
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: execDate,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null) setDlgState(() => execDate = picked);
                },
                icon: const Icon(Icons.calendar_today_rounded, size: 16),
                label: Text('Date: ${DateFormat('dd MMM yyyy').format(execDate)}'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                final nav = double.tryParse(navCtrl.text.trim()) ?? 0;
                final gross = double.tryParse(amountCtrl.text.trim()) ?? 0;
                final stt = double.tryParse(exitLoadCtrl.text.trim()) ?? 0;
                if (nav <= 0 || gross <= 0) return;
                await _storage.executeSipSwpInstallment(
                  plan: plan,
                  executionDate: execDate,
                  navPrice: nav,
                  grossAmountOverride: gross,
                  sttOrExitLoad: stt,
                  status: MfTransactionStatus.success,
                );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Record'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showSipSwpLedgerSheet(SipSwpPlan plan) async {
    final schemeTxs = _mfTransactions
        .where((t) => t.schemeCode.trim().toLowerCase() == plan.schemeCode.trim().toLowerCase())
        .toList()
      ..sort((a, b) => b.executionDate.compareTo(a.executionDate));

    final totalUnits = MfPortfolioEngine.totalUnits(schemeTxs);
    final latestNav = schemeTxs.firstWhere(
      (t) => t.navPrice > 0,
      orElse: () => MfTransaction(
        transactionId: '',
        folioNumber: '',
        schemeCode: '',
        transactionType: MfTransactionType.sipPurchase,
        executionDate: DateTime.now(),
        navDate: DateTime.now(),
        navPrice: 0,
        grossAmount: 0,
        netAmount: 0,
        units: 0,
        transactionStatus: MfTransactionStatus.pending,
      ),
    ).navPrice;
    final currentVal = MfPortfolioEngine.currentValue(schemeTxs, latestNav);
    final fifo = MfPortfolioEngine.computeFifoCapitalGains(schemeTxs);
    final xirr = MfPortfolioEngine.computeXirr(schemeTxs, currentVal);
    final df = DateFormat('dd MMM yyyy');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.85),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        plan.schemeName,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 12,
                        runSpacing: 6,
                        children: [
                          Text('Units: ${totalUnits.toStringAsFixed(3)}', style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text('Value: ₹${IndianCurrency.format(currentVal)}', style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text(
                            'XIRR: ${xirr != null ? "${xirr.toStringAsFixed(2)}%" : "N/A"}',
                            style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF059669)),
                          ),
                          Text('FIFO STCG: ₹${IndianCurrency.format(fifo.realizedStcg)}'),
                          Text('FIFO LTCG: ₹${IndianCurrency.format(fifo.realizedLtcg)}'),
                        ],
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: schemeTxs.isEmpty
                      ? const Center(child: Text('No executed MF transactions yet.'))
                      : ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: schemeTxs.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final tx = schemeTxs[i];
                            final isSipTx = tx.transactionType == MfTransactionType.sipPurchase;
                            return ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                '${isSipTx ? "SIP Purchase" : "SWP Redemption"} · ${tx.transactionStatus.name.toUpperCase()}',
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                              ),
                              subtitle: Text(
                                '${df.format(tx.executionDate)} · NAV ₹${tx.navPrice.toStringAsFixed(4)}'
                                '${tx.stampDuty > 0 ? " · Stamp ₹${tx.stampDuty.toStringAsFixed(2)}" : ""}'
                                '${tx.sttOrExitLoad > 0 ? " · Exit/STT ₹${tx.sttOrExitLoad.toStringAsFixed(2)}" : ""}',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              trailing: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '₹${IndianCurrency.format(tx.grossAmount)}',
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                  Text(
                                    '${tx.units >= 0 ? "+" : ""}${tx.units.toStringAsFixed(3)} u',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: tx.units >= 0 ? const Color(0xFF059669) : const Color(0xFFD97706),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showRecordPortfolioTxnDialog(PortfolioHolding holding) async {
    PortfolioTxnType txnType = PortfolioTxnType.buyDepositSipContribution;
    final grossCtrl = TextEditingController();
    final unitsCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final chargesCtrl = TextEditingController(text: '0');
    final notesCtrl = TextEditingController();
    DateTime txnDate = DateTime.now();
    bool isReinvested = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text('Record Txn · ${holding.assetName}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<PortfolioTxnType>(
                  initialValue: txnType,
                  decoration: const InputDecoration(labelText: 'Transaction Type', border: OutlineInputBorder()),
                  items: PortfolioTxnType.values
                      .map((t) => DropdownMenuItem(value: t, child: Text(t.label, style: const TextStyle(fontSize: 13))))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlgState(() => txnType = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: grossCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Gross Amount (₹)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: unitsCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Units / Grams (Opt)', border: OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: priceCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Price/Unit (Opt)', border: OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: chargesCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Taxes / Charges / TDS (₹)', border: OutlineInputBorder()),
                ),
                if (txnType == PortfolioTxnType.interestCredit)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Reinvested (Cumulative)', style: TextStyle(fontSize: 13)),
                    value: isReinvested,
                    onChanged: (v) => setDlgState(() => isReinvested = v),
                  ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(labelText: 'Notes / UTR / Ref ID', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: txnDate,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) setDlgState(() => txnDate = picked);
                  },
                  icon: const Icon(Icons.calendar_today_rounded, size: 16),
                  label: Text('Date: ${DateFormat('dd MMM yyyy').format(txnDate)}'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                final gross = double.tryParse(grossCtrl.text.trim()) ?? 0;
                if (gross <= 0 && txnType != PortfolioTxnType.splitBonus) return;
                await _storage.recordPortfolioTransaction(
                  holding: holding,
                  txnType: txnType,
                  txnDate: txnDate,
                  quantityOrUnits: double.tryParse(unitsCtrl.text.trim()),
                  pricePerUnit: double.tryParse(priceCtrl.text.trim()),
                  grossAmount: gross,
                  taxesAndCharges: double.tryParse(chargesCtrl.text.trim()) ?? 0.0,
                  isReinvestedInterest: isReinvested,
                  notesOrRefId: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
