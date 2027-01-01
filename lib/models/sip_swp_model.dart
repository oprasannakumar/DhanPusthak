import 'dart:math' as math;

enum SipSwpPlanType { sip, swp }

extension SipSwpPlanTypeX on SipSwpPlanType {
  String get label => this == SipSwpPlanType.sip ? 'SIP' : 'SWP';
  String get fullLabel =>
      this == SipSwpPlanType.sip ? 'Systematic Investment Plan (SIP)' : 'Systematic Withdrawal Plan (SWP)';
}

enum SipSwpFrequency { daily, weekly, monthly, quarterly }

extension SipSwpFrequencyX on SipSwpFrequency {
  String get label {
    switch (this) {
      case SipSwpFrequency.daily:
        return 'Daily';
      case SipSwpFrequency.weekly:
        return 'Weekly';
      case SipSwpFrequency.monthly:
        return 'Monthly';
      case SipSwpFrequency.quarterly:
        return 'Quarterly';
    }
  }
}

enum StepUpType { percentage, fixedAmount }

extension StepUpTypeX on StepUpType {
  String get label => this == StepUpType.percentage ? 'Percentage (%)' : 'Fixed Amount (₹)';
}

enum StepUpFrequency { halfYearly, yearly }

extension StepUpFrequencyX on StepUpFrequency {
  String get label => this == StepUpFrequency.halfYearly ? 'Half-Yearly' : 'Yearly';
  int get months => this == StepUpFrequency.halfYearly ? 6 : 12;
}

enum SipSwpStatus { active, paused, completed, cancelled }

extension SipSwpStatusX on SipSwpStatus {
  String get label {
    switch (this) {
      case SipSwpStatus.active:
        return 'ACTIVE';
      case SipSwpStatus.paused:
        return 'PAUSED';
      case SipSwpStatus.completed:
        return 'COMPLETED';
      case SipSwpStatus.cancelled:
        return 'CANCELLED';
    }
  }
}

enum MfTransactionType { sipPurchase, swpRedemption }

extension MfTransactionTypeX on MfTransactionType {
  String get label =>
      this == MfTransactionType.sipPurchase ? 'SIP Purchase' : 'SWP Redemption';
}

enum MfTransactionStatus { success, failed, skipped, pending }

extension MfTransactionStatusX on MfTransactionStatus {
  String get label {
    switch (this) {
      case MfTransactionStatus.success:
        return 'SUCCESS';
      case MfTransactionStatus.failed:
        return 'FAILED';
      case MfTransactionStatus.skipped:
        return 'SKIPPED';
      case MfTransactionStatus.pending:
        return 'PENDING';
    }
  }
}

class SipSwpPlan {
  final String planId;
  final String userId;
  final String folioNumber;
  final String schemeCode;
  final String schemeName;
  final String amcName;
  final SipSwpPlanType planType;

  final double amount;
  final SipSwpFrequency frequency;
  final int executionDay;
  final DateTime startDate;
  final DateTime? endDate;
  final int? totalInstallments;
  final DateTime nextExecutionDate;

  final String bankAccountId;
  final String? mandateId;
  final String? platform;

  final bool hasStepUp;
  final StepUpType? stepUpType;
  final double? stepUpValue;
  final StepUpFrequency? stepUpFrequency;

  final SipSwpStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;

  const SipSwpPlan({
    required this.planId,
    this.userId = 'default',
    this.folioNumber = '',
    required this.schemeCode,
    required this.schemeName,
    this.amcName = '',
    required this.planType,
    required this.amount,
    this.frequency = SipSwpFrequency.monthly,
    required this.executionDay,
    required this.startDate,
    this.endDate,
    this.totalInstallments,
    required this.nextExecutionDate,
    this.bankAccountId = '',
    this.mandateId,
    this.platform,
    this.hasStepUp = false,
    this.stepUpType,
    this.stepUpValue,
    this.stepUpFrequency,
    this.status = SipSwpStatus.active,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Returns the effective installment amount on [asOf] after applying any configured step-ups.
  double effectiveAmountOn(DateTime asOf) {
    if (!hasStepUp || stepUpValue == null || stepUpValue! <= 0 || stepUpFrequency == null) {
      return amount;
    }
    final s = DateTime(startDate.year, startDate.month, startDate.day);
    final target = DateTime(asOf.year, asOf.month, asOf.day);
    if (!target.isAfter(s)) return amount;

    final stepMonths = stepUpFrequency!.months;
    final elapsedMonths = (target.year - s.year) * 12 + (target.month - s.month) -
        (target.day < s.day ? 1 : 0);
    if (elapsedMonths < stepMonths) return amount;
    final periods = elapsedMonths ~/ stepMonths;

    double current = amount;
    for (int i = 0; i < periods; i++) {
      if (stepUpType == StepUpType.percentage) {
        current = current * (1.0 + stepUpValue! / 100.0);
      } else {
        current = current + stepUpValue!;
      }
    }
    return double.parse(current.toStringAsFixed(2));
  }

  static DateTime computeNextDate({
    required DateTime fromDate,
    required SipSwpFrequency frequency,
    required int executionDay,
  }) {
    final base = DateTime(fromDate.year, fromDate.month, fromDate.day);
    switch (frequency) {
      case SipSwpFrequency.daily:
        return base.add(const Duration(days: 1));
      case SipSwpFrequency.weekly:
        return base.add(const Duration(days: 7));
      case SipSwpFrequency.monthly:
        return _addMonthsClamped(base, 1, executionDay);
      case SipSwpFrequency.quarterly:
        return _addMonthsClamped(base, 3, executionDay);
    }
  }

  static DateTime _addMonthsClamped(DateTime date, int monthsToAdd, int anchorDay) {
    final totalMonths = (date.year * 12 + (date.month - 1)) + monthsToAdd;
    final newYear = totalMonths ~/ 12;
    final newMonth = (totalMonths % 12) + 1;
    final maxDay = DateTime(newYear, newMonth + 1, 0).day;
    return DateTime(newYear, newMonth, anchorDay.clamp(1, maxDay));
  }

  Map<String, dynamic> toJson() => {
        'planId': planId,
        'userId': userId,
        'folioNumber': folioNumber,
        'schemeCode': schemeCode,
        'schemeName': schemeName,
        'amcName': amcName,
        'planType': planType.name,
        'amount': amount,
        'frequency': frequency.name,
        'executionDay': executionDay,
        'startDate': startDate.toIso8601String(),
        if (endDate != null) 'endDate': endDate!.toIso8601String(),
        if (totalInstallments != null) 'totalInstallments': totalInstallments,
        'nextExecutionDate': nextExecutionDate.toIso8601String(),
        'bankAccountId': bankAccountId,
        if (mandateId != null && mandateId!.isNotEmpty) 'mandateId': mandateId,
        if (platform != null && platform!.isNotEmpty) 'platform': platform,
        'hasStepUp': hasStepUp,
        if (stepUpType != null) 'stepUpType': stepUpType!.name,
        if (stepUpValue != null) 'stepUpValue': stepUpValue,
        if (stepUpFrequency != null) 'stepUpFrequency': stepUpFrequency!.name,
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory SipSwpPlan.fromJson(Map<String, dynamic> json) {
    return SipSwpPlan(
      planId: (json['planId'] ?? '').toString(),
      userId: (json['userId'] ?? 'default').toString(),
      folioNumber: (json['folioNumber'] ?? '').toString(),
      schemeCode: (json['schemeCode'] ?? '').toString(),
      schemeName: (json['schemeName'] ?? '').toString(),
      amcName: (json['amcName'] ?? '').toString(),
      planType: SipSwpPlanType.values.firstWhere(
        (e) => e.name == (json['planType'] ?? '').toString(),
        orElse: () => SipSwpPlanType.sip,
      ),
      amount: (json['amount'] as num? ?? 0).toDouble(),
      frequency: SipSwpFrequency.values.firstWhere(
        (e) => e.name == (json['frequency'] ?? '').toString(),
        orElse: () => SipSwpFrequency.monthly,
      ),
      executionDay: (json['executionDay'] as num? ?? 1).toInt(),
      startDate: DateTime.tryParse((json['startDate'] ?? '').toString()) ?? DateTime.now(),
      endDate: json['endDate'] != null ? DateTime.tryParse(json['endDate'].toString()) : null,
      totalInstallments: (json['totalInstallments'] as num?)?.toInt(),
      nextExecutionDate:
          DateTime.tryParse((json['nextExecutionDate'] ?? '').toString()) ?? DateTime.now(),
      bankAccountId: (json['bankAccountId'] ?? '').toString(),
      mandateId: json['mandateId']?.toString(),
      platform: json['platform']?.toString(),
      hasStepUp: json['hasStepUp'] as bool? ?? false,
      stepUpType: json['stepUpType'] != null
          ? StepUpType.values.firstWhere(
              (e) => e.name == json['stepUpType'].toString(),
              orElse: () => StepUpType.percentage,
            )
          : null,
      stepUpValue: (json['stepUpValue'] as num?)?.toDouble(),
      stepUpFrequency: json['stepUpFrequency'] != null
          ? StepUpFrequency.values.firstWhere(
              (e) => e.name == json['stepUpFrequency'].toString(),
              orElse: () => StepUpFrequency.yearly,
            )
          : null,
      status: SipSwpStatus.values.firstWhere(
        (e) => e.name == (json['status'] ?? '').toString(),
        orElse: () => SipSwpStatus.active,
      ),
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ?? DateTime.now(),
      updatedAt: DateTime.tryParse((json['updatedAt'] ?? '').toString()) ?? DateTime.now(),
    );
  }

  SipSwpPlan copyWith({
    String? planId,
    String? userId,
    String? folioNumber,
    String? schemeCode,
    String? schemeName,
    String? amcName,
    SipSwpPlanType? planType,
    double? amount,
    SipSwpFrequency? frequency,
    int? executionDay,
    DateTime? startDate,
    DateTime? endDate,
    bool clearEndDate = false,
    int? totalInstallments,
    bool clearTotalInstallments = false,
    DateTime? nextExecutionDate,
    String? bankAccountId,
    String? mandateId,
    String? platform,
    bool? hasStepUp,
    StepUpType? stepUpType,
    double? stepUpValue,
    StepUpFrequency? stepUpFrequency,
    SipSwpStatus? status,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return SipSwpPlan(
      planId: planId ?? this.planId,
      userId: userId ?? this.userId,
      folioNumber: folioNumber ?? this.folioNumber,
      schemeCode: schemeCode ?? this.schemeCode,
      schemeName: schemeName ?? this.schemeName,
      amcName: amcName ?? this.amcName,
      planType: planType ?? this.planType,
      amount: amount ?? this.amount,
      frequency: frequency ?? this.frequency,
      executionDay: executionDay ?? this.executionDay,
      startDate: startDate ?? this.startDate,
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      totalInstallments:
          clearTotalInstallments ? null : (totalInstallments ?? this.totalInstallments),
      nextExecutionDate: nextExecutionDate ?? this.nextExecutionDate,
      bankAccountId: bankAccountId ?? this.bankAccountId,
      mandateId: mandateId ?? this.mandateId,
      platform: platform ?? this.platform,
      hasStepUp: hasStepUp ?? this.hasStepUp,
      stepUpType: stepUpType ?? this.stepUpType,
      stepUpValue: stepUpValue ?? this.stepUpValue,
      stepUpFrequency: stepUpFrequency ?? this.stepUpFrequency,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class MfTransaction {
  final String transactionId;
  final String? planId;
  final String folioNumber;
  final String schemeCode;
  final MfTransactionType transactionType;
  final DateTime executionDate;
  final DateTime navDate;
  final double navPrice;
  final double grossAmount;
  final double stampDuty;
  final double sttOrExitLoad;
  final double netAmount;
  final double units;
  final MfTransactionStatus transactionStatus;
  final String? orderReferenceNo;

  const MfTransaction({
    required this.transactionId,
    this.planId,
    this.folioNumber = '',
    required this.schemeCode,
    required this.transactionType,
    required this.executionDate,
    required this.navDate,
    required this.navPrice,
    required this.grossAmount,
    this.stampDuty = 0.0,
    this.sttOrExitLoad = 0.0,
    required this.netAmount,
    required this.units,
    this.transactionStatus = MfTransactionStatus.success,
    this.orderReferenceNo,
  });

  /// Indian statutory stamp duty on mutual fund purchases: 0.005%.
  static double computeStampDuty(double grossAmount) =>
      double.parse((grossAmount * 0.00005).toStringAsFixed(2));

  Map<String, dynamic> toJson() => {
        'transactionId': transactionId,
        if (planId != null && planId!.isNotEmpty) 'planId': planId,
        'folioNumber': folioNumber,
        'schemeCode': schemeCode,
        'transactionType': transactionType.name,
        'executionDate': executionDate.toIso8601String(),
        'navDate': navDate.toIso8601String(),
        'navPrice': navPrice,
        'grossAmount': grossAmount,
        'stampDuty': stampDuty,
        'sttOrExitLoad': sttOrExitLoad,
        'netAmount': netAmount,
        'units': units,
        'transactionStatus': transactionStatus.name,
        if (orderReferenceNo != null && orderReferenceNo!.isNotEmpty)
          'orderReferenceNo': orderReferenceNo,
      };

  factory MfTransaction.fromJson(Map<String, dynamic> json) {
    return MfTransaction(
      transactionId: (json['transactionId'] ?? '').toString(),
      planId: json['planId']?.toString(),
      folioNumber: (json['folioNumber'] ?? '').toString(),
      schemeCode: (json['schemeCode'] ?? '').toString(),
      transactionType: MfTransactionType.values.firstWhere(
        (e) => e.name == (json['transactionType'] ?? '').toString(),
        orElse: () => MfTransactionType.sipPurchase,
      ),
      executionDate: DateTime.tryParse((json['executionDate'] ?? '').toString()) ?? DateTime.now(),
      navDate: DateTime.tryParse((json['navDate'] ?? '').toString()) ?? DateTime.now(),
      navPrice: (json['navPrice'] as num? ?? 0).toDouble(),
      grossAmount: (json['grossAmount'] as num? ?? 0).toDouble(),
      stampDuty: (json['stampDuty'] as num? ?? 0).toDouble(),
      sttOrExitLoad: (json['sttOrExitLoad'] as num? ?? 0).toDouble(),
      netAmount: (json['netAmount'] as num? ?? 0).toDouble(),
      units: (json['units'] as num? ?? 0).toDouble(),
      transactionStatus: MfTransactionStatus.values.firstWhere(
        (e) => e.name == (json['transactionStatus'] ?? '').toString(),
        orElse: () => MfTransactionStatus.success,
      ),
      orderReferenceNo: json['orderReferenceNo']?.toString(),
    );
  }
}

class FifoCapitalGainSummary {
  final double realizedStcg;
  final double realizedLtcg;
  final double remainingUnits;
  final double remainingCostBasis;

  const FifoCapitalGainSummary({
    required this.realizedStcg,
    required this.realizedLtcg,
    required this.remainingUnits,
    required this.remainingCostBasis,
  });

  double get totalRealizedGain => realizedStcg + realizedLtcg;
}

class MfPortfolioEngine {
  static double totalUnits(List<MfTransaction> txs) {
    return txs
        .where((t) => t.transactionStatus == MfTransactionStatus.success)
        .fold<double>(0.0, (s, t) => s + t.units);
  }

  static double currentValue(List<MfTransaction> txs, double latestNav) {
    final u = totalUnits(txs);
    return u > 0 && latestNav > 0 ? u * latestNav : 0.0;
  }

  /// FIFO capital gains (STCG < 365 days, LTCG >= 365 days) for a scheme's ledger.
  static FifoCapitalGainSummary computeFifoCapitalGains(List<MfTransaction> txs) {
    final ordered = txs
        .where((t) => t.transactionStatus == MfTransactionStatus.success)
        .toList()
      ..sort((a, b) => a.executionDate.compareTo(b.executionDate));

    final List<({DateTime date, double units, double costPerUnit})> lots = [];
    double stcg = 0.0;
    double ltcg = 0.0;

    for (final tx in ordered) {
      if (tx.transactionType == MfTransactionType.sipPurchase && tx.units > 0) {
        final costPerUnit = tx.netAmount / tx.units;
        lots.add((date: tx.executionDate, units: tx.units, costPerUnit: costPerUnit));
      } else if (tx.transactionType == MfTransactionType.swpRedemption && tx.units < 0) {
        double unitsToRedeem = tx.units.abs();
        final sellPriceNet = unitsToRedeem > 0 ? (tx.netAmount / unitsToRedeem) : tx.navPrice;
        while (unitsToRedeem > 1e-7 && lots.isNotEmpty) {
          final first = lots.first;
          final take = math.min(unitsToRedeem, first.units);
          final gain = take * (sellPriceNet - first.costPerUnit);
          final heldDays = tx.executionDate.difference(first.date).inDays;
          if (heldDays >= 365) {
            ltcg += gain;
          } else {
            stcg += gain;
          }
          final left = first.units - take;
          if (left <= 1e-7) {
            lots.removeAt(0);
          } else {
            lots[0] = (date: first.date, units: left, costPerUnit: first.costPerUnit);
          }
          unitsToRedeem -= take;
        }
      }
    }

    final remUnits = lots.fold<double>(0.0, (s, l) => s + l.units);
    final remCost = lots.fold<double>(0.0, (s, l) => s + l.units * l.costPerUnit);
    return FifoCapitalGainSummary(
      realizedStcg: stcg,
      realizedLtcg: ltcg,
      remainingUnits: remUnits,
      remainingCostBasis: remCost,
    );
  }

  /// Annualized XIRR (%) using Newton-Raphson over executed SUCCESS cashflows.
  static double? computeXirr(
    List<MfTransaction> txs,
    double currentValue, {
    DateTime? asOf,
  }) {
    final valid = txs
        .where((t) => t.transactionStatus == MfTransactionStatus.success)
        .toList()
      ..sort((a, b) => a.executionDate.compareTo(b.executionDate));
    if (valid.isEmpty) return null;

    final cashflows = <({DateTime date, double amount})>[];
    for (final tx in valid) {
      if (tx.transactionType == MfTransactionType.sipPurchase) {
        cashflows.add((date: tx.executionDate, amount: -tx.grossAmount));
      } else {
        cashflows.add((date: tx.executionDate, amount: tx.netAmount));
      }
    }
    final endDate = asOf ?? DateTime.now();
    if (currentValue > 0) {
      cashflows.add((date: endDate, amount: currentValue));
    }
    return computeXirrFromCashflows(cashflows);
  }

  /// Annualized XIRR (%) using Newton-Raphson over arbitrary signed cashflows.
  static double? computeXirrFromCashflows(
    List<({DateTime date, double amount})> rawCashflows,
  ) {
    final cashflows = List<({DateTime date, double amount})>.from(rawCashflows)
      ..sort((a, b) => a.date.compareTo(b.date));
    if (cashflows.length < 2) return null;

    final d0 = cashflows.first.date;
    double npv(double rate) {
      double sum = 0.0;
      for (final cf in cashflows) {
        final t = cf.date.difference(d0).inDays / 365.0;
        sum += cf.amount / math.pow(1.0 + rate, t);
      }
      return sum;
    }

    double dNpv(double rate) {
      double sum = 0.0;
      for (final cf in cashflows) {
        final t = cf.date.difference(d0).inDays / 365.0;
        if (t == 0) continue;
        sum -= t * cf.amount / math.pow(1.0 + rate, t + 1.0);
      }
      return sum;
    }

    double rate = 0.12;
    for (int i = 0; i < 60; i++) {
      final f = npv(rate);
      if (f.abs() < 1e-4) return rate * 100.0;
      final df = dNpv(rate);
      if (df.abs() < 1e-9) break;
      final next = (rate - f / df).clamp(-0.95, 10.0);
      if ((next - rate).abs() < 1e-6) return next * 100.0;
      rate = next;
    }
    return rate.isFinite ? rate * 100.0 : null;
  }
}
