import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/account_balance_model.dart';
import '../models/emi_plan_model.dart';
import '../models/investment_model.dart';
import '../models/jar_model.dart';
import '../models/transaction_model.dart';
import '../utils/currency_formatter.dart';
import 'storage_service.dart';

enum AiEngineMode { local, gemini, grok }

class FinanceAiResponse {
  final String answer;
  final bool usedGemini;
  final List<String> followUps;

  const FinanceAiResponse({
    required this.answer,
    this.usedGemini = false,
    this.followUps = const [],
  });
}

class FinanceAiService {
  FinanceAiService._();
  static final FinanceAiService instance = FinanceAiService._();

  static const String _engineModePref = 'ai_assistant_engine_v1';

  Future<AiEngineMode> getEngineMode() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_engineModePref) ?? 'local';
    return AiEngineMode.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => AiEngineMode.local,
    );
  }

  Future<void> setEngineMode(AiEngineMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_engineModePref, mode.name);
  }

  Future<FinanceAiResponse> ask(String rawQuery) async {
    final query = rawQuery.trim();
    if (query.isEmpty) {
      return const FinanceAiResponse(
        answer: 'Ask me anything about your expenses, income, bank balances, credit card limits, EMIs, or loans.',
      );
    }

    final storage = StorageService.instance;
    final results = await Future.wait<dynamic>([
      storage.getLiveAccountBalances(),
      storage.getMonthlyTransactions(forceRefresh: false),
      storage.getTransactions(forceRefresh: false),
      storage.getCachedEmiPlans(),
      storage.getRecurringTransactions(),
      storage.getJars(),
      storage.getLoanEntries(),
      storage.getAccountBalanceConfig(),
      storage.getInvestments(),
    ]);

    final summary = results[0] as LiveAccountBalanceSummary;
    final monthlyTxs = results[1] as List<FinanceTransaction>;
    final allTxs = results[2] as List<FinanceTransaction>;
    final emiPlans = results[3] as List<EmiPlan>;
    final recurrings = results[4] as List<RecurringTransaction>;
    final jars = results[5] as List<dynamic>;
    final loanEntries = results[6] as List<dynamic>;
    final balanceConfig = results[7] as AccountBalanceConfig;
    final investments = results[8] as List<InvestmentEntry>;

    final mode = await getEngineMode();
    final grokKey = (await storage.getGrokApiKey())?.trim();
    final geminiKey = (await storage.getGeminiApiKey())?.trim();

    if (mode == AiEngineMode.grok && grokKey != null && grokKey.isNotEmpty) {
      try {
        final ans = await _askGrok(
          apiKey: grokKey,
          query: query,
          summary: summary,
          monthlyTxs: monthlyTxs,
          emiPlans: emiPlans,
          recurrings: recurrings,
          bankMabTargets: balanceConfig.bankMabTargets,
          investments: investments,
        );
        if (ans != null && ans.isNotEmpty) {
          return FinanceAiResponse(answer: ans, usedGemini: true);
        }
      } catch (_) {}
    }

    if (mode == AiEngineMode.gemini && geminiKey != null && geminiKey.isNotEmpty) {
      try {
        final ans = await _askGemini(
          apiKey: geminiKey,
          query: query,
          summary: summary,
          monthlyTxs: monthlyTxs,
          emiPlans: emiPlans,
          recurrings: recurrings,
          bankMabTargets: balanceConfig.bankMabTargets,
          investments: investments,
        );
        if (ans != null && ans.isNotEmpty) {
          return FinanceAiResponse(answer: ans, usedGemini: true);
        }
      } catch (_) {}
    }

    // 1. Instant offline local engine
    final local = _tryLocalAnswer(
      query: query,
      summary: summary,
      monthlyTxs: monthlyTxs,
      allTxs: allTxs,
      emiPlans: emiPlans,
      recurrings: recurrings,
      jars: jars,
      loanEntries: loanEntries,
      bankMabTargets: balanceConfig.bankMabTargets,
      investments: investments,
    );
    if (local != null) {
      final isTelugu = RegExp(r'[\u0C00-\u0C7F]').hasMatch(query);
      return isTelugu
          ? FinanceAiResponse(
              answer: _localizeToTelugu(local.answer),
              usedGemini: local.usedGemini,
              followUps: local.followUps,
            )
          : local;
    }

    // 2. Fallback to Grok -> Gemini only when not in Local-only mode
    if (mode != AiEngineMode.local) {
      if (grokKey != null && grokKey.isNotEmpty) {
        try {
          final ans = await _askGrok(
            apiKey: grokKey,
            query: query,
            summary: summary,
            monthlyTxs: monthlyTxs,
            emiPlans: emiPlans,
            recurrings: recurrings,
          );
          if (ans != null && ans.isNotEmpty) {
            return FinanceAiResponse(answer: ans, usedGemini: true);
          }
        } catch (_) {}
      }
      if (geminiKey != null && geminiKey.isNotEmpty) {
        try {
          final geminiAnswer = await _askGemini(
            apiKey: geminiKey,
            query: query,
            summary: summary,
            monthlyTxs: monthlyTxs,
            emiPlans: emiPlans,
            recurrings: recurrings,
          );
          if (geminiAnswer != null && geminiAnswer.isNotEmpty) {
            return FinanceAiResponse(
              answer: geminiAnswer,
              usedGemini: true,
            );
          }
        } catch (e) {
          return FinanceAiResponse(
            answer: 'Gemini API request failed ($e). Try asking a direct question like "total expenses this month", "available in SBI", or "HDFC PhonePe card limit".',
          );
        }
      }
    }

    // 3. Fallback helpful response
    return const FinanceAiResponse(
      answer: 'I can answer questions like:\n'
          '• "Total expenses this month"\n'
          '• "Income this month"\n'
          '• "How much is available in SBI?"\n'
          '• "What is the current limit of HDFC PhonePe credit card?"\n'
          '• "Active EMIs" or "Who owes me?"\n\n'
          'Tip: Tap the key icon in the top-right to add a free Gemini API key for open-ended AI analysis.',
      followUps: [
        'Total expenses this month',
        'Income this month',
        'Active EMIs',
      ],
    );
  }

  @visibleForTesting
  FinanceAiResponse? tryLocalAnswerForTest({
    required String query,
    required LiveAccountBalanceSummary summary,
    List<FinanceTransaction> monthlyTxs = const [],
    List<FinanceTransaction> allTxs = const [],
    List<EmiPlan> emiPlans = const [],
    List<RecurringTransaction> recurrings = const [],
    List<dynamic> jars = const [],
    List<dynamic> loanEntries = const [],
    Map<String, double> bankMabTargets = const {},
    List<InvestmentEntry> investments = const [],
  }) =>
      _tryLocalAnswer(
        query: query,
        summary: summary,
        monthlyTxs: monthlyTxs,
        allTxs: allTxs,
        emiPlans: emiPlans,
        recurrings: recurrings,
        jars: jars,
        loanEntries: loanEntries,
        bankMabTargets: bankMabTargets,
        investments: investments,
      );

  FinanceAiResponse? _tryLocalAnswer({
    required String query,
    required LiveAccountBalanceSummary summary,
    required List<FinanceTransaction> monthlyTxs,
    required List<FinanceTransaction> allTxs,
    required List<EmiPlan> emiPlans,
    required List<RecurringTransaction> recurrings,
    required List<dynamic> jars,
    required List<dynamic> loanEntries,
    Map<String, double> bankMabTargets = const {},
    List<InvestmentEntry> investments = const [],
  }) {
    final q = _normalizeTeluguQuery(query.toLowerCase());
    final now = DateTime.now();
    final range = _extractDateRange(q, now);

    // Check Account / Card recommendation (e.g. "spend 370 suggest an account", "which credit card")
    if ((q.contains('which account') ||
            q.contains('which card') ||
            q.contains('which credit card') ||
            q.contains('should i use') ||
            q.contains('suggest') ||
            q.contains('recommend') ||
            q.contains('best account') ||
            q.contains('best card')) &&
        (q.contains('spend') || q.contains('pay') || q.contains('use') || q.contains('account') || q.contains('card'))) {
      final numMatch = RegExp(r'(\d+(?:\.\d+)?)\s*(crores?|cr|lakhs?|lacs?|thousands?|k)?\b').firstMatch(q);
      double targetAmt = numMatch != null ? (double.tryParse(numMatch.group(1)!) ?? 0.0) : 0.0;
      final unit = numMatch?.group(2) ?? '';
      if (unit.startsWith('cr')) {
        targetAmt *= 10000000;
      } else if (unit.startsWith('l')) {
        targetAmt *= 100000;
      } else if (unit.startsWith('t') || unit == 'k') {
        targetAmt *= 1000;
      }
      final eligibleBanks = summary.bankBalances.entries
          .where((e) => e.value >= targetAmt)
          .toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final todayDate = DateTime(now.year, now.month, now.day);
      final eligibleCards = summary.creditCardSummaries.values
          .where((c) => c.availableLimit >= targetAmt)
          .toList()
        ..sort((a, b) {
          int score(LiveCreditCardSummary c) {
            int s = 0;
            final freeDays = c.nextDueDate != null ? c.nextDueDate!.difference(todayDate).inDays : 0;
            s += freeDays.clamp(0, 60) * 2;
            if (c.milestoneTargetAmount != null &&
                c.milestoneTargetAmount! > 0 &&
                c.milestoneCurrentSpend < c.milestoneTargetAmount!) {
              s += 40;
            }
            if (c.totalLimit > 0 && (c.usedLimit / c.totalLimit) < 0.30) {
              s += 20;
            }
            return s;
          }
          final cmp = score(b).compareTo(score(a));
          if (cmp != 0) return cmp;
          return b.availableLimit.compareTo(a.availableLimit);
        });

      final buf = StringBuffer('💡 **Recommended for ${targetAmt > 0 ? IndianCurrency.format(targetAmt) : 'your spend'}**\n');
      if (!q.contains('credit card') && eligibleBanks.isNotEmpty) {
        final topBank = eligibleBanks.first;
        buf.writeln('• 🏦 **${topBank.key}** (Available: ${IndianCurrency.format(topBank.value)})');
      }
      if (eligibleCards.isNotEmpty) {
        final topCard = eligibleCards.first;
        final extras = <String>['Available Limit: ${IndianCurrency.format(topCard.availableLimit)}'];
        if (topCard.nextDueDate != null) {
          final freeDays = topCard.nextDueDate!.difference(todayDate).inDays;
          if (freeDays > 0) extras.add('~${freeDays}d interest-free');
        }
        if (topCard.milestoneTargetAmount != null &&
            topCard.milestoneTargetAmount! > 0 &&
            topCard.milestoneCurrentSpend < topCard.milestoneTargetAmount!) {
          final rem = topCard.milestoneTargetAmount! - topCard.milestoneCurrentSpend;
          extras.add('${IndianCurrency.format(rem)} away from milestone');
        }
        buf.writeln('• 💳 **${topCard.cardName}** (${extras.join(', ')})');
      }
      if (eligibleBanks.isEmpty && eligibleCards.isEmpty) {
        buf.writeln('No single bank account or credit card has ${IndianCurrency.format(targetAmt)} available.');
      }
      return FinanceAiResponse(answer: buf.toString().trim());
    }

    // Check Credit Card queries
    if (q.contains('limit') ||
        q.contains('credit card') ||
        q.contains('card') ||
        q.contains('due') ||
        q.contains('bill')) {
      final matchedCards = _matchAccounts(
        q,
        summary.creditCardSummaries.keys.toList(),
      );
      if (matchedCards.isNotEmpty) {
        if (matchedCards.length == 1) {
          final c = summary.creditCardSummaries[matchedCards.first]!;
          final today = DateTime(now.year, now.month, now.day);
          if (q.contains('bill date') || q.contains('billing date') || q.contains('next bill')) {
            if (c.nextBillDate != null) {
              final d = DateTime(c.nextBillDate!.year, c.nextBillDate!.month, c.nextBillDate!.day);
              final days = d.difference(today).inDays;
              final daysText = days == 0 ? 'today' : (days == 1 ? 'in 1 day' : 'in $days days');
              return FinanceAiResponse(
                answer: 'The next bill date for **${c.cardName}** is **${DateFormat('dd MMMM yyyy').format(d)}** ($daysText).',
              );
            }
          }
          if (q.contains('due date') || q.contains('next due')) {
            if (c.nextDueDate != null) {
              final d = DateTime(c.nextDueDate!.year, c.nextDueDate!.month, c.nextDueDate!.day);
              final days = d.difference(today).inDays;
              final daysText = days == 0 ? 'today' : (days == 1 ? 'in 1 day' : 'in $days days');
              return FinanceAiResponse(
                answer: 'The next due date for **${c.cardName}** is **${DateFormat('dd MMMM yyyy').format(d)}** ($daysText).',
              );
            }
          }
        }
        final buf = StringBuffer();
        for (final name in matchedCards) {
          final c = summary.creditCardSummaries[name]!;
          final avail = IndianCurrency.format(c.availableLimit);
          final total = IndianCurrency.format(c.totalLimit);
          final used = IndianCurrency.format(c.usedLimit);
          buf.writeln('💳 **${c.cardName}**');
          buf.writeln('• Available Limit: **$avail**');
          buf.writeln('• Total Limit: $total');
          buf.writeln('• Used / Due: $used');
          if (c.dueDay != null) {
            buf.writeln('• Due Day: ${c.dueDay} of month');
          }
          buf.writeln();
        }
        return FinanceAiResponse(
          answer: buf.toString().trim(),
          followUps: ['Total expenses this month', 'Active EMIs'],
        );
      } else if (q.contains('credit card') || q.contains('card limit')) {
        if (summary.creditCardSummaries.isEmpty) {
          return const FinanceAiResponse(answer: 'No credit cards are configured.');
        }
        final buf = StringBuffer('💳 **Credit Card Limits & Dues**\n');
        for (final c in summary.creditCardSummaries.values) {
          buf.writeln(
            '• **${c.cardName}**: Available **${IndianCurrency.format(c.availableLimit)}** (Used: ${IndianCurrency.format(c.usedLimit)})',
          );
        }
        return FinanceAiResponse(answer: buf.toString().trim());
      }
    }

    // Check Cash Change / Collect Calculation (e.g. "pay 3025, given 8*500 / 8 500 / eight 500 notes, how much to collect")
    if (q.contains('collect') || q.contains('get back') || q.contains('return') || q.contains('change')) {
      String normQ = q;
      const wordNums = <String, String>{
        'one': '1',
        'two': '2',
        'three': '3',
        'four': '4',
        'five': '5',
        'six': '6',
        'seven': '7',
        'eight': '8',
        'nine': '9',
        'ten': '10',
        'eleven': '11',
        'twelve': '12',
        'thirteen': '13',
        'fourteen': '14',
        'fifteen': '15',
        'sixteen': '16',
        'seventeen': '17',
        'eighteen': '18',
        'nineteen': '19',
        'twenty': '20',
      };
      wordNums.forEach((word, digit) {
        normQ = normQ.replaceAll(RegExp('\\b$word\\b'), digit);
      });

      final pairRegex = RegExp(
        r'(\d+)\s*(?:\*|x|×|of|into|times)\s*(\d+)'
        r'|(\d+)\s+(2000|500|200|100|50|20|10|5|2|1)\s*(?:rupee|rupees|rs\.?|₹)?\s*notes?\b'
        r'|(\d+)\s+notes?\s+of\s*(?:₹|rs\.?)?\s*(2000|500|200|100|50|20|10|5|2|1)\b',
      );
      final pairMatches = pairRegex.allMatches(normQ).toList();
      if (pairMatches.isNotEmpty) {
        double givenTotal = 0.0;
        final parts = <String>[];
        for (final m in pairMatches) {
          final cStr = m.group(1) ?? m.group(3) ?? m.group(5);
          final dStr = m.group(2) ?? m.group(4) ?? m.group(6);
          final count = int.tryParse(cStr ?? '') ?? 0;
          final denom = double.tryParse(dStr ?? '') ?? 0.0;
          if (count > 0 && denom > 0) {
            givenTotal += count * denom;
            parts.add('$count × ₹${denom % 1 == 0 ? denom.toInt() : denom}');
          }
        }
        final stripped = normQ.replaceAll(pairRegex, ' ');
        final billMatch = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(stripped);
        if (billMatch != null && givenTotal > 0) {
          final billAmount = double.tryParse(billMatch.group(1)!) ?? 0.0;
          if (billAmount > 0) {
            final diff = givenTotal - billAmount;
            if (diff >= 0) {
              return FinanceAiResponse(
                answer: '💵 **Change to Collect: ₹${IndianCurrency.format(diff)}**\n'
                    '• Bill Amount: ₹${IndianCurrency.format(billAmount)}\n'
                    '• Given: ${parts.join(' + ')} = ₹${IndianCurrency.format(givenTotal)}',
              );
            } else {
              return FinanceAiResponse(
                answer: '⚠️ **Short by ₹${IndianCurrency.format(diff.abs())}**\n'
                    '• Bill Amount: ₹${IndianCurrency.format(billAmount)}\n'
                    '• Given: ${parts.join(' + ')} = ₹${IndianCurrency.format(givenTotal)}',
              );
            }
          }
        }
      }
    }

    // Check Cash Denomination Breakdown for a target amount (e.g. "spend 850 using only cash")
    if ((q.contains('cash') || q.contains('denomination') || q.contains('change')) &&
        (q.contains('only cash') || q.contains('in cash') || q.contains('using cash') || q.contains('spend') || q.contains('pay') || q.contains('give'))) {
      final numMatch = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(q);
      if (numMatch != null) {
        int remaining = (double.tryParse(numMatch.group(1)!) ?? 0.0).round();
        if (remaining > 0) {
          final sortedDenoms = summary.cashDenominations.keys.toList()..sort((a, b) => b.compareTo(a));
          final used = <int, int>{};
          for (final d in sortedDenoms) {
            if (d <= 0) continue;
            final avail = summary.cashDenominations[d] ?? 0;
            if (avail <= 0) continue;
            final take = (remaining ~/ d).clamp(0, avail);
            if (take > 0) {
              used[d] = take;
              remaining -= take * d;
            }
          }
          if (used.isEmpty) {
            return FinanceAiResponse(
              answer: '💵 You don\'t have enough cash denominations available (Total Cash: ${IndianCurrency.format(summary.totalCashInHand)}).',
            );
          }
          final buf = StringBuffer('💵 **Cash Breakdown for ${IndianCurrency.format(double.parse(numMatch.group(1)!))}**\n');
          used.forEach((d, count) {
            buf.writeln('• **$count × ₹$d** (${IndianCurrency.format(d * count)})');
          });
          if (remaining > 0) {
            buf.writeln('\n⚠️ Short by **₹$remaining** (exact change not available).');
          }
          return FinanceAiResponse(answer: buf.toString().trim());
        }
      }
    }

    // Check Cash Denominations (e.g. "how many 500 notes available", "500 రూపాయలు నోట్లు")
    if (q.contains('note') || q.contains('denomination') || q.contains('coin')) {
      final denomMatch = RegExp(r'\b(2000|500|200|100|50|20|10|5|2|1)\b').firstMatch(q);
      if (denomMatch != null) {
        final d = int.parse(denomMatch.group(1)!);
        final count = summary.cashDenominations[d] ?? 0;
        return FinanceAiResponse(
          answer: '💵 **₹$d Notes/Coins**: **$count** available (Value: ${IndianCurrency.format(d * count)})',
        );
      }
      final buf = StringBuffer('💵 **Cash Denominations**\n');
      final sorted = summary.cashDenominations.entries.toList()
        ..sort((a, b) => b.key.compareTo(a.key));
      for (final e in sorted) {
        if (e.value > 0) {
          buf.writeln('• ₹${e.key}: **${e.value}** (${IndianCurrency.format(e.key * e.value)})');
        }
      }
      buf.writeln('\nTotal Cash: **${IndianCurrency.format(summary.totalCashInHand)}**');
      return FinanceAiResponse(answer: buf.toString().trim());
    }

    // Check Investments & Net Worth queries
    if (q.contains('investment') ||
        q.contains('net worth') ||
        q.contains('networth') ||
        q.contains('mutual fund') ||
        q.contains('fixed deposit') ||
        q.contains('interest payout') ||
        q.contains('maturity') ||
        RegExp(r'\b(fd|rd|ppf|nps|sip|stocks)\b').hasMatch(q)) {
      final invTotal = investments.fold<double>(0.0, (s, e) => s + e.effectiveCurrentValue());
      final invInvested = investments.fold<double>(0.0, (s, e) => s + e.totalInvestedAmount());
      final liquidAssets = summary.totalBankBalance + summary.totalCashInHand + summary.totalWalletBalance;
      final netWorth = liquidAssets + invTotal - summary.totalCreditCardUsed;

      if (q.contains('net worth') || q.contains('networth')) {
        return FinanceAiResponse(
          answer: '💎 **Net Worth**: **${IndianCurrency.format(netWorth)}**\n'
              '• Liquid Assets (Banks + Cash + Wallets): ${IndianCurrency.format(liquidAssets)}\n'
              '• Investments: ${IndianCurrency.format(invTotal)}\n'
              '• Credit Card Liabilities: -${IndianCurrency.format(summary.totalCreditCardUsed)}',
        );
      }

      if (investments.isEmpty) {
        return const FinanceAiResponse(
          answer: 'No investments are added yet. Open Account Balances -> Investments tab to track FDs, RDs, Mutual Funds, Stocks, or Gold.',
        );
      }

      final buf = StringBuffer('📈 **Investments (${investments.length})**\n');
      for (final inv in investments) {
        final val = inv.effectiveCurrentValue();
        final gain = val - inv.totalInvestedAmount();
        final payout = inv.payoutAmountPerCycle;
        final nextPayout = inv.nextPayoutDate();
        final payoutNote = (payout != null && nextPayout != null)
            ? ' · Payout ${IndianCurrency.format(payout)} on ${DateFormat('dd MMM').format(nextPayout)}'
            : '';
        buf.writeln('• **${inv.name}** (${inv.type.shortLabel}): **${IndianCurrency.format(val)}** (${gain >= 0 ? "+" : "-"}${IndianCurrency.format(gain.abs())})$payoutNote');
      }
      buf.writeln('\n**Total Value**: **${IndianCurrency.format(invTotal)}** (Invested: ${IndianCurrency.format(invInvested)})');
      buf.writeln('**Overall Net Worth**: **${IndianCurrency.format(netWorth)}**');
      return FinanceAiResponse(answer: buf.toString().trim());
    }

    // Check Monthly Average Balance (MAB) queries
    if (RegExp(r'\bmab\b').hasMatch(q) ||
        q.contains('average balance') ||
        q.contains('minimum balance') ||
        q.contains('min balance') ||
        q.contains('avg balance') ||
        q.contains('minimum avg')) {
      final matchedBanks = _matchAccounts(
        q,
        summary.bankBalances.keys.toList(),
      );
      final targetBanks = matchedBanks.isNotEmpty
          ? matchedBanks
          : summary.bankBalances.keys.toList();

      if (targetBanks.isEmpty) {
        return const FinanceAiResponse(
          answer: 'No bank accounts are configured yet to calculate Monthly Average Balance (MAB).',
        );
      }

      final buf = StringBuffer('📊 **Monthly Average Balance (MAB)**\n');
      final remainingDays = DateTime(now.year, now.month + 1, 0).day - now.day;
      for (final name in targetBanks) {
        final mab = summary.bankMonthlyAverageBalances[name] ?? (summary.bankBalances[name] ?? 0.0);
        final target = bankMabTargets[name] ?? 0.0;
        if (target > 0) {
          final diff = target - mab;
          if (diff <= 0) {
            buf.writeln('• 🏦 **$name**: **${IndianCurrency.format(mab)}** (Target: ${IndianCurrency.format(target)} · MAB Met)');
          } else {
            final reqDaily = LiveAccountBalanceSummary.requiredRemainingDailyBalanceForMab(
              currentMab: mab,
              targetMab: target,
              referenceDate: now,
            );
            final dailyHint = (reqDaily != null && reqDaily > 0 && remainingDays > 0)
                ? ' · Keep ${IndianCurrency.format(reqDaily)}/day (${remainingDays}d left)'
                : '';
            buf.writeln('• 🏦 **$name**: **${IndianCurrency.format(mab)}** (Target: ${IndianCurrency.format(target)} · Short by ${IndianCurrency.format(diff)}$dailyHint)');
          }
        } else {
          buf.writeln('• 🏦 **$name**: **${IndianCurrency.format(mab)}**');
        }
      }
      return FinanceAiResponse(
        answer: buf.toString().trim(),
        followUps: ['All bank balances', 'Total expenses this month'],
      );
    }

    // Check Bank Account / Balance / Available queries
    if (q.contains('available') ||
        q.contains('balance') ||
        q.contains('account') ||
        q.contains('bank') ||
        q.contains('cash') ||
        q.contains('pocket') ||
        q.contains('wallet')) {
      final matchedBanks = _matchAccounts(
        q,
        summary.bankBalances.keys.toList(),
      );
      if (matchedBanks.isNotEmpty) {
        final buf = StringBuffer();
        for (final name in matchedBanks) {
          final bal = summary.bankBalances[name] ?? 0.0;
          final mab = summary.bankMonthlyAverageBalances[name];
          final mabSuffix = mab != null ? ' (MAB: ${IndianCurrency.format(mab)})' : '';
          buf.writeln('🏦 **$name**: **${IndianCurrency.format(bal)}** available$mabSuffix');
        }
        return FinanceAiResponse(
          answer: buf.toString().trim(),
          followUps: ['Total expenses this month', 'Income this month'],
        );
      }

      final matchedWallets = _matchAccounts(
        q,
        [...summary.walletBalances.keys, ...summary.rewardBalances.keys],
      );
      if (matchedWallets.isNotEmpty) {
        final buf = StringBuffer();
        for (final name in matchedWallets) {
          final bal = summary.walletBalances[name] ?? summary.rewardBalances[name] ?? 0.0;
          buf.writeln('👛 **$name**: **${IndianCurrency.format(bal)}**');
        }
        return FinanceAiResponse(answer: buf.toString().trim());
      }

      if (q.contains('cash') || q.contains('pocket')) {
        return FinanceAiResponse(
          answer: '💵 **Cash in Hand**: **${IndianCurrency.format(summary.totalCashInHand)}**',
        );
      }

      if (q.contains('all') || q.contains('total') || q.contains('bank') || q.contains('balance')) {
        final buf = StringBuffer('🏦 **Account Balances**\n');
        for (final entry in summary.bankBalances.entries) {
          buf.writeln('• **${entry.key}**: ${IndianCurrency.format(entry.value)}');
        }
        buf.writeln('• **Cash**: ${IndianCurrency.format(summary.totalCashInHand)}');
        buf.writeln('\n**Total Bank + Cash**: **${IndianCurrency.format(summary.totalBankBalance + summary.totalCashInHand)}**');
        return FinanceAiResponse(answer: buf.toString().trim());
      }
    }

    // Check Upcoming 30 days spends / obligations
    if (q.contains('upcoming') || q.contains('30 days') || q.contains('obligation')) {
      final horizon = now.add(const Duration(days: 30));
      double total = 0.0;
      final buf = StringBuffer('📆 **Upcoming 30 Days Obligations**\n');

      for (final b in summary.dueBills) {
        total += b.remainingDue;
        buf.writeln('• 💳 ${b.cardName} Bill: ${IndianCurrency.format(b.remainingDue)}');
      }
      for (final r in recurrings.where((r) => !r.isPaused && r.flow == 'Withdraw' && !r.nextDueDate.isAfter(horizon))) {
        total += r.totalAmount;
        final label = r.narration.isNotEmpty ? r.narration : r.purpose;
        buf.writeln('• 🔁 $label: ${IndianCurrency.format(r.totalAmount)} (${DateFormat('dd MMM').format(r.nextDueDate)})');
      }
      for (final e in emiPlans.where((e) => e.status == 'ACTIVE')) {
        for (final inst in e.installments.where((i) => !i.isPaid && !i.billingDate.isAfter(horizon))) {
          total += inst.emiAmount;
          buf.writeln('• 📅 ${e.title} EMI: ${IndianCurrency.format(inst.emiAmount)} (${DateFormat('dd MMM').format(inst.billingDate)})');
        }
      }
      buf.writeln('\n**Total Upcoming (30d)**: **${IndianCurrency.format(total)}**');
      return FinanceAiResponse(answer: buf.toString().trim());
    }

    // Check EMIs (prioritize over recurring when 'emi' is mentioned)
    if (q.contains('emi')) {
      final active = emiPlans.where((e) => e.status == 'ACTIVE').toList();
      if (active.isEmpty) {
        return const FinanceAiResponse(answer: 'You have no active EMI plans.');
      }
      final stop = {'how', 'many', 'months', 'should', 'i', 'have', 'to', 'pay', 'for', 'the', 'emi', 'emis', 'active', 'left', 'remaining', 'is', 'my'};
      final kws = q
          .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
          .split(RegExp(r'\s+'))
          .where((w) => w.length >= 2 && !stop.contains(w))
          .toList();
      final matched = kws.isEmpty
          ? active
          : active.where((e) {
              final hay = '${e.title} ${e.account}'.toLowerCase();
              return kws.any((k) => hay.contains(k));
            }).toList();
      if (kws.isNotEmpty && matched.isEmpty) {
        final recMatches = recurrings.where((r) {
          if (r.isPaused) return false;
          final hay = '${r.narration} ${r.purpose}'.toLowerCase();
          return kws.any((k) => hay.contains(k));
        }).toList();
        if (recMatches.isNotEmpty) {
          final buf = StringBuffer('🔁 **Matching Recurring EMIs**\n');
          for (final r in recMatches) {
            final label = r.narration.isNotEmpty ? r.narration : r.purpose;
            buf.writeln('• **$label**: **${IndianCurrency.format(r.totalAmount)}** (${r.frequency}) • Next: ${DateFormat('dd MMM yyyy').format(r.nextDueDate)}');
          }
          return FinanceAiResponse(answer: buf.toString().trim());
        }
      }
      final list = matched.isNotEmpty ? matched : active;
      final buf = StringBuffer(
        matched.isNotEmpty
            ? '📅 **Matching EMIs (${list.length})**\n'
            : '📅 **Active EMIs (${list.length})**\n',
      );
      for (final e in list) {
        final unpaid = e.installments.where((i) => !i.isPaid).toList();
        final nextAmt = unpaid.isNotEmpty ? unpaid.first.emiAmount : 0.0;
        final nextDate = unpaid.isNotEmpty ? DateFormat('dd MMM yyyy').format(unpaid.first.billingDate) : 'N/A';
        final lastDate = unpaid.isNotEmpty ? DateFormat('dd MMMM yyyy').format(unpaid.last.billingDate) : 'N/A';
        if (list.length == 1 && (q.contains('last date') || q.contains('last month') || q.contains('end date'))) {
          return FinanceAiResponse(
            answer: 'The last date for **${e.title}** is **$lastDate**.',
          );
        }
        if (list.length == 1 && (q.contains('how many months') || q.contains('months left'))) {
          return FinanceAiResponse(
            answer: '**${unpaid.length} months left** for **${e.title}** (${IndianCurrency.format(nextAmt)}/mo).',
          );
        }
        buf.writeln('• **${e.title}** (${e.account}): ${IndianCurrency.format(nextAmt)}/mo • **${unpaid.length} months left** (Next: $nextDate • Last: $lastDate)');
      }
      return FinanceAiResponse(answer: buf.toString().trim());
    }

    // Check Loans / Borrowers (prioritize over recurring bills when a borrower name is mentioned)
    final byPerson = <String, double>{};
    for (final e in loanEntries) {
      final name = (e.borrower as String).trim();
      if (name.isEmpty) continue;
      final net = (e.givenAmount as double) - (e.receivedAmount as double);
      byPerson[name] = (byPerson[name] ?? 0.0) + net;
    }
    final matchedPeople = _matchAccounts(q, byPerson.keys.toList());
    if (matchedPeople.isNotEmpty &&
        (q.contains('owe') ||
            q.contains('own') ||
            q.contains('pay') ||
            q.contains('give') ||
            q.contains('get') ||
            q.contains('loan') ||
            q.contains('balance') ||
            q.contains('how much'))) {
      final buf = StringBuffer();
      for (final person in matchedPeople) {
        final net = byPerson[person] ?? 0.0;
        if (net > 0.01) {
          buf.writeln('You don\'t have to pay anything to **$person**. **$person** owes you **${IndianCurrency.format(net)}**.');
        } else if (net < -0.01) {
          buf.writeln('You owe **$person** **${IndianCurrency.format(net.abs())}**.');
        } else {
          buf.writeln('You and **$person** are settled (**₹0.00**).');
        }
      }
      return FinanceAiResponse(answer: buf.toString().trim());
    }
    if (q.contains('owe') || q.contains('own') || q.contains('loan') || q.contains('lent') || q.contains('borrow')) {
      final totalReceivable = byPerson.values.where((v) => v > 0).fold<double>(0.0, (s, v) => s + v);
      return FinanceAiResponse(
        answer: '🤝 **Total Loan Receivable**: **${IndianCurrency.format(totalReceivable)}**',
      );
    }

    // Check Recurring / LIC / specific upcoming bill by keyword (e.g. "how much do i have to pay for lic in next month")
    if (!q.contains('emi') && (q.contains('pay') || q.contains('next month') || q.contains('recurring') || q.contains('subscription'))) {
      final stop = {'how', 'much', 'do', 'i', 'have', 'to', 'pay', 'for', 'in', 'next', 'month', 'this', 'the', 'is', 'on'};
      final kws = q
          .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
          .split(RegExp(r'\s+'))
          .where((w) => w.length >= 2 && !stop.contains(w))
          .toList();
      if (kws.isNotEmpty) {
        final recMatches = recurrings.where((r) {
          if (r.isPaused) return false;
          final hay = '${r.narration} ${r.purpose}'.toLowerCase();
          return kws.any((k) => hay.contains(k));
        }).toList();
        if (recMatches.isNotEmpty) {
          final buf = StringBuffer('🔁 **Matching Recurring Bills**\n');
          for (final r in recMatches) {
            final label = r.narration.isNotEmpty ? r.narration : r.purpose;
            buf.writeln('• **$label**: **${IndianCurrency.format(r.totalAmount)}** (${r.frequency}) • Next: ${DateFormat('dd MMM yyyy').format(r.nextDueDate)}');
          }
          return FinanceAiResponse(answer: buf.toString().trim());
        }
      }
    }

    // Check Expenses / Spending
    if (q.contains('expense') ||
        q.contains('expence') ||
        q.contains('spent') ||
        q.contains('spend') ||
        q.contains('spending') ||
        q.contains('outflow')) {
      final filtered = monthlyTxs.where((tx) {
        if (tx.flow != 'Withdraw') return false;
        return !tx.date.isBefore(range.start) && !tx.date.isAfter(range.end);
      }).toList();

      final total = filtered.fold<double>(0.0, (s, tx) => s + tx.totalAmount);
      final byPurpose = <String, double>{};
      for (final tx in filtered) {
        final p = tx.purpose.isNotEmpty ? tx.purpose : 'Other';
        byPurpose[p] = (byPurpose[p] ?? 0.0) + tx.totalAmount;
      }
      final topPurposes = byPurpose.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));

      final buf = StringBuffer();
      buf.writeln('📉 **Expenses (${range.label})**: **${IndianCurrency.format(total)}** (${filtered.length} transactions)');
      if (topPurposes.isNotEmpty) {
        buf.writeln('\nTop categories:');
        for (final e in topPurposes.take(5)) {
          buf.writeln('• ${e.key}: ${IndianCurrency.format(e.value)}');
        }
      }
      return FinanceAiResponse(
        answer: buf.toString().trim(),
        followUps: ['Income ${range.label.toLowerCase()}', 'Active EMIs'],
      );
    }

    // Check Income / Inflow / Salary
    if (q.contains('income') ||
        q.contains('earned') ||
        q.contains('inflow') ||
        q.contains('salary')) {
      final filtered = monthlyTxs.where((tx) {
        if (tx.flow != 'Deposit') return false;
        return !tx.date.isBefore(range.start) && !tx.date.isAfter(range.end);
      }).toList();

      final total = filtered.fold<double>(0.0, (s, tx) => s + tx.totalAmount);
      return FinanceAiResponse(
        answer: '📈 **Income (${range.label})**: **${IndianCurrency.format(total)}** (${filtered.length} transactions)',
        followUps: ['Total expenses ${range.label.toLowerCase()}', 'Net savings ${range.label.toLowerCase()}'],
      );
    }

    // Check Savings / Net
    if (q.contains('saving') || q.contains('net')) {
      final filtered = monthlyTxs.where((tx) {
        return !tx.date.isBefore(range.start) && !tx.date.isAfter(range.end);
      }).toList();
      double income = 0.0;
      double expense = 0.0;
      for (final tx in filtered) {
        if (tx.flow == 'Deposit') income += tx.totalAmount;
        if (tx.flow == 'Withdraw') expense += tx.totalAmount;
      }
      final net = income - expense;
      return FinanceAiResponse(
        answer: '📊 **Net Cashflow (${range.label})**: **${IndianCurrency.format(net)}**\n'
            '• Income: ${IndianCurrency.format(income)}\n'
            '• Expenses: ${IndianCurrency.format(expense)}',
      );
    }

    // Check EMIs
    if (q.contains('emi')) {
      final active = emiPlans.where((e) => e.status == 'ACTIVE').toList();
      if (active.isEmpty) {
        return const FinanceAiResponse(answer: 'You have no active EMI plans.');
      }
      final buf = StringBuffer('📅 **Active EMIs (${active.length})**\n');
      for (final e in active) {
        final unpaid = e.installments.where((i) => !i.isPaid).toList();
        final nextAmt = unpaid.isNotEmpty ? unpaid.first.emiAmount : 0.0;
        buf.writeln('• **${e.title}** (${e.account}): ${IndianCurrency.format(nextAmt)}/mo • ${unpaid.length} left');
      }
      return FinanceAiResponse(answer: buf.toString().trim());
    }

    // Check Recurring
    if (q.contains('recurring') || q.contains('subscription')) {
      final active = recurrings.where((r) => !r.isPaused).toList();
      if (active.isEmpty) {
        return const FinanceAiResponse(answer: 'No active recurring transactions found.');
      }
      final buf = StringBuffer('🔁 **Active Recurring (${active.length})**\n');
      for (final r in active.take(6)) {
        final label = r.narration.isNotEmpty ? r.narration : r.purpose;
        buf.writeln('• **$label**: ${IndianCurrency.format(r.totalAmount)} (${r.frequency}) • Next: ${DateFormat('dd MMM').format(r.nextDueDate)}');
      }
      return FinanceAiResponse(answer: buf.toString().trim());
    }

    // Check Category / Merchant / Purpose / SpentFor queries (e.g. "how much on food", "spent for mother")
    if (q.contains('how much') || q.contains('total') || q.contains('spent') || q.contains('paid')) {
      final stop = {
        'how', 'much', 'did', 'do', 'does', 'i', 'me', 'my', 'spend', 'spent', 'pay', 'paid',
        'owe', 'own', 'on', 'at', 'for', 'in', 'to', 'the', 'this', 'last', 'month', 'year',
        'week', 'today', 'yesterday', 'total', 'was', 'is', 'are',
        'january', 'jan', 'february', 'feb', 'march', 'mar', 'april', 'apr', 'may', 'june', 'jun',
        'july', 'jul', 'august', 'aug', 'september', 'sep', 'sept', 'october', 'oct', 'november', 'nov',
        'december', 'dec',
      };
      final keywords = q
          .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
          .split(RegExp(r'\s+'))
          .where((w) => w.length >= 2 && !stop.contains(w) && !RegExp(r'^20\d{2}$').hasMatch(w))
          .toList();
      if (keywords.isNotEmpty) {
        final matches = allTxs.where((tx) {
          if (tx.date.isBefore(range.start) || tx.date.isAfter(range.end)) return false;
          final hay = '${tx.narration} ${tx.purpose} ${tx.spentFor}'.toLowerCase();
          return keywords.any((k) => hay.contains(k));
        }).toList();
        if (matches.isNotEmpty) {
          final total = matches.fold<double>(0.0, (s, t) => s + t.totalAmount);
          final buf = StringBuffer();
          buf.writeln('🔍 **Matches for "${keywords.join(' ')}" (${range.label})**: **${IndianCurrency.format(total)}** (${matches.length} logs)');
          for (final t in matches.take(5)) {
            buf.writeln('• ${DateFormat('dd MMM').format(t.date)}: ${t.narration} — ${IndianCurrency.format(t.totalAmount)}');
          }
          return FinanceAiResponse(answer: buf.toString().trim());
        }
      }
    }

    // Check Jars
    if (q.contains('jar') && !q.contains('how to') && !q.contains('what is')) {
      final activeJars = jars.cast<JarDefinition>().where((j) => !j.isArchived).toList();
      if (activeJars.isEmpty) {
        return const FinanceAiResponse(answer: 'No Jars are configured yet.');
      }
      final summaries = LiveJarSummary.calculateAll(jars: activeJars, transactions: allTxs);
      final matched = _matchAccounts(q, summaries.map((s) => s.jar.name).toList());
      final list = matched.isNotEmpty
          ? summaries.where((s) => matched.contains(s.jar.name)).toList()
          : summaries;
      final buf = StringBuffer('🏺 **Jars (${list.length})**\n');
      for (final s in list) {
        final targetText = s.jar.targetAmount != null ? ' (Target: ${IndianCurrency.format(s.jar.targetAmount!)})' : '';
        buf.writeln('• **${s.jar.name}**: **${IndianCurrency.format(s.currentBalance)}**$targetText');
      }
      return FinanceAiResponse(answer: buf.toString().trim());
    }

    // Check App Help / How-To questions
    if (q.contains('passbook') || q.contains('personal transaction') || q.contains('sync') || q.contains('backup') || q.contains('jar') || q.contains('split')) {
      return const FinanceAiResponse(
        answer: 'ℹ️ **DhanPusthak Quick Guide**\n'
            '• **Passbook vs Personal Transactions**: Passbook shows all logs including transfers & 100% splits; Personal Transactions shows only your personal income/expenses.\n'
            '• **SMS Auto-Fill**: Tap SMS on the Smart Entry screen to auto-fill bank/card SMS.\n'
            '• **EMIs & Recurring**: Manage card EMIs and recurring bills from the Hub/EMI Manager.\n'
            '• **Google Sheets Sync**: Connect your Google account in the top-left profile menu to sync Full Statement, Monthly Transaction, and Loan sheets.',
      );
    }

    return null;
  }

  String _localizeToTelugu(String text) {
    var out = text;
    const map = {
      'Expenses': 'ఖర్చులు',
      'Income': 'ఆదాయం',
      'transactions': 'లావాదేవీలు',
      'Top categories:': 'ప్రధాన విభాగాలు:',
      'Available Limit:': 'అందుబాటులో ఉన్న లిమిట్:',
      'Total Limit:': 'మొత్తం లిమిట్:',
      'Used / Due:': 'వాడినది / బకాయి:',
      'Due Day:': 'డ్యూ తేదీ:',
      'of month': 'వ తేదీ',
      'available': 'అందుబాటులో ఉంది',
      'Cash in Hand': 'చేతిలో నగదు',
      'Notes/Coins': 'నోట్లు/నాణేలు',
      'Value:': 'విలువ:',
      'Recommended for': 'సూచించినది:',
      'Active EMIs': 'యాక్టివ్ ఈఎంఐలు',
      'months left': 'నెలలు మిగిలి ఉన్నాయి',
      'The last date for': 'చివరి తేదీ',
      'is': ':',
      'Total Loan Receivable': 'మొత్తం రావాల్సిన అప్పు',
      'You don\'t have to pay anything to': 'మీరు ఎటువంటి డబ్బు చెల్లించాల్సిన అవసరం లేదు:',
      'owes you': 'మీకు ఇవ్వాల్సినది',
      'You owe': 'మీరు ఇవ్వాల్సినది',
      'are settled': 'సెటిల్ అయింది',
      'Upcoming 30 Days Obligations': 'రాబోయే 30 రోజుల ఖర్చులు',
      'Total Upcoming (30d)': 'మొత్తం రాబోయే ఖర్చు (30 రోజులు)',
      'Monthly Average Balance (MAB)': 'నెలవారీ సగటు బ్యాలెన్స్ (MAB)',
      'Target:': 'లక్ష్యం:',
      'Short by': 'తక్కువ:',
      'MAB Met': 'MAB పూర్తయింది',
    };
    map.forEach((en, te) {
      out = out.replaceAll(en, te);
    });
    return out;
  }

  String _normalizeTeluguQuery(String input) {
    var q = input;
    // Fix speech-to-text number quirks: "3:52" -> "352", "30052" -> "352"
    q = q.replaceAllMapped(RegExp(r'\b(\d{1,2}):(\d{2})\b'), (m) => '${m[1]}${m[2]}');
    q = q.replaceAllMapped(RegExp(r'\b([1-9])00(\d{2})\b'), (m) => '${m[1]}${m[2]}');
    const replacements = {
      'ఏ అకౌంట్': 'which account',
      'ఏ కార్డు': 'which credit card',
      'వాడమంటావు': 'should i use',
      'వాడాలి': 'should i use',
      'ఖర్చు': 'spend expense',
      'ఖర్చులు': 'expenses',
      'ఆదాయం': 'income',
      'జీతం': 'salary',
      'పొదుపు': 'savings',
      'ఎస్బిఐ': 'sbi',
      'హెచ్డిఎఫ్సి': 'hdfc',
      'కోటక్': 'kotak',
      'యాక్సిస్': 'axis',
      'ఐసిఐసిఐ': 'icici',
      'అకౌంట్లో': 'account',
      'అకౌంట్': 'account',
      'ఎకౌంటు': 'account',
      'ఖాతా': 'account',
      'బ్యాంకు': 'bank',
      'క్రెడిట్ కార్డ్': 'credit card',
      'కార్డు': 'card',
      'లిమిట్': 'limit',
      'బిల్లు': 'bill',
      'బ్యాలెన్స్': 'balance',
      'సగటు': 'average',
      'కనీస': 'minimum',
      'ఎంఏబి': 'mab',
      'డబ్బులు': 'amount',
      'డబ్బు': 'amount',
      'నగదు': 'cash',
      'నోట్లు': 'notes',
      'ఈఎంఐ': 'emi',
      'అప్పు': 'loan owe',
      'రుణం': 'loan',
      'ఇవ్వాలి': 'pay owe',
      'కట్టాలి': 'pay',
      'రావాలి': 'owe me',
      'ఎంత': 'how much',
      'ఎన్ని నెలలు': 'how many months',
      'చివరి తేదీ': 'last date',
      'తర్వాతి బిల్లు': 'next bill date',
      'నిన్న': 'yesterday',
      'ఈరోజు': 'today',
      'ఈ నెల': 'this month',
      'గత నెల': 'last month',
      'వచ్చే నెల': 'next month',
      'ఈ సంవత్సరం': 'this year',
      'వచ్చే 30 రోజులు': 'upcoming 30 days',
      'ఐదు వేల': '5000',
      'పది వేల': '10000',
      'రెండు వేల': '2000',
      'మూడు వేల': '3000',
      'నాలుగు వేల': '4000',
      'వెయ్యి': '1000',
      'రెండు': '2',
      'మూడు': '3',
      'నాలుగు': '4',
      'ఐదు': '5',
      'ఆరు': '6',
      'ఏడు': '7',
      'ఎనిమిది': '8',
      'తొమ్మిది': '9',
      'పది': '10',
      'లక్షలు': 'lakhs',
      'లక్షల': 'lakh',
      'లక్ష': 'lakh',
      'కోటి': 'crore',
      'వేల': 'thousand',
    };
    replacements.forEach((te, en) {
      q = q.replaceAll(te, ' $en ');
    });
    return q;
  }

  List<String> _matchAccounts(String query, List<String> names) {
    final q = query.toLowerCase();
    final stopWords = {'my', 'the', 'in', 'of', 'for', 'account', 'bank', 'card', 'credit', 'limit', 'current', 'available', 'balance', 'amount', 'how', 'much', 'is', 'what'};
    final qTokens = q
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty && !stopWords.contains(t))
        .toList();

    final exactMatches = <String>[];
    final tokenMatches = <String>[];
    for (final name in names) {
      final lower = name.toLowerCase();
      if (q.contains(lower)) {
        exactMatches.add(name);
        continue;
      }
      final nameTokens = lower.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
      if (qTokens.isNotEmpty && nameTokens.any((nt) => qTokens.contains(nt))) {
        tokenMatches.add(name);
      }
    }
    return exactMatches.isNotEmpty ? exactMatches : tokenMatches;
  }

  _DateRange _extractDateRange(String q, DateTime now) {
    if (q.contains('yesterday')) {
      final y = now.subtract(const Duration(days: 1));
      return _DateRange(
        start: DateTime(y.year, y.month, y.day),
        end: DateTime(y.year, y.month, y.day, 23, 59, 59),
        label: 'Yesterday (${DateFormat('dd MMM').format(y)})',
      );
    }
    if (q.contains('today')) {
      return _DateRange(
        start: DateTime(now.year, now.month, now.day),
        end: DateTime(now.year, now.month, now.day, 23, 59, 59),
        label: 'Today',
      );
    }
    if (q.contains('this week') || q.contains('week')) {
      final startOfWeek = DateTime(now.year, now.month, now.day)
          .subtract(Duration(days: now.weekday - 1));
      return _DateRange(
        start: startOfWeek,
        end: DateTime(now.year, now.month, now.day, 23, 59, 59),
        label: 'This Week',
      );
    }
    if (q.contains('next month')) {
      final next = DateTime(now.year, now.month + 1, 1);
      final end = DateTime(now.year, now.month + 2, 0, 23, 59, 59);
      return _DateRange(
        start: next,
        end: end,
        label: DateFormat('MMM yyyy').format(next),
      );
    }
    if (q.contains('last month')) {
      final prev = DateTime(now.year, now.month - 1, 1);
      final end = DateTime(now.year, now.month, 0, 23, 59, 59);
      return _DateRange(
        start: prev,
        end: end,
        label: DateFormat('MMM yyyy').format(prev),
      );
    }

    // Explicit month name (e.g. "nov 2026", "november", "oct")
    const months = {
      'january': 1, 'jan': 1,
      'february': 2, 'feb': 2,
      'march': 3, 'mar': 3,
      'april': 4, 'apr': 4,
      'may': 5,
      'june': 6, 'jun': 6,
      'july': 7, 'jul': 7,
      'august': 8, 'aug': 8,
      'september': 9, 'sep': 9, 'sept': 9,
      'october': 10, 'oct': 10,
      'november': 11, 'nov': 11,
      'december': 12, 'dec': 12,
    };
    final words = q.replaceAll(RegExp(r'[^a-z0-9\s]'), ' ').split(RegExp(r'\s+'));
    int? matchedMonth;
    for (final w in words) {
      if (months.containsKey(w)) {
        matchedMonth = months[w];
        break;
      }
    }
    if (matchedMonth != null) {
      final yearMatch = RegExp(r'\b(20\d{2})\b').firstMatch(q);
      final year = yearMatch != null ? int.parse(yearMatch.group(1)!) : now.year;
      final start = DateTime(year, matchedMonth, 1);
      final end = DateTime(year, matchedMonth + 1, 0, 23, 59, 59);
      return _DateRange(
        start: start,
        end: end,
        label: DateFormat('MMM yyyy').format(start),
      );
    }
    if (q.contains('this year') || q.contains('year')) {
      return _DateRange(
        start: DateTime(now.year, 1, 1),
        end: DateTime(now.year, 12, 31, 23, 59, 59),
        label: '${now.year}',
      );
    }
    return _DateRange(
      start: DateTime(now.year, now.month, 1),
      end: DateTime(now.year, now.month + 1, 0, 23, 59, 59),
      label: DateFormat('MMM yyyy').format(now),
    );
  }

  Future<String?> _askGrok({
    required String apiKey,
    required String query,
    required LiveAccountBalanceSummary summary,
    required List<FinanceTransaction> monthlyTxs,
    required List<EmiPlan> emiPlans,
    required List<RecurringTransaction> recurrings,
    Map<String, double> bankMabTargets = const {},
    List<InvestmentEntry> investments = const [],
  }) async {
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);
    final thisMonthTxs = monthlyTxs.where((t) => !t.date.isBefore(monthStart)).toList();

    final invTotal = investments.fold<double>(0.0, (s, e) => s + e.effectiveCurrentValue());
    final netWorth = summary.totalBankBalance + summary.totalCashInHand + summary.totalWalletBalance + invTotal - summary.totalCreditCardUsed;

    final contextData = {
      'date': DateFormat('yyyy-MM-dd').format(now),
      'banks': summary.bankBalances,
      'bankMab': summary.bankBalances.keys.fold<Map<String, dynamic>>({}, (m, acc) {
        m[acc] = {
          'currentMab': summary.bankMonthlyAverageBalances[acc] ?? summary.bankBalances[acc],
          if ((bankMabTargets[acc] ?? 0) > 0) 'targetMab': bankMabTargets[acc],
        };
        return m;
      }),
      'investments': investments.map((e) => e.toJson()).toList(),
      'totalInvestments': invTotal,
      'netWorth': netWorth,
      'cash': summary.totalCashInHand,
      'creditCards': summary.creditCardSummaries.values.map((c) => {
        'name': c.cardName,
        'used': c.usedLimit,
        'limit': c.totalLimit,
        'availableLimit': c.availableLimit,
      }).toList(),
      'thisMonthIncome': thisMonthTxs.where((t) => t.flow == 'Deposit').fold<double>(0, (s, t) => s + t.totalAmount),
      'thisMonthExpenses': thisMonthTxs.where((t) => t.flow == 'Withdraw').fold<double>(0, (s, t) => s + t.totalAmount),
      'activeEmis': emiPlans.where((e) => e.status == 'ACTIVE').map((e) => {'title': e.title, 'account': e.account}).toList(),
      'activeRecurringCount': recurrings.where((r) => !r.isPaused).length,
      'recentTransactions': monthlyTxs.take(35).map((t) => {
        'date': DateFormat('yyyy-MM-dd').format(t.date),
        'flow': t.flow,
        'amount': t.totalAmount,
        'purpose': t.purpose,
        'narration': t.narration,
      }).toList(),
    };

    final uri = Uri.parse('https://api.groq.com/openai/v1/chat/completions');
    final resp = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $apiKey',
      },
      body: jsonEncode({
        'model': 'qwen/qwen3-32b',
        'messages': [
          {
            'role': 'system',
            'content': 'You are DhanPusthak AI, a concise personal finance assistant. '
                'Use INR (₹) formatting. Reply in Telugu if the user asks in Telugu. '
                'Answer based ONLY on this live financial summary:\n${jsonEncode(contextData)}',
          },
          {'role': 'user', 'content': query},
        ],
      }),
    );

    if (resp.statusCode != 200) {
      throw Exception('HTTP ${resp.statusCode}');
    }
    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    final choices = decoded['choices'] as List<dynamic>?;
    if (choices == null || choices.isEmpty) return null;
    final msg = choices[0]['message'] as Map<String, dynamic>?;
    return msg?['content']?.toString().trim();
  }

  Future<String?> _askGemini({
    required String apiKey,
    required String query,
    required LiveAccountBalanceSummary summary,
    required List<FinanceTransaction> monthlyTxs,
    required List<EmiPlan> emiPlans,
    required List<RecurringTransaction> recurrings,
    Map<String, double> bankMabTargets = const {},
    List<InvestmentEntry> investments = const [],
  }) async {
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);
    final thisMonthTxs = monthlyTxs.where((t) => !t.date.isBefore(monthStart)).toList();

    final invTotal = investments.fold<double>(0.0, (s, e) => s + e.effectiveCurrentValue());
    final netWorth = summary.totalBankBalance + summary.totalCashInHand + summary.totalWalletBalance + invTotal - summary.totalCreditCardUsed;

    final contextData = {
      'date': DateFormat('yyyy-MM-dd').format(now),
      'banks': summary.bankBalances,
      'bankMab': summary.bankBalances.keys.fold<Map<String, dynamic>>({}, (m, acc) {
        m[acc] = {
          'currentMab': summary.bankMonthlyAverageBalances[acc] ?? summary.bankBalances[acc],
          if ((bankMabTargets[acc] ?? 0) > 0) 'targetMab': bankMabTargets[acc],
        };
        return m;
      }),
      'investments': investments.map((e) => e.toJson()).toList(),
      'totalInvestments': invTotal,
      'netWorth': netWorth,
      'cash': summary.totalCashInHand,
      'creditCards': summary.creditCardSummaries.values.map((c) => {
        'name': c.cardName,
        'used': c.usedLimit,
        'limit': c.totalLimit,
        'availableLimit': c.availableLimit,
      }).toList(),
      'thisMonthIncome': thisMonthTxs.where((t) => t.flow == 'Deposit').fold<double>(0, (s, t) => s + t.totalAmount),
      'thisMonthExpenses': thisMonthTxs.where((t) => t.flow == 'Withdraw').fold<double>(0, (s, t) => s + t.totalAmount),
      'activeEmis': emiPlans.where((e) => e.status == 'ACTIVE').map((e) => {'title': e.title, 'account': e.account}).toList(),
      'activeRecurringCount': recurrings.where((r) => !r.isPaused).length,
      'recentTransactions': monthlyTxs.take(35).map((t) => {
        'date': DateFormat('yyyy-MM-dd').format(t.date),
        'flow': t.flow,
        'amount': t.totalAmount,
        'purpose': t.purpose,
        'narration': t.narration,
      }).toList(),
    };

    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=$apiKey',
    );
    final resp = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'contents': [
          {
            'parts': [
              {
                'text': 'You are DhanPusthak AI, a concise personal finance assistant. '
                    'Use INR (₹) formatting. Reply in Telugu if the user asks in Telugu. Answer based ONLY on this live financial summary:\n'
                    '${jsonEncode(contextData)}\n\nUser question: $query',
              }
            ]
          }
        ],
      }),
    );

    if (resp.statusCode != 200) {
      throw Exception('HTTP ${resp.statusCode}');
    }
    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    final candidates = decoded['candidates'] as List<dynamic>?;
    if (candidates == null || candidates.isEmpty) return null;
    final content = candidates[0]['content'] as Map<String, dynamic>?;
    final parts = content?['parts'] as List<dynamic>?;
    if (parts == null || parts.isEmpty) return null;
    return parts[0]['text']?.toString().trim();
  }
}

class _DateRange {
  final DateTime start;
  final DateTime end;
  final String label;
  const _DateRange({required this.start, required this.end, required this.label});
}
