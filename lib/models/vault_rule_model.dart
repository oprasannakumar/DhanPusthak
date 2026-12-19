import 'package:flutter/material.dart';

/// Supported rule categories for Vault forms.
enum VaultRuleCategory {
  validation('Validation', Icons.verified_user_rounded, Color(0xFF0EA5E9)),
  visibility('Visibility & State', Icons.visibility_rounded, Color(0xFF0284C7)),
  autofill('Auto-Fill & Calc', Icons.auto_fix_high_rounded, Color(0xFF10B981)),
  reminder('Reminder & Badge', Icons.notifications_active_rounded, Color(0xFFF59E0B)),
  security('Security & Privacy', Icons.lock_rounded, Color(0xFFEF4444));

  final String label;
  final IconData icon;
  final Color color;
  const VaultRuleCategory(this.label, this.icon, this.color);
}

/// Supported rule actions.
enum VaultRuleAction {
  requiredIf(VaultRuleCategory.validation, 'Required (Conditional)', 'required_if'),
  minLength(VaultRuleCategory.validation, 'Min Length', 'min_length'),
  maxLength(VaultRuleCategory.validation, 'Max Length', 'max_length'),
  minValue(VaultRuleCategory.validation, 'Min Value', 'min_value'),
  maxValue(VaultRuleCategory.validation, 'Max Value', 'max_value'),
  regex(VaultRuleCategory.validation, 'Format / Regex', 'regex'),
  unique(VaultRuleCategory.validation, 'Unique Value', 'unique'),
  showIf(VaultRuleCategory.visibility, 'Show Field If', 'show_if'),
  hideIf(VaultRuleCategory.visibility, 'Hide Field If', 'hide_if'),
  readOnlyAfterSave(VaultRuleCategory.visibility, 'Lock After Save', 'read_only_after_save'),
  formula(VaultRuleCategory.autofill, 'Formula Calculation', 'formula'),
  dateOffset(VaultRuleCategory.autofill, 'Auto-Calculate Date (Add Duration)', 'date_offset'),
  defaultValue(VaultRuleCategory.autofill, 'Default Value', 'default_value'),
  dueAlert(VaultRuleCategory.reminder, 'Due / Expiry Alert (Days)', 'due_alert'),
  maskValue(VaultRuleCategory.security, 'Mask Value (Tap to Reveal)', 'mask_value'),
  requireAuth(VaultRuleCategory.security, 'Require Auth to View/Edit', 'require_auth');

  final VaultRuleCategory category;
  final String label;
  final String key;
  const VaultRuleAction(this.category, this.label, this.key);

  static VaultRuleAction fromKey(String? key) {
    return VaultRuleAction.values.firstWhere(
      (e) => e.key == key,
      orElse: () => VaultRuleAction.requiredIf,
    );
  }
}

/// Condition operators for rules.
enum VaultRuleOp {
  equals('equals', 'Equals'),
  notEquals('not_equals', 'Not Equals'),
  contains('contains', 'Contains'),
  isEmpty('is_empty', 'Is Empty'),
  isNotEmpty('is_not_empty', 'Is Not Empty'),
  greaterThan('gt', 'Greater Than'),
  lessThan('lt', 'Less Than');

  final String key;
  final String label;
  const VaultRuleOp(this.key, this.label);

  static VaultRuleOp fromKey(String? key) {
    return VaultRuleOp.values.firstWhere(
      (e) => e.key == key,
      orElse: () => VaultRuleOp.equals,
    );
  }
}

class VaultFormRule {
  final String id;
  final String name;
  final VaultRuleAction action;
  final String targetFieldId;
  final String? conditionFieldId;
  final VaultRuleOp conditionOp;
  final String conditionValue;
  final String actionValue;
  final String errorMessage;
  final bool enabled;

  const VaultFormRule({
    required this.id,
    required this.name,
    required this.action,
    required this.targetFieldId,
    this.conditionFieldId,
    this.conditionOp = VaultRuleOp.equals,
    this.conditionValue = '',
    this.actionValue = '',
    this.errorMessage = '',
    this.enabled = true,
  });

  VaultFormRule copyWith({
    String? id,
    String? name,
    VaultRuleAction? action,
    String? targetFieldId,
    String? conditionFieldId,
    VaultRuleOp? conditionOp,
    String? conditionValue,
    String? actionValue,
    String? errorMessage,
    bool? enabled,
  }) {
    return VaultFormRule(
      id: id ?? this.id,
      name: name ?? this.name,
      action: action ?? this.action,
      targetFieldId: targetFieldId ?? this.targetFieldId,
      conditionFieldId: conditionFieldId ?? this.conditionFieldId,
      conditionOp: conditionOp ?? this.conditionOp,
      conditionValue: conditionValue ?? this.conditionValue,
      actionValue: actionValue ?? this.actionValue,
      errorMessage: errorMessage ?? this.errorMessage,
      enabled: enabled ?? this.enabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'action': action.key,
        'targetFieldId': targetFieldId,
        'conditionFieldId': conditionFieldId,
        'conditionOp': conditionOp.key,
        'conditionValue': conditionValue,
        'actionValue': actionValue,
        'errorMessage': errorMessage,
        'enabled': enabled,
      };

  factory VaultFormRule.fromJson(Map<String, dynamic> json) => VaultFormRule(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? 'Rule',
        action: VaultRuleAction.fromKey(json['action']?.toString()),
        targetFieldId: json['targetFieldId']?.toString() ?? '',
        conditionFieldId: json['conditionFieldId']?.toString(),
        conditionOp: VaultRuleOp.fromKey(json['conditionOp']?.toString()),
        conditionValue: json['conditionValue']?.toString() ?? '',
        actionValue: json['actionValue']?.toString() ?? '',
        errorMessage: json['errorMessage']?.toString() ?? '',
        enabled: json['enabled'] != false,
      );

  /// Evaluates whether this rule's condition is satisfied for [values].
  /// If [conditionFieldId] is null or empty, returns true (unconditional).
  bool matchesCondition(Map<String, String> values) {
    final condId = conditionFieldId?.trim() ?? '';
    if (condId.isEmpty) return true;
    final actual = (values[condId] ?? '').trim();
    final expected = conditionValue.trim();

    switch (conditionOp) {
      case VaultRuleOp.equals:
        return actual.toLowerCase() == expected.toLowerCase();
      case VaultRuleOp.notEquals:
        return actual.toLowerCase() != expected.toLowerCase();
      case VaultRuleOp.contains:
        return actual.toLowerCase().contains(expected.toLowerCase());
      case VaultRuleOp.isEmpty:
        return actual.isEmpty;
      case VaultRuleOp.isNotEmpty:
        return actual.isNotEmpty;
      case VaultRuleOp.greaterThan:
        final a = double.tryParse(actual.replaceAll(',', ''));
        final b = double.tryParse(expected.replaceAll(',', ''));
        return a != null && b != null && a > b;
      case VaultRuleOp.lessThan:
        final a = double.tryParse(actual.replaceAll(',', ''));
        final b = double.tryParse(expected.replaceAll(',', ''));
        return a != null && b != null && a < b;
    }
  }
}

class VaultRuleEngine {
  static bool isFieldVisible(
    List<VaultFormRule> rules,
    String fieldId,
    Map<String, String> values,
  ) {
    final showRules = rules.where(
      (r) => r.enabled && r.targetFieldId == fieldId && r.action == VaultRuleAction.showIf,
    );
    if (showRules.isNotEmpty && !showRules.any((r) => r.matchesCondition(values))) {
      return false;
    }
    final hideRules = rules.where(
      (r) => r.enabled && r.targetFieldId == fieldId && r.action == VaultRuleAction.hideIf,
    );
    if (hideRules.any((r) => r.matchesCondition(values))) {
      return false;
    }
    return true;
  }

  static bool isFieldReadOnly(
    List<VaultFormRule> rules,
    String fieldId,
    Map<String, String> values,
    bool isEditing,
  ) {
    if (!isEditing) return false;
    return rules.any(
      (r) =>
          r.enabled &&
          r.targetFieldId == fieldId &&
          r.action == VaultRuleAction.readOnlyAfterSave &&
          r.matchesCondition(values),
    );
  }

  static bool isFieldMasked(
    List<VaultFormRule> rules,
    String fieldId,
    Map<String, String> values,
  ) {
    return rules.any(
      (r) =>
          r.enabled &&
          r.targetFieldId == fieldId &&
          r.action == VaultRuleAction.maskValue &&
          r.matchesCondition(values),
    );
  }

  static bool requiresAuth(
    List<VaultFormRule> rules,
    Map<String, String> values,
  ) {
    return rules.any(
      (r) =>
          r.enabled &&
          r.action == VaultRuleAction.requireAuth &&
          r.matchesCondition(values),
    );
  }

  static Map<String, String> applyAutoFill(
    List<VaultFormRule> rules,
    Map<String, String> currentValues, {
    required bool isNewRecord,
  }) {
    final out = Map<String, String>.from(currentValues);
    for (final r in rules) {
      if (!r.enabled) continue;
      if (r.action != VaultRuleAction.dateOffset && !r.matchesCondition(out)) continue;
      if (r.action == VaultRuleAction.defaultValue) {
        if (isNewRecord && (out[r.targetFieldId] ?? '').trim().isEmpty) {
          out[r.targetFieldId] = r.actionValue;
        }
      } else if (r.action == VaultRuleAction.formula) {
        final computed = _evalFormula(r.actionValue, out);
        if (computed != null) {
          out[r.targetFieldId] = computed % 1 == 0
              ? computed.toInt().toString()
              : computed.toStringAsFixed(2);
        }
      } else if (r.action == VaultRuleAction.dateOffset) {
        final srcId = r.conditionFieldId ?? '';
        final srcDate = _tryParseDate(out[srcId] ?? '');
        if (srcDate != null) {
          final resolvedOffset = r.actionValue.replaceAllMapped(
            RegExp(r'\{([^}]+)\}'),
            (m) {
              final rawVal = (out[m.group(1)] ?? '').replaceAll(',', '').trim();
              if (rawVal.isEmpty) return '0';
              final numVal = double.tryParse(rawVal);
              return numVal != null ? numVal.round().toString() : rawVal;
            },
          );
          final shifted = _applyDateOffset(srcDate, resolvedOffset);
          if (shifted != null) {
            out[r.targetFieldId] = _formatDate(shifted);
          }
        }
      }
    }
    return out;
  }

  static String? validateField(
    List<VaultFormRule> rules,
    String fieldId,
    Map<String, String> values,
    List<Map<String, String>> otherRecordsValues,
    String Function(String fieldId) fieldLabel,
  ) {
    final fieldRules = rules.where((r) => r.targetFieldId == fieldId).toList();
    if (fieldRules.isEmpty) return null;
    return validate(fieldRules, values, otherRecordsValues, fieldLabel);
  }

  static String? validate(
    List<VaultFormRule> rules,
    Map<String, String> values,
    List<Map<String, String>> otherRecordsValues,
    String Function(String fieldId) fieldLabel,
  ) {
    for (final r in rules) {
      if (!r.enabled || !r.matchesCondition(values)) continue;
      final val = (values[r.targetFieldId] ?? '').trim();
      final label = fieldLabel(r.targetFieldId);
      final customErr = r.errorMessage.trim();

      switch (r.action) {
        case VaultRuleAction.requiredIf:
          if (val.isEmpty) {
            return customErr.isNotEmpty ? customErr : '$label is required';
          }
          break;
        case VaultRuleAction.minLength:
          final minLen = int.tryParse(r.actionValue.trim());
          if (minLen != null && val.isNotEmpty && val.length < minLen) {
            return customErr.isNotEmpty ? customErr : '$label must be at least $minLen characters';
          }
          break;
        case VaultRuleAction.maxLength:
          final maxLen = int.tryParse(r.actionValue.trim());
          if (maxLen != null && val.length > maxLen) {
            return customErr.isNotEmpty ? customErr : '$label must be at most $maxLen characters';
          }
          break;
        case VaultRuleAction.minValue:
          final minVal = double.tryParse(r.actionValue.trim());
          final numVal = double.tryParse(val.replaceAll(',', ''));
          if (minVal != null && val.isNotEmpty && (numVal == null || numVal < minVal)) {
            return customErr.isNotEmpty ? customErr : '$label must be at least ${r.actionValue}';
          }
          break;
        case VaultRuleAction.maxValue:
          final maxVal = double.tryParse(r.actionValue.trim());
          final numVal = double.tryParse(val.replaceAll(',', ''));
          if (maxVal != null && val.isNotEmpty && (numVal == null || numVal > maxVal)) {
            return customErr.isNotEmpty ? customErr : '$label must be at most ${r.actionValue}';
          }
          break;
        case VaultRuleAction.regex:
          if (val.isNotEmpty && r.actionValue.trim().isNotEmpty) {
            try {
              final re = RegExp(r.actionValue.trim());
              if (!re.hasMatch(val)) {
                return customErr.isNotEmpty ? customErr : '$label format is invalid';
              }
            } catch (_) {}
          }
          break;
        case VaultRuleAction.unique:
          if (val.isNotEmpty) {
            final dup = otherRecordsValues.any(
              (other) => (other[r.targetFieldId] ?? '').trim().toLowerCase() == val.toLowerCase(),
            );
            if (dup) {
              return customErr.isNotEmpty ? customErr : '$label must be unique ("$val" already exists)';
            }
          }
          break;
        default:
          break;
      }
    }
    return null;
  }

  static ({bool isOverdue, int daysLeft, String label})? evaluateDueAlert(
    List<VaultFormRule> rules,
    Map<String, String> values,
  ) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    for (final r in rules) {
      if (!r.enabled || r.action != VaultRuleAction.dueAlert || !r.matchesCondition(values)) {
        continue;
      }
      final dt = _tryParseDate(values[r.targetFieldId] ?? '');
      if (dt == null) continue;
      final daysThreshold = int.tryParse(r.actionValue.trim()) ?? 7;
      final diff = DateTime(dt.year, dt.month, dt.day).difference(today).inDays;
      if (diff < 0) {
        return (isOverdue: true, daysLeft: diff, label: 'Overdue ${-diff}d');
      } else if (diff <= daysThreshold) {
        return (isOverdue: false, daysLeft: diff, label: diff == 0 ? 'Due Today' : 'Due in ${diff}d');
      }
    }
    return null;
  }

  static double? _evalFormula(String expr, Map<String, String> values) {
    var s = expr.trim();
    if (s.isEmpty) return null;
    s = s.replaceAllMapped(RegExp(r'\{([^}]+)\}'), (m) {
      final v = double.tryParse((values[m.group(1)] ?? '').replaceAll(',', '').trim()) ?? 0.0;
      return v.toString();
    });
    // Simple binary/chained + - * / evaluator
    final tokens = RegExp(r'(\d+(?:\.\d+)?|[+\-*/])')
        .allMatches(s.replaceAll(' ', ''))
        .map((m) => m.group(0)!)
        .toList();
    if (tokens.isEmpty) return null;
    double? acc = double.tryParse(tokens[0]);
    if (acc == null) return null;
    for (int i = 1; i + 1 < tokens.length; i += 2) {
      final op = tokens[i];
      final rhs = double.tryParse(tokens[i + 1]);
      if (rhs == null) return null;
      if (op == '+') acc = acc! + rhs;
      if (op == '-') acc = acc! - rhs;
      if (op == '*') acc = acc! * rhs;
      if (op == '/' && rhs != 0) acc = acc! / rhs;
    }
    return acc;
  }

  static DateTime? _tryParseDate(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return null;
    final iso = DateTime.tryParse(s);
    if (iso != null) return iso;
    // dd/MMM/yyyy or dd MMM yyyy
    final parts = s.split(RegExp(r'[/\-\s]+'));
    if (parts.length == 3) {
      final d = int.tryParse(parts[0]);
      final y = int.tryParse(parts[2]);
      const months = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'];
      final mIdx = months.indexOf(parts[1].toLowerCase().substring(0, parts[1].length >= 3 ? 3 : parts[1].length));
      if (d != null && y != null && mIdx != -1) {
        return DateTime(y, mIdx + 1, d);
      }
    }
    return null;
  }

  static DateTime? _applyDateOffset(DateTime base, String offsetRaw) {
    final trimmed = offsetRaw.trim();
    if (trimmed.isEmpty) return null;

    // Support compound offsets like "+2y 3m 10d", "2y3m10d", "-1y 6m", or single "+365d" / "30"
    final tokenRegex = RegExp(
      r'([+-]?\d+)\s*(years?|yrs?|y|months?|mos?|m|days?|d)?',
      caseSensitive: false,
    );
    final matches = tokenRegex
        .allMatches(trimmed)
        .where((m) => (m.group(0) ?? '').trim().isNotEmpty)
        .toList();
    if (matches.isEmpty) return null;

    // Ensure the whole string is made of valid offset tokens (and optional spaces/commas)
    final leftover = trimmed.replaceAll(tokenRegex, '').replaceAll(RegExp(r'[\s,]+'), '');
    if (leftover.isNotEmpty) return null;

    int addYears = 0;
    int addMonths = 0;
    int addDays = 0;
    for (final m in matches) {
      final n = int.tryParse(m.group(1) ?? '');
      if (n == null) continue;
      final unit = (m.group(2) ?? 'd').toLowerCase();
      if (unit.startsWith('y')) {
        addYears += n;
      } else if (unit.startsWith('m')) {
        addMonths += n;
      } else {
        addDays += n;
      }
    }
    return DateTime(base.year + addYears, base.month + addMonths, base.day + addDays);
  }

  static String _formatDate(DateTime d) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final dd = d.day.toString().padLeft(2, '0');
    return '$dd/${months[d.month - 1]}/${d.year}';
  }
}
