/// Client-side card validation for the custom card form.
///
/// This is a UX affordance only — it catches typos before a network round
/// trip. Stripe re-validates everything server side, so nothing here is a
/// security control.
class CardValidator {
  const CardValidator._();

  /// Luhn checksum. Catches single-digit typos and most transpositions.
  static bool isValidCardNumber(String input) {
    final String digits = input.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 12 || digits.length > 19) return false;

    int sum = 0;
    bool shouldDouble = false;
    for (int i = digits.length - 1; i >= 0; i--) {
      int digit = digits.codeUnitAt(i) - 48;
      if (digit < 0 || digit > 9) return false;
      if (shouldDouble) {
        digit *= 2;
        if (digit > 9) digit -= 9;
      }
      sum += digit;
      shouldDouble = !shouldDouble;
    }
    return sum % 10 == 0;
  }

  /// Expiry is valid through the final day of the stated month, so a card
  /// expiring this month is still good today.
  static bool isValidExpiry(int month, int year, {DateTime? now}) {
    if (month < 1 || month > 12) return false;

    final DateTime current = now ?? DateTime.now();
    final int fullYear = year < 100 ? 2000 + year : year;

    if (fullYear < current.year) return false;
    if (fullYear == current.year && month < current.month) return false;
    // Reject implausibly distant expiries — almost always a typo.
    if (fullYear > current.year + 20) return false;
    return true;
  }

  /// Amex uses a 4-digit CID; every other brand uses 3.
  static bool isValidCvc(String cvc, {CardBrand brand = CardBrand.unknown}) {
    final String digits = cvc.replaceAll(RegExp(r'\D'), '');
    if (digits.length != cvc.length) return false;
    if (brand == CardBrand.amex) return digits.length == 4;
    if (brand == CardBrand.unknown) {
      return digits.length == 3 || digits.length == 4;
    }
    return digits.length == 3;
  }

  static CardBrand detectBrand(String input) {
    final String d = input.replaceAll(RegExp(r'\D'), '');
    if (d.isEmpty) return CardBrand.unknown;

    if (d.startsWith('4')) return CardBrand.visa;
    if (RegExp(r'^3[47]').hasMatch(d)) return CardBrand.amex;
    if (RegExp(r'^(5[1-5]|2(2[2-9]|[3-6]\d|7[01]|720))').hasMatch(d)) {
      return CardBrand.mastercard;
    }
    if (RegExp(r'^(6011|65|64[4-9])').hasMatch(d)) return CardBrand.discover;
    if (RegExp(r'^3(0[0-5]|[68])').hasMatch(d)) return CardBrand.dinersClub;
    if (RegExp(r'^35(2[89]|[3-8]\d)').hasMatch(d)) return CardBrand.jcb;
    if (RegExp(r'^62').hasMatch(d)) return CardBrand.unionPay;
    return CardBrand.unknown;
  }

  /// Groups digits the way the brand prints them: 4-6-5 for Amex, 4-4-4-4
  /// otherwise.
  static String formatCardNumber(String input) {
    final String d = input.replaceAll(RegExp(r'\D'), '');
    final CardBrand brand = detectBrand(d);
    final List<int> groups = brand == CardBrand.amex
        ? const <int>[4, 6, 5]
        : const <int>[4, 4, 4, 4];

    final StringBuffer buffer = StringBuffer();
    int index = 0;
    for (final int size in groups) {
      if (index >= d.length) break;
      if (buffer.isNotEmpty) buffer.write(' ');
      final int end = (index + size).clamp(0, d.length);
      buffer.write(d.substring(index, end));
      index = end;
    }
    if (index < d.length) buffer.write(d.substring(index));
    return buffer.toString();
  }

  static int maxLengthFor(CardBrand brand) {
    switch (brand) {
      case CardBrand.amex:
        return 15;
      case CardBrand.dinersClub:
        return 14;
      default:
        return 16;
    }
  }

  static int cvcLengthFor(CardBrand brand) =>
      brand == CardBrand.amex ? 4 : 3;
}

enum CardBrand {
  visa,
  mastercard,
  amex,
  discover,
  dinersClub,
  jcb,
  unionPay,
  unknown;

  String get displayName {
    switch (this) {
      case CardBrand.visa:
        return 'Visa';
      case CardBrand.mastercard:
        return 'Mastercard';
      case CardBrand.amex:
        return 'American Express';
      case CardBrand.discover:
        return 'Discover';
      case CardBrand.dinersClub:
        return 'Diners Club';
      case CardBrand.jcb:
        return 'JCB';
      case CardBrand.unionPay:
        return 'UnionPay';
      case CardBrand.unknown:
        return 'Card';
    }
  }

  /// Parses the brand string Stripe returns on a PaymentMethod.
  static CardBrand fromStripe(String? value) {
    switch (value?.toLowerCase()) {
      case 'visa':
        return CardBrand.visa;
      case 'mastercard':
        return CardBrand.mastercard;
      case 'amex':
      case 'american_express':
        return CardBrand.amex;
      case 'discover':
        return CardBrand.discover;
      case 'diners':
      case 'diners_club':
        return CardBrand.dinersClub;
      case 'jcb':
        return CardBrand.jcb;
      case 'unionpay':
        return CardBrand.unionPay;
      default:
        return CardBrand.unknown;
    }
  }
}
