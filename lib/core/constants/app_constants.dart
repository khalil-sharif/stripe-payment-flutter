/// Static, non-secret configuration for the app.
///
/// Secrets (publishable key, API base URL) come from `--dart-define` at build
/// time via [AppConfig]; nothing sensitive is hardcoded here.
class AppConstants {
  const AppConstants._();

  static const String appName = 'Stripe Payments';
  static const String merchantDisplayName = 'Stripe Payments Demo';

  /// Apple Pay merchant identifier. Must match the merchant ID configured in
  /// the Xcode "Apple Pay" capability, or Apple Pay silently fails to appear.
  static const String merchantIdentifier = 'merchant.com.example.stripepayments';

  static const String defaultCurrency = 'usd';
  static const String defaultCountryCode = 'US';

  static const Duration networkTimeout = Duration(seconds: 30);

  static const List<String> supportedCurrencies = <String>[
    'usd',
    'eur',
    'gbp',
    'cad',
    'aud',
    'jpy',
  ];

  /// Currencies Stripe treats as having no minor unit — amounts are whole
  /// units, not cents. Getting this wrong overcharges by 100x.
  static const Set<String> zeroDecimalCurrencies = <String>{
    'bif', 'clp', 'djf', 'gnf', 'jpy', 'kmf', 'krw',
    'mga', 'pyg', 'rwf', 'ugx', 'vnd', 'vuv', 'xaf', 'xof', 'xpf',
  };
}

/// Backend REST endpoints. Every Stripe call is proxied through the backend —
/// the app never talks to api.stripe.com directly (PCI scope containment).
class ApiEndpoints {
  const ApiEndpoints._();

  static const String createPaymentIntent = '/create-payment-intent';
  static const String confirmPaymentIntent = '/confirm-payment-intent';
  static const String createSetupIntent = '/create-setup-intent';
  static const String validateCoupon = '/validate-coupon';

  static const String plans = '/subscription/plans';
  static const String activeSubscription = '/subscription/active';
  static const String subscribe = '/subscription/subscribe';
  static const String cancelSubscription = '/subscription/cancel';
  static const String changePlan = '/subscription/change-plan';

  static const String paymentMethods = '/payment-methods';
  static const String defaultPaymentMethod = '/payment-methods/default';

  static const String transactions = '/transactions';
}
