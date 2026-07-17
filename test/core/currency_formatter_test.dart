import 'package:flutter_test/flutter_test.dart';
import 'package:stripe_payment_flutter/core/utils/currency_formatter.dart';

void main() {
  // Every `format()` call below passes an explicit locale. Without it the
  // formatter falls back to `Intl.getCurrentLocale()`, which is whatever the
  // machine running the suite is set to — grouping separators and symbol
  // placement would then differ between a developer's laptop and CI, and the
  // test would be asserting the environment rather than the code.
  const String locale = 'en_US';

  group('format', () {
    test('renders usd minor units as dollars and cents', () {
      expect(CurrencyFormatter.format(1050, 'usd', locale: locale), r'$10.50');
    });

    test('renders eur with the euro symbol', () {
      expect(CurrencyFormatter.format(1050, 'eur', locale: locale), '€10.50');
    });

    test('renders gbp with the pound symbol', () {
      expect(CurrencyFormatter.format(1050, 'gbp', locale: locale), '£10.50');
    });

    test('returns ¥1,000 for a zero-decimal currency, not ¥10.00', () {
      // The 100x bug this branch exists to prevent.
      expect(CurrencyFormatter.format(1000, 'jpy', locale: locale), '¥1,000');
    });

    test('groups thousands in a decimal currency', () {
      expect(
        CurrencyFormatter.format(123456, 'usd', locale: locale),
        r'$1,234.56',
      );
    });

    test('is case insensitive about the currency code', () {
      expect(
        CurrencyFormatter.format(1000, 'JPY', locale: locale),
        CurrencyFormatter.format(1000, 'jpy', locale: locale),
      );
    });
  });

  group('isZeroDecimal / decimalDigitsFor', () {
    test('reports jpy and krw as zero-decimal', () {
      expect(CurrencyFormatter.isZeroDecimal('jpy'), isTrue);
      expect(CurrencyFormatter.isZeroDecimal('KRW'), isTrue);
    });

    test('reports usd as a decimal currency', () {
      expect(CurrencyFormatter.isZeroDecimal('usd'), isFalse);
    });

    test('returns 2 digits for usd and 0 for jpy', () {
      expect(CurrencyFormatter.decimalDigitsFor('usd'), 2);
      expect(CurrencyFormatter.decimalDigitsFor('eur'), 2);
      expect(CurrencyFormatter.decimalDigitsFor('jpy'), 0);
    });
  });

  group('toMinorUnits', () {
    test('converts major units to cents', () {
      expect(CurrencyFormatter.toMinorUnits(10.50, 'usd'), 1050);
    });

    test('rounds away float drift instead of shaving a cent', () {
      // 10.1 * 100 is 1010.0000000000001 in IEEE 754; truncation would charge
      // $10.10 as 1010 only by luck, and 0.29 * 100 is 28.999999999999996,
      // which truncates to 28.
      expect(CurrencyFormatter.toMinorUnits(10.1, 'usd'), 1010);
      expect(CurrencyFormatter.toMinorUnits(0.29, 'usd'), 29);
    });

    test('leaves a zero-decimal amount as a whole unit', () {
      expect(CurrencyFormatter.toMinorUnits(1000, 'jpy'), 1000);
    });
  });

  group('toMajorUnits', () {
    test('converts cents back to major units', () {
      expect(CurrencyFormatter.toMajorUnits(1050, 'usd'), 10.5);
    });

    test('leaves a zero-decimal amount unscaled', () {
      expect(CurrencyFormatter.toMajorUnits(1000, 'jpy'), 1000.0);
    });

    test('round-trips through toMinorUnits for both currency kinds', () {
      expect(
        CurrencyFormatter.toMinorUnits(
          CurrencyFormatter.toMajorUnits(1050, 'usd'),
          'usd',
        ),
        1050,
      );
      expect(
        CurrencyFormatter.toMinorUnits(
          CurrencyFormatter.toMajorUnits(1000, 'jpy'),
          'jpy',
        ),
        1000,
      );
    });
  });

  group('toPlatformPayAmount', () {
    test('returns a two-decimal string for a decimal currency', () {
      expect(CurrencyFormatter.toPlatformPayAmount(1050, 'usd'), '10.50');
    });

    test('returns a whole-number string for a zero-decimal currency', () {
      expect(CurrencyFormatter.toPlatformPayAmount(1000, 'jpy'), '1000');
    });

    test('never groups or prefixes a symbol', () {
      expect(CurrencyFormatter.toPlatformPayAmount(123456, 'usd'), '1234.56');
    });
  });

  group('symbolFor', () {
    test('returns the known symbol for a mapped currency', () {
      expect(CurrencyFormatter.symbolFor('usd'), r'$');
      expect(CurrencyFormatter.symbolFor('JPY'), '¥');
    });

    test('falls back to the uppercased code for an unknown currency', () {
      expect(CurrencyFormatter.symbolFor('zzz'), 'ZZZ ');
    });
  });
}
