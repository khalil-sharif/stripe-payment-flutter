import 'package:equatable/equatable.dart';

/// Base type for every error surfaced to the UI layer.
///
/// [message] is always safe to display: it is either written by us or mapped
/// from a Stripe error code by `StripeErrorMapper`. Raw exception text never
/// reaches this field.
abstract class Failure extends Equatable {
  const Failure({
    required this.message,
    this.code,
    this.isRetryable = false,
  });

  final String message;
  final String? code;
  final bool isRetryable;

  @override
  List<Object?> get props => <Object?>[message, code, isRetryable];

  @override
  String toString() => '$runtimeType(code: $code, message: $message)';
}

/// The backend responded with a non-2xx status.
class ServerFailure extends Failure {
  const ServerFailure({
    required super.message,
    super.code,
    super.isRetryable = true,
    this.statusCode,
  });

  final int? statusCode;

  @override
  List<Object?> get props => <Object?>[...super.props, statusCode];
}

/// No usable connection, DNS failure, or timeout.
class NetworkFailure extends Failure {
  const NetworkFailure({
    super.message = 'No internet connection. Check your network and try again.',
    super.code = 'network_error',
    super.isRetryable = true,
  });
}

/// A payment was declined or otherwise rejected by Stripe.
class PaymentFailure extends Failure {
  const PaymentFailure({
    required super.message,
    super.code,
    super.isRetryable = true,
    this.declineCode,
  });

  final String? declineCode;

  @override
  List<Object?> get props => <Object?>[...super.props, declineCode];
}

/// The user dismissed the Payment Sheet or platform pay sheet.
///
/// Modelled as a distinct type because cancellation is not an error — the UI
/// returns to checkout silently rather than showing a red banner.
class PaymentCanceledFailure extends Failure {
  const PaymentCanceledFailure({
    super.message = 'Payment canceled.',
    super.code = 'canceled',
    super.isRetryable = true,
  });
}

/// 3D Secure / SCA challenge is required but was not completed.
class AuthenticationFailure extends Failure {
  const AuthenticationFailure({
    super.message =
        'This payment requires additional authentication from your bank.',
    super.code = 'authentication_required',
    super.isRetryable = true,
  });
}

/// Client-side validation rejected the input before any network call.
class ValidationFailure extends Failure {
  const ValidationFailure({
    required super.message,
    super.code = 'validation_error',
    super.isRetryable = false,
    this.fieldErrors = const <String, String>{},
  });

  final Map<String, String> fieldErrors;

  @override
  List<Object?> get props => <Object?>[...super.props, fieldErrors];
}

/// Response body did not match the expected shape.
class ParsingFailure extends Failure {
  const ParsingFailure({
    super.message = 'Something went wrong. Please try again.',
    super.code = 'parse_error',
    super.isRetryable = false,
  });
}

/// Anything we could not classify.
class UnknownFailure extends Failure {
  const UnknownFailure({
    super.message = 'Something went wrong. Please try again.',
    super.code = 'unknown',
    super.isRetryable = true,
  });
}
