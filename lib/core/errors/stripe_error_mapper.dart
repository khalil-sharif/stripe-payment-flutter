import 'package:flutter_stripe/flutter_stripe.dart';

import 'failures.dart';

/// Translates Stripe error codes into messages a customer can act on.
///
/// Stripe's own `message` field is written for developers and sometimes leaks
/// internal detail, so we map on the stable `code`/`decline_code` values and
/// only fall back to Stripe's text when we have no mapping.
class StripeErrorMapper {
  const StripeErrorMapper._();

  /// Keyed on Stripe `decline_code`, which is more specific than the
  /// `card_declined` error code it accompanies.
  static const Map<String, String> _declineCodeMessages = <String, String>{
    'insufficient_funds':
        'Your card has insufficient funds. Try a different payment method.',
    'lost_card': 'This card was reported lost and cannot be used.',
    'stolen_card': 'This card was reported stolen and cannot be used.',
    'expired_card': 'Your card has expired. Try a different card.',
    'incorrect_cvc': "Your card's security code is incorrect.",
    'incorrect_number': 'Your card number is incorrect.',
    'invalid_expiry_month': "Your card's expiration month is invalid.",
    'invalid_expiry_year': "Your card's expiration year is invalid.",
    'processing_error':
        'An error occurred while processing your card. Please try again.',
    'card_velocity_exceeded':
        'This card has exceeded its transaction limit. Try another card.',
    'currency_not_supported':
        'This card does not support the selected currency.',
    'do_not_honor':
        'Your card was declined by your bank. Contact them for details.',
    'fraudulent':
        'Your card was declined. Contact your bank for more information.',
    'generic_decline':
        'Your card was declined. Contact your bank for more information.',
    'pickup_card': 'This card cannot be used. Contact your bank.',
    'restricted_card': 'This card cannot be used. Contact your bank.',
    'try_again_later': 'Your card was declined. Please try again in a moment.',
    'withdrawal_count_limit_exceeded':
        'This card has exceeded its balance or credit limit.',
  };

  /// Keyed on Stripe `code` (error code).
  static const Map<String, String> _errorCodeMessages = <String, String>{
    'card_declined':
        'Your card was declined. Contact your bank or try a different card.',
    'expired_card': 'Your card has expired. Try a different card.',
    'incorrect_cvc': "Your card's security code is incorrect.",
    'invalid_cvc': "Your card's security code is invalid.",
    'incorrect_number': 'Your card number is incorrect.',
    'invalid_number': 'Your card number is invalid.',
    'invalid_expiry_month': "Your card's expiration month is invalid.",
    'invalid_expiry_year': "Your card's expiration year is invalid.",
    'processing_error':
        'An error occurred while processing your card. Please try again.',
    'authentication_required':
        'This payment requires additional authentication from your bank.',
    'insufficient_funds':
        'Your card has insufficient funds. Try a different payment method.',
    'payment_intent_authentication_failure':
        'We could not authenticate your payment method. Try a different card.',
    'payment_intent_payment_attempt_failed':
        'The payment attempt failed. Please try again.',
    'setup_intent_authentication_failure':
        'We could not verify this card. Try a different one.',
    'amount_too_small': 'The payment amount is below the minimum allowed.',
    'amount_too_large': 'The payment amount is above the maximum allowed.',
    'rate_limit': 'Too many requests. Please wait a moment and try again.',
    'api_connection_error':
        'We could not reach the payment network. Check your connection.',
    'testmode_charges_only':
        'This payment method is not available in test mode.',
  };

  static const String _fallbackMessage =
      'We could not process your payment. Please try again.';

  /// Errors where retrying the identical request cannot succeed.
  static const Set<String> _nonRetryableCodes = <String>{
    'lost_card',
    'stolen_card',
    'fraudulent',
    'pickup_card',
    'restricted_card',
    'amount_too_small',
    'amount_too_large',
  };

  /// Maps a code (either an error code or a decline code) to a message.
  static String messageForCode(String? code) {
    if (code == null || code.isEmpty) return _fallbackMessage;
    return _declineCodeMessages[code] ??
        _errorCodeMessages[code] ??
        _fallbackMessage;
  }

  static bool isRetryable(String? code) =>
      code == null || !_nonRetryableCodes.contains(code);

  /// Converts an exception thrown by the Stripe SDK into a [Failure].
  static Failure map(Object error) {
    if (error is Failure) return error;

    if (error is StripeException) {
      final LocalizedErrorMessage e = error.error;
      final String? declineCode = e.declineCode;
      final String? code = e.code.name == 'unknown' ? null : e.code.name;
      final String? stripeCode = e.stripeErrorCode;

      // Cancellation is a normal outcome, not a failure to report.
      if (e.code == FailureCode.Canceled) {
        return const PaymentCanceledFailure();
      }

      final String? resolved = declineCode ?? stripeCode ?? code;

      if (resolved == 'authentication_required') {
        return const AuthenticationFailure();
      }

      final String message = _declineCodeMessages[declineCode] ??
          _errorCodeMessages[stripeCode] ??
          _errorCodeMessages[code] ??
          // Stripe's own text is the last resort — better than nothing, but
          // only when we have no mapping for the code.
          (e.localizedMessage?.isNotEmpty ?? false
              ? e.localizedMessage!
              : _fallbackMessage);

      return PaymentFailure(
        message: message,
        code: resolved,
        declineCode: declineCode,
        isRetryable: isRetryable(resolved),
      );
    }

    return const UnknownFailure();
  }
}
