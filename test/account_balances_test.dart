import 'package:flutter_test/flutter_test.dart';
import 'package:daily_finance_app/models/account_balance_model.dart';
import 'package:daily_finance_app/models/investment_model.dart';
import 'package:daily_finance_app/models/portfolio_model.dart';
import 'package:daily_finance_app/models/sip_swp_model.dart';
import 'package:daily_finance_app/models/transaction_model.dart';
import 'package:daily_finance_app/services/email_alert_service.dart';
import 'package:daily_finance_app/services/finance_ai_service.dart';
import 'package:daily_finance_app/services/market_price_service.dart';
import 'package:daily_finance_app/utils/currency_formatter.dart';

void main() {
  group('AccountBalanceConfig and Live Calculation Tests', () {
    test('Calculates live balances, CC limits, and cash denominations accurately', () {
      final baselineDate = DateTime(2026, 11, 23);

      final config = AccountBalanceConfig(
        setupDate: baselineDate,
        isConfigured: true,
        bankOpeningBalances: {
          'HDFC Bank A/c': 50000.0,
          'SBI Savings A/c': 20000.0,
        },
        creditCardLimits: {
          'HDFC Regalia Card': const CreditCardLimit(totalLimit: 150000.0, initialUsedAmount: 30000.0),
        },
        cashOpeningDenominations: {
          500: 10, // 5000
          200: 5,  // 1000
          100: 10, // 1000
          50: 0,
          20: 0,
          10: 0,
          5: 0,
          2: 0,
          1: 0,
        },
      );

      expect(config.totalCashInHand, 7000.0);
      expect(config.creditCardLimits['HDFC Regalia Card']!.initialAvailableLimit, 120000.0);

      final categories = {
        'Bank Accounts': ['HDFC Bank A/c', 'SBI Savings A/c'],
        'Credit Cards': ['HDFC Regalia Card'],
      };

      // Transaction 1: Expense from HDFC Bank A/c (Withdraw ₹5,000)
      final tx1 = FinanceTransaction(
        id: 'tx_1',
        date: DateTime(2026, 11, 23, 10, 0),
        referenceId: '261123-0001',
        narration: 'Grocery shopping',
        flow: 'Withdraw',
        invoice: 'INV-1',
        purpose: 'Food & Groceries',
        spentFor: 'Self',
        breakdowns: [
          PaymentBreakdown(
            paymentType: 'UPI',
            account: 'HDFC Bank A/c',
            amount: 5000.0,
          ),
        ],
        totalAmount: 5000.0,
      );

      // Transaction 2: Expense on Credit Card (Withdraw ₹10,000)
      final tx2 = FinanceTransaction(
        id: 'tx_2',
        date: DateTime(2026, 11, 23, 12, 0),
        referenceId: '261123-0002',
        narration: 'Flight tickets',
        flow: 'Withdraw',
        invoice: 'INV-2',
        purpose: 'Travel',
        spentFor: 'Self',
        breakdowns: [
          PaymentBreakdown(
            paymentType: 'Credit',
            account: 'HDFC Regalia Card',
            amount: 10000.0,
          ),
        ],
        totalAmount: 10000.0,
      );

      // Transaction 3: Self Transfer (Pay credit card bill: HDFC Bank -> HDFC Regalia Card ₹15,000)
      final tx3 = FinanceTransaction(
        id: 'tx_3',
        date: DateTime(2026, 11, 23, 14, 0),
        referenceId: '261123-0003',
        narration: 'Cleared card bill',
        flow: 'Transfer',
        invoice: 'INV-3',
        purpose: 'Self Transfer',
        spentFor: 'Self',
        isSelfTransfer: true,
        breakdowns: [
          PaymentBreakdown(
            paymentType: 'Net',
            account: 'HDFC Bank A/c',
            amount: 15000.0,
          ),
        ],
        toBreakdowns: [
          PaymentBreakdown(
            paymentType: 'Credit',
            account: 'HDFC Regalia Card',
            amount: 15000.0,
          ),
        ],
        totalAmount: 15000.0,
      );

      // Transaction 4: Cash Expense (Spent 2 x ₹500 = ₹1,000)
      final tx4 = FinanceTransaction(
        id: 'tx_4',
        date: DateTime(2026, 11, 23, 16, 0),
        referenceId: '261123-0004',
        narration: 'Snacks & Tea',
        flow: 'Withdraw',
        invoice: 'INV-4',
        purpose: 'Food',
        spentFor: 'Self',
        breakdowns: [
          PaymentBreakdown(
            paymentType: 'Cash',
            amount: 1000.0,
            denominations: {
              500: 2,
              200: 0,
              100: 0,
              50: 0,
              20: 0,
              10: 0,
              5: 0,
              2: 0,
              1: 0,
            },
          ),
        ],
        totalAmount: 1000.0,
      );

      final summary = LiveAccountBalanceSummary.calculate(
        config: config,
        transactions: [tx1, tx2, tx3, tx4],
        categories: categories,
      );

      // Bank Balance:
      // Opening HDFC: 50,000 - 5,000 (tx1) - 15,000 (tx3 bill pay) = 30,000
      expect(summary.bankBalances['HDFC Bank A/c'], 30000.0);
      expect(summary.bankBalances['SBI Savings A/c'], 20000.0);

      // Running Balances Map:
      // After tx1: HDFC Bank was 45,000
      expect(summary.txRunningBalances['tx_1']!['HDFC Bank A/c'], 45000.0);
      // After tx3: HDFC Bank was 30,000
      expect(summary.txRunningBalances['tx_3']!['HDFC Bank A/c'], 30000.0);

      // Credit Card:
      // Total: 150,000
      // Initial used: 30,000 + 10,000 (tx2) - 15,000 (tx3 bill pay) = 25,000
      // Available: 150,000 - 25,000 = 125,000
      final ccSummary = summary.creditCardSummaries['HDFC Regalia Card']!;
      expect(ccSummary.totalLimit, 150000.0);
      expect(ccSummary.usedLimit, 25000.0);
      expect(ccSummary.availableLimit, 125000.0);

      // Cash:
      // Opening: 10 x 500, spent 2 -> 8 remaining
      expect(summary.cashDenominations[500], 8);
      expect(summary.cashDenominations[200], 5);
      expect(summary.cashDenominations[100], 10);
      // Total cash remaining: 7000 - 1000 = 6000
      expect(summary.totalCashInHand, 6000.0);
    });

    test('Shared credit limit groups and bill due notifications calculate accurately', () {
      final today = DateTime(2026, 11, 23);

      final config = AccountBalanceConfig(
        setupDate: DateTime(2026, 11, 1),
        isConfigured: true,
        bankOpeningBalances: {'HDFC Bank A/c': 100000.0},
        creditCardLimits: {
          'Axis Flipkart': const CreditCardLimit(
            totalLimit: 150000.0,
            initialUsedAmount: 20000.0,
            sharedGroupName: 'Axis Group',
            groupTotalLimit: 150000.0,
            billDay: 15,
            dueDay: 5,
            statementBilledAmount: 20000.0,
          ),
          'Axis MyZone': const CreditCardLimit(
            totalLimit: 150000.0,
            initialUsedAmount: 10000.0,
            sharedGroupName: 'Axis Group',
            groupTotalLimit: 150000.0,
            billDay: 18,
            dueDay: 8,
          ),
        },
      );

      final categories = {
        'Bank Accounts': ['HDFC Bank A/c'],
        'Credit Cards': ['Axis Flipkart', 'Axis MyZone'],
      };

      // 1. Without payments:
      // Axis Flipkart bill generated on Nov 15th, due on Dec 5th.
      // Billed amount: 20,000.
      var summary = LiveAccountBalanceSummary.calculate(
        config: config,
        transactions: [],
        categories: categories,
        referenceDate: today,
      );

      expect(summary.creditCardSummaries['Axis Flipkart']!.isShared, true);
      expect(summary.creditCardSummaries['Axis Flipkart']!.groupTotalLimit, 150000.0);
      // Shared used: 20,000 + 10,000 = 30,000.
      // Available in group: 150,000 - 30,000 = 120,000.
      expect(summary.creditCardSummaries['Axis Flipkart']!.availableLimit, 120000.0);
      expect(summary.creditCardSummaries['Axis MyZone']!.availableLimit, 120000.0);

      // Check due bills
      expect(summary.dueBills.length, 2);
      final flipkartDue = summary.dueBills.firstWhere((b) => b.cardName == 'Axis Flipkart');
      expect(flipkartDue.billedAmount, 20000.0);
      expect(flipkartDue.paidAmount, 0.0);
      expect(flipkartDue.remainingDue, 20000.0);
      expect(flipkartDue.dueDate.month, 12);
      expect(flipkartDue.dueDate.day, 5);

      // 2. Partial Payment via Self Transfer (₹8,000 paid to Axis Flipkart with narration "Cleared card bill")
      final txPayPartial = FinanceTransaction(
        id: 'tx_pay_1',
        date: DateTime(2026, 11, 20),
        referenceId: '261120-0001',
        narration: 'Cleared card bill',
        flow: 'Transfer',
        invoice: '',
        purpose: 'Self Transfer',
        spentFor: 'Self',
        isSelfTransfer: true,
        breakdowns: [
          PaymentBreakdown(paymentType: 'Net', account: 'HDFC Bank A/c', amount: 8000.0),
        ],
        toBreakdowns: [
          PaymentBreakdown(paymentType: 'Credit', account: 'Axis Flipkart', amount: 8000.0),
        ],
        totalAmount: 8000.0,
      );

      summary = LiveAccountBalanceSummary.calculate(
        config: config,
        transactions: [txPayPartial],
        categories: categories,
        referenceDate: today,
      );

      final flipkartDuePartial = summary.dueBills.firstWhere((b) => b.cardName == 'Axis Flipkart');
      expect(flipkartDuePartial.paidAmount, 8000.0);
      expect(flipkartDuePartial.remainingDue, 12000.0);

      // 3. Full Payment via Self Transfer (remaining ₹12,000 paid to Axis Flipkart)
      final txPayFull = FinanceTransaction(
        id: 'tx_pay_2',
        date: DateTime(2026, 11, 22),
        referenceId: '261122-0001',
        narration: 'Cleared card bill',
        flow: 'Transfer',
        invoice: '',
        purpose: 'Self Transfer',
        spentFor: 'Self',
        isSelfTransfer: true,
        breakdowns: [
          PaymentBreakdown(paymentType: 'Net', account: 'HDFC Bank A/c', amount: 12000.0),
        ],
        toBreakdowns: [
          PaymentBreakdown(paymentType: 'Credit', account: 'Axis Flipkart', amount: 12000.0),
        ],
        totalAmount: 12000.0,
      );

      summary = LiveAccountBalanceSummary.calculate(
        config: config,
        transactions: [txPayPartial, txPayFull],
        categories: categories,
        referenceDate: today,
      );

      // Axis Flipkart is now fully paid! It should be removed from dueBills.
      expect(summary.dueBills.any((b) => b.cardName == 'Axis Flipkart'), false);

      // 4. Test Manual "Mark as Paid" override
      final configManuallyPaid = config.copyWith(
        creditCardLimits: {
          ...config.creditCardLimits,
          'Axis MyZone': config.creditCardLimits['Axis MyZone']!.copyWith(
            manualPaidCycle: summary.creditCardSummaries['Axis MyZone']!.dueBill!.cycleKey,
          ),
        },
      );

      final summaryManual = LiveAccountBalanceSummary.calculate(
        config: configManuallyPaid,
        transactions: [],
        categories: categories,
        referenceDate: today,
      );

      expect(summaryManual.dueBills.any((b) => b.cardName == 'Axis MyZone'), false);
    });

    test('Indian currency formatter formats according to Indian numbering system (12,34,56,789)', () {
      expect(IndianCurrency.format(123456789), '12,34,56,789.00');
      expect(IndianCurrency.format(123456789, showDecimals: false), '12,34,56,789');
      expect(IndianCurrency.formatSmart(123456789), '12,34,56,789');
      expect(IndianCurrency.formatSmart(123456.50), '1,23,456.50');
      expect(IndianCurrency.formatSmart(500), '500');
      expect(IndianCurrency.formatSmart(15000), '15,000');
      expect(IndianCurrency.formatSmart(150000), '1,50,000');
      expect(IndianCurrency.format(150000), '1,50,000.00');
    });

    test('Wallets and Rewards opening balances and live tracking calculations', () {
      final config = AccountBalanceConfig(
        isConfigured: true,
        setupDate: DateTime(2026, 11, 24, 0, 0),
        walletOpeningBalances: {
          'Paytm Wallet': 1500.0,
          'Amazon Pay Balance': 350.0,
        },
        rewardOpeningBalances: {
          'Credit Card Reward Points': 12000.0,
          'Flipkart SuperCoins': 450.0,
        },
      );

      expect(config.totalWalletOpeningBalance, 1850.0);
      expect(config.totalRewardOpeningBalance, 12450.0);

      // Verify JSON serialization round-trip
      final json = config.toJson();
      final restored = AccountBalanceConfig.fromJson(json);
      expect(restored.walletOpeningBalances['Paytm Wallet'], 1500.0);
      expect(restored.walletOpeningBalances['Amazon Pay Balance'], 350.0);
      expect(restored.rewardOpeningBalances['Credit Card Reward Points'], 12000.0);
      expect(restored.rewardOpeningBalances['Flipkart SuperCoins'], 450.0);
      expect(restored.totalWalletOpeningBalance, 1850.0);
      expect(restored.totalRewardOpeningBalance, 12450.0);

      final categories = {
        'Bank Accounts': ['HDFC Bank A/c'],
        'Wallets': ['Paytm Wallet', 'Amazon Pay Balance'],
        'Rewards': ['Credit Card Reward Points', 'Flipkart SuperCoins'],
      };

      // Tx1: Expense from Paytm Wallet (Withdraw ₹300)
      final tx1 = FinanceTransaction(
        id: 'tx_w1',
        date: DateTime(2026, 11, 24, 10, 0),
        referenceId: '261124-0001',
        narration: 'Cab ride',
        flow: 'Withdraw',
        invoice: '',
        purpose: 'Travel',
        spentFor: 'Self',
        breakdowns: [
          PaymentBreakdown(paymentType: 'Wallet', account: 'Paytm Wallet', amount: 300.0),
        ],
        totalAmount: 300.0,
      );

      // Tx2: Top up Amazon Pay from HDFC Bank (Transfer ₹1000)
      final tx2 = FinanceTransaction(
        id: 'tx_w2',
        date: DateTime(2026, 11, 24, 11, 0),
        referenceId: '261124-0002',
        narration: 'Wallet top up',
        flow: 'Transfer',
        invoice: '',
        purpose: 'Self Transfer',
        spentFor: 'Self',
        isSelfTransfer: true,
        breakdowns: [
          PaymentBreakdown(paymentType: 'Net', account: 'HDFC Bank A/c', amount: 1000.0),
        ],
        toBreakdowns: [
          PaymentBreakdown(paymentType: 'Wallet', account: 'Amazon Pay Balance', amount: 1000.0),
        ],
        totalAmount: 1000.0,
      );

      // Tx3: Reward earned (Deposit 500 reward points)
      final tx3 = FinanceTransaction(
        id: 'tx_r1',
        date: DateTime(2026, 11, 24, 12, 0),
        referenceId: '261124-0003',
        narration: 'Card milestone rewards',
        flow: 'Deposit',
        invoice: '',
        purpose: 'Cashback & Rewards',
        spentFor: 'Self',
        breakdowns: [
          PaymentBreakdown(paymentType: 'Reward Points', account: 'Credit Card Reward Points', amount: 500.0),
        ],
        totalAmount: 500.0,
      );

      // Tx4: Redeem SuperCoins (Withdraw 100 points)
      final tx4 = FinanceTransaction(
        id: 'tx_r2',
        date: DateTime(2026, 11, 24, 13, 0),
        referenceId: '261124-0004',
        narration: 'Discount voucher',
        flow: 'Withdraw',
        invoice: '',
        purpose: 'Shopping',
        spentFor: 'Self',
        breakdowns: [
          PaymentBreakdown(paymentType: 'Reward Points', account: 'Flipkart SuperCoins', amount: 100.0),
        ],
        totalAmount: 100.0,
      );

      final summary = LiveAccountBalanceSummary.calculate(
        config: config,
        transactions: [tx1, tx2, tx3, tx4],
        categories: categories,
      );

      // Paytm Wallet: 1500 - 300 = 1200
      expect(summary.walletBalances['Paytm Wallet'], 1200.0);
      // Amazon Pay: 350 + 1000 = 1350
      expect(summary.walletBalances['Amazon Pay Balance'], 1350.0);
      // Total wallet: 1200 + 1350 = 2550
      expect(summary.totalWalletBalance, 2550.0);

      // Reward Points: 12000 + 500 = 12500
      expect(summary.rewardBalances['Credit Card Reward Points'], 12500.0);
      // SuperCoins: 450 - 100 = 350
      expect(summary.rewardBalances['Flipkart SuperCoins'], 350.0);
      // Total reward: 12500 + 350 = 12850
      expect(summary.totalRewardBalance, 12850.0);
    });

    test('computes Monthly Average Balance (MAB) across current month days and serializes targets', () {
      final config = AccountBalanceConfig(
        bankOpeningBalances: {'SBI': 10000.0},
        bankMabTargets: {'SBI': 10000.0},
        setupDate: DateTime(2026, 12, 1),
        isConfigured: true,
      );

      final roundTrip = AccountBalanceConfig.fromJson(config.toJson());
      expect(roundTrip.bankMabTargets['SBI'], 10000.0);

      final categories = {
        'Bank Accounts': ['SBI'],
      };

      // Pre-month tx: Dec 15 -> -2000 => enters Jan 1 with 8000
      final preMonthTx = FinanceTransaction(
        id: 'tx_dec',
        date: DateTime(2026, 12, 15),
        referenceId: '261215-0001',
        narration: 'Dec spend',
        flow: 'Withdraw',
        invoice: '',
        purpose: 'General',
        spentFor: 'Self',
        breakdowns: [PaymentBreakdown(paymentType: 'UPI', account: 'SBI', amount: 2000.0)],
        totalAmount: 2000.0,
      );

      // Jan 3 -> +5000 => EOD Jan 3 = 13000
      final jan3Tx = FinanceTransaction(
        id: 'tx_jan3',
        date: DateTime(2027, 1, 3),
        referenceId: '270103-0001',
        narration: 'Jan deposit',
        flow: 'Deposit',
        invoice: '',
        purpose: 'Income',
        spentFor: 'Self',
        breakdowns: [PaymentBreakdown(paymentType: 'Account', account: 'SBI', amount: 5000.0)],
        totalAmount: 5000.0,
      );

      // Jan 5 -> -1000 => EOD Jan 5 = 12000
      final jan5Tx = FinanceTransaction(
        id: 'tx_jan5',
        date: DateTime(2027, 1, 5),
        referenceId: '270105-0001',
        narration: 'Jan spend',
        flow: 'Withdraw',
        invoice: '',
        purpose: 'General',
        spentFor: 'Self',
        breakdowns: [PaymentBreakdown(paymentType: 'UPI', account: 'SBI', amount: 1000.0)],
        totalAmount: 1000.0,
      );

      final summary = LiveAccountBalanceSummary.calculate(
        config: config,
        transactions: [preMonthTx, jan3Tx, jan5Tx],
        categories: categories,
        referenceDate: DateTime(2027, 1, 5),
      );

      // Days 1..5: 8000, 8000, 13000, 13000, 12000 => sum 54000 / 5 = 10800
      expect(summary.bankBalances['SBI'], 12000.0);
      expect(summary.bankMonthlyAverageBalances['SBI'], 10800.0);

      // AI answers MAB queries (specific bank and all banks)
      final sbiMabResp = FinanceAiService.instance.tryLocalAnswerForTest(
        query: 'What is SBI MAB?',
        summary: summary,
        bankMabTargets: config.bankMabTargets,
      );
      expect(sbiMabResp, isNotNull);
      expect(sbiMabResp!.answer, contains('SBI'));
      expect(sbiMabResp.answer, contains('10,800.00'));
      expect(sbiMabResp.answer, contains('MAB Met'));

      final allMabResp = FinanceAiService.instance.tryLocalAnswerForTest(
        query: 'Show my minimum average balance',
        summary: summary,
        bankMabTargets: {'SBI': 15000.0},
      );
      expect(allMabResp, isNotNull);
      expect(allMabResp!.answer, contains('Short by'));
      expect(allMabResp.answer, contains('4,200.00'));

      // Required daily balance calculation for remaining days in Jan 2027 (31 days, 26 left)
      final reqDaily = LiveAccountBalanceSummary.requiredRemainingDailyBalanceForMab(
        currentMab: 10800.0,
        targetMab: 15000.0,
        referenceDate: DateTime(2027, 1, 5),
        setupDate: DateTime(2026, 12, 1),
      );
      // (15000 * 31 - 10800 * 5) / 26 = (465000 - 54000) / 26 = 15807.692...
      expect(reqDaily, isNotNull);
      expect(reqDaily!, closeTo(15807.69, 0.05));
    });

    test('InvestmentEntry serializes and AI answers investment and net worth queries', () {
      final inv = InvestmentEntry(
        id: 'inv_1',
        name: 'SBI FD',
        type: InvestmentType.fd,
        investedAmount: 50000.0,
        currentValue: 53500.0,
        interestRate: 7.0,
        maturityDate: DateTime(2027, 6, 1),
      );
      final roundTrip = InvestmentEntry.fromJson(inv.toJson());
      expect(roundTrip.name, 'SBI FD');
      expect(roundTrip.type, InvestmentType.fd);
      expect(roundTrip.gainLoss, 3500.0);

      final summary = LiveAccountBalanceSummary(
        bankBalances: {'SBI': 20000.0},
        creditCardSummaries: {
          'Axis Card': LiveCreditCardSummary(
            cardName: 'Axis Card',
            totalLimit: 100000.0,
            usedLimit: 5000.0,
            availableLimit: 95000.0,
            nextDueDate: DateTime.now().add(const Duration(days: 35)),
            milestoneTargetAmount: 50000.0,
            milestoneCurrentSpend: 45000.0,
          ),
        },
        cashDenominations: const {},
        totalCashInHand: 2000.0,
        txRunningBalances: const {},
      );

      final invResp = FinanceAiService.instance.tryLocalAnswerForTest(
        query: 'Show my investments',
        summary: summary,
        investments: [roundTrip],
      );
      expect(invResp, isNotNull);
      expect(invResp!.answer, contains('SBI FD'));
      expect(invResp.answer, contains('53,500.00'));

      final nwResp = FinanceAiService.instance.tryLocalAnswerForTest(
        query: 'What is my net worth?',
        summary: summary,
        investments: [roundTrip],
      );
      expect(nwResp, isNotNull);
      // 20000 + 2000 + 53500 - 5000 = 70500
      expect(nwResp!.answer, contains('70,500.00'));

      final cardRec = FinanceAiService.instance.tryLocalAnswerForTest(
        query: 'Which credit card should I use to spend 1000?',
        summary: summary,
      );
      expect(cardRec, isNotNull);
      expect(cardRec!.answer, contains('Axis Card'));
      expect(cardRec.answer, contains('away from milestone'));
    });

    test('InvestmentEntry computes cumulative value and periodic payouts from startDate', () {
      // Cumulative FD: 1,00,000 @ 8% p.a. from 2026-01-01 to 2027-01-01 (1 year, quarterly compounding)
      final cumFd = InvestmentEntry(
        id: 'inv_cum',
        name: 'Cumulative FD',
        type: InvestmentType.fd,
        investedAmount: 100000.0,
        currentValue: 100000.0,
        interestRate: 8.0,
        startDate: DateTime(2026, 1, 1),
        maturityDate: DateTime(2028, 1, 1),
        interestPayoutFrequency: InterestPayoutFrequency.reinvested,
        autoCalculateValue: true,
      );
      final val1Yr = cumFd.effectiveCurrentValue(DateTime(2027, 1, 1));
      // 100000 * (1.02)^4 = 108243.216
      expect(val1Yr, closeTo(108243.22, 1.0));
      expect(cumFd.projectedMaturityValue!, greaterThan(116000.0));

      // Quarterly Payout FD: 1,20,000 @ 8% p.a. from 2026-01-15 -> ₹2,400 per quarter
      final qtrFd = InvestmentEntry(
        id: 'inv_qtr',
        name: 'Quarterly FD',
        type: InvestmentType.fd,
        investedAmount: 120000.0,
        currentValue: 120000.0,
        interestRate: 8.0,
        startDate: DateTime(2026, 1, 15),
        maturityDate: DateTime(2028, 1, 15),
        interestPayoutFrequency: InterestPayoutFrequency.quarterly,
        autoCalculateValue: true,
      );
      // Principal remains investedAmount when interest is withdrawn
      expect(qtrFd.effectiveCurrentValue(DateTime(2027, 1, 1)), 120000.0);
      expect(qtrFd.payoutAmountPerCycle, closeTo(2400.0, 0.01));
      // Completed payouts on Apr 15, Jul 15, Oct 15 (3 cycles by Jan 1 2027)
      expect(qtrFd.interestReceivedSoFar(DateTime(2027, 1, 1)), closeTo(7200.0, 0.01));
      expect(qtrFd.nextPayoutDate(DateTime(2027, 1, 1)), DateTime(2027, 1, 15));

      final roundTrip = InvestmentEntry.fromJson(qtrFd.toJson());
      expect(roundTrip.interestPayoutFrequency, InterestPayoutFrequency.quarterly);
      expect(roundTrip.startDate, DateTime(2026, 1, 15));
      expect(roundTrip.autoCalculateValue, true);

      // Half-Yearly Payout: 1,00,000 @ 8% -> 4,000 every 6 months
      final halfYearly = InvestmentEntry(
        id: 'inv_hy',
        name: 'Half-Yearly Bond',
        type: InvestmentType.other,
        investedAmount: 100000.0,
        currentValue: 100000.0,
        interestRate: 8.0,
        startDate: DateTime(2026, 1, 1),
        interestPayoutFrequency: InterestPayoutFrequency.halfYearly,
      );
      expect(halfYearly.payoutAmountPerCycle, closeTo(4000.0, 0.01));
      expect(halfYearly.nextPayoutDate(DateTime(2026, 8, 1)), DateTime(2027, 1, 1));

      // Custom Days Payout (Every 73 days): 1,00,000 @ 10% -> 2,000 per 73 days
      final customDays = InvestmentEntry(
        id: 'inv_cd',
        name: '73-Day Payout',
        type: InvestmentType.other,
        investedAmount: 100000.0,
        currentValue: 100000.0,
        interestRate: 10.0,
        startDate: DateTime(2026, 1, 1),
        interestPayoutFrequency: InterestPayoutFrequency.customDays,
        customPayoutInterval: 73,
      );
      expect(customDays.payoutAmountPerCycle, closeTo(2000.0, 0.01));
      expect(customDays.payoutCycleDisplayLabel, 'Every 73d');
      expect(customDays.nextPayoutDate(DateTime(2026, 1, 2)), DateTime(2026, 3, 15));

      // Custom Months Payout (Every 2 months): 1,20,000 @ 6% -> 1,200 every 2 months
      final customMonths = InvestmentEntry(
        id: 'inv_cm',
        name: 'Bi-Monthly',
        type: InvestmentType.other,
        investedAmount: 120000.0,
        currentValue: 120000.0,
        interestRate: 6.0,
        startDate: DateTime(2026, 1, 10),
        interestPayoutFrequency: InterestPayoutFrequency.customMonths,
        customPayoutInterval: 2,
      );
      expect(customMonths.payoutAmountPerCycle, closeTo(1200.0, 0.01));
      expect(customMonths.payoutCycleDisplayLabel, 'Every 2m');
      expect(customMonths.nextPayoutDate(DateTime(2026, 2, 1)), DateTime(2026, 3, 10));
      expect(InvestmentEntry.fromJson(customMonths.toJson()).customPayoutInterval, 2);
    });

    test('MarketPriceService parses Yahoo & MFAPI quotes and computes live value and Day P&L', () {
      const yahooJson = '{"chart":{"result":[{"meta":{"regularMarketPrice":2950.5,"chartPreviousClose":2900.0}}]}}';
      final stockQuote = MarketPriceService.parseYahooChartResponse('RELIANCE.NS', yahooJson);
      expect(stockQuote, isNotNull);
      expect(stockQuote!.price, 2950.5);
      expect(stockQuote.previousClose, 2900.0);

      const mfJson = '{"data":[{"date":"01-01-2027","nav":"84.25"},{"date":"31-12-2026","nav":"83.90"}]}';
      final mfQuote = MarketPriceService.parseMfApiLatestResponse('122639', mfJson);
      expect(mfQuote, isNotNull);
      expect(mfQuote!.price, 84.25);
      expect(mfQuote.previousClose, 83.90);

      final holding = InvestmentEntry(
        id: 'inv_rel',
        name: 'Reliance Industries',
        type: InvestmentType.stocks,
        investedAmount: 25000.0,
        currentValue: 25000.0,
        marketSymbol: 'RELIANCE.NS',
        units: 10.0,
        liveUnitPrice: stockQuote.price,
        previousClosePrice: stockQuote.previousClose,
      );
      expect(holding.effectiveCurrentValue(), closeTo(29505.0, 0.01));
      expect(holding.dayChangeAmount, closeTo(505.0, 0.01));
      expect(holding.dayChangePct, closeTo(1.741, 0.01));

      // Friday 10:00 AM IST -> 04:30 UTC
      expect(MarketPriceService.isIndianMarketOpen(DateTime.utc(2027, 1, 1, 4, 30)), isTrue);
      // Sunday 10:00 AM IST -> 04:30 UTC
      expect(MarketPriceService.isIndianMarketOpen(DateTime.utc(2027, 1, 3, 4, 30)), isFalse);
    });

    test('RD computes monthly cumulative deposits and quarterly compounded value', () {
      // RD: ₹5,000/month @ 7.0% p.a. starting 2026-10-01
      // As of 2027-01-01: 4 installments (Oct 1, Nov 1, Dec 1, Jan 1) = ₹20,000 deposited
      final rd = InvestmentEntry(
        id: 'inv_rd',
        name: 'SBI RD',
        type: InvestmentType.rd,
        investedAmount: 5000.0,
        currentValue: 5000.0,
        interestRate: 7.0,
        startDate: DateTime(2026, 10, 1),
        maturityDate: DateTime(2027, 10, 1),
        autoCalculateValue: true,
      );
      final asOf = DateTime(2027, 1, 1);
      expect(rd.rdInstallmentsCount(asOf), 4);
      expect(rd.totalInvestedAmount(asOf), 20000.0);
      final val = rd.effectiveCurrentValue(asOf);
      expect(val, greaterThan(20000.0));
      expect(val, lessThan(20500.0));
      expect(rd.projectedMaturityValue!, greaterThan(65000.0));
    });

    test('InvestmentEntry supports customPayoutAmount and acknowledgedPayoutKeys', () {
      final fd = InvestmentEntry(
        id: 'inv_fd_custom',
        name: 'SBI FD',
        type: InvestmentType.fd,
        investedAmount: 50000.0,
        currentValue: 50000.0,
        interestRate: 6.25,
        startDate: DateTime(2026, 11, 1),
        interestPayoutFrequency: InterestPayoutFrequency.monthly,
        customPayoutAmount: 259.0,
        acknowledgedPayoutKeys: const ['2027-01-01'],
        platformOrBank: 'SBI',
        accountNumber: '40123456789',
      );
      expect(fd.payoutAmountPerCycle, 259.0);
      expect(fd.isPayoutAcknowledged(DateTime(2027, 1, 1)), isTrue);
      expect(fd.isPayoutAcknowledged(DateTime(2027, 2, 1)), isFalse);

      final roundTrip = InvestmentEntry.fromJson(fd.toJson());
      expect(roundTrip.customPayoutAmount, 259.0);
      expect(roundTrip.isPayoutAcknowledged(DateTime(2027, 1, 1)), isTrue);
      expect(roundTrip.platformOrBank, 'SBI');
      expect(roundTrip.accountNumber, '40123456789');
    });

    test('SipSwpPlan step-up, computeNextDate, and MfTransaction stamp duty', () {
      final plan = SipSwpPlan(
        planId: 'plan_1',
        userId: 'u1',
        folioNumber: '12345/67',
        schemeCode: '122639',
        schemeName: 'Parag Parikh Flexi Cap Fund',
        amcName: 'PPFAS',
        planType: SipSwpPlanType.sip,
        amount: 10000.0,
        frequency: SipSwpFrequency.monthly,
        executionDay: 5,
        startDate: DateTime(2025, 1, 5),
        nextExecutionDate: DateTime(2026, 1, 5),
        bankAccountId: 'HDFC',
        hasStepUp: true,
        stepUpType: StepUpType.percentage,
        stepUpValue: 10.0,
        stepUpFrequency: StepUpFrequency.yearly,
        status: SipSwpStatus.active,
        createdAt: DateTime(2025, 1, 1),
        updatedAt: DateTime(2025, 1, 1),
      );

      // Year 0: 10,000; Year 1: +10% => 11,000
      expect(plan.effectiveAmountOn(DateTime(2025, 6, 5)), closeTo(10000.0, 0.01));
      expect(plan.effectiveAmountOn(DateTime(2026, 1, 5)), closeTo(11000.0, 0.01));
      expect(
        SipSwpPlan.computeNextDate(
          fromDate: DateTime(2026, 1, 5),
          frequency: plan.frequency,
          executionDay: plan.executionDay,
        ),
        DateTime(2026, 2, 5),
      );

      final roundTrip = SipSwpPlan.fromJson(plan.toJson());
      expect(roundTrip.schemeCode, '122639');
      expect(roundTrip.hasStepUp, isTrue);

      // 0.005% stamp duty on 10,000 = 0.50
      expect(MfTransaction.computeStampDuty(10000.0), closeTo(0.50, 0.001));
    });

    test('MfPortfolioEngine computes FIFO STCG/LTCG and XIRR accurately', () {
      final txs = [
        // Batch 1: 100 units @ NAV 50 (> 365 days old => LTCG)
        MfTransaction(
          transactionId: 'tx1',
          planId: 'p1',
          folioNumber: 'F1',
          schemeCode: '122639',
          transactionType: MfTransactionType.sipPurchase,
          executionDate: DateTime(2025, 1, 10),
          navDate: DateTime(2025, 1, 10),
          navPrice: 50.0,
          grossAmount: 5000.0,
          stampDuty: 0.25,
          netAmount: 4999.75,
          units: 100.0,
          transactionStatus: MfTransactionStatus.success,
        ),
        // Batch 2: 100 units @ NAV 80 (< 365 days old => STCG)
        MfTransaction(
          transactionId: 'tx2',
          planId: 'p1',
          folioNumber: 'F1',
          schemeCode: '122639',
          transactionType: MfTransactionType.sipPurchase,
          executionDate: DateTime(2026, 9, 10),
          navDate: DateTime(2026, 9, 10),
          navPrice: 80.0,
          grossAmount: 8000.0,
          stampDuty: 0.40,
          netAmount: 7999.60,
          units: 100.0,
          transactionStatus: MfTransactionStatus.success,
        ),
        // SWP Redemption of 120 units @ NAV 100 on 2026-12-10
        // FIFO: 100 units from Batch 1 (LTCG: 100 * (100 - 50) = 5000)
        //     +  20 units from Batch 2 (STCG:  20 * (100 - 80) =  400)
        MfTransaction(
          transactionId: 'tx3',
          planId: 'p2',
          folioNumber: 'F1',
          schemeCode: '122639',
          transactionType: MfTransactionType.swpRedemption,
          executionDate: DateTime(2026, 12, 10),
          navDate: DateTime(2026, 12, 10),
          navPrice: 100.0,
          grossAmount: 12000.0,
          netAmount: 12000.0,
          units: -120.0,
          transactionStatus: MfTransactionStatus.success,
        ),
      ];

      expect(MfPortfolioEngine.totalUnits(txs), closeTo(80.0, 0.0001));
      expect(MfPortfolioEngine.currentValue(txs, 100.0), closeTo(8000.0, 0.01));

      final fifo = MfPortfolioEngine.computeFifoCapitalGains(txs);
      expect(fifo.realizedLtcg, closeTo(5000.25, 0.01));
      expect(fifo.realizedStcg, closeTo(400.08, 0.01));
      expect(fifo.remainingUnits, closeTo(80.0, 0.0001));
      expect(fifo.remainingCostBasis, closeTo(6399.68, 0.01));

      final xirr = MfPortfolioEngine.computeXirr(
        txs,
        8000.0,
        asOf: DateTime(2026, 12, 10),
      );
      expect(xirr, isNotNull);
      expect(xirr!, greaterThan(0.20));
    });

    test('UnifiedPortfolioEngine values FD (cumulative vs non-cumulative), SGB, Gold, and computes Unified XIRR', () {
      final now = DateTime(2027, 1, 1);

      // 1. Cumulative FD: 1,00,000 @ 8% quarterly for 1 year => ~1,08,243
      final cumFd = PortfolioHolding(
        holdingId: 'h_fd1',
        assetClass: PortfolioAssetClass.fd,
        subType: PortfolioSubType.regularFd,
        assetName: 'SBI Cum FD',
        metadata: {
          'principal_amount': 100000.0,
          'interest_rate': 8.0,
          'compounding_frequency': 'QUARTERLY',
          'payout_type': 'CUMULATIVE',
          'start_date': DateTime(2026, 1, 1).toIso8601String(),
        },
        createdAt: DateTime(2026, 1, 1),
        updatedAt: now,
      );
      final cumVal = UnifiedPortfolioEngine.computeHoldingCurrentValue(
        holding: cumFd,
        txns: const [],
        asOf: now,
      );
      expect(cumVal, greaterThan(108000.0));
      expect(cumVal, lessThan(108500.0));

      // 2. Non-Cumulative FD: current value stays at principal
      final nonCumFd = cumFd.copyWith(
        holdingId: 'h_fd2',
        metadata: {
          'principal_amount': 100000.0,
          'interest_rate': 8.0,
          'payout_type': 'NON_CUMULATIVE',
          'start_date': DateTime(2026, 1, 1).toIso8601String(),
        },
      );
      expect(
        UnifiedPortfolioEngine.computeHoldingCurrentValue(
          holding: nonCumFd,
          txns: const [],
          asOf: now,
        ),
        100000.0,
      );

      // 3. Physical Gold: 10g * ₹7,500/g = ₹75,000
      final gold = PortfolioHolding(
        holdingId: 'h_gold',
        assetClass: PortfolioAssetClass.gold,
        subType: PortfolioSubType.physicalGold,
        assetName: '24K Coin',
        metadata: {'purity': '24K', 'net_weight_grams': 10.0},
        createdAt: DateTime(2026, 1, 1),
        updatedAt: now,
      );
      final goldVal = UnifiedPortfolioEngine.computeHoldingCurrentValue(
        holding: gold,
        txns: [
          PortfolioTransaction(
            txnId: 't_g1',
            holdingId: 'h_gold',
            txnType: PortfolioTxnType.buyDepositSipContribution,
            txnDate: DateTime(2026, 1, 1),
            quantityOrUnits: 10.0,
            pricePerUnit: 6500.0,
            grossAmount: 65000.0,
            netCashFlow: -65000.0,
          ),
        ],
        latestMarketPrice: 7500.0,
        asOf: now,
      );
      expect(goldVal, 75000.0);

      // 4. Unified XIRR across gold purchase (-65000) -> current value (+75000) over 1 yr (~15.38%)
      final unifiedXirr = UnifiedPortfolioEngine.computeUnifiedXirr(
        txns: [
          PortfolioTransaction(
            txnId: 't_g1',
            holdingId: 'h_gold',
            txnType: PortfolioTxnType.buyDepositSipContribution,
            txnDate: DateTime(2026, 1, 1),
            quantityOrUnits: 10.0,
            grossAmount: 65000.0,
            netCashFlow: -65000.0,
          ),
        ],
        currentTotalValue: 75000.0,
        asOf: now,
      );
      expect(unifiedXirr, isNotNull);
      expect(unifiedXirr!, closeTo(15.38, 0.25));
    });

    test('FinanceAiService computes change to collect from count*denom cash payment queries', () {
      final summary = LiveAccountBalanceSummary(
        bankBalances: {},
        creditCardSummaries: {},
        cashDenominations: {500: 15},
        totalCashInHand: 7500.0,
        txRunningBalances: {},
      );
      final resp = FinanceAiService.instance.tryLocalAnswerForTest(
        query: 'I am at D-Mart I have to pay an amount of 3025 but I have given them 8*500 notes how much should I have to collect',
        summary: summary,
      );
      expect(resp, isNotNull);
      expect(resp!.answer, contains('975.00'));
      expect(resp.answer, contains('4,000.00'));
      expect(resp.answer, contains('3,025.00'));

      final voiceSpaced = FinanceAiService.instance.tryLocalAnswerForTest(
        query: 'I am at d Mart I have to pay an amount of 3025 but I have given them eight 500 notes how much should I have to collect',
        summary: summary,
      );
      expect(voiceSpaced, isNotNull);
      expect(voiceSpaced!.answer, contains('975.00'));

      final digitSpaced = FinanceAiService.instance.tryLocalAnswerForTest(
        query: 'I am at d Mart I have to pay an amount of 3025 but I have given then 8 500 notes how much should I have to collect',
        summary: summary,
      );
      expect(digitSpaced, isNotNull);
      expect(digitSpaced!.answer, contains('975.00'));
    });

    test('EmailAlertService parses sub-500 bank alert emails and deduplicates 1-to-1', () {
      final today = DateTime(2027, 1, 2, 10, 30);
      final hdfcDebit = BankEmailMessage(
        id: 'msg_1',
        sender: 'HDFC Bank InstaAlerts',
        subject: 'UPI txn of Rs. 120.00 debited',
        body: 'Dear Customer, Rs.120.00 has been debited from account **1234 to VPA tea@okaxis on 02-01-27. UPI Ref No 700211223344.',
        timestamp: today,
      );
      final sbiCredit = BankEmailMessage(
        id: 'msg_2',
        sender: 'SBI Alerts',
        subject: 'Credit Alert: INR 45.00',
        body: 'Your A/c X5678 is credited with INR 45.00 on 02-01-27 via UPI Ref 700299887766.',
        timestamp: today,
      );
      final otpEmail = BankEmailMessage(
        id: 'msg_3',
        sender: 'HDFC Bank',
        subject: 'Your OTP is 458912',
        body: '458912 is your One Time Password for login. Do not share OTP.',
        timestamp: today,
      );

      final parsedDebit = EmailAlertService.parseTransactionFromEmail(hdfcDebit);
      expect(parsedDebit, isNotNull);
      expect(parsedDebit!.amount, 120.0);
      expect(parsedDebit.flow, 'Withdraw');

      final parsedCredit = EmailAlertService.parseTransactionFromEmail(sbiCredit);
      expect(parsedCredit, isNotNull);
      expect(parsedCredit!.amount, 45.0);
      expect(parsedCredit.flow, 'Deposit');

      expect(EmailAlertService.parseTransactionFromEmail(otpEmail), isNull);

      // Deduplicate: 1 logged Rs 120 tx leaves only the Rs 45 email unlogged
      final loggedTx = FinanceTransaction(
        id: 'tx_1',
        date: today,
        referenceId: '700211223344',
        narration: 'Tea',
        flow: 'Withdraw',
        invoice: '',
        purpose: 'Food',
        spentFor: 'Self',
        breakdowns: [PaymentBreakdown(paymentType: 'UPI', account: 'HDFC', amount: 120.0)],
        totalAmount: 120.0,
      );

      final unlogged = EmailAlertService.findUnloggedEmails(
        emails: [hdfcDebit, sbiCredit, otpEmail],
        transactions: [loggedTx],
      );
      expect(unlogged.length, 1);
      expect(unlogged.first.email.id, 'msg_2');
      expect(unlogged.first.amount, 45.0);
      expect(unlogged.first.flow, 'Deposit');
    });
  });
}
