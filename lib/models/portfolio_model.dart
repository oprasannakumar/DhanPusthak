import 'dart:math' as math;
import 'investment_model.dart';
import 'sip_swp_model.dart';

enum PortfolioAssetClass {
  fd,
  rd,
  mutualFund,
  stock,
  gold,
  ppf,
  nps,
  other;

  String get label {
    switch (this) {
      case PortfolioAssetClass.fd:
        return 'Fixed Deposit (FD)';
      case PortfolioAssetClass.rd:
        return 'Recurring Deposit (RD)';
      case PortfolioAssetClass.mutualFund:
        return 'Mutual Fund';
      case PortfolioAssetClass.stock:
        return 'Stock / Equity';
      case PortfolioAssetClass.gold:
        return 'Gold';
      case PortfolioAssetClass.ppf:
        return 'PPF';
      case PortfolioAssetClass.nps:
        return 'NPS';
      case PortfolioAssetClass.other:
        return 'Other';
    }
  }

  String get shortLabel {
    switch (this) {
      case PortfolioAssetClass.fd:
        return 'FD';
      case PortfolioAssetClass.rd:
        return 'RD';
      case PortfolioAssetClass.mutualFund:
        return 'MF';
      case PortfolioAssetClass.stock:
        return 'Stock';
      case PortfolioAssetClass.gold:
        return 'Gold';
      case PortfolioAssetClass.ppf:
        return 'PPF';
      case PortfolioAssetClass.nps:
        return 'NPS';
      case PortfolioAssetClass.other:
        return 'Other';
    }
  }

  static PortfolioAssetClass fromInvestmentType(InvestmentType t) {
    switch (t) {
      case InvestmentType.fd:
        return PortfolioAssetClass.fd;
      case InvestmentType.rd:
        return PortfolioAssetClass.rd;
      case InvestmentType.mutualFund:
        return PortfolioAssetClass.mutualFund;
      case InvestmentType.stocks:
        return PortfolioAssetClass.stock;
      case InvestmentType.gold:
        return PortfolioAssetClass.gold;
      case InvestmentType.ppfNps:
        return PortfolioAssetClass.ppf;
      case InvestmentType.other:
        return PortfolioAssetClass.other;
    }
  }
}

enum PortfolioSubType {
  regularFd,
  taxSaverFd,
  rd,
  mutualFund,
  stock,
  physicalGold,
  sgb,
  digitalGold,
  goldEtf,
  ppf,
  npsTier1,
  npsTier2,
  other;

  String get label {
    switch (this) {
      case PortfolioSubType.regularFd:
        return 'Regular FD';
      case PortfolioSubType.taxSaverFd:
        return 'Tax-Saver FD (5Y)';
      case PortfolioSubType.rd:
        return 'Recurring Deposit';
      case PortfolioSubType.mutualFund:
        return 'Mutual Fund';
      case PortfolioSubType.stock:
        return 'Equity Stock';
      case PortfolioSubType.physicalGold:
        return 'Physical Gold';
      case PortfolioSubType.sgb:
        return 'Sovereign Gold Bond (SGB)';
      case PortfolioSubType.digitalGold:
        return 'Digital Gold';
      case PortfolioSubType.goldEtf:
        return 'Gold ETF';
      case PortfolioSubType.ppf:
        return 'PPF';
      case PortfolioSubType.npsTier1:
        return 'NPS Tier 1';
      case PortfolioSubType.npsTier2:
        return 'NPS Tier 2';
      case PortfolioSubType.other:
        return 'Other';
    }
  }

  static List<PortfolioSubType> forAssetClass(PortfolioAssetClass ac) {
    switch (ac) {
      case PortfolioAssetClass.fd:
        return [PortfolioSubType.regularFd, PortfolioSubType.taxSaverFd];
      case PortfolioAssetClass.rd:
        return [PortfolioSubType.rd];
      case PortfolioAssetClass.mutualFund:
        return [PortfolioSubType.mutualFund];
      case PortfolioAssetClass.stock:
        return [PortfolioSubType.stock];
      case PortfolioAssetClass.gold:
        return [
          PortfolioSubType.physicalGold,
          PortfolioSubType.sgb,
          PortfolioSubType.digitalGold,
          PortfolioSubType.goldEtf,
        ];
      case PortfolioAssetClass.ppf:
        return [PortfolioSubType.ppf];
      case PortfolioAssetClass.nps:
        return [PortfolioSubType.npsTier1, PortfolioSubType.npsTier2];
      case PortfolioAssetClass.other:
        return [PortfolioSubType.other];
    }
  }
}

enum PortfolioHoldingStatus {
  active,
  matured,
  closed,
  locked;

  String get label {
    switch (this) {
      case PortfolioHoldingStatus.active:
        return 'Active';
      case PortfolioHoldingStatus.matured:
        return 'Matured';
      case PortfolioHoldingStatus.closed:
        return 'Closed';
      case PortfolioHoldingStatus.locked:
        return 'Locked';
    }
  }
}

enum PortfolioTxnType {
  buyDepositSipContribution,
  sellRedeemSwpMaturity,
  interestCredit,
  dividend,
  splitBonus,
  tdsDeducted;

  String get label {
    switch (this) {
      case PortfolioTxnType.buyDepositSipContribution:
        return 'Buy / Deposit / SIP';
      case PortfolioTxnType.sellRedeemSwpMaturity:
        return 'Sell / Redeem / SWP';
      case PortfolioTxnType.interestCredit:
        return 'Interest Credit';
      case PortfolioTxnType.dividend:
        return 'Dividend';
      case PortfolioTxnType.splitBonus:
        return 'Split / Bonus';
      case PortfolioTxnType.tdsDeducted:
        return 'TDS Deducted';
    }
  }

  bool get isOutOfPocketInvestment => this == PortfolioTxnType.buyDepositSipContribution;
  bool get isCashInflow =>
      this == PortfolioTxnType.sellRedeemSwpMaturity ||
      this == PortfolioTxnType.dividend;
}

class PortfolioHolding {
  final String holdingId;
  final String userId;
  final PortfolioAssetClass assetClass;
  final PortfolioSubType subType;
  final String institutionName;
  final String accountOrFolioNo;
  final String assetName;
  final String? linkedBankId;
  final String? nomineeName;
  final PortfolioHoldingStatus status;
  final Map<String, dynamic> metadata;
  final String? legacyInvestmentId;
  final DateTime createdAt;
  final DateTime updatedAt;

  const PortfolioHolding({
    required this.holdingId,
    this.userId = 'default_user',
    required this.assetClass,
    required this.subType,
    this.institutionName = '',
    this.accountOrFolioNo = '',
    required this.assetName,
    this.linkedBankId,
    this.nomineeName,
    this.status = PortfolioHoldingStatus.active,
    this.metadata = const {},
    this.legacyInvestmentId,
    required this.createdAt,
    required this.updatedAt,
  });

  String? get marketIdentifier {
    final isin = metadata['isin']?.toString().trim();
    final amfi = metadata['amfi_scheme_code']?.toString().trim();
    final ticker = metadata['ticker_symbol']?.toString().trim();
    final npsId = metadata['nps_scheme_id']?.toString().trim();
    if (ticker != null && ticker.isNotEmpty) return ticker;
    if (amfi != null && amfi.isNotEmpty) return amfi;
    if (isin != null && isin.isNotEmpty) return isin;
    if (npsId != null && npsId.isNotEmpty) return npsId;
    if (subType == PortfolioSubType.physicalGold) {
      final purity = metadata['purity']?.toString().toUpperCase() ?? '24K';
      return purity == '22K' ? 'GOLD_22K_INR' : 'GOLD_24K_INR';
    }
    if (subType == PortfolioSubType.sgb || subType == PortfolioSubType.digitalGold) {
      return 'GOLD_24K_INR';
    }
    return null;
  }

  PortfolioHolding copyWith({
    String? holdingId,
    String? userId,
    PortfolioAssetClass? assetClass,
    PortfolioSubType? subType,
    String? institutionName,
    String? accountOrFolioNo,
    String? assetName,
    String? linkedBankId,
    String? nomineeName,
    PortfolioHoldingStatus? status,
    Map<String, dynamic>? metadata,
    String? legacyInvestmentId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return PortfolioHolding(
      holdingId: holdingId ?? this.holdingId,
      userId: userId ?? this.userId,
      assetClass: assetClass ?? this.assetClass,
      subType: subType ?? this.subType,
      institutionName: institutionName ?? this.institutionName,
      accountOrFolioNo: accountOrFolioNo ?? this.accountOrFolioNo,
      assetName: assetName ?? this.assetName,
      linkedBankId: linkedBankId ?? this.linkedBankId,
      nomineeName: nomineeName ?? this.nomineeName,
      status: status ?? this.status,
      metadata: metadata ?? this.metadata,
      legacyInvestmentId: legacyInvestmentId ?? this.legacyInvestmentId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'holding_id': holdingId,
        'user_id': userId,
        'asset_class': assetClass.name,
        'sub_type': subType.name,
        'institution_name': institutionName,
        'account_or_folio_no': accountOrFolioNo,
        'asset_name': assetName,
        'linked_bank_id': linkedBankId,
        'nominee_name': nomineeName,
        'status': status.name,
        'metadata': metadata,
        'legacy_investment_id': legacyInvestmentId,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory PortfolioHolding.fromJson(Map<String, dynamic> json) {
    final ac = PortfolioAssetClass.values.firstWhere(
      (e) => e.name == json['asset_class'],
      orElse: () => PortfolioAssetClass.other,
    );
    final st = PortfolioSubType.values.firstWhere(
      (e) => e.name == json['sub_type'],
      orElse: () => PortfolioSubType.forAssetClass(ac).first,
    );
    final status = PortfolioHoldingStatus.values.firstWhere(
      (e) => e.name == json['status'],
      orElse: () => PortfolioHoldingStatus.active,
    );
    return PortfolioHolding(
      holdingId: json['holding_id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? 'default_user',
      assetClass: ac,
      subType: st,
      institutionName: json['institution_name']?.toString() ?? '',
      accountOrFolioNo: json['account_or_folio_no']?.toString() ?? '',
      assetName: json['asset_name']?.toString() ?? '',
      linkedBankId: json['linked_bank_id']?.toString(),
      nomineeName: json['nominee_name']?.toString(),
      status: status,
      metadata: json['metadata'] is Map
          ? Map<String, dynamic>.from(json['metadata'] as Map)
          : const {},
      legacyInvestmentId: json['legacy_investment_id']?.toString(),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
      updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

class PortfolioTransaction {
  final String txnId;
  final String holdingId;
  final PortfolioTxnType txnType;
  final DateTime txnDate;
  final double? quantityOrUnits;
  final double? pricePerUnit;
  final double grossAmount;
  final double taxesAndCharges;
  final double netCashFlow;
  final String? notesOrRefId;

  const PortfolioTransaction({
    required this.txnId,
    required this.holdingId,
    required this.txnType,
    required this.txnDate,
    this.quantityOrUnits,
    this.pricePerUnit,
    required this.grossAmount,
    this.taxesAndCharges = 0.0,
    required this.netCashFlow,
    this.notesOrRefId,
  });

  /// Computes signed XIRR cashflow:
  /// - BUY / DEPOSIT / SIP / CONTRIBUTION -> -(gross + charges) if not already signed
  /// - SELL / REDEEM / SWP / MATURITY / DIVIDEND -> +(gross - charges)
  /// - INTEREST_CREDIT -> 0 if reinvested/cumulative, or +(gross - charges) if paid out
  static double computeSignedCashFlow({
    required PortfolioTxnType txnType,
    required double grossAmount,
    double taxesAndCharges = 0.0,
    bool isReinvestedInterest = false,
  }) {
    switch (txnType) {
      case PortfolioTxnType.buyDepositSipContribution:
        return -(grossAmount + taxesAndCharges);
      case PortfolioTxnType.sellRedeemSwpMaturity:
      case PortfolioTxnType.dividend:
        return (grossAmount - taxesAndCharges);
      case PortfolioTxnType.interestCredit:
        return isReinvestedInterest ? 0.0 : (grossAmount - taxesAndCharges);
      case PortfolioTxnType.splitBonus:
        return 0.0;
      case PortfolioTxnType.tdsDeducted:
        return -grossAmount;
    }
  }

  Map<String, dynamic> toJson() => {
        'txn_id': txnId,
        'holding_id': holdingId,
        'txn_type': txnType.name,
        'txn_date': txnDate.toIso8601String(),
        'quantity_or_units': quantityOrUnits,
        'price_per_unit': pricePerUnit,
        'gross_amount': grossAmount,
        'taxes_and_charges': taxesAndCharges,
        'net_cash_flow': netCashFlow,
        'notes_or_ref_id': notesOrRefId,
      };

  factory PortfolioTransaction.fromJson(Map<String, dynamic> json) {
    final type = PortfolioTxnType.values.firstWhere(
      (e) => e.name == json['txn_type'],
      orElse: () => PortfolioTxnType.buyDepositSipContribution,
    );
    return PortfolioTransaction(
      txnId: json['txn_id']?.toString() ?? '',
      holdingId: json['holding_id']?.toString() ?? '',
      txnType: type,
      txnDate: DateTime.tryParse(json['txn_date']?.toString() ?? '') ??
          DateTime.now(),
      quantityOrUnits: (json['quantity_or_units'] as num?)?.toDouble(),
      pricePerUnit: (json['price_per_unit'] as num?)?.toDouble(),
      grossAmount: (json['gross_amount'] as num?)?.toDouble() ?? 0.0,
      taxesAndCharges: (json['taxes_and_charges'] as num?)?.toDouble() ?? 0.0,
      netCashFlow: (json['net_cash_flow'] as num?)?.toDouble() ?? 0.0,
      notesOrRefId: json['notes_or_ref_id']?.toString(),
    );
  }
}

class MarketPriceEntry {
  final String priceId;
  final String assetIdentifier;
  final DateTime priceDate;
  final double closePrice;

  const MarketPriceEntry({
    required this.priceId,
    required this.assetIdentifier,
    required this.priceDate,
    required this.closePrice,
  });

  Map<String, dynamic> toJson() => {
        'price_id': priceId,
        'asset_identifier': assetIdentifier,
        'price_date': priceDate.toIso8601String(),
        'close_price': closePrice,
      };

  factory MarketPriceEntry.fromJson(Map<String, dynamic> json) {
    return MarketPriceEntry(
      priceId: json['price_id']?.toString() ?? '',
      assetIdentifier: json['asset_identifier']?.toString() ?? '',
      priceDate: DateTime.tryParse(json['price_date']?.toString() ?? '') ??
          DateTime.now(),
      closePrice: (json['close_price'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class UnifiedPortfolioEngine {
  /// Returns net units / weight across all transactions for a holding.
  static double sumUnits(List<PortfolioTransaction> txns) {
    double total = 0.0;
    for (final t in txns) {
      total += (t.quantityOrUnits ?? 0.0);
    }
    return total;
  }

  /// Computes current value of a [PortfolioHolding] using the user's valuation rules:
  /// - MF / Stock / NPS / Gold ETF / Digital Gold: SUM(units) * latestMarketPrice
  /// - Physical Gold: SUM(net_weight_grams) * today_22k_or_24k_rate
  /// - SGB: (units * today_24k_gold_rate) + unpaid_accrued_interest (2.5% p.a.)
  /// - FD (Cumulative) / PPF: Principal + Compounded Accrued Interest till [asOf]
  /// - FD (Non-Cumulative): Principal
  /// - RD: Cumulative monthly installments + quarterly compounded interest
  static double computeHoldingCurrentValue({
    required PortfolioHolding holding,
    required List<PortfolioTransaction> txns,
    double? latestMarketPrice,
    DateTime? asOf,
  }) {
    final now = asOf ?? DateTime.now();
    final meta = holding.metadata;
    final units = sumUnits(txns);

    switch (holding.assetClass) {
      case PortfolioAssetClass.mutualFund:
      case PortfolioAssetClass.stock:
      case PortfolioAssetClass.nps:
        if (latestMarketPrice != null && latestMarketPrice > 0 && units > 0) {
          return units * latestMarketPrice;
        }
        // Fallback to net invested cash if no market price yet
        return _netInvestedPrincipal(txns);

      case PortfolioAssetClass.gold:
        final weightOrUnits = units > 0
            ? units
            : ((meta['net_weight_grams'] as num?)?.toDouble() ?? 0.0);
        if (holding.subType == PortfolioSubType.sgb) {
          final baseVal = (latestMarketPrice != null && latestMarketPrice > 0)
              ? weightOrUnits * latestMarketPrice
              : _netInvestedPrincipal(txns);
          final issuePrice = (meta['issue_price'] as num?)?.toDouble() ?? 0.0;
          final couponRate = (meta['coupon_rate'] as num?)?.toDouble() ?? 2.5;
          final issueDate = DateTime.tryParse(meta['issue_date']?.toString() ?? '');
          double unpaidAccrued = 0.0;
          if (issuePrice > 0 && issueDate != null && now.isAfter(issueDate)) {
            final daysSinceLastHalfYear = now.difference(issueDate).inDays % 182;
            unpaidAccrued = (weightOrUnits * issuePrice) *
                (couponRate / 100.0) *
                (daysSinceLastHalfYear / 365.0);
          }
          return baseVal + unpaidAccrued;
        }
        if (latestMarketPrice != null && latestMarketPrice > 0 && weightOrUnits > 0) {
          return weightOrUnits * latestMarketPrice;
        }
        return _netInvestedPrincipal(txns);

      case PortfolioAssetClass.fd:
        final principal = (meta['principal_amount'] as num?)?.toDouble() ??
            _netInvestedPrincipal(txns);
        final payoutType = meta['payout_type']?.toString().toUpperCase() ?? 'CUMULATIVE';
        if (payoutType == 'NON_CUMULATIVE') {
          return principal;
        }
        final rate = (meta['interest_rate'] as num?)?.toDouble() ?? 0.0;
        final startDate = DateTime.tryParse(meta['start_date']?.toString() ?? '') ??
            holding.createdAt;
        final matDate = DateTime.tryParse(meta['maturity_date']?.toString() ?? '');
        final endDate = (matDate != null && now.isAfter(matDate)) ? matDate : now;
        final years = math.max(0, endDate.difference(startDate).inDays) / 365.0;
        final compFreq = _compoundingPeriodsPerYear(meta['compounding_frequency']?.toString());
        if (rate <= 0 || years <= 0) return principal;
        return principal * math.pow(1 + (rate / 100.0) / compFreq, compFreq * years);

      case PortfolioAssetClass.ppf:
        final principal = _netInvestedPrincipal(txns);
        final rate = (meta['current_interest_rate'] as num?)?.toDouble() ?? 7.1;
        final opening = DateTime.tryParse(meta['opening_date']?.toString() ?? '') ??
            holding.createdAt;
        final years = math.max(0, now.difference(opening).inDays) / 365.0;
        if (rate <= 0 || years <= 0) return principal;
        return principal * math.pow(1 + rate / 100.0, years);

      case PortfolioAssetClass.rd:
        final monthly = (meta['installment_amount'] as num?)?.toDouble() ?? 0.0;
        final rate = (meta['interest_rate'] as num?)?.toDouble() ?? 0.0;
        final start = DateTime.tryParse(meta['start_date']?.toString() ?? '') ??
            holding.createdAt;
        if (monthly <= 0) return _netInvestedPrincipal(txns);
        final monthsElapsed = math.max(
          1,
          (now.year - start.year) * 12 + (now.month - start.month) + 1,
        );
        if (rate <= 0) return monthly * monthsElapsed;
        double total = 0.0;
        for (int m = 0; m < monthsElapsed; m++) {
          final remYears = (monthsElapsed - m) / 12.0;
          total += monthly * math.pow(1 + (rate / 100.0) / 4.0, 4.0 * remYears);
        }
        return total;

      case PortfolioAssetClass.other:
        return _netInvestedPrincipal(txns);
    }
  }

  static int _compoundingPeriodsPerYear(String? freq) {
    switch (freq?.toUpperCase()) {
      case 'MONTHLY':
        return 12;
      case 'AT_MATURITY':
        return 1;
      case 'QUARTERLY':
      default:
        return 4;
    }
  }

  static double _netInvestedPrincipal(List<PortfolioTransaction> txns) {
    double sum = 0.0;
    for (final t in txns) {
      if (t.txnType == PortfolioTxnType.buyDepositSipContribution) {
        sum += t.grossAmount;
      } else if (t.txnType == PortfolioTxnType.sellRedeemSwpMaturity) {
        sum -= t.grossAmount;
      }
    }
    return math.max(0.0, sum);
  }

  /// Single unified XIRR across any set of [PortfolioTransaction]s + terminal [currentTotalValue].
  /// Uses signed `netCashFlow` directly (`-` out of pocket, `+` cash received, `0` reinvested).
  static double? computeUnifiedXirr({
    required List<PortfolioTransaction> txns,
    required double currentTotalValue,
    DateTime? asOf,
  }) {
    final cashflows = <({DateTime date, double amount})>[];
    for (final t in txns) {
      if (t.netCashFlow == 0) continue;
      cashflows.add((date: t.txnDate, amount: t.netCashFlow));
    }
    final endDate = asOf ?? DateTime.now();
    if (currentTotalValue > 0) {
      cashflows.add((date: endDate, amount: currentTotalValue));
    }
    return MfPortfolioEngine.computeXirrFromCashflows(cashflows);
  }
}
