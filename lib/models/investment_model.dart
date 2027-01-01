import 'dart:math' as math;

enum InvestmentType {
  fd,
  rd,
  mutualFund,
  stocks,
  gold,
  ppfNps,
  other,
}

extension InvestmentTypeX on InvestmentType {
  String get label {
    switch (this) {
      case InvestmentType.fd:
        return 'Fixed Deposit (FD)';
      case InvestmentType.rd:
        return 'Recurring Deposit (RD)';
      case InvestmentType.mutualFund:
        return 'Mutual Fund';
      case InvestmentType.stocks:
        return 'Stocks / Equity';
      case InvestmentType.gold:
        return 'Gold / SGB';
      case InvestmentType.ppfNps:
        return 'PPF / NPS / EPF';
      case InvestmentType.other:
        return 'Other Investment';
    }
  }

  String get shortLabel {
    switch (this) {
      case InvestmentType.fd:
        return 'FD';
      case InvestmentType.rd:
        return 'RD';
      case InvestmentType.mutualFund:
        return 'MF';
      case InvestmentType.stocks:
        return 'Stocks';
      case InvestmentType.gold:
        return 'Gold';
      case InvestmentType.ppfNps:
        return 'PPF/NPS';
      case InvestmentType.other:
        return 'Other';
    }
  }
}

enum InterestPayoutFrequency {
  reinvested,
  monthly,
  quarterly,
  halfYearly,
  yearly,
  customDays,
  customMonths,
}

extension InterestPayoutFrequencyX on InterestPayoutFrequency {
  String get label {
    switch (this) {
      case InterestPayoutFrequency.reinvested:
        return 'Reinvested (Cumulative)';
      case InterestPayoutFrequency.monthly:
        return 'Monthly Payout';
      case InterestPayoutFrequency.quarterly:
        return 'Quarterly Payout';
      case InterestPayoutFrequency.halfYearly:
        return 'Half-Yearly Payout';
      case InterestPayoutFrequency.yearly:
        return 'Yearly Payout';
      case InterestPayoutFrequency.customDays:
        return 'Custom Days Payout';
      case InterestPayoutFrequency.customMonths:
        return 'Custom Months Payout';
    }
  }

  String get shortLabel {
    switch (this) {
      case InterestPayoutFrequency.reinvested:
        return 'Cumulative';
      case InterestPayoutFrequency.monthly:
        return 'Monthly';
      case InterestPayoutFrequency.quarterly:
        return 'Quarterly';
      case InterestPayoutFrequency.halfYearly:
        return 'Half-Yearly';
      case InterestPayoutFrequency.yearly:
        return 'Yearly';
      case InterestPayoutFrequency.customDays:
        return 'Custom Days';
      case InterestPayoutFrequency.customMonths:
        return 'Custom Months';
    }
  }

  bool get isCustom =>
      this == InterestPayoutFrequency.customDays ||
      this == InterestPayoutFrequency.customMonths;

  int get stepMonths {
    switch (this) {
      case InterestPayoutFrequency.monthly:
        return 1;
      case InterestPayoutFrequency.quarterly:
        return 3;
      case InterestPayoutFrequency.halfYearly:
        return 6;
      case InterestPayoutFrequency.yearly:
        return 12;
      case InterestPayoutFrequency.reinvested:
      case InterestPayoutFrequency.customDays:
      case InterestPayoutFrequency.customMonths:
        return 0;
    }
  }
}

class InvestmentEntry {
  final String id;
  final String name;
  final InvestmentType type;
  final double investedAmount;
  final double currentValue;
  final double? interestRate;
  final DateTime? startDate;
  final DateTime? maturityDate;
  final InterestPayoutFrequency interestPayoutFrequency;
  final int? customPayoutInterval;
  final double? customPayoutAmount;
  final List<String> acknowledgedPayoutKeys;
  final bool autoCalculateValue;
  final String? marketSymbol;
  final double? units;
  final double? liveUnitPrice;
  final double? previousClosePrice;
  final DateTime? lastPriceUpdatedAt;
  final String? platformOrBank;
  final String? accountNumber;
  final String notes;

  const InvestmentEntry({
    required this.id,
    required this.name,
    required this.type,
    required this.investedAmount,
    required this.currentValue,
    this.interestRate,
    this.startDate,
    this.maturityDate,
    this.interestPayoutFrequency = InterestPayoutFrequency.reinvested,
    this.customPayoutInterval,
    this.customPayoutAmount,
    this.acknowledgedPayoutKeys = const [],
    this.autoCalculateValue = false,
    this.marketSymbol,
    this.units,
    this.liveUnitPrice,
    this.previousClosePrice,
    this.lastPriceUpdatedAt,
    this.platformOrBank,
    this.accountNumber,
    this.notes = '',
  });

  bool get hasLiveMarketLink =>
      marketSymbol != null && marketSymbol!.trim().isNotEmpty;

  double? get dayChangeAmount {
    if (units == null ||
        units! <= 0 ||
        liveUnitPrice == null ||
        previousClosePrice == null ||
        previousClosePrice! <= 0) {
      return null;
    }
    return units! * (liveUnitPrice! - previousClosePrice!);
  }

  double? get dayChangePct {
    if (liveUnitPrice == null || previousClosePrice == null || previousClosePrice! <= 0) {
      return null;
    }
    return ((liveUnitPrice! - previousClosePrice!) / previousClosePrice!) * 100.0;
  }

  int rdInstallmentsCount([DateTime? asOf]) {
    if (type != InvestmentType.rd || startDate == null || investedAmount <= 0) {
      return 1;
    }
    final now = asOf ?? DateTime.now();
    DateTime end = DateTime(now.year, now.month, now.day);
    if (maturityDate != null) {
      final mat = DateTime(maturityDate!.year, maturityDate!.month, maturityDate!.day);
      if (mat.isBefore(end)) end = mat;
    }
    final start = DateTime(startDate!.year, startDate!.month, startDate!.day);
    if (end.isBefore(start)) return 0;
    int count = 0;
    DateTime cursor = start;
    while (!cursor.isAfter(end)) {
      count++;
      cursor = _addMonthsClamped(cursor, 1, startDate!.day);
    }
    return count;
  }

  double totalInvestedAmount([DateTime? asOf]) {
    if (type == InvestmentType.rd && startDate != null) {
      return investedAmount * rdInstallmentsCount(asOf);
    }
    return investedAmount;
  }

  double _calculateRdValue(DateTime start, DateTime end) {
    if (end.isBefore(start) || investedAmount <= 0) return 0.0;
    final rate = interestRate ?? 0.0;
    double total = 0.0;
    DateTime cursor = start;
    while (!cursor.isAfter(end)) {
      final days = end.difference(cursor).inDays;
      if (days <= 0 || rate <= 0) {
        total += investedAmount;
      } else {
        final years = days / 365.0;
        total += investedAmount * math.pow(1.0 + (rate / 400.0), 4.0 * years);
      }
      cursor = _addMonthsClamped(cursor, 1, start.day);
    }
    return total;
  }

  double effectiveCurrentValue([DateTime? asOf]) {
    if (hasLiveMarketLink &&
        units != null &&
        units! > 0 &&
        liveUnitPrice != null &&
        liveUnitPrice! > 0) {
      return units! * liveUnitPrice!;
    }
    if (!autoCalculateValue ||
        startDate == null ||
        interestRate == null ||
        interestRate! <= 0 ||
        investedAmount <= 0) {
      return currentValue;
    }
    final now = asOf ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = DateTime(startDate!.year, startDate!.month, startDate!.day);
    DateTime end = today;
    if (maturityDate != null) {
      final mat = DateTime(maturityDate!.year, maturityDate!.month, maturityDate!.day);
      if (mat.isBefore(end)) end = mat;
    }
    if (type == InvestmentType.rd) {
      return _calculateRdValue(start, end);
    }
    if (interestPayoutFrequency != InterestPayoutFrequency.reinvested) {
      // Interest is withdrawn/paid out periodically, so principal stays investedAmount
      return investedAmount;
    }
    final days = end.difference(start).inDays;
    if (days <= 0) return investedAmount;
    final years = days / 365.0;
    // Quarterly compounding
    return investedAmount * math.pow(1.0 + (interestRate! / 400.0), 4.0 * years);
  }

  double? get projectedMaturityValue {
    if (startDate == null ||
        maturityDate == null ||
        interestRate == null ||
        interestRate! <= 0 ||
        investedAmount <= 0) {
      return null;
    }
    final start = DateTime(startDate!.year, startDate!.month, startDate!.day);
    final mat = DateTime(maturityDate!.year, maturityDate!.month, maturityDate!.day);
    if (type == InvestmentType.rd) {
      return _calculateRdValue(start, mat);
    }
    if (interestPayoutFrequency != InterestPayoutFrequency.reinvested) {
      return investedAmount;
    }
    final days = mat.difference(start).inDays;
    if (days <= 0) return investedAmount;
    final years = days / 365.0;
    return investedAmount * math.pow(1.0 + (interestRate! / 400.0), 4.0 * years);
  }

  String get payoutCycleDisplayLabel {
    final interval = (customPayoutInterval ?? 1).clamp(1, 3650);
    switch (interestPayoutFrequency) {
      case InterestPayoutFrequency.customDays:
        return 'Every ${interval}d';
      case InterestPayoutFrequency.customMonths:
        return 'Every ${interval}m';
      default:
        return interestPayoutFrequency.shortLabel;
    }
  }

  static String payoutKeyForDate(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  bool isPayoutAcknowledged(DateTime payoutDate) =>
      acknowledgedPayoutKeys.contains(payoutKeyForDate(payoutDate));

  double? get payoutAmountPerCycle {
    if (interestPayoutFrequency == InterestPayoutFrequency.reinvested) {
      return null;
    }
    if (customPayoutAmount != null && customPayoutAmount! > 0) {
      return customPayoutAmount;
    }
    if (interestRate == null || interestRate! <= 0 || investedAmount <= 0) {
      return null;
    }
    final annualInterest = investedAmount * (interestRate! / 100.0);
    switch (interestPayoutFrequency) {
      case InterestPayoutFrequency.reinvested:
        return null;
      case InterestPayoutFrequency.monthly:
        return annualInterest / 12.0;
      case InterestPayoutFrequency.quarterly:
        return annualInterest / 4.0;
      case InterestPayoutFrequency.halfYearly:
        return annualInterest / 2.0;
      case InterestPayoutFrequency.yearly:
        return annualInterest;
      case InterestPayoutFrequency.customDays:
        final days = (customPayoutInterval ?? 0);
        if (days <= 0) return null;
        return annualInterest * (days / 365.0);
      case InterestPayoutFrequency.customMonths:
        final months = (customPayoutInterval ?? 0);
        if (months <= 0) return null;
        return annualInterest * (months / 12.0);
    }
  }

  DateTime? _advancePayoutCursor(DateTime current, int anchorDay) {
    if (interestPayoutFrequency == InterestPayoutFrequency.customDays) {
      final days = customPayoutInterval ?? 0;
      if (days <= 0) return null;
      return current.add(Duration(days: days));
    }
    final stepMonths = interestPayoutFrequency == InterestPayoutFrequency.customMonths
        ? (customPayoutInterval ?? 0)
        : interestPayoutFrequency.stepMonths;
    if (stepMonths <= 0) return null;
    return _addMonthsClamped(current, stepMonths, anchorDay);
  }

  DateTime? nextPayoutDate([DateTime? asOf]) {
    if (interestPayoutFrequency == InterestPayoutFrequency.reinvested || startDate == null) {
      return null;
    }
    final now = asOf ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = DateTime(startDate!.year, startDate!.month, startDate!.day);
    DateTime? cursor = _advancePayoutCursor(start, startDate!.day);
    if (cursor == null) return null;
    while (cursor!.isBefore(today)) {
      final next = _advancePayoutCursor(cursor, startDate!.day);
      if (next == null) return null;
      cursor = next;
    }
    if (maturityDate != null) {
      final mat = DateTime(maturityDate!.year, maturityDate!.month, maturityDate!.day);
      if (cursor.isAfter(mat)) return null;
    }
    return cursor;
  }

  double interestReceivedSoFar([DateTime? asOf]) {
    final perCycle = payoutAmountPerCycle;
    if (perCycle == null || startDate == null) return 0.0;
    final now = asOf ?? DateTime.now();
    DateTime end = DateTime(now.year, now.month, now.day);
    if (maturityDate != null) {
      final mat = DateTime(maturityDate!.year, maturityDate!.month, maturityDate!.day);
      if (mat.isBefore(end)) end = mat;
    }
    int cycles = 0;
    final start = DateTime(startDate!.year, startDate!.month, startDate!.day);
    DateTime? cursor = _advancePayoutCursor(start, startDate!.day);
    while (cursor != null && !cursor.isAfter(end)) {
      cycles++;
      cursor = _advancePayoutCursor(cursor, startDate!.day);
    }
    return cycles * perCycle;
  }

  static DateTime _addMonthsClamped(DateTime date, int monthsToAdd, int anchorDay) {
    final totalMonths = (date.year * 12 + (date.month - 1)) + monthsToAdd;
    final newYear = totalMonths ~/ 12;
    final newMonth = (totalMonths % 12) + 1;
    final maxDay = DateTime(newYear, newMonth + 1, 0).day;
    return DateTime(newYear, newMonth, anchorDay.clamp(1, maxDay));
  }

  double get gainLoss => effectiveCurrentValue() - totalInvestedAmount();
  double get gainLossPct {
    final tot = totalInvestedAmount();
    return tot > 0 ? (gainLoss / tot) * 100.0 : 0.0;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'investedAmount': investedAmount,
        'currentValue': currentValue,
        if (interestRate != null) 'interestRate': interestRate,
        if (startDate != null) 'startDate': startDate!.toIso8601String(),
        if (maturityDate != null) 'maturityDate': maturityDate!.toIso8601String(),
        'interestPayoutFrequency': interestPayoutFrequency.name,
        if (customPayoutInterval != null) 'customPayoutInterval': customPayoutInterval,
        if (customPayoutAmount != null) 'customPayoutAmount': customPayoutAmount,
        if (acknowledgedPayoutKeys.isNotEmpty) 'acknowledgedPayoutKeys': acknowledgedPayoutKeys,
        'autoCalculateValue': autoCalculateValue,
        if (marketSymbol != null && marketSymbol!.isNotEmpty) 'marketSymbol': marketSymbol,
        if (units != null) 'units': units,
        if (liveUnitPrice != null) 'liveUnitPrice': liveUnitPrice,
        if (previousClosePrice != null) 'previousClosePrice': previousClosePrice,
        if (lastPriceUpdatedAt != null) 'lastPriceUpdatedAt': lastPriceUpdatedAt!.toIso8601String(),
        if (platformOrBank != null && platformOrBank!.isNotEmpty) 'platformOrBank': platformOrBank,
        if (accountNumber != null && accountNumber!.isNotEmpty) 'accountNumber': accountNumber,
        if (notes.isNotEmpty) 'notes': notes,
      };

  factory InvestmentEntry.fromJson(Map<String, dynamic> json) {
    final rawType = (json['type'] ?? '').toString();
    final parsedType = InvestmentType.values.firstWhere(
      (e) => e.name == rawType,
      orElse: () => InvestmentType.other,
    );
    final rawPayout = (json['interestPayoutFrequency'] ?? '').toString();
    final parsedPayout = InterestPayoutFrequency.values.firstWhere(
      (e) => e.name == rawPayout,
      orElse: () => InterestPayoutFrequency.reinvested,
    );
    return InvestmentEntry(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      type: parsedType,
      investedAmount: (json['investedAmount'] as num? ?? 0).toDouble(),
      currentValue: (json['currentValue'] as num? ?? 0).toDouble(),
      interestRate: (json['interestRate'] as num?)?.toDouble(),
      startDate: json['startDate'] != null
          ? DateTime.tryParse(json['startDate'].toString())
          : null,
      maturityDate: json['maturityDate'] != null
          ? DateTime.tryParse(json['maturityDate'].toString())
          : null,
      interestPayoutFrequency: parsedPayout,
      customPayoutInterval: (json['customPayoutInterval'] as num?)?.toInt(),
      customPayoutAmount: (json['customPayoutAmount'] as num?)?.toDouble(),
      acknowledgedPayoutKeys: (json['acknowledgedPayoutKeys'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      autoCalculateValue: json['autoCalculateValue'] as bool? ?? false,
      marketSymbol: json['marketSymbol']?.toString(),
      units: (json['units'] as num?)?.toDouble(),
      liveUnitPrice: (json['liveUnitPrice'] as num?)?.toDouble(),
      previousClosePrice: (json['previousClosePrice'] as num?)?.toDouble(),
      lastPriceUpdatedAt: json['lastPriceUpdatedAt'] != null
          ? DateTime.tryParse(json['lastPriceUpdatedAt'].toString())
          : null,
      platformOrBank: json['platformOrBank']?.toString(),
      accountNumber: json['accountNumber']?.toString(),
      notes: (json['notes'] ?? '').toString(),
    );
  }

  InvestmentEntry copyWith({
    String? id,
    String? name,
    InvestmentType? type,
    double? investedAmount,
    double? currentValue,
    double? interestRate,
    bool clearInterestRate = false,
    DateTime? startDate,
    bool clearStartDate = false,
    DateTime? maturityDate,
    bool clearMaturityDate = false,
    InterestPayoutFrequency? interestPayoutFrequency,
    int? customPayoutInterval,
    bool clearCustomPayoutInterval = false,
    double? customPayoutAmount,
    bool clearCustomPayoutAmount = false,
    List<String>? acknowledgedPayoutKeys,
    bool? autoCalculateValue,
    String? marketSymbol,
    bool clearMarketSymbol = false,
    double? units,
    double? liveUnitPrice,
    double? previousClosePrice,
    DateTime? lastPriceUpdatedAt,
    String? platformOrBank,
    bool clearPlatformOrBank = false,
    String? accountNumber,
    bool clearAccountNumber = false,
    String? notes,
  }) {
    return InvestmentEntry(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      investedAmount: investedAmount ?? this.investedAmount,
      currentValue: currentValue ?? this.currentValue,
      interestRate: clearInterestRate ? null : (interestRate ?? this.interestRate),
      startDate: clearStartDate ? null : (startDate ?? this.startDate),
      maturityDate: clearMaturityDate ? null : (maturityDate ?? this.maturityDate),
      interestPayoutFrequency: interestPayoutFrequency ?? this.interestPayoutFrequency,
      customPayoutInterval: clearCustomPayoutInterval ? null : (customPayoutInterval ?? this.customPayoutInterval),
      customPayoutAmount: clearCustomPayoutAmount ? null : (customPayoutAmount ?? this.customPayoutAmount),
      acknowledgedPayoutKeys: acknowledgedPayoutKeys ?? List<String>.from(this.acknowledgedPayoutKeys),
      autoCalculateValue: autoCalculateValue ?? this.autoCalculateValue,
      marketSymbol: clearMarketSymbol ? null : (marketSymbol ?? this.marketSymbol),
      units: units ?? this.units,
      liveUnitPrice: liveUnitPrice ?? this.liveUnitPrice,
      previousClosePrice: previousClosePrice ?? this.previousClosePrice,
      lastPriceUpdatedAt: lastPriceUpdatedAt ?? this.lastPriceUpdatedAt,
      platformOrBank: clearPlatformOrBank ? null : (platformOrBank ?? this.platformOrBank),
      accountNumber: clearAccountNumber ? null : (accountNumber ?? this.accountNumber),
      notes: notes ?? this.notes,
    );
  }
}
