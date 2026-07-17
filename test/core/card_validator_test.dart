import 'package:flutter_test/flutter_test.dart';
import 'package:stripe_payment_flutter/core/utils/card_validator.dart';

void main() {
  group('isValidCardNumber', () {
    test('accepts the Stripe test Visa', () {
      expect(CardValidator.isValidCardNumber('4242424242424242'), isTrue);
    });

    test('accepts the Stripe test Mastercard', () {
      expect(CardValidator.isValidCardNumber('5555555555554444'), isTrue);
    });

    test('accepts the Stripe test Amex', () {
      expect(CardValidator.isValidCardNumber('378282246310005'), isTrue);
    });

    test('ignores spaces and dashes between digits', () {
      expect(CardValidator.isValidCardNumber('4242 4242 4242 4242'), isTrue);
      expect(CardValidator.isValidCardNumber('4242-4242-4242-4242'), isTrue);
    });

    test('rejects a number that fails the Luhn checksum', () {
      expect(CardValidator.isValidCardNumber('4242424242424241'), isFalse);
    });

    test('rejects a number shorter than 12 digits', () {
      expect(CardValidator.isValidCardNumber('424242'), isFalse);
    });

    test('rejects a number longer than 19 digits', () {
      expect(CardValidator.isValidCardNumber('42424242424242424242'), isFalse);
    });

    test('rejects input with no digits at all', () {
      expect(CardValidator.isValidCardNumber('not-a-card-number'), isFalse);
    });

    test('rejects an empty string', () {
      expect(CardValidator.isValidCardNumber(''), isFalse);
    });
  });

  group('isValidExpiry', () {
    // Injected so the suite does not change meaning as the wall clock moves.
    final DateTime now = DateTime(2024, 6, 15);

    test('accepts a card expiring in the current month', () {
      // Cards are good through the last day of their stated month.
      expect(CardValidator.isValidExpiry(6, 2024, now: now), isTrue);
    });

    test('accepts a card expiring later this year', () {
      expect(CardValidator.isValidExpiry(12, 2024, now: now), isTrue);
    });

    test('rejects a card that expired last month', () {
      expect(CardValidator.isValidExpiry(5, 2024, now: now), isFalse);
    });

    test('rejects a card that expired in a previous year', () {
      expect(CardValidator.isValidExpiry(12, 2023, now: now), isFalse);
    });

    test('rejects an expiry more than 20 years out as a typo', () {
      expect(CardValidator.isValidExpiry(6, 2045, now: now), isFalse);
    });

    test('accepts an expiry exactly 20 years out', () {
      expect(CardValidator.isValidExpiry(6, 2044, now: now), isTrue);
    });

    test('rejects month 0 and month 13', () {
      expect(CardValidator.isValidExpiry(0, 2030, now: now), isFalse);
      expect(CardValidator.isValidExpiry(13, 2030, now: now), isFalse);
    });

    test('expands a two-digit year to 20xx', () {
      expect(CardValidator.isValidExpiry(6, 30, now: now), isTrue);
      expect(CardValidator.isValidExpiry(6, 23, now: now), isFalse);
    });
  });

  group('isValidCvc', () {
    test('requires 4 digits for amex', () {
      expect(CardValidator.isValidCvc('1234', brand: CardBrand.amex), isTrue);
      expect(CardValidator.isValidCvc('123', brand: CardBrand.amex), isFalse);
    });

    test('requires 3 digits for visa', () {
      expect(CardValidator.isValidCvc('123', brand: CardBrand.visa), isTrue);
      expect(CardValidator.isValidCvc('1234', brand: CardBrand.visa), isFalse);
    });

    test('requires 3 digits for mastercard', () {
      expect(
        CardValidator.isValidCvc('123', brand: CardBrand.mastercard),
        isTrue,
      );
      expect(
        CardValidator.isValidCvc('12', brand: CardBrand.mastercard),
        isFalse,
      );
    });

    test('accepts 3 or 4 digits when the brand is unknown', () {
      expect(CardValidator.isValidCvc('123'), isTrue);
      expect(CardValidator.isValidCvc('1234'), isTrue);
      expect(CardValidator.isValidCvc('12'), isFalse);
    });

    test('rejects a cvc containing anything but digits', () {
      expect(CardValidator.isValidCvc('12a', brand: CardBrand.visa), isFalse);
      expect(CardValidator.isValidCvc('1 2', brand: CardBrand.visa), isFalse);
      expect(CardValidator.isValidCvc('abc'), isFalse);
    });

    test('rejects an empty cvc', () {
      expect(CardValidator.isValidCvc(''), isFalse);
    });
  });

  group('detectBrand', () {
    test('detects visa from a leading 4', () {
      expect(CardValidator.detectBrand('4242424242424242'), CardBrand.visa);
    });

    test('detects mastercard in both the 5x and 2x ranges', () {
      expect(
        CardValidator.detectBrand('5555555555554444'),
        CardBrand.mastercard,
      );
      expect(
        CardValidator.detectBrand('2223003122003222'),
        CardBrand.mastercard,
      );
    });

    test('detects amex from 34 and 37', () {
      expect(CardValidator.detectBrand('378282246310005'), CardBrand.amex);
      expect(CardValidator.detectBrand('348282246310005'), CardBrand.amex);
    });

    test('detects discover', () {
      expect(CardValidator.detectBrand('6011111111111117'), CardBrand.discover);
      expect(CardValidator.detectBrand('6511111111111119'), CardBrand.discover);
    });

    test('detects diners club', () {
      expect(CardValidator.detectBrand('30569309025904'), CardBrand.dinersClub);
      expect(CardValidator.detectBrand('36227206271667'), CardBrand.dinersClub);
    });

    test('detects jcb', () {
      expect(CardValidator.detectBrand('3566002020360505'), CardBrand.jcb);
    });

    test('detects unionpay', () {
      expect(CardValidator.detectBrand('6200000000000005'), CardBrand.unionPay);
    });

    test('returns unknown for an empty or unrecognised prefix', () {
      expect(CardValidator.detectBrand(''), CardBrand.unknown);
      expect(CardValidator.detectBrand('9999999999999999'), CardBrand.unknown);
    });
  });

  group('formatCardNumber', () {
    test('groups a 16-digit card as 4-4-4-4', () {
      expect(
        CardValidator.formatCardNumber('4242424242424242'),
        '4242 4242 4242 4242',
      );
    });

    test('groups an amex card as 4-6-5', () {
      expect(
        CardValidator.formatCardNumber('378282246310005'),
        '3782 822463 10005',
      );
    });

    test('groups a partially typed number without a trailing separator', () {
      expect(CardValidator.formatCardNumber('42424'), '4242 4');
      expect(CardValidator.formatCardNumber('4242'), '4242');
    });

    test('re-groups a number that already contains spaces', () {
      expect(
        CardValidator.formatCardNumber('4242 4242 4242 4242'),
        '4242 4242 4242 4242',
      );
    });

    test('appends digits beyond the last group rather than dropping them', () {
      expect(
        CardValidator.formatCardNumber('42424242424242421234'),
        '4242 4242 4242 42421234',
      );
    });

    test('returns an empty string for input with no digits', () {
      expect(CardValidator.formatCardNumber('abc'), '');
    });
  });

  group('maxLengthFor / cvcLengthFor', () {
    test('reports the printed length per brand', () {
      expect(CardValidator.maxLengthFor(CardBrand.amex), 15);
      expect(CardValidator.maxLengthFor(CardBrand.dinersClub), 14);
      expect(CardValidator.maxLengthFor(CardBrand.visa), 16);
      expect(CardValidator.cvcLengthFor(CardBrand.amex), 4);
      expect(CardValidator.cvcLengthFor(CardBrand.visa), 3);
    });
  });

  group('CardBrand.fromStripe', () {
    test('maps every brand string Stripe returns', () {
      expect(CardBrand.fromStripe('visa'), CardBrand.visa);
      expect(CardBrand.fromStripe('mastercard'), CardBrand.mastercard);
      expect(CardBrand.fromStripe('amex'), CardBrand.amex);
      expect(CardBrand.fromStripe('american_express'), CardBrand.amex);
      expect(CardBrand.fromStripe('discover'), CardBrand.discover);
      expect(CardBrand.fromStripe('diners'), CardBrand.dinersClub);
      expect(CardBrand.fromStripe('diners_club'), CardBrand.dinersClub);
      expect(CardBrand.fromStripe('jcb'), CardBrand.jcb);
      expect(CardBrand.fromStripe('unionpay'), CardBrand.unionPay);
    });

    test('is case insensitive', () {
      expect(CardBrand.fromStripe('VISA'), CardBrand.visa);
    });

    test('falls back to unknown for null or an unrecognised brand', () {
      expect(CardBrand.fromStripe(null), CardBrand.unknown);
      expect(CardBrand.fromStripe('elo'), CardBrand.unknown);
      expect(CardBrand.fromStripe(''), CardBrand.unknown);
    });

    test('gives the unknown brand a neutral display name', () {
      expect(CardBrand.unknown.displayName, 'Card');
      expect(CardBrand.amex.displayName, 'American Express');
    });
  });
}
