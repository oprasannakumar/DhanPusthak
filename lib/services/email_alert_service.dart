import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/transaction_model.dart';
import 'clipboard_transaction_parser.dart';
import 'google_auth_service.dart';

class BankEmailMessage {
  final String id;
  final String sender;
  final String subject;
  final String body;
  final DateTime timestamp;

  const BankEmailMessage({
    required this.id,
    required this.sender,
    required this.subject,
    required this.body,
    required this.timestamp,
  });

  String get uniqueKey => 'email|$id';

  String get combinedText => '${subject.trim()}\n${body.trim()}'.trim();
}

class UnloggedEmailTransaction {
  final BankEmailMessage email;
  final double amount;
  final DateTime date;
  final String flow;

  const UnloggedEmailTransaction({
    required this.email,
    required this.amount,
    required this.date,
    required this.flow,
  });

  String get key => email.uniqueKey;
}

class EmailAlertService {
  static final EmailAlertService instance = EmailAlertService._internal();
  EmailAlertService._internal();

  static const String _manualOverridesPrefKey = 'email_manual_status_overrides_v1';
  static const String _dismissedEmailPrefKey = 'email_dismissed_keys_v1';

  final ValueNotifier<int> emailAlertsNotifier = ValueNotifier<int>(0);

  static const List<String> _ignoreSubjectOrBodyHints = [
    'one time password',
    'otp is',
    'otp for',
    'do not share otp',
    'statement is ready',
    'e-statement',
    'monthly statement',
    'pre-approved',
    'apply now',
    'credit score',
    'emi offer',
    'cashback offer',
    'newsletter',
    'unsubscribe',
  ];

  static final RegExp _txnVerbRegex = RegExp(
    r'\b(debited|credited|spent|paid|withdrawn|received|deposited|transfer|upi|imps|neft|rtgs|pos|purchase)\b',
    caseSensitive: false,
  );

  static ParsedTransactionDraft? parseTransactionFromEmail(BankEmailMessage email) {
    final text = email.combinedText;
    final lower = text.toLowerCase();
    if (text.trim().isEmpty) return null;

    // Skip non-transactional OTP / promo / statement emails
    for (final hint in _ignoreSubjectOrBodyHints) {
      if (lower.contains(hint) && !_txnVerbRegex.hasMatch(lower)) {
        return null;
      }
    }
    if (lower.contains('otp') && !lower.contains('debited') && !lower.contains('credited') && !lower.contains('spent')) {
      return null;
    }

    if (!_txnVerbRegex.hasMatch(lower)) {
      return null;
    }

    final parsedList = ClipboardTransactionParser.parse(text);
    if (parsedList.isNotEmpty && parsedList.first.amount > 0) {
      return parsedList.first;
    }

    // Fallback: direct bank email alert regex (Rs. / INR / ₹ + debit/credit verbs)
    final amtMatch = RegExp(
      r'(?:rs\.?|inr|₹)\s*([0-9,]+(?:\.[0-9]{1,2})?)',
      caseSensitive: false,
    ).firstMatch(text);
    if (amtMatch == null) return null;
    final amount = double.tryParse((amtMatch.group(1) ?? '').replaceAll(',', ''));
    if (amount == null || amount <= 0) return null;

    final isCredit = RegExp(
      r'\b(credit|credited|received|deposited|refund|cashback)\b',
      caseSensitive: false,
    ).hasMatch(text);
    final refMatch = RegExp(
      r'(?:upi\s*ref(?:\s*no\.?)?|utr|ref(?:\s*no\.?)?)\s*[:#-]?\s*([A-Za-z0-9]{5,})',
      caseSensitive: false,
    ).firstMatch(text);

    return ParsedTransactionDraft(
      date: email.timestamp,
      referenceId: refMatch?.group(1) ?? '',
      narration: email.subject.isNotEmpty ? email.subject : email.sender,
      flow: isCredit ? 'Deposit' : 'Withdraw',
      purpose: '',
      spentFor: 'Self',
      paymentType: lower.contains('card') ? 'Credit' : 'UPI',
      account: '',
      amount: amount,
    );
  }

  static bool _txMatchesRefId(ParsedTransactionDraft parsed, FinanceTransaction tx) {
    final ref = parsed.referenceId.trim().toLowerCase();
    if (ref.isEmpty || ref.length < 5) return false;
    final txRef = tx.referenceId.trim().toLowerCase();
    final txNarr = tx.narration.trim().toLowerCase();
    return (txRef.isNotEmpty && txRef.contains(ref)) || txNarr.contains(ref);
  }

  static bool _txMatchesAmountAndDate(ParsedTransactionDraft parsed, FinanceTransaction tx) {
    final amt = parsed.amount;
    if (amt <= 0) return false;
    final txDate = DateTime(tx.date.year, tx.date.month, tx.date.day);
    final emailDate = parsed.date;
    final emDay = DateTime(emailDate.year, emailDate.month, emailDate.day);
    final dayDiff = txDate.difference(emDay).inDays.abs();
    return dayDiff <= 1 && (tx.totalAmount - amt).abs() < 0.01;
  }

  static Map<String, bool> computeLoggedStatuses({
    required List<BankEmailMessage> emails,
    required List<FinanceTransaction> transactions,
    Map<String, bool> manualOverrides = const {},
  }) {
    final result = <String, bool>{};
    final consumedTxIndices = <int>{};
    final parsedEntries = <({BankEmailMessage email, ParsedTransactionDraft parsed})>[];

    for (final email in emails) {
      final manual = manualOverrides[email.uniqueKey];
      if (manual != null) {
        result[email.uniqueKey] = manual;
        continue;
      }
      final parsed = parseTransactionFromEmail(email);
      if (parsed == null || parsed.amount <= 0) {
        result[email.uniqueKey] = false;
        continue;
      }
      parsedEntries.add((email: email, parsed: parsed));
    }

    // Pass 1: 1-to-1 match by reference/UTR
    final remaining = <({BankEmailMessage email, ParsedTransactionDraft parsed})>[];
    for (final item in parsedEntries) {
      int matchedIdx = -1;
      for (int i = 0; i < transactions.length; i++) {
        if (consumedTxIndices.contains(i)) continue;
        if (_txMatchesRefId(item.parsed, transactions[i])) {
          matchedIdx = i;
          break;
        }
      }
      if (matchedIdx != -1) {
        consumedTxIndices.add(matchedIdx);
        result[item.email.uniqueKey] = true;
      } else {
        remaining.add(item);
      }
    }

    // Pass 2: 1-to-1 match by amount + date (+/- 1 day)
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
        result[item.email.uniqueKey] = true;
      } else {
        result[item.email.uniqueKey] = false;
      }
    }

    return result;
  }

  static List<UnloggedEmailTransaction> findUnloggedEmails({
    required List<BankEmailMessage> emails,
    required List<FinanceTransaction> transactions,
    Set<String> dismissedKeys = const {},
    Map<String, bool> manualOverrides = const {},
  }) {
    final statuses = computeLoggedStatuses(
      emails: emails,
      transactions: transactions,
      manualOverrides: manualOverrides,
    );
    final List<UnloggedEmailTransaction> unlogged = [];
    for (final email in emails) {
      if (dismissedKeys.contains(email.uniqueKey)) continue;
      final parsed = parseTransactionFromEmail(email);
      if (parsed == null || parsed.amount <= 0) continue;
      final logged = statuses[email.uniqueKey] ?? false;
      if (!logged) {
        unlogged.add(
          UnloggedEmailTransaction(
            email: email,
            amount: parsed.amount,
            date: parsed.date,
            flow: parsed.flow,
          ),
        );
      }
    }
    return unlogged;
  }

  Future<List<BankEmailMessage>> fetchRecentBankEmails({
    int days = 14,
    int maxResults = 25,
  }) async {
    try {
      final hasPerm = await GoogleAuthService.instance.hasGmailPermission();
      if (!hasPerm) return const [];
      final token = await GoogleAuthService.instance.getAccessToken();
      if (token == null || token.isEmpty) return const [];

      final query = Uri.encodeQueryComponent(
        'newer_than:${days}d (debited OR credited OR spent OR withdrawn OR UPI OR "transaction alert" OR "a/c") -category:promotions -category:social',
      );
      final listUri = Uri.parse(
        'https://gmail.googleapis.com/gmail/v1/users/me/messages?q=$query&maxResults=$maxResults',
      );
      final listResp = await http
          .get(listUri, headers: {'Authorization': 'Bearer $token'})
          .timeout(const Duration(seconds: 12));
      if (listResp.statusCode == 401 || listResp.statusCode == 403) {
        await GoogleAuthService.instance.clearGmailConnectedFlag();
        return const [];
      }
      if (listResp.statusCode != 200) return const [];

      final listJson = jsonDecode(listResp.body) as Map<String, dynamic>;
      final messagesRaw = listJson['messages'] as List<dynamic>? ?? const [];
      if (messagesRaw.isEmpty) return const [];

      final ids = messagesRaw
          .whereType<Map>()
          .map((m) => m['id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toList();

      final fetched = await Future.wait(ids.map((id) async {
        try {
          final msgUri = Uri.parse(
            'https://gmail.googleapis.com/gmail/v1/users/me/messages/$id?format=full',
          );
          final resp = await http
              .get(msgUri, headers: {'Authorization': 'Bearer $token'})
              .timeout(const Duration(seconds: 10));
          if (resp.statusCode != 200) return null;
          final data = jsonDecode(resp.body) as Map<String, dynamic>;
          return _parseGmailMessage(data);
        } catch (_) {
          return null;
        }
      }));

      return fetched.whereType<BankEmailMessage>().toList()
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    } catch (e) {
      if (kDebugMode) print('fetchRecentBankEmails error: $e');
      return const [];
    }
  }

  static BankEmailMessage? _parseGmailMessage(Map<String, dynamic> data) {
    final id = data['id']?.toString() ?? '';
    if (id.isEmpty) return null;
    final internalMs = int.tryParse(data['internalDate']?.toString() ?? '') ?? 0;
    final timestamp = internalMs > 0
        ? DateTime.fromMillisecondsSinceEpoch(internalMs)
        : DateTime.now();

    final payload = data['payload'] as Map<String, dynamic>? ?? const {};
    final headers = (payload['headers'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .toList();

    String headerVal(String name) {
      for (final h in headers) {
        if (h['name']?.toString().toLowerCase() == name.toLowerCase()) {
          return h['value']?.toString() ?? '';
        }
      }
      return '';
    }

    final sender = _cleanSender(headerVal('From'));
    final subject = headerVal('Subject').trim();
    var body = _extractTextFromPayload(payload).trim();
    if (body.isEmpty) {
      body = (data['snippet']?.toString() ?? '').trim();
    }

    return BankEmailMessage(
      id: id,
      sender: sender.isEmpty ? 'Bank Email' : sender,
      subject: subject,
      body: body,
      timestamp: timestamp,
    );
  }

  static String _cleanSender(String raw) {
    final angleIdx = raw.indexOf('<');
    if (angleIdx > 0) {
      return raw.substring(0, angleIdx).replaceAll('"', '').trim();
    }
    return raw.trim();
  }

  static String _extractTextFromPayload(Map<String, dynamic> part) {
    final mimeType = part['mimeType']?.toString().toLowerCase() ?? '';
    final bodyData = (part['body'] as Map?)?['data']?.toString();
    if (bodyData != null && bodyData.isNotEmpty) {
      final decoded = _decodeBase64Url(bodyData);
      if (mimeType == 'text/plain') return decoded;
      if (mimeType == 'text/html') return _stripHtml(decoded);
    }

    final parts = (part['parts'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    // Prefer text/plain over text/html
    for (final p in parts) {
      if ((p['mimeType']?.toString().toLowerCase() ?? '') == 'text/plain') {
        final txt = _extractTextFromPayload(p);
        if (txt.trim().isNotEmpty) return txt;
      }
    }
    for (final p in parts) {
      final txt = _extractTextFromPayload(p);
      if (txt.trim().isNotEmpty) return txt;
    }
    return '';
  }

  static String _decodeBase64Url(String input) {
    try {
      var normalized = input.replaceAll('-', '+').replaceAll('_', '/');
      while (normalized.length % 4 != 0) {
        normalized += '=';
      }
      return utf8.decode(base64Decode(normalized), allowMalformed: true);
    } catch (_) {
      return '';
    }
  }

  static String _stripHtml(String html) {
    return html
        .replaceAll(RegExp(r'<style[^>]*>[\s\S]*?</style>', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'<script[^>]*>[\s\S]*?</script>', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</(p|div|tr|li|h\d)>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .replaceAll(RegExp(r'\n\s*\n+'), '\n')
        .trim();
  }

  Future<Set<String>> getDismissedKeys() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_dismissedEmailPrefKey) ?? const []).toSet();
  }

  Future<void> dismissEmailKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_dismissedEmailPrefKey) ?? [];
    if (!list.contains(key)) {
      list.add(key);
      await prefs.setStringList(_dismissedEmailPrefKey, list);
      emailAlertsNotifier.value++;
    }
  }

  Future<Map<String, bool>> getManualStatusOverrides() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_manualOverridesPrefKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, v == true));
    } catch (_) {
      return {};
    }
  }

  Future<void> setManualStatusOverride(String key, bool? isLogged) async {
    final prefs = await SharedPreferences.getInstance();
    final current = await getManualStatusOverrides();
    if (isLogged == null) {
      current.remove(key);
    } else {
      current[key] = isLogged;
    }
    await prefs.setString(_manualOverridesPrefKey, jsonEncode(current));
    emailAlertsNotifier.value++;
  }
}
