import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:stripe_payment_flutter/core/errors/failures.dart';
import 'package:stripe_payment_flutter/core/errors/stripe_error_mapper.dart';
import 'package:stripe_payment_flutter/features/payment/bloc/payment_bloc.dart';
import 'package:stripe_payment_flutter/shared/models/payment_models.dart';

import '../helpers/mocks.dart';

void main() {
  setUpAll(registerFallbacks);

  late MockStripeService stripe;
  late MockPaymentApiService api;

  /// The order the bloc lands on once SAVE20 is applied.
  final OrderSummary discountedOrder = tOrder.copyWith(coupon: tCoupon);

  PaymentBloc build() => PaymentBloc(stripeService: stripe, apiService: api);

  void stubCreateIntent([PaymentIntentResponse intent = tIntent]) {
    when(
      () => api.createPaymentIntent(
        amount: any(named: 'amount'),
        currency: any(named: 'currency'),
        couponCode: any(named: 'couponCode'),
        paymentMethodId: any(named: 'paymentMethodId'),
        items: any(named: 'items'),
        savePaymentMethod: any(named: 'savePaymentMethod'),
      ),
    ).thenAnswer((_) async => intent);
  }

  setUp(() {
    stripe = MockStripeService();
    api = MockPaymentApiService();

    stubCreateIntent();
    when(
      () => stripe.initPaymentSheet(
        intent: any(named: 'intent'),
        themeMode: any(named: 'themeMode'),
        allowDelayedPaymentMethods: any(named: 'allowDelayedPaymentMethods'),
      ),
    ).thenAnswer((_) async {});
    when(() => stripe.presentPaymentSheet()).thenAnswer((_) async {});
    when(() => api.fetchReceipt(any())).thenAnswer((_) async => tReceipt);
  });

  group('InitializePayment', () {
    blocTest<PaymentBloc, PaymentState>(
      'opens an intent and readies the sheet',
      build: build,
      act: (PaymentBloc bloc) => bloc.add(const InitializePayment(order: tOrder)),
      expect: () => <PaymentState>[
        const PaymentLoading(order: tOrder),
        const PaymentSheetReady(intent: tIntent, order: tOrder),
      ],
      verify: (_) {
        verify(
          () => api.createPaymentIntent(
            amount: 12500,
            currency: 'usd',
            couponCode: null,
            paymentMethodId: any(named: 'paymentMethodId'),
            items: any(named: 'items'),
            savePaymentMethod: any(named: 'savePaymentMethod'),
          ),
        ).called(1);
        verify(
          () => stripe.initPaymentSheet(
            intent: tIntent,
            themeMode: any(named: 'themeMode'),
            allowDelayedPaymentMethods:
                any(named: 'allowDelayedPaymentMethods'),
          ),
        ).called(1);
      },
    );

    blocTest<PaymentBloc, PaymentState>(
      'fails with the order retained when the intent cannot be opened',
      build: () {
        when(
          () => api.createPaymentIntent(
            amount: any(named: 'amount'),
            currency: any(named: 'currency'),
            couponCode: any(named: 'couponCode'),
            paymentMethodId: any(named: 'paymentMethodId'),
            items: any(named: 'items'),
            savePaymentMethod: any(named: 'savePaymentMethod'),
          ),
        ).thenThrow(const ServerFailure(message: 'The server is unavailable.'));
        return build();
      },
      act: (PaymentBloc bloc) => bloc.add(const InitializePayment(order: tOrder)),
      expect: () => <PaymentState>[
        const PaymentLoading(order: tOrder),
        const PaymentFailed(
          failure: ServerFailure(message: 'The server is unavailable.'),
          order: tOrder,
        ),
      ],
      verify: (_) {
        verifyNever(
          () => stripe.initPaymentSheet(
            intent: any(named: 'intent'),
            themeMode: any(named: 'themeMode'),
            allowDelayedPaymentMethods:
                any(named: 'allowDelayedPaymentMethods'),
          ),
        );
      },
    );
  });

  group('PresentPaymentSheet', () {
    blocTest<PaymentBloc, PaymentState>(
      'emits the receipt once the sheet resolves',
      build: build,
      seed: () => const PaymentSheetReady(intent: tIntent, order: tOrder),
      act: (PaymentBloc bloc) => bloc.add(const PresentPaymentSheet()),
      expect: () => <PaymentState>[
        const PaymentProcessing(intent: tIntent, order: tOrder),
        PaymentSuccess(receipt: tReceipt),
      ],
      verify: (_) {
        verify(() => stripe.presentPaymentSheet()).called(1);
        verify(() => api.fetchReceipt('pi_123')).called(1);
      },
    );

    blocTest<PaymentBloc, PaymentState>(
      'emits PaymentCanceled, not PaymentFailed, when the user dismisses the '
      'sheet',
      build: () {
        when(() => stripe.presentPaymentSheet())
            .thenThrow(const PaymentCanceledFailure());
        return build();
      },
      seed: () => const PaymentSheetReady(intent: tIntent, order: tOrder),
      act: (PaymentBloc bloc) => bloc.add(const PresentPaymentSheet()),
      expect: () => <PaymentState>[
        const PaymentProcessing(intent: tIntent, order: tOrder),
        // Dismissing is a choice, not an error — no red banner, and the order
        // survives so checkout can be resumed.
        const PaymentCanceled(order: tOrder),
      ],
      verify: (_) {
        verifyNever(() => api.fetchReceipt(any()));
      },
    );

    blocTest<PaymentBloc, PaymentState>(
      'carries the mapped decline message when the card is declined',
      build: () {
        when(() => stripe.presentPaymentSheet()).thenThrow(
          PaymentFailure(
            message: StripeErrorMapper.messageForCode('card_declined'),
            code: 'card_declined',
          ),
        );
        return build();
      },
      seed: () => const PaymentSheetReady(intent: tIntent, order: tOrder),
      act: (PaymentBloc bloc) => bloc.add(const PresentPaymentSheet()),
      expect: () => <PaymentState>[
        const PaymentProcessing(intent: tIntent, order: tOrder),
        PaymentFailed(
          failure: PaymentFailure(
            message: StripeErrorMapper.messageForCode('card_declined'),
            code: 'card_declined',
          ),
          order: tOrder,
        ),
      ],
      verify: (PaymentBloc bloc) {
        final PaymentFailed failed = bloc.state as PaymentFailed;
        expect(failed.failure.message, contains('declined'));
        expect(failed.failure.message, isNot(contains('card_declined')));
      },
    );

    blocTest<PaymentBloc, PaymentState>(
      'is ignored unless the sheet is ready',
      build: build,
      act: (PaymentBloc bloc) => bloc.add(const PresentPaymentSheet()),
      expect: () => <PaymentState>[],
    );

    blocTest<PaymentBloc, PaymentState>(
      'ignores a second tap while a charge is already being confirmed',
      build: build,
      // The double-charge guard: a second confirm on the same intent can take
      // the customer's money twice.
      seed: () => const PaymentProcessing(intent: tIntent, order: tOrder),
      act: (PaymentBloc bloc) => bloc.add(const PresentPaymentSheet()),
      expect: () => <PaymentState>[],
      verify: (_) {
        verifyNever(() => stripe.presentPaymentSheet());
      },
    );
  });

  group('ProcessCardPayment', () {
    setUp(() {
      when(() => stripe.createPaymentMethod(
            billingDetails: any(named: 'billingDetails'),
          )).thenAnswer((_) async => 'pm_card_1');
      when(() => stripe.handleNextAction(any()))
          .thenAnswer((_) async => MockPaymentIntent());
    });

    blocTest<PaymentBloc, PaymentState>(
      'runs the 3D Secure challenge when the intent requires an action',
      build: () {
        when(
          () => api.confirmPaymentIntent(
            paymentIntentId: any(named: 'paymentIntentId'),
            paymentMethodId: any(named: 'paymentMethodId'),
          ),
        ).thenAnswer((_) async => tRequiresActionIntent);
        return build();
      },
      seed: () => const PaymentSheetReady(intent: tIntent, order: tOrder),
      act: (PaymentBloc bloc) =>
          bloc.add(const ProcessCardPayment(billingDetails: null)),
      expect: () => <PaymentState>[
        const PaymentProcessing(intent: tIntent, order: tOrder),
        PaymentSuccess(receipt: tReceipt),
      ],
      verify: (_) {
        // Only the SDK on the device can present the bank's challenge, so the
        // client must run it before the payment can be called done.
        verify(() => stripe.handleNextAction('pi_123_secret_abc')).called(1);
        verify(
          () => api.confirmPaymentIntent(
            paymentIntentId: 'pi_123',
            paymentMethodId: 'pm_card_1',
          ),
        ).called(1);
        verify(() => api.fetchReceipt('pi_123')).called(1);
      },
    );

    blocTest<PaymentBloc, PaymentState>(
      'skips the challenge when the intent does not require an action',
      build: () {
        when(
          () => api.confirmPaymentIntent(
            paymentIntentId: any(named: 'paymentIntentId'),
            paymentMethodId: any(named: 'paymentMethodId'),
          ),
        ).thenAnswer((_) async => tIntent);
        return build();
      },
      seed: () => const PaymentSheetReady(intent: tIntent, order: tOrder),
      act: (PaymentBloc bloc) =>
          bloc.add(const ProcessCardPayment(billingDetails: null)),
      expect: () => <PaymentState>[
        const PaymentProcessing(intent: tIntent, order: tOrder),
        PaymentSuccess(receipt: tReceipt),
      ],
      verify: (_) {
        verifyNever(() => stripe.handleNextAction(any()));
      },
    );

    blocTest<PaymentBloc, PaymentState>(
      'fails with the mapped message when the challenge is rejected',
      build: () {
        when(
          () => api.confirmPaymentIntent(
            paymentIntentId: any(named: 'paymentIntentId'),
            paymentMethodId: any(named: 'paymentMethodId'),
          ),
        ).thenAnswer((_) async => tRequiresActionIntent);
        when(() => stripe.handleNextAction(any()))
            .thenThrow(const AuthenticationFailure());
        return build();
      },
      seed: () => const PaymentSheetReady(intent: tIntent, order: tOrder),
      act: (PaymentBloc bloc) =>
          bloc.add(const ProcessCardPayment(billingDetails: null)),
      expect: () => <PaymentState>[
        const PaymentProcessing(intent: tIntent, order: tOrder),
        const PaymentFailed(failure: AuthenticationFailure(), order: tOrder),
      ],
      verify: (_) {
        verifyNever(() => api.fetchReceipt(any()));
      },
    );
  });

  group('ApplyPromoCode', () {
    blocTest<PaymentBloc, PaymentState>(
      're-creates the intent with the coupon attached',
      build: () {
        when(
          () => api.validateCoupon(
            code: any(named: 'code'),
            subtotal: any(named: 'subtotal'),
            currency: any(named: 'currency'),
          ),
        ).thenAnswer((_) async => tCoupon);
        return build();
      },
      seed: () => const PaymentSheetReady(intent: tIntent, order: tOrder),
      act: (PaymentBloc bloc) => bloc.add(const ApplyPromoCode(code: 'save20')),
      expect: () => <PaymentState>[
        const PaymentLoading(order: tOrder),
        PaymentLoading(order: discountedOrder),
        PaymentSheetReady(intent: tIntent, order: discountedOrder),
      ],
      verify: (_) {
        verify(
          () => api.validateCoupon(
            code: 'SAVE20',
            subtotal: 12500,
            currency: 'usd',
          ),
        ).called(1);
        // The old intent is fixed at the pre-discount amount, so a fresh one
        // must be opened or the customer is charged the undiscounted total.
        verify(
          () => api.createPaymentIntent(
            amount: 10000,
            currency: 'usd',
            couponCode: 'SAVE20',
            paymentMethodId: any(named: 'paymentMethodId'),
            items: any(named: 'items'),
            savePaymentMethod: any(named: 'savePaymentMethod'),
          ),
        ).called(1);
      },
    );

    blocTest<PaymentBloc, PaymentState>(
      'keeps the order on screen when the code is rejected',
      build: () {
        when(
          () => api.validateCoupon(
            code: any(named: 'code'),
            subtotal: any(named: 'subtotal'),
            currency: any(named: 'currency'),
          ),
        ).thenThrow(
          const ValidationFailure(message: 'That promo code is not valid.'),
        );
        return build();
      },
      seed: () => const PaymentSheetReady(intent: tIntent, order: tOrder),
      act: (PaymentBloc bloc) => bloc.add(const ApplyPromoCode(code: 'NOPE')),
      expect: () => <PaymentState>[
        const PaymentLoading(order: tOrder),
        const PaymentFailed(
          failure: ValidationFailure(message: 'That promo code is not valid.'),
          order: tOrder,
        ),
      ],
      verify: (PaymentBloc bloc) {
        // A bad code must not tear down checkout.
        expect(bloc.state.order, tOrder);
      },
    );

    blocTest<PaymentBloc, PaymentState>(
      'rejects an empty code without calling the backend',
      build: build,
      seed: () => const PaymentSheetReady(intent: tIntent, order: tOrder),
      act: (PaymentBloc bloc) => bloc.add(const ApplyPromoCode(code: '   ')),
      expect: () => <PaymentState>[
        const PaymentFailed(
          failure: ValidationFailure(message: 'Enter a promo code.'),
          order: tOrder,
        ),
      ],
      verify: (_) {
        verifyNever(
          () => api.validateCoupon(
            code: any(named: 'code'),
            subtotal: any(named: 'subtotal'),
            currency: any(named: 'currency'),
          ),
        );
      },
    );

    blocTest<PaymentBloc, PaymentState>(
      'is ignored when no order has been seen yet',
      build: build,
      act: (PaymentBloc bloc) => bloc.add(const ApplyPromoCode(code: 'SAVE20')),
      expect: () => <PaymentState>[],
    );
  });

  group('RemovePromoCode', () {
    blocTest<PaymentBloc, PaymentState>(
      're-creates the intent without the coupon',
      build: build,
      seed: () => PaymentSheetReady(intent: tIntent, order: discountedOrder),
      act: (PaymentBloc bloc) => bloc.add(const RemovePromoCode()),
      expect: () => <PaymentState>[
        const PaymentLoading(order: tOrder),
        const PaymentSheetReady(intent: tIntent, order: tOrder),
      ],
      verify: (_) {
        verify(
          () => api.createPaymentIntent(
            amount: 12500,
            currency: 'usd',
            couponCode: null,
            paymentMethodId: any(named: 'paymentMethodId'),
            items: any(named: 'items'),
            savePaymentMethod: any(named: 'savePaymentMethod'),
          ),
        ).called(1);
      },
    );
  });

  group('RetryPayment', () {
    blocTest<PaymentBloc, PaymentState>(
      'reopens an intent for the order the failure was carrying',
      build: build,
      seed: () => const PaymentFailed(
        failure: PaymentFailure(message: 'Declined.', code: 'card_declined'),
        order: tOrder,
      ),
      act: (PaymentBloc bloc) => bloc.add(const RetryPayment()),
      expect: () => <PaymentState>[
        const PaymentLoading(order: tOrder),
        const PaymentSheetReady(intent: tIntent, order: tOrder),
      ],
    );
  });
}
