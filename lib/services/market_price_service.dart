import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/investment_model.dart';

class MarketSearchResult {
  final String symbol;
  final String name;
  final String exchange;
  final bool isMutualFund;

  const MarketSearchResult({
    required this.symbol,
    required this.name,
    required this.exchange,
    required this.isMutualFund,
  });
}

class MarketQuote {
  final String symbol;
  final double price;
  final double? previousClose;
  final DateTime fetchedAt;

  const MarketQuote({
    required this.symbol,
    required this.price,
    this.previousClose,
    required this.fetchedAt,
  });
}

class MarketPriceService {
  MarketPriceService._();
  static final MarketPriceService instance = MarketPriceService._();

  static const Map<String, String> _headers = {
    'User-Agent': 'Mozilla/5.0 (Linux; Android 13) DhanPusthak/1.0',
    'Accept': 'application/json',
  };

  /// Returns true during NSE/BSE regular market hours (Mon–Fri, 09:15–15:30 IST).
  static bool isIndianMarketOpen([DateTime? now]) {
    final ist = (now ?? DateTime.now()).toUtc().add(const Duration(hours: 5, minutes: 30));
    if (ist.weekday == DateTime.saturday || ist.weekday == DateTime.sunday) {
      return false;
    }
    final minutes = ist.hour * 60 + ist.minute;
    return minutes >= (9 * 60 + 15) && minutes <= (15 * 60 + 30);
  }

  Future<List<MarketSearchResult>> searchMarket(
    String query, {
    required InvestmentType type,
  }) async {
    final q = query.trim();
    if (q.length < 2) return [];

    if (type == InvestmentType.mutualFund) {
      try {
        final uri = Uri.parse('https://api.mfapi.in/mf/search?q=${Uri.encodeQueryComponent(q)}');
        final resp = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 8));
        if (resp.statusCode != 200) return [];
        final list = jsonDecode(resp.body) as List<dynamic>;
        return list.take(10).map((e) {
          final m = Map<String, dynamic>.from(e as Map);
          return MarketSearchResult(
            symbol: (m['schemeCode'] ?? '').toString(),
            name: (m['schemeName'] ?? '').toString(),
            exchange: 'AMFI MF',
            isMutualFund: true,
          );
        }).where((r) => r.symbol.isNotEmpty).toList();
      } catch (_) {
        return [];
      }
    }

    try {
      final uri = Uri.parse(
        'https://query1.finance.yahoo.com/v1/finance/search?q=${Uri.encodeQueryComponent(q)}&quotesCount=10&newsCount=0',
      );
      final resp = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 8));
      if (resp.statusCode != 200) return [];
      final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
      final quotes = (decoded['quotes'] as List<dynamic>?) ?? const [];
      return quotes.map((e) {
        final m = Map<String, dynamic>.from(e as Map);
        final sym = (m['symbol'] ?? '').toString();
        final name = (m['shortname'] ?? m['longname'] ?? sym).toString();
        final exch = (m['exchDisp'] ?? m['exchange'] ?? '').toString();
        return MarketSearchResult(
          symbol: sym,
          name: name,
          exchange: exch,
          isMutualFund: false,
        );
      }).where((r) => r.symbol.isNotEmpty).toList();
    } catch (_) {
      return [];
    }
  }

  Future<MarketQuote?> fetchQuote(
    String symbol, {
    required bool isMutualFund,
  }) async {
    final sym = symbol.trim();
    if (sym.isEmpty) return null;

    if (isMutualFund) {
      try {
        final uri = Uri.parse('https://api.mfapi.in/mf/${Uri.encodeComponent(sym)}/latest');
        final resp = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 8));
        if (resp.statusCode != 200) return null;
        return parseMfApiLatestResponse(sym, resp.body);
      } catch (_) {
        return null;
      }
    }

    try {
      final uri = Uri.parse(
        'https://query1.finance.yahoo.com/v8/finance/chart/${Uri.encodeComponent(sym)}?interval=1d&range=1d',
      );
      final resp = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 8));
      if (resp.statusCode != 200) return null;
      return parseYahooChartResponse(sym, resp.body);
    } catch (_) {
      return null;
    }
  }

  static MarketQuote? parseYahooChartResponse(String symbol, String body) {
    try {
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      final chart = decoded['chart'] as Map<String, dynamic>?;
      final result = (chart?['result'] as List<dynamic>?)?.firstOrNull as Map<String, dynamic>?;
      final meta = result?['meta'] as Map<String, dynamic>?;
      if (meta == null) return null;
      final price = (meta['regularMarketPrice'] as num?)?.toDouble();
      if (price == null || price <= 0) return null;
      final prevClose = (meta['chartPreviousClose'] as num? ?? meta['previousClose'] as num?)?.toDouble();
      return MarketQuote(
        symbol: symbol,
        price: price,
        previousClose: prevClose,
        fetchedAt: DateTime.now(),
      );
    } catch (_) {
      return null;
    }
  }

  static MarketQuote? parseMfApiLatestResponse(String schemeCode, String body) {
    try {
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      final data = (decoded['data'] as List<dynamic>?) ?? const [];
      if (data.isEmpty) return null;
      final latest = Map<String, dynamic>.from(data.first as Map);
      final nav = double.tryParse((latest['nav'] ?? '').toString());
      if (nav == null || nav <= 0) return null;
      double? prevNav;
      if (data.length > 1) {
        final prev = Map<String, dynamic>.from(data[1] as Map);
        prevNav = double.tryParse((prev['nav'] ?? '').toString());
      }
      return MarketQuote(
        symbol: schemeCode,
        price: nav,
        previousClose: prevNav,
        fetchedAt: DateTime.now(),
      );
    } catch (_) {
      return null;
    }
  }

  /// Refreshes live prices for all linked holdings. Returns updated list and count of refreshed items.
  Future<({List<InvestmentEntry> updated, int refreshedCount})> refreshPortfolio(
    List<InvestmentEntry> items, {
    bool includeMutualFunds = true,
  }) async {
    int refreshed = 0;
    final futures = items.map((item) async {
      if (!item.hasLiveMarketLink) return item;
      final isMf = item.type == InvestmentType.mutualFund;
      if (isMf && !includeMutualFunds) return item;

      final quote = await fetchQuote(item.marketSymbol!, isMutualFund: isMf);
      if (quote == null) return item;

      refreshed++;
      final newCurrent = (item.units != null && item.units! > 0)
          ? item.units! * quote.price
          : item.currentValue;
      return item.copyWith(
        liveUnitPrice: quote.price,
        previousClosePrice: quote.previousClose ?? item.previousClosePrice,
        currentValue: newCurrent,
        lastPriceUpdatedAt: quote.fetchedAt,
      );
    });

    final updated = await Future.wait(futures);
    return (updated: updated, refreshedCount: refreshed);
  }
}
