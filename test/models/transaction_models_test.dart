import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:stripe_payment_flutter/core/utils/card_validator.dart';
import 'package:stripe_payment_flutter/shared/models/transaction_models.dart';

void main() {
  setUpAll(() => Intl.defaultLocale = 'en_US');

  group('TransactionStatus.fromString', () {
    test('maps the plain statuses', () {
      expect(
        TransactionStatus.fromString('succeeded'),
        TransactionStatus.succeeded,
      );
      expect(TransactionStatus.fromString('pending'), TransactionStatus.pending);
      expect(
        TransactionStatus.fromString('processing'),
        TransactionStatus.processing,
      );
      expect(TransactionStatus.fromString('failed'), TransactionStatus.failed);
      expect(
        TransactionStatus.fromString('refunded'),
        TransactionStatus.refunded,
      );
      expect(
        TransactionStatus.fromString('partially_refunded'),
        TransactionStatus.partiallyRefunded,
      );
      expect(
        TransactionStatus.fromString('canceled'),
        TransactionStatus.canceled,
      );
    });

    test('treats requires_action as pending', () {
      // The charge is not lost, the bank just wants a challenge finished.
      expect(
        TransactionStatus.fromString('requires_action'),
        TransactionStatus.pending,
      );
      expect(
        TransactionStatus.fromString('requires_confirmation'),
        TransactionStatus.pending,
      );
    });

    test('treats requires_payment_method as failed', () {
      // The customer's card was rejected and a new one is needed.
      expect(
        TransactionStatus.fromString('requires_payment_method'),
        TransactionStatus.failed,
      );
    });

    test('is case insensitive', () {
      expect(
        TransactionStatus.fromString('SUCCEEDED'),
        TransactionStatus.succeeded,
      );
    });

    test('defaults to unknown for null or an unrecognised status', () {
      expect(TransactionStatus.fromString(null), TransactionStatus.unknown);
      expect(TransactionStatus.fromString('teleported'), TransactionStatus.unknown);
    });
  });

  group('Transaction.fromJson refund derivation', () {
    test('reports a fully refunded charge the backend still calls succeeded',
        () {
      final Transaction transaction = Transaction.fromJson(<String, dynamic>{
        'id': 'tx_1',
        'amount': 5000,
        'refundedAmount': 5000,
        'status': 'succeeded',
        'currency': 'usd',
      });
      expect(transaction.status, TransactionStatus.refunded);
    });

    test('reports a partially refunded charge the backend calls succeeded', () {
      final Transaction transaction = Transaction.fromJson(<String, dynamic>{
        'id': 'tx_2',
        'amount': 5000,
        'refundedAmount': 2000,
        'status': 'succeeded',
        'currency': 'usd',
      });
      expect(transaction.status, TransactionStatus.partiallyRefunded);
    });

    test('leaves a succeeded charge with no refund alone', () {
      final Transaction transaction = Transaction.fromJson(<String, dynamic>{
        'id': 'tx_3',
        'amount': 5000,
        'status': 'succeeded',
        'currency': 'usd',
      });
      expect(transaction.status, TransactionStatus.succeeded);
      expect(transaction.refundedAmount, 0);
    });

    test('does not rewrite a status that is not succeeded', () {
      final Transaction transaction = Transaction.fromJson(<String, dynamic>{
        'id': 'tx_4',
        'amount': 5000,
        'refundedAmount': 5000,
        'status': 'failed',
        'currency': 'usd',
      });
      expect(transaction.status, TransactionStatus.failed);
    });
  });

  group('Transaction.fromJson field parsing', () {
    test('reads last4 from either cardLast4 or last4', () {
      expect(
        Transaction.fromJson(<String, dynamic>{
          'id': 'tx',
          'amount': 100,
          'cardLast4': '4242',
        }).cardLast4,
        '4242',
      );
      expect(
        Transaction.fromJson(<String, dynamic>{
          'id': 'tx',
          'amount': 100,
          'last4': '0005',
        }).cardLast4,
        '0005',
      );
    });

    test('parses a Unix-seconds created field', () {
      final Transaction transaction = Transaction.fromJson(<String, dynamic>{
        'id': 'tx',
        'amount': 100,
        'created': 1710412200,
      });
      expect(
        transaction.createdAt.millisecondsSinceEpoch,
        1710412200 * 1000,
      );
    });

    test('parses an ISO-8601 createdAt field', () {
      final Transaction transaction = Transaction.fromJson(<String, dynamic>{
        'id': 'tx',
        'amount': 100,
        'createdAt': '2024-03-14T10:30:00Z',
      });
      expect(
        transaction.createdAt.toUtc(),
        DateTime.utc(2024, 3, 14, 10, 30),
      );
    });

    test('defaults a missing currency to usd', () {
      expect(
        Transaction.fromJson(<String, dynamic>{'id': 'tx', 'amount': 1}).currency,
        'usd',
      );
    });
  });

  group('Transaction amounts', () {
    final Transaction partial = Transaction(
      id: 'tx_partial',
      amount: 5000,
      currency: 'usd',
      status: TransactionStatus.partiallyRefunded,
      createdAt: DateTime(2024, 3, 14),
      refundedAmount: 2000,
    );
    final Transaction full = Transaction(
      id: 'tx_full',
      amount: 5000,
      currency: 'usd',
      status: TransactionStatus.refunded,
      createdAt: DateTime(2024, 3, 14),
      refundedAmount: 5000,
    );
    final Transaction clean = Transaction(
      id: 'tx_clean',
      amount: 5000,
      currency: 'usd',
      status: TransactionStatus.succeeded,
      createdAt: DateTime(2024, 3, 14),
      cardBrand: 'visa',
      cardLast4: '4242',
    );

    test('netAmount is what the customer is actually out', () {
      expect(partial.netAmount, 3000);
      expect(full.netAmount, 0);
      expect(clean.netAmount, 5000);
    });

    test('hasRefund is true only once something was refunded', () {
      expect(clean.hasRefund, isFalse);
      expect(partial.hasRefund, isTrue);
      expect(full.hasRefund, isTrue);
    });

    test('isFullyRefunded is true only when the whole charge came back', () {
      expect(partial.isFullyRefunded, isFalse);
      expect(full.isFullyRefunded, isTrue);
      expect(clean.isFullyRefunded, isFalse);
    });

    test('isFullyRefunded is false for a zero-amount charge', () {
      final Transaction zero = Transaction(
        id: 'tx_zero',
        amount: 0,
        currency: 'usd',
        status: TransactionStatus.succeeded,
        createdAt: DateTime(2024, 3, 14),
      );
      expect(zero.isFullyRefunded, isFalse);
    });

    test('formats the charge, the refund and the net', () {
      expect(partial.formattedAmount, r'$50.00');
      expect(partial.formattedRefundedAmount, r'$20.00');
      expect(partial.formattedNetAmount, r'$30.00');
    });

    test('paymentMethodLabel names the brand and last four', () {
      expect(clean.paymentMethodLabel, 'Visa ····4242');
    });

    test('paymentMethodLabel degrades to Card with no last four', () {
      expect(partial.paymentMethodLabel, 'Card');
    });
  });

  group('TransactionFilter.matches', () {
    final Transaction succeeded = Transaction(
      id: 'tx_ok',
      amount: 100,
      currency: 'usd',
      status: TransactionStatus.succeeded,
      createdAt: DateTime(2024, 3, 14),
    );
    final Transaction failed = Transaction(
      id: 'tx_bad',
      amount: 100,
      currency: 'usd',
      status: TransactionStatus.failed,
      createdAt: DateTime(2024, 3, 14),
    );

    test('matches everything when the filter is empty', () {
      const TransactionFilter filter = TransactionFilter();
      expect(filter.isEmpty, isTrue);
      expect(filter.matches(succeeded), isTrue);
      expect(filter.matches(failed), isTrue);
    });

    test('keeps only the selected statuses', () {
      const TransactionFilter filter = TransactionFilter(
        statuses: <TransactionStatus>{TransactionStatus.succeeded},
      );
      expect(filter.matches(succeeded), isTrue);
      expect(filter.matches(failed), isFalse);
    });

    test('drops anything before startDate', () {
      final TransactionFilter filter =
          TransactionFilter(startDate: DateTime(2024, 3, 20));
      expect(filter.matches(succeeded), isFalse);
      expect(filter.isEmpty, isFalse);
    });

    test('keeps anything on or after startDate', () {
      final TransactionFilter filter =
          TransactionFilter(startDate: DateTime(2024, 3, 1));
      expect(filter.matches(succeeded), isTrue);
    });

    test('drops anything after endDate', () {
      final TransactionFilter filter =
          TransactionFilter(endDate: DateTime(2024, 3, 1));
      expect(filter.matches(succeeded), isFalse);
    });

    test('keeps a transaction inside a start/end window', () {
      final TransactionFilter filter = TransactionFilter(
        startDate: DateTime(2024, 3, 1),
        endDate: DateTime(2024, 3, 31),
      );
      expect(filter.matches(succeeded), isTrue);
    });
  });

  group('TransactionFilter.toQueryParameters', () {
    test('is empty when nothing is filtered', () {
      expect(const TransactionFilter().toQueryParameters(), isEmpty);
    });

    test('joins statuses into a single comma-separated parameter', () {
      const TransactionFilter filter = TransactionFilter(
        statuses: <TransactionStatus>{
          TransactionStatus.succeeded,
          TransactionStatus.refunded,
        },
      );
      expect(filter.toQueryParameters()['status'], 'succeeded,refunded');
    });

    test('sends dates as ISO-8601', () {
      final DateTime start = DateTime(2024, 3, 1);
      final DateTime end = DateTime(2024, 3, 31);
      final TransactionFilter filter =
          TransactionFilter(startDate: start, endDate: end);
      final Map<String, dynamic> params = filter.toQueryParameters();
      expect(params['startDate'], start.toIso8601String());
      expect(params['endDate'], end.toIso8601String());
    });
  });

  group('TransactionFilter.copyWith', () {
    test('clearDates drops both ends of the window', () {
      final TransactionFilter filter = TransactionFilter(
        statuses: const <TransactionStatus>{TransactionStatus.failed},
        startDate: DateTime(2024, 3, 1),
        endDate: DateTime(2024, 3, 31),
      );
      final TransactionFilter cleared = filter.copyWith(clearDates: true);
      expect(cleared.startDate, isNull);
      expect(cleared.endDate, isNull);
      expect(cleared.statuses, <TransactionStatus>{TransactionStatus.failed});
    });
  });

  group('SavedPaymentMethod', () {
    final int thisYear = DateTime.now().year;

    SavedPaymentMethod card({
      int? expMonth,
      int? expYear,
      CardBrand brand = CardBrand.visa,
    }) =>
        SavedPaymentMethod(
          id: 'pm_1',
          brand: brand,
          last4: '4242',
          expMonth: expMonth ?? 12,
          expYear: expYear ?? thisYear + 3,
        );

    test('displayLabel names the brand and last four', () {
      expect(card().displayLabel, 'Visa ····4242');
      expect(card(brand: CardBrand.amex).displayLabel, 'American Express ····4242');
    });

    test('formattedExpiry zero-pads the month and shortens the year', () {
      expect(
        SavedPaymentMethod(
          id: 'pm',
          brand: CardBrand.visa,
          last4: '4242',
          expMonth: 1,
          expYear: 2030,
        ).formattedExpiry,
        '01/30',
      );
      expect(
        SavedPaymentMethod(
          id: 'pm',
          brand: CardBrand.visa,
          last4: '4242',
          expMonth: 11,
          expYear: 2029,
        ).formattedExpiry,
        '11/29',
      );
    });

    test('isExpired is true for a card from a past year', () {
      expect(card(expYear: thisYear - 1).isExpired, isTrue);
    });

    test('isExpired is false for a card years away', () {
      expect(card(expYear: thisYear + 3).isExpired, isFalse);
    });

    test('isExpired is false for a card expiring this month', () {
      // Valid through the last day of the stated month.
      final DateTime now = DateTime.now();
      expect(card(expMonth: now.month, expYear: now.year).isExpired, isFalse);
    });

    test('isExpiringSoon is false for a card years away', () {
      expect(card(expYear: thisYear + 3).isExpiringSoon, isFalse);
    });

    test('isExpiringSoon is false for a card that already expired', () {
      // An expired card is a different problem with a different message.
      final SavedPaymentMethod expired = card(expMonth: 1, expYear: thisYear - 2);
      expect(expired.isExpired, isTrue);
      expect(expired.isExpiringSoon, isFalse);
    });

    test('isExpiringSoon is true for a card inside the 60-day window', () {
      final DateTime soon = DateTime.now().add(const Duration(days: 20));
      final SavedPaymentMethod method = card(
        expMonth: soon.month,
        expYear: soon.year,
      );
      expect(method.isExpired, isFalse);
      expect(method.isExpiringSoon, isTrue);
    });

    test('copyWith flips the default flag and keeps the card', () {
      final SavedPaymentMethod promoted = card().copyWith(isDefault: true);
      expect(promoted.isDefault, isTrue);
      expect(promoted.id, 'pm_1');
      expect(promoted.last4, '4242');
    });

    test('fromJson reads a nested Stripe card object', () {
      final SavedPaymentMethod method =
          SavedPaymentMethod.fromJson(<String, dynamic>{
        'id': 'pm_nested',
        'isDefault': true,
        'billingName': 'Ada Lovelace',
        'card': <String, dynamic>{
          'brand': 'visa',
          'last4': '4242',
          'exp_month': 12,
          'exp_year': 2031,
        },
      });
      expect(method.id, 'pm_nested');
      expect(method.brand, CardBrand.visa);
      expect(method.last4, '4242');
      expect(method.expMonth, 12);
      expect(method.expYear, 2031);
      expect(method.isDefault, isTrue);
      expect(method.billingName, 'Ada Lovelace');
    });

    test('fromJson reads a flattened card object', () {
      final SavedPaymentMethod method =
          SavedPaymentMethod.fromJson(<String, dynamic>{
        'id': 'pm_flat',
        'brand': 'amex',
        'last4': '0005',
        'expMonth': 6,
        'expYear': 2030,
      });
      expect(method.id, 'pm_flat');
      expect(method.brand, CardBrand.amex);
      expect(method.last4, '0005');
      expect(method.expMonth, 6);
      expect(method.expYear, 2030);
      expect(method.isDefault, isFalse);
    });

    test('fromJson masks a missing last4 rather than crashing', () {
      final SavedPaymentMethod method =
          SavedPaymentMethod.fromJson(<String, dynamic>{'id': 'pm_bare'});
      expect(method.last4, '••••');
      expect(method.brand, CardBrand.unknown);
      expect(method.expMonth, 1);
    });
  });
}
