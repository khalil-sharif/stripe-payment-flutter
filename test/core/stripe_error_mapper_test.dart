import 'package:flutter_test/flutter_test.dart';
import 'package:stripe_payment_flutter/core/errors/failures.dart';
import 'package:stripe_payment_flutter/core/errors/stripe_error_mapper.dart';

void main() {
  const String fallback = 'We could not process your payment. Please try again.';

  group('messageForCode', () {
    test('explains a card_declined error without naming the code', () {
      final String message = StripeErrorMapper.messageForCode('card_declined');
      expect(message, isNot(fallback));
      expect(message, contains('declined'));
    });

    test('explains an expired_card error', () {
      expect(
        StripeErrorMapper.messageForCode('expired_card'),
        'Your card has expired. Try a different card.',
      );
    });

    test('explains an incorrect_cvc error', () {
      expect(
        StripeErrorMapper.messageForCode('incorrect_cvc'),
        "Your card's security code is incorrect.",
      );
    });

    test('explains an insufficient_funds error', () {
      expect(
        StripeErrorMapper.messageForCode('insufficient_funds'),
        'Your card has insufficient funds. Try a different payment method.',
      );
    });

    test('explains an authentication_required error', () {
      expect(
        StripeErrorMapper.messageForCode('authentication_required'),
        'This payment requires additional authentication from your bank.',
      );
    });

    test('prefers the decline-code table over the error-code table', () {
      // `expired_card` exists in both tables; the decline-code entry wins
      // because a decline code is the more specific signal.
      expect(
        StripeErrorMapper.messageForCode('expired_card'),
        'Your card has expired. Try a different card.',
      );
      // lost_card only exists in the decline table, so a hit there proves the
      // decline table is consulted at all.
      expect(
        StripeErrorMapper.messageForCode('lost_card'),
        'This card was reported lost and cannot be used.',
      );
      expect(
        StripeErrorMapper.messageForCode('do_not_honor'),
        'Your card was declined by your bank. Contact them for details.',
      );
    });

    test('falls back for a null code', () {
      expect(StripeErrorMapper.messageForCode(null), fallback);
    });

    test('falls back for an empty code', () {
      expect(StripeErrorMapper.messageForCode(''), fallback);
    });

    test('falls back for an unrecognised code', () {
      expect(StripeErrorMapper.messageForCode('some_new_code_2030'), fallback);
    });

    test('never returns an empty message and never leaks the raw code', () {
      const List<String> codes = <String>[
        'card_declined',
        'expired_card',
        'incorrect_cvc',
        'invalid_cvc',
        'incorrect_number',
        'invalid_number',
        'insufficient_funds',
        'authentication_required',
        'processing_error',
        'lost_card',
        'stolen_card',
        'fraudulent',
        'generic_decline',
        'do_not_honor',
        'card_velocity_exceeded',
        'amount_too_small',
        'amount_too_large',
        'rate_limit',
        'try_again_later',
      ];

      for (final String code in codes) {
        final String message = StripeErrorMapper.messageForCode(code);
        expect(message, isNotEmpty, reason: 'empty message for $code');
        // A customer should never see `card_velocity_exceeded` on screen.
        expect(
          message,
          isNot(contains(code)),
          reason: 'message for $code leaks the raw code',
        );
      }
    });
  });

  group('isRetryable', () {
    test('is false for a card that cannot ever work again', () {
      expect(StripeErrorMapper.isRetryable('lost_card'), isFalse);
      expect(StripeErrorMapper.isRetryable('stolen_card'), isFalse);
      expect(StripeErrorMapper.isRetryable('fraudulent'), isFalse);
      expect(StripeErrorMapper.isRetryable('pickup_card'), isFalse);
      expect(StripeErrorMapper.isRetryable('restricted_card'), isFalse);
    });

    test('is false when the amount itself is out of bounds', () {
      expect(StripeErrorMapper.isRetryable('amount_too_small'), isFalse);
      expect(StripeErrorMapper.isRetryable('amount_too_large'), isFalse);
    });

    test('is true for a transient or correctable failure', () {
      expect(StripeErrorMapper.isRetryable('processing_error'), isTrue);
      expect(StripeErrorMapper.isRetryable('insufficient_funds'), isTrue);
      expect(StripeErrorMapper.isRetryable('incorrect_cvc'), isTrue);
      expect(StripeErrorMapper.isRetryable('try_again_later'), isTrue);
      expect(StripeErrorMapper.isRetryable('generic_decline'), isTrue);
    });

    test('is true for a null or unrecognised code', () {
      expect(StripeErrorMapper.isRetryable(null), isTrue);
      expect(StripeErrorMapper.isRetryable('some_new_code_2030'), isTrue);
    });
  });

  group('map', () {
    // A real `StripeException` is not constructed here: its `error` field
    // requires SDK types that cannot be faked cheaply. The pure code->message
    // surface above covers the mapping logic; these two cases cover the
    // branches that need no SDK type.
    test('returns an existing Failure unchanged', () {
      const Failure failure = PaymentFailure(
        message: 'Your card was declined.',
        code: 'card_declined',
      );
      expect(identical(StripeErrorMapper.map(failure), failure), isTrue);
    });

    test('returns the same instance for every Failure subtype', () {
      const Failure canceled = PaymentCanceledFailure();
      const Failure validation = ValidationFailure(message: 'Enter a code.');
      expect(StripeErrorMapper.map(canceled), same(canceled));
      expect(StripeErrorMapper.map(validation), same(validation));
    });

    test('returns UnknownFailure for an object it cannot classify', () {
      final Failure mapped = StripeErrorMapper.map(Exception('socket died'));
      expect(mapped, isA<UnknownFailure>());
      expect(mapped.message, 'Something went wrong. Please try again.');
      // The raw exception text must never reach the UI.
      expect(mapped.message, isNot(contains('socket')));
    });
  });
}
