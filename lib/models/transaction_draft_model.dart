import 'transaction_model.dart';

/// Persistent semi-filled or share-extracted transaction form draft.
class SavedFormDraft {
  final String id;
  final DateTime updatedAt;
  final String source; // 'manual', 'shared_image', 'shared_text'
  final String? sharedImagePath;
  final DateTime date;
  final String referenceId;
  final String narration;
  final String invoice;
  final String eventTag;
  final String? flow;
  final String? purpose;
  final String? spentFor;
  final String customPurpose;
  final String customSpentFor;
  final bool isSelfTransferMode;
  final bool isSplitModeEnabled;
  final String splitType;
  final bool isRecurrenceMode;
  final String recurrenceFrequency;
  final int? customMonths;
  final int? customDays;
  final bool isJarSectionEnabled;
  final bool excludeFromMonthly;
  final List<PaymentBreakdown> breakdowns;
  final List<PaymentBreakdown> toBreakdowns;
  final List<SplitRecipient> splitRecipients;
  final List<JarAllocation> jarAllocations;

  const SavedFormDraft({
    required this.id,
    required this.updatedAt,
    this.source = 'manual',
    this.sharedImagePath,
    required this.date,
    required this.referenceId,
    this.narration = '',
    this.invoice = '',
    this.eventTag = '',
    this.flow,
    this.purpose,
    this.spentFor,
    this.customPurpose = '',
    this.customSpentFor = '',
    this.isSelfTransferMode = false,
    this.isSplitModeEnabled = false,
    this.splitType = 'Value',
    this.isRecurrenceMode = false,
    this.recurrenceFrequency = 'Month',
    this.customMonths,
    this.customDays,
    this.isJarSectionEnabled = false,
    this.excludeFromMonthly = false,
    this.breakdowns = const [],
    this.toBreakdowns = const [],
    this.splitRecipients = const [],
    this.jarAllocations = const [],
  });

  double get totalAmount =>
      breakdowns.fold<double>(0.0, (sum, b) => sum + b.amount);

  static bool _isValidSelection(String? v) {
    final t = (v ?? '').trim();
    return t.isNotEmpty && t.toLowerCase() != 'select' && t != '__LEAVE_BLANK__';
  }

  bool get hasMeaningfulContent {
    if (narration.trim().isNotEmpty ||
        invoice.trim().isNotEmpty ||
        eventTag.trim().isNotEmpty ||
        customPurpose.trim().isNotEmpty ||
        customSpentFor.trim().isNotEmpty ||
        (sharedImagePath ?? '').trim().isNotEmpty) {
      return true;
    }
    if (totalAmount > 0 ||
        toBreakdowns.any((b) => b.amount > 0) ||
        splitRecipients.isNotEmpty ||
        jarAllocations.isNotEmpty) {
      return true;
    }
    if (_isValidSelection(purpose) || _isValidSelection(spentFor)) {
      return true;
    }
    if (breakdowns.any(
      (b) => _isValidSelection(b.paymentType) || _isValidSelection(b.account),
    )) {
      return true;
    }
    return false;
  }

  String get displayTitle {
    final n = narration.trim();
    if (n.isNotEmpty) return n;
    final p = purpose == 'Others' && customPurpose.trim().isNotEmpty
        ? customPurpose.trim()
        : (purpose ?? '');
    if (p.isNotEmpty) return p;
    if (totalAmount > 0) return 'Amount ₹${totalAmount.toStringAsFixed(0)}';
    return 'Untitled Draft';
  }

  SavedFormDraft copyWith({
    String? id,
    DateTime? updatedAt,
    String? source,
    String? sharedImagePath,
    DateTime? date,
    String? referenceId,
    String? narration,
    String? invoice,
    String? eventTag,
    String? flow,
    String? purpose,
    String? spentFor,
    String? customPurpose,
    String? customSpentFor,
    bool? isSelfTransferMode,
    bool? isSplitModeEnabled,
    String? splitType,
    bool? isRecurrenceMode,
    String? recurrenceFrequency,
    int? customMonths,
    int? customDays,
    bool? isJarSectionEnabled,
    bool? excludeFromMonthly,
    List<PaymentBreakdown>? breakdowns,
    List<PaymentBreakdown>? toBreakdowns,
    List<SplitRecipient>? splitRecipients,
    List<JarAllocation>? jarAllocations,
  }) {
    return SavedFormDraft(
      id: id ?? this.id,
      updatedAt: updatedAt ?? this.updatedAt,
      source: source ?? this.source,
      sharedImagePath: sharedImagePath ?? this.sharedImagePath,
      date: date ?? this.date,
      referenceId: referenceId ?? this.referenceId,
      narration: narration ?? this.narration,
      invoice: invoice ?? this.invoice,
      eventTag: eventTag ?? this.eventTag,
      flow: flow ?? this.flow,
      purpose: purpose ?? this.purpose,
      spentFor: spentFor ?? this.spentFor,
      customPurpose: customPurpose ?? this.customPurpose,
      customSpentFor: customSpentFor ?? this.customSpentFor,
      isSelfTransferMode: isSelfTransferMode ?? this.isSelfTransferMode,
      isSplitModeEnabled: isSplitModeEnabled ?? this.isSplitModeEnabled,
      splitType: splitType ?? this.splitType,
      isRecurrenceMode: isRecurrenceMode ?? this.isRecurrenceMode,
      recurrenceFrequency: recurrenceFrequency ?? this.recurrenceFrequency,
      customMonths: customMonths ?? this.customMonths,
      customDays: customDays ?? this.customDays,
      isJarSectionEnabled: isJarSectionEnabled ?? this.isJarSectionEnabled,
      excludeFromMonthly: excludeFromMonthly ?? this.excludeFromMonthly,
      breakdowns: breakdowns ?? this.breakdowns,
      toBreakdowns: toBreakdowns ?? this.toBreakdowns,
      splitRecipients: splitRecipients ?? this.splitRecipients,
      jarAllocations: jarAllocations ?? this.jarAllocations,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'updatedAt': updatedAt.toIso8601String(),
        'source': source,
        if (sharedImagePath != null) 'sharedImagePath': sharedImagePath,
        'date': date.toIso8601String(),
        'referenceId': referenceId,
        'narration': narration,
        'invoice': invoice,
        'eventTag': eventTag,
        if (flow != null) 'flow': flow,
        if (purpose != null) 'purpose': purpose,
        if (spentFor != null) 'spentFor': spentFor,
        'customPurpose': customPurpose,
        'customSpentFor': customSpentFor,
        'isSelfTransferMode': isSelfTransferMode,
        'isSplitModeEnabled': isSplitModeEnabled,
        'splitType': splitType,
        'isRecurrenceMode': isRecurrenceMode,
        'recurrenceFrequency': recurrenceFrequency,
        if (customMonths != null) 'customMonths': customMonths,
        if (customDays != null) 'customDays': customDays,
        'isJarSectionEnabled': isJarSectionEnabled,
        'excludeFromMonthly': excludeFromMonthly,
        'breakdowns': breakdowns.map((b) => b.toJson()).toList(),
        'toBreakdowns': toBreakdowns.map((b) => b.toJson()).toList(),
        'splitRecipients': splitRecipients.map((s) => s.toJson()).toList(),
        'jarAllocations': jarAllocations.map((j) => j.toJson()).toList(),
      };

  factory SavedFormDraft.fromJson(Map<String, dynamic> json) {
    return SavedFormDraft(
      id: json['id']?.toString() ?? '',
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? '') ??
          DateTime.now(),
      source: json['source']?.toString() ?? 'manual',
      sharedImagePath: json['sharedImagePath']?.toString(),
      date: DateTime.tryParse(json['date']?.toString() ?? '') ?? DateTime.now(),
      referenceId: json['referenceId']?.toString() ?? '',
      narration: json['narration']?.toString() ?? '',
      invoice: json['invoice']?.toString() ?? '',
      eventTag: json['eventTag']?.toString() ?? '',
      flow: json['flow']?.toString(),
      purpose: json['purpose']?.toString(),
      spentFor: json['spentFor']?.toString(),
      customPurpose: json['customPurpose']?.toString() ?? '',
      customSpentFor: json['customSpentFor']?.toString() ?? '',
      isSelfTransferMode: json['isSelfTransferMode'] == true,
      isSplitModeEnabled: json['isSplitModeEnabled'] == true,
      splitType: json['splitType']?.toString() ?? 'Value',
      isRecurrenceMode: json['isRecurrenceMode'] == true,
      recurrenceFrequency: json['recurrenceFrequency']?.toString() ?? 'Month',
      customMonths: (json['customMonths'] as num?)?.toInt(),
      customDays: (json['customDays'] as num?)?.toInt(),
      isJarSectionEnabled: json['isJarSectionEnabled'] == true,
      excludeFromMonthly: json['excludeFromMonthly'] == true,
      breakdowns: (json['breakdowns'] as List? ?? [])
          .map((b) => PaymentBreakdown.fromJson(Map<String, dynamic>.from(b as Map)))
          .toList(),
      toBreakdowns: (json['toBreakdowns'] as List? ?? [])
          .map((b) => PaymentBreakdown.fromJson(Map<String, dynamic>.from(b as Map)))
          .toList(),
      splitRecipients: (json['splitRecipients'] as List? ?? [])
          .map((s) => SplitRecipient.fromJson(Map<String, dynamic>.from(s as Map)))
          .toList(),
      jarAllocations: (json['jarAllocations'] as List? ?? [])
          .map((j) => JarAllocation.fromJson(Map<String, dynamic>.from(j as Map)))
          .toList(),
    );
  }
}
