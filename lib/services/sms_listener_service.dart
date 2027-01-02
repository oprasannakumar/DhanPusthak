import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/transaction_model.dart';
import 'clipboard_transaction_parser.dart';

class BankSmsMessage {
  final String sender;
  final String body;
  final DateTime timestamp;

  const BankSmsMessage({
    required this.sender,
    required this.body,
    required this.timestamp,
  });

  factory BankSmsMessage.fromMap(Map<dynamic, dynamic> map) {
    final tsMs = (map['timestamp'] is int)
        ? map['timestamp'] as int
        : int.tryParse((map['timestamp'] ?? '0').toString()) ?? 0;
    return BankSmsMessage(
      sender: (map['sender'] ?? 'Bank SMS').toString(),
      body: (map['body'] ?? '').toString(),
      timestamp: DateTime.fromMillisecondsSinceEpoch(tsMs),
    );
  }

  String get uniqueKey =>
      '${sender.trim()}|${timestamp.millisecondsSinceEpoch}|${body.trim().hashCode}';
}

class UnloggedSmsTransaction {
  final BankSmsMessage sms;
  final double amount;
  final DateTime date;
  final String flow;

  const UnloggedSmsTransaction({
    required this.sms,
    required this.amount,
    required this.date,
    required this.flow,
  });

  String get key => sms.uniqueKey;
}

class SmsListenerService {
  static final SmsListenerService instance = SmsListenerService._internal();
  SmsListenerService._internal();

  static const MethodChannel _channel =
      MethodChannel('com.example.finance.daily_finance_app/sms');
  static const EventChannel _events =
      EventChannel('com.example.finance.daily_finance_app/sms_events');

  final ValueNotifier<BankSmsMessage?> latestIncomingSms = ValueNotifier<BankSmsMessage?>(null);
  StreamSubscription<dynamic>? _sub;

  bool get isSupportedPlatform => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  void startListening() {
    if (!isSupportedPlatform || _sub != null) return;
    try {
      _sub = _events.receiveBroadcastStream().listen(
        (event) {
          if (event is Map) {
            latestIncomingSms.value = BankSmsMessage.fromMap(event);
          }
        },
        onError: (_) {},
      );
    } catch (_) {}
  }

  Future<bool> hasSmsPermission() async {
    if (!isSupportedPlatform) return false;
    try {
      final res = await _channel.invokeMethod<bool>('hasSmsPermission');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestSmsPermission() async {
    if (!isSupportedPlatform) return false;
    try {
      final res = await _channel.invokeMethod<bool>('requestSmsPermission');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static const String _startupPermissionsPromptedKey =
      'startup_permissions_prompted_v1';

  Future<void> requestStartupPermissionsIfNeeded() async {
    if (!isSupportedPlatform) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_startupPermissionsPromptedKey) == true) return;
      await prefs.setBool(_startupPermissionsPromptedKey, true);
      await _channel.invokeMethod<bool>('requestStartupPermissions');
    } catch (_) {}
  }

  static final RegExp _amountRegex = RegExp(
    r'(?:rs\.?|inr|₹)\s*([0-9,]+(?:\.[0-9]{1,2})?)',
    caseSensitive: false,
  );

  static final RegExp _txnKeywordRegex = RegExp(
    r'\b(debited|credited|spent|paid|received|withdrawn|sent|purchase|upi|txn|a/c|acct|account|card)\b',
    caseSensitive: false,
  );

  static final RegExp _otpRegex = RegExp(
    r'\b(otp|one time password|verification code)\b',
    caseSensitive: false,
  );

  static ({double amount, DateTime date, String flow})? parseTransactionFromSms(
    BankSmsMessage sms,
  ) {
    final body = sms.body.trim();
    if (body.isEmpty) return null;

    if (ClipboardTransactionParser.isStructuredFormat(body)) {
      final drafts = ClipboardTransactionParser.parse(body);
      if (drafts.isNotEmpty && drafts.first.amount > 0) {
        return (
          amount: drafts.first.amount,
          date: drafts.first.date,
          flow: drafts.first.flow,
        );
      }
    }

    if (!_txnKeywordRegex.hasMatch(body)) return null;
    if (_otpRegex.hasMatch(body) &&
        !RegExp(r'\b(debited|credited|spent|paid|withdrawn)\b', caseSensitive: false)
            .hasMatch(body)) {
      return null;
    }

    final match = _amountRegex.firstMatch(body);
    if (match == null) return null;
    final rawAmt = match.group(1)?.replaceAll(',', '') ?? '';
    final amount = double.tryParse(rawAmt);
    if (amount == null || amount <= 0) return null;

    final isCredit = RegExp(
      r'\b(credit|credited|received|deposited|refund|cashback)\b',
      caseSensitive: false,
    ).hasMatch(body);

    return (
      amount: amount,
      date: sms.timestamp,
      flow: isCredit ? 'Deposit' : 'Withdraw',
    );
  }

  /// Returns `true` if a transaction matching [sms]'s amount and calendar date
  /// exists in [transactions], `false` if not logged, or `null` if [sms] is not a
  /// financial transaction SMS.
  static bool? isSmsLoggedInHistory(
    BankSmsMessage sms,
    List<FinanceTransaction> transactions,
  ) {
    final parsed = parseTransactionFromSms(sms);
    if (parsed == null) return null;

    return transactions.any((tx) {
      final sameDate = tx.date.year == parsed.date.year &&
          tx.date.month == parsed.date.month &&
          tx.date.day == parsed.date.day;
      if (!sameDate) return false;
      if ((tx.totalAmount.abs() - parsed.amount).abs() < 0.01) return true;
      return tx.breakdowns.any((b) => (b.amount.abs() - parsed.amount).abs() < 0.01);
    });
  }

  static bool _txMatchesAmountAndDate(
    ({double amount, DateTime date, String flow}) parsed,
    FinanceTransaction tx,
  ) {
    final sameDate = tx.date.year == parsed.date.year &&
        tx.date.month == parsed.date.month &&
        tx.date.day == parsed.date.day;
    if (!sameDate) return false;
    if ((tx.totalAmount.abs() - parsed.amount).abs() < 0.01) return true;
    return tx.breakdowns.any((b) => (b.amount.abs() - parsed.amount).abs() < 0.01);
  }

  static bool _sharesCounterparty(BankSmsMessage sms, FinanceTransaction tx) {
    const generic = {
      'paid', 'received', 'refund', 'sent', 'from', 'your', 'bank', 'card',
      'account', 'debited', 'credited', 'with', 'transfer', 'payment',
    };
    final bodyLower = sms.body.toLowerCase();
    final tokens = tx.narration
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.length >= 4 && !generic.contains(w));
    return tokens.any((t) => bodyLower.contains(t));
  }

  static Map<String, bool> computeLoggedStatuses({
    required List<BankSmsMessage> smsList,
    required List<FinanceTransaction> transactions,
    Map<String, bool> manualOverrides = const {},
  }) {
    final Map<String, bool> result = {};
    final Set<int> consumedTxIndices = {};
    final List<({BankSmsMessage sms, ({double amount, DateTime date, String flow}) parsed})> pending = [];

    for (final sms in smsList) {
      final parsed = parseTransactionFromSms(sms);
      if (parsed == null) continue;
      if (manualOverrides.containsKey(sms.uniqueKey)) {
        result[sms.uniqueKey] = manualOverrides[sms.uniqueKey]!;
        continue;
      }
      pending.add((sms: sms, parsed: parsed));
    }

    // Pass 1: 1-to-1 match preferring counterparty/narration match
    final List<({BankSmsMessage sms, ({double amount, DateTime date, String flow}) parsed})> remaining = [];
    for (final item in pending) {
      int matchedIdx = -1;
      for (int i = 0; i < transactions.length; i++) {
        if (consumedTxIndices.contains(i)) continue;
        final tx = transactions[i];
        if (_txMatchesAmountAndDate(item.parsed, tx) && _sharesCounterparty(item.sms, tx)) {
          matchedIdx = i;
          break;
        }
      }
      if (matchedIdx != -1) {
        consumedTxIndices.add(matchedIdx);
        result[item.sms.uniqueKey] = true;
      } else {
        remaining.add(item);
      }
    }

    // Pass 2: 1-to-1 match any remaining unconsumed same-amount, same-date transaction
    for (final item in remaining) {
      int matchedIdx = -1;
      for (int i = 0; i < transactions.length; i++) {
        if (consumedTxIndices.contains(i)) continue;
        if (_txMatchesAmountAndDate(item.parsed, transactions[i])) {
          matchedIdx = i;
          break;
        }
      }
      if (matchedIdx != -1) {
        consumedTxIndices.add(matchedIdx);
        result[item.sms.uniqueKey] = true;
      } else {
        result[item.sms.uniqueKey] = false;
      }
    }

    return result;
  }

  static List<UnloggedSmsTransaction> findUnloggedSms({
    required List<BankSmsMessage> smsList,
    required List<FinanceTransaction> transactions,
    Set<String> dismissedKeys = const {},
    Map<String, bool> manualOverrides = const {},
  }) {
    final statuses = computeLoggedStatuses(
      smsList: smsList,
      transactions: transactions,
      manualOverrides: manualOverrides,
    );
    final List<UnloggedSmsTransaction> unlogged = [];
    for (final sms in smsList) {
      if (dismissedKeys.contains(sms.uniqueKey)) continue;
      final parsed = parseTransactionFromSms(sms);
      if (parsed == null) continue;
      final logged = statuses[sms.uniqueKey] ?? false;
      if (!logged) {
        unlogged.add(
          UnloggedSmsTransaction(
            sms: sms,
            amount: parsed.amount,
            date: parsed.date,
            flow: parsed.flow,
          ),
        );
      }
    }
    return unlogged;
  }

  Future<List<BankSmsMessage>> getRecentBankSms() async {
    if (!isSupportedPlatform) return const [];
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('getRecentBankSms');
      if (raw == null) return const [];
      final mapped = raw
          .whereType<Map>()
          .map(BankSmsMessage.fromMap)
          .where((m) => m.body.trim().isNotEmpty)
          .toList();
      final deduped = <BankSmsMessage>[];
      for (final m in mapped) {
        final normSender = m.sender.trim().toLowerCase();
        final normBody = m.body.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
        final isDup = deduped.any((existing) =>
            existing.sender.trim().toLowerCase() == normSender &&
            existing.body.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase() == normBody &&
            existing.timestamp.difference(m.timestamp).abs().inMinutes <= 10);
        if (!isDup) deduped.add(m);
      }
      return deduped;
    } catch (_) {
      return const [];
    }
  }

  static const String _manualStatusOverridesKey = 'sms_manual_status_overrides_v1';
  static const String _dismissedSmsPrefKey = 'sms_dismissed_keys_v1';

  Future<Set<String>> getDismissedSmsKeys() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return (prefs.getStringList(_dismissedSmsPrefKey) ?? const []).toSet();
    } catch (_) {
      return {};
    }
  }

  Future<void> dismissSmsKey(String uniqueKey) async {
    final prefs = await SharedPreferences.getInstance();
    final list = List<String>.from(prefs.getStringList(_dismissedSmsPrefKey) ?? const []);
    if (!list.contains(uniqueKey)) {
      list.add(uniqueKey);
      await prefs.setStringList(_dismissedSmsPrefKey, list);
    }
  }

  Future<Map<String, bool>> getManualStatusOverrides() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_manualStatusOverridesKey);
      if (raw == null || raw.isEmpty) return {};
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, v == true));
    } catch (_) {
      return {};
    }
  }

  Future<void> setManualStatusOverride(String uniqueKey, bool isLogged) async {
    final prefs = await SharedPreferences.getInstance();
    final current = await getManualStatusOverrides();
    current[uniqueKey] = isLogged;
    await prefs.setString(_manualStatusOverridesKey, jsonEncode(current));
  }
}
