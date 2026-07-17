import 'package:intl/intl.dart';

import '../constants/app_constants.dart';

/// Converts between Stripe's integer minor units and display strings.
///
/// Stripe represents amounts as integers in the currency's smallest unit
/// ($10.50 -> 1050). Zero-decimal currencies (JPY, KRW, ...) have no minor
/// unit, so ¥1000 is the integer 1000, not 100000. Treating them uniformly is
/// a 100x error in either direction, so every conversion routes through here.
class CurrencyFormatter {
  const CurrencyFormatter._();

  static bool isZeroDecimal(String currency) =>
      AppConstants.zeroDecimalCurrencies.contains(currency.toLowerCase());

  static int decimalDigitsFor(String currency) =>
      isZeroDecimal(currency) ? 0 : 2;

  /// Formats minor units for display: `(1050, 'usd')` -> `$10.50`.
  static String format(
    int amountInMinorUnits,
    String currency, {
    String? locale,
  }) {
    final int digits = decimalDigitsFor(currency);
    final num value =
        digits == 0 ? amountInMinorUnits : amountInMinorUnits / 100;

    final NumberFormat formatter = NumberFormat.currency(
      locale: locale ?? Intl.getCurrentLocale(),
      name: currency.toUpperCase(),
      symbol: symbolFor(currency),
      decimalDigits: digits,
    );
    return formatter.format(value);
  }

  /// Major units -> minor units: `(10.50, 'usd')` -> `1050`.
  ///
  /// Rounds rather than truncates so 0.1 + 0.2 style float drift cannot shave
  /// a cent off the charge.
  static int toMinorUnits(double amount, String currency) =>
      isZeroDecimal(currency) ? amount.round() : (amount * 100).round();

  /// Minor units -> major units: `(1050, 'usd')` -> `10.5`.
  static double toMajorUnits(int amountInMinorUnits, String currency) =>
      isZeroDecimal(currency)
          ? amountInMinorUnits.toDouble()
          : amountInMinorUnits / 100;

  /// A plain decimal string, as required by the Apple/Google Pay sheets, which
  /// take `"10.50"` rather than an integer.
  static String toPlatformPayAmount(int amountInMinorUnits, String currency) {
    final double major = toMajorUnits(amountInMinorUnits, currency);
    return major.toStringAsFixed(decimalDigitsFor(currency));
  }

  static const Map<String, String> _symbols = <String, String>{
    'usd': r'$',
    'eur': '€',
    'gbp': '£',
    'jpy': '¥',
    'cad': r'CA$',
    'aud': r'A$',
    'chf': 'CHF',
    'cny': '¥',
    'inr': '₹',
    'krw': '₩',
    'brl': r'R$',
    'mxn': r'MX$',
  };

  static String symbolFor(String currency) =>
      _symbols[currency.toLowerCase()] ?? '${currency.toUpperCase()} ';
}
