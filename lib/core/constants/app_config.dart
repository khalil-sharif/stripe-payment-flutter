/// Build-time configuration supplied with `--dart-define`.
///
/// Example:
/// ```
/// flutter run \
///   --dart-define=STRIPE_PUBLISHABLE_KEY=pk_test_xxx \
///   --dart-define=API_BASE_URL=https://api.example.com \
///   --dart-define=STRIPE_ENV=test
/// ```
class AppConfig {
  const AppConfig._();

  static const String stripePublishableKey =
      String.fromEnvironment('STRIPE_PUBLISHABLE_KEY');

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8080',
  );

  static const String stripeEnv =
      String.fromEnvironment('STRIPE_ENV', defaultValue: 'test');

  static bool get isProduction => stripeEnv == 'production';

  /// Fail fast at startup rather than at the checkout screen, where a missing
  /// key surfaces as an opaque Stripe SDK error mid-payment.
  static void validate() {
    if (stripePublishableKey.isEmpty) {
      throw StateError(
        'STRIPE_PUBLISHABLE_KEY is not set. Pass it with '
        '--dart-define=STRIPE_PUBLISHABLE_KEY=pk_test_xxx',
      );
    }
    if (isProduction && stripePublishableKey.startsWith('pk_test_')) {
      throw StateError(
        'A test publishable key was supplied with STRIPE_ENV=production.',
      );
    }
  }
}
