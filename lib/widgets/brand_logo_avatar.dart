import 'package:flutter/material.dart';

/// Displays the real brand logo for a bank account, credit card, wallet, or reward
/// using its matched official domain, with a graceful fallback to [fallbackIcon].
class BrandLogoAvatar extends StatelessWidget {
  final String name;
  final IconData fallbackIcon;
  final Color fallbackColor;
  final Color? backgroundColor;
  final double size;
  final double borderRadius;
  final double iconSize;

  const BrandLogoAvatar({
    super.key,
    required this.name,
    required this.fallbackIcon,
    required this.fallbackColor,
    this.backgroundColor,
    this.size = 38,
    this.borderRadius = 11,
    this.iconSize = 18,
  });

  static String? resolveDomain(String rawName) {
    final n = rawName.trim().toLowerCase();
    if (n.isEmpty) return null;

    // Order matters: more specific matches first
    const domainMap = <String, String>{
      'hdfc': 'hdfcbank.com',
      'sbi card': 'sbicard.com',
      'state bank': 'onlinesbi.sbi',
      'sbi': 'onlinesbi.sbi',
      'icici': 'icicibank.com',
      'axis': 'axisbank.com',
      'kotak': 'kotak.com',
      'rbl': 'rblbank.com',
      'au ': 'aubank.in',
      'au bank': 'aubank.in',
      'au small': 'aubank.in',
      'aubank': 'aubank.in',
      'fi ': 'fi.money',
      'fi money': 'fi.money',
      'jupiter': 'jupiter.money',
      'yes bank': 'yesbank.in',
      'yes ': 'yesbank.in',
      'indusind': 'indusind.com',
      'idfc': 'idfcfirstbank.com',
      'federal': 'federalbank.co.in',
      'canara': 'canarabank.com',
      'baroda': 'bankofbaroda.in',
      'bob': 'bankofbaroda.in',
      'punjab national': 'pnbindia.in',
      'pnb': 'pnbindia.in',
      'union bank': 'unionbankofindia.co.in',
      'indian bank': 'indianbank.in',
      'bandhan': 'bandhanbank.com',
      'hsbc': 'hsbc.co.in',
      'citi': 'citibank.co.in',
      'standard chartered': 'sc.com',
      'sc ': 'sc.com',
      'amex': 'americanexpress.com',
      'american express': 'americanexpress.com',
      'onecard': 'getonecard.app',
      'one card': 'getonecard.app',
      'slice': 'sliceit.com',
      'uni ': 'uni.cards',
      'kiwi': 'gokiwi.in',
      'tata neu': 'tataneu.com',
      'phonepe': 'phonepe.com',
      'gpay': 'pay.google.com',
      'google pay': 'pay.google.com',
      'paytm': 'paytm.com',
      'amazon': 'amazon.in',
      'apay': 'amazon.in',
      'cred': 'cred.club',
      'mobikwik': 'mobikwik.com',
      'freecharge': 'freecharge.in',
      'airtel': 'airtel.in',
      'jio': 'jio.com',
      'flipkart': 'flipkart.com',
      'swiggy': 'swiggy.com',
      'zomato': 'zomato.com',
      'myntra': 'myntra.com',
      'bigbasket': 'bigbasket.com',
      'zepto': 'zeptonow.com',
      'blinkit': 'blinkit.com',
      'makemytrip': 'makemytrip.com',
      'mmt': 'makemytrip.com',
      'payzap': 'hdfcbank.com',
      'payzapp': 'hdfcbank.com',
      'bhim': 'bhimupi.org.in',
      'super.money': 'super.money',
      'supermoney': 'super.money',
    };

    if (n == 'au' || n == 'fi' || n == 'yes') {
      if (n == 'au') return 'aubank.in';
      if (n == 'fi') return 'fi.money';
      if (n == 'yes') return 'yesbank.in';
    }

    for (final entry in domainMap.entries) {
      if (n.contains(entry.key)) {
        return entry.value;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final domain = resolveDomain(name);
    final bg = backgroundColor ?? fallbackColor.withValues(alpha: 0.12);

    Widget fallback() => Icon(fallbackIcon, color: fallbackColor, size: iconSize);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      clipBehavior: Clip.antiAlias,
      child: domain == null
          ? Center(child: fallback())
          : Padding(
              padding: EdgeInsets.all(size * 0.14),
              child: Image.network(
                'https://t0.gstatic.com/faviconV2?client=SOCIAL&type=FAVICON&fallback_opts=TYPE,SIZE,URL&url=https://$domain&size=256',
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
                errorBuilder: (_, _, _) => Image.network(
                  'https://icons.duckduckgo.com/ip3/$domain.ico',
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                  errorBuilder: (_, _, _) => Center(child: fallback()),
                ),
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Center(child: fallback());
                },
              ),
            ),
    );
  }
}
