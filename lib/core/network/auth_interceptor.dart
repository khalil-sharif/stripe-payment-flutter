import 'package:dio/dio.dart';

/// Attaches the caller's session token to every backend request.
///
/// The backend uses this to resolve the Stripe customer — the app never sends
/// a customer ID it chose itself, which would let a client pay from, or read,
/// another customer's account.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({required this.tokenProvider});

  /// Returns the current session token, or null when signed out.
  final Future<String?> Function() tokenProvider;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final String? token = await tokenProvider();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }
}

/// Adds an idempotency key to mutating requests so a retry after a timeout
/// cannot charge the customer twice.
class IdempotencyInterceptor extends Interceptor {
  IdempotencyInterceptor();

  int _counter = 0;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (options.method == 'POST' &&
        !options.headers.containsKey('Idempotency-Key')) {
      _counter++;
      options.headers['Idempotency-Key'] =
          '${DateTime.now().microsecondsSinceEpoch}-$_counter';
    }
    handler.next(options);
  }
}
