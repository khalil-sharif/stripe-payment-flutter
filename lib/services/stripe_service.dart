import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart';

import '../core/constants/app_config.dart';
import '../core/constants/app_constants.dart';
import '../core/errors/failures.dart';
import '../core/errors/stripe_error_mapper.dart';
import '../core/utils/currency_formatter.dart';
import '../shared/models/payment_models.dart';

/// Wraps the Stripe SDK behind an interface the BLoCs can depend on — and
/// tests can fake.
///
/// Every method converts SDK exceptions into [Failure] via
/// [StripeErrorMapper], so no `StripeException` escapes this class.
abstract class StripeService {
  Future<void> initialize();

  Future<void> initPaymentSheet({
    required PaymentIntentResponse intent,
    ThemeMode themeMode = ThemeMode.system,
    bool allowDelayedPaymentMethods = false,
  });

  Future<void> presentPaymentSheet();

  Future<String> createPaymentMethod({
    BillingDetails? billingDetails,
  });

  Future<PaymentIntent> handleNextAction(String clientSecret);

  Future<SetupIntent> confirmSetupIntent({
    required String clientSecret,
    BillingDetails? billingDetails,
  });

  Future<bool> isApplePaySupported();

  Future<bool> isGooglePaySupported();

  Future<String> payWithPlatformPay({
    required PaymentIntentResponse intent,
    required String label,
  });
}

class StripeServiceImpl implements StripeService {
  StripeServiceImpl();

  @override
  Future<void> initialize() async {
    AppConfig.validate();

    Stripe.publishableKey = AppConfig.stripePublishableKey;
    // Required for Apple Pay; ignored on Android. Must match the merchant ID
    // in the Xcode Apple Pay capability.
    Stripe.merchantIdentifier = AppConstants.merchantIdentifier;
    Stripe.urlScheme = 'flutterstripe';

    await Stripe.instance.applySettings();
  }

  @override
  Future<void> initPaymentSheet({
    required PaymentIntentResponse intent,
    ThemeMode themeMode = ThemeMode.system,
    bool allowDelayedPaymentMethods = false,
  }) async {
    try {
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          paymentIntentClientSecret: intent.clientSecret,
          merchantDisplayName: AppConstants.merchantDisplayName,
          customerId: intent.customerId,
          customerEphemeralKeySecret: intent.ephemeralKey,
          // Delayed methods (SEPA, etc.) settle after the sheet closes, so the
          // UI must not promise "paid" — off unless the caller opts in.
          allowsDelayedPaymentMethods: allowDelayedPaymentMethods,
          style: themeMode,
          applePay: PaymentSheetApplePay(
            merchantCountryCode: AppConstants.defaultCountryCode,
          ),
          googlePay: PaymentSheetGooglePay(
            merchantCountryCode: AppConstants.defaultCountryCode,
            currencyCode: intent.currency,
            testEnv: !AppConfig.isProduction,
          ),
          billingDetailsCollectionConfiguration:
              const BillingDetailsCollectionConfiguration(
            email: CollectionMode.automatic,
            name: CollectionMode.automatic,
            address: AddressCollectionMode.automatic,
          ),
        ),
      );
    } catch (e) {
      throw StripeErrorMapper.map(e);
    }
  }

  @override
  Future<void> presentPaymentSheet() async {
    try {
      await Stripe.instance.presentPaymentSheet();
    } catch (e) {
      throw StripeErrorMapper.map(e);
    }
  }

  @override
  Future<String> createPaymentMethod({BillingDetails? billingDetails}) async {
    try {
      final PaymentMethod method = await Stripe.instance.createPaymentMethod(
        params: PaymentMethodParams.card(
          paymentMethodData: PaymentMethodData(
            billingDetails: billingDetails,
          ),
        ),
      );
      return method.id;
    } catch (e) {
      throw StripeErrorMapper.map(e);
    }
  }

  @override
  Future<PaymentIntent> handleNextAction(String clientSecret) async {
    try {
      return await Stripe.instance.handleNextAction(clientSecret);
    } catch (e) {
      throw StripeErrorMapper.map(e);
    }
  }

  @override
  Future<SetupIntent> confirmSetupIntent({
    required String clientSecret,
    BillingDetails? billingDetails,
  }) async {
    try {
      return await Stripe.instance.confirmSetupIntent(
        paymentIntentClientSecret: clientSecret,
        params: PaymentMethodParams.card(
          paymentMethodData: PaymentMethodData(billingDetails: billingDetails),
        ),
      );
    } catch (e) {
      throw StripeErrorMapper.map(e);
    }
  }

  @override
  Future<bool> isApplePaySupported() async {
    if (!defaultTargetPlatform.isIOS) return false;
    try {
      return await Stripe.instance.isPlatformPaySupported();
    } catch (_) {
      // Support probing must never break checkout — degrade to "no button".
      return false;
    }
  }

  @override
  Future<bool> isGooglePaySupported() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await Stripe.instance.isPlatformPaySupported(
        googlePay: IsGooglePaySupportedParams(
          testEnv: !AppConfig.isProduction,
        ),
      );
    } catch (_) {
      return false;
    }
  }

  /// Confirms the intent through the native Apple Pay or Google Pay sheet,
  /// picking the right one for the platform. The card never touches our
  /// process — the platform returns a token Stripe redeems directly.
  @override
  Future<String> payWithPlatformPay({
    required PaymentIntentResponse intent,
    required String label,
  }) async {
    try {
      final PlatformPayConfirmParams params =
          defaultTargetPlatform == TargetPlatform.android
              ? PlatformPayConfirmParams.googlePay(
                  googlePay: GooglePayParams(
                    merchantCountryCode: AppConstants.defaultCountryCode,
                    merchantName: AppConstants.merchantDisplayName,
                    currencyCode: intent.currency.toUpperCase(),
                    testEnv: !AppConfig.isProduction,
                  ),
                )
              : PlatformPayConfirmParams.applePay(
                  applePay: ApplePayParams(
                    merchantCountryCode: AppConstants.defaultCountryCode,
                    currencyCode: intent.currency.toUpperCase(),
                    cartItems: <ApplePayCartSummaryItem>[
                      ApplePayCartSummaryItem.immediate(
                        label: label,
                        amount: CurrencyFormatter.toPlatformPayAmount(
                          intent.amount,
                          intent.currency,
                        ),
                      ),
                    ],
                  ),
                );

      final PaymentIntent result =
          await Stripe.instance.confirmPlatformPayPaymentIntent(
        clientSecret: intent.clientSecret,
        confirmParams: params,
      );
      return result.id;
    } catch (e) {
      throw StripeErrorMapper.map(e);
    }
  }
}

extension _PlatformCheck on TargetPlatform {
  bool get isIOS => this == TargetPlatform.iOS || this == TargetPlatform.macOS;
}

/// Thrown when platform pay is invoked on a device that does not support it.
const Failure platformPayUnavailable = ValidationFailure(
  message: 'This payment method is not available on your device.',
  code: 'platform_pay_unavailable',
);
