import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:stripe_payment_flutter/core/errors/failures.dart';
import 'package:stripe_payment_flutter/features/subscription/bloc/subscription_bloc.dart';
import 'package:stripe_payment_flutter/features/subscription/bloc/subscription_event.dart';
import 'package:stripe_payment_flutter/features/subscription/bloc/subscription_state.dart';
import 'package:stripe_payment_flutter/shared/models/subscription_models.dart';

import '../helpers/mocks.dart';

void main() {
  setUpAll(registerFallbacks);

  late MockStripeService stripe;
  late MockPaymentApiService api;

  final List<SubscriptionPlan> plans = <SubscriptionPlan>[tPlan, tYearlyPlan];

  SubscriptionBloc build() =>
      SubscriptionBloc(apiService: api, stripeService: stripe);

  /// The state the plans screen sits in before any mutation.
  SubscriptionLoaded loaded({
    ActiveSubscription? active,
    SubscriptionPlan? selected,
  }) =>
      SubscriptionLoaded(
        plans: plans,
        activeSubscription: active,
        selectedPlan: selected ?? tPlan,
      );

  setUp(() {
    stripe = MockStripeService();
    api = MockPaymentApiService();

    when(() => api.fetchPlans()).thenAnswer((_) async => plans);
    when(() => api.fetchActiveSubscription())
        .thenAnswer((_) async => tActiveSubscription);
    when(
      () => stripe.initPaymentSheet(
        intent: any(named: 'intent'),
        themeMode: any(named: 'themeMode'),
        allowDelayedPaymentMethods: any(named: 'allowDelayedPaymentMethods'),
      ),
    ).thenAnswer((_) async {});
    when(() => stripe.presentPaymentSheet()).thenAnswer((_) async {});
  });

  group('LoadPlans', () {
    blocTest<SubscriptionBloc, SubscriptionState>(
      'loads the catalogue and the current subscription together',
      build: build,
      act: (SubscriptionBloc bloc) => bloc.add(const LoadPlans()),
      expect: () => <SubscriptionState>[
        const SubscriptionLoading(),
        SubscriptionLoaded(
          plans: plans,
          activeSubscription: tActiveSubscription,
          // The plan list cannot mark "current" without the subscription, so
          // the two are fetched as one unit.
          selectedPlan: tPlan,
        ),
      ],
      verify: (_) {
        verify(() => api.fetchPlans()).called(1);
        verify(() => api.fetchActiveSubscription()).called(1);
      },
    );

    blocTest<SubscriptionBloc, SubscriptionState>(
      'selects the popular plan when the customer has no subscription',
      build: () {
        when(() => api.fetchActiveSubscription()).thenAnswer((_) async => null);
        return build();
      },
      act: (SubscriptionBloc bloc) => bloc.add(const LoadPlans()),
      expect: () => <SubscriptionState>[
        const SubscriptionLoading(),
        SubscriptionLoaded(plans: plans, selectedPlan: tPlan),
      ],
    );

    blocTest<SubscriptionBloc, SubscriptionState>(
      'surfaces an error when the catalogue cannot be fetched',
      build: () {
        when(() => api.fetchPlans()).thenAnswer(
          (_) async => throw const ServerFailure(message: 'Plans are down.'),
        );
        return build();
      },
      act: (SubscriptionBloc bloc) => bloc.add(const LoadPlans()),
      expect: () => <SubscriptionState>[
        const SubscriptionLoading(),
        const SubscriptionError(
          failure: ServerFailure(message: 'Plans are down.'),
        ),
      ],
    );
  });

  group('Subscribe', () {
    blocTest<SubscriptionBloc, SubscriptionState>(
      'starts a trial without presenting a payment sheet',
      build: () {
        // A trial plan activates with nothing to pay today, so the backend
        // returns no intent and there is no sheet to show.
        when(
          () => api.subscribe(
            priceId: any(named: 'priceId'),
            couponCode: any(named: 'couponCode'),
            paymentMethodId: any(named: 'paymentMethodId'),
          ),
        ).thenAnswer((_) async => null);
        return build();
      },
      seed: () => loaded(),
      act: (SubscriptionBloc bloc) => bloc.add(const Subscribe(plan: tPlan)),
      expect: () => <dynamic>[
        loaded().copyWith(isMutating: true),
        isA<SubscriptionActionSuccess>().having(
          (SubscriptionActionSuccess s) => s.data.activeSubscription,
          'activeSubscription',
          tActiveSubscription,
        ),
        loaded(active: tActiveSubscription),
      ],
      verify: (_) {
        verifyNever(() => stripe.presentPaymentSheet());
        verifyNever(
          () => stripe.initPaymentSheet(
            intent: any(named: 'intent'),
            themeMode: any(named: 'themeMode'),
            allowDelayedPaymentMethods:
                any(named: 'allowDelayedPaymentMethods'),
          ),
        );
        verify(() => api.subscribe(priceId: 'price_monthly')).called(1);
      },
    );

    blocTest<SubscriptionBloc, SubscriptionState>(
      'presents the payment sheet when the first invoice needs paying',
      build: () {
        when(
          () => api.subscribe(
            priceId: any(named: 'priceId'),
            couponCode: any(named: 'couponCode'),
            paymentMethodId: any(named: 'paymentMethodId'),
          ),
        ).thenAnswer((_) async => tIntent);
        return build();
      },
      seed: () => loaded(),
      act: (SubscriptionBloc bloc) => bloc.add(const Subscribe(plan: tPlan)),
      expect: () => <dynamic>[
        loaded().copyWith(isMutating: true),
        isA<SubscriptionActionSuccess>(),
        loaded(active: tActiveSubscription),
      ],
      verify: (_) {
        verify(
          () => stripe.initPaymentSheet(
            intent: tIntent,
            themeMode: any(named: 'themeMode'),
            allowDelayedPaymentMethods:
                any(named: 'allowDelayedPaymentMethods'),
          ),
        ).called(1);
        verify(() => stripe.presentPaymentSheet()).called(1);
      },
    );

    blocTest<SubscriptionBloc, SubscriptionState>(
      'restores the list quietly when the sheet is dismissed',
      build: () {
        when(
          () => api.subscribe(
            priceId: any(named: 'priceId'),
            couponCode: any(named: 'couponCode'),
            paymentMethodId: any(named: 'paymentMethodId'),
          ),
        ).thenAnswer((_) async => tIntent);
        when(() => stripe.presentPaymentSheet())
            .thenThrow(const PaymentCanceledFailure());
        return build();
      },
      seed: () => loaded(),
      act: (SubscriptionBloc bloc) => bloc.add(const Subscribe(plan: tPlan)),
      expect: () => <SubscriptionState>[
        loaded().copyWith(isMutating: true),
        // Dismissing is a choice — no error is surfaced.
        loaded(),
      ],
      verify: (SubscriptionBloc bloc) {
        expect(bloc.state, isNot(isA<SubscriptionError>()));
      },
    );

    blocTest<SubscriptionBloc, SubscriptionState>(
      'reports a failure with the plan list still behind it',
      build: () {
        when(
          () => api.subscribe(
            priceId: any(named: 'priceId'),
            couponCode: any(named: 'couponCode'),
            paymentMethodId: any(named: 'paymentMethodId'),
          ),
        ).thenThrow(const PaymentFailure(message: 'Declined.'));
        return build();
      },
      seed: () => loaded(),
      act: (SubscriptionBloc bloc) => bloc.add(const Subscribe(plan: tPlan)),
      expect: () => <SubscriptionState>[
        loaded().copyWith(isMutating: true),
        SubscriptionError(
          failure: const PaymentFailure(message: 'Declined.'),
          previous: loaded(),
        ),
      ],
    );

    blocTest<SubscriptionBloc, SubscriptionState>(
      'ignores a second tap while a subscribe is already in flight',
      build: build,
      seed: () => loaded().copyWith(isMutating: true),
      act: (SubscriptionBloc bloc) => bloc.add(const Subscribe(plan: tPlan)),
      expect: () => <SubscriptionState>[],
      verify: (_) {
        verifyNever(
          () => api.subscribe(
            priceId: any(named: 'priceId'),
            couponCode: any(named: 'couponCode'),
            paymentMethodId: any(named: 'paymentMethodId'),
          ),
        );
      },
    );
  });

  group('CancelSubscription', () {
    final ActiveSubscription canceledAtPeriodEnd = ActiveSubscription(
      id: 'sub_123',
      plan: tPlan,
      status: SubscriptionStatus.active,
      currentPeriodEnd: tActiveSubscription.currentPeriodEnd,
      cancelAtPeriodEnd: true,
    );

    blocTest<SubscriptionBloc, SubscriptionState>(
      'cancels at period end by default so paid-for access is kept',
      build: () {
        when(
          () => api.cancelSubscription(
            subscriptionId: any(named: 'subscriptionId'),
            immediately: any(named: 'immediately'),
          ),
        ).thenAnswer((_) async => canceledAtPeriodEnd);
        return build();
      },
      seed: () => loaded(active: tActiveSubscription),
      act: (SubscriptionBloc bloc) =>
          bloc.add(const CancelSubscription(subscriptionId: 'sub_123')),
      expect: () => <dynamic>[
        loaded(active: tActiveSubscription).copyWith(isMutating: true),
        isA<SubscriptionActionSuccess>().having(
          (SubscriptionActionSuccess s) => s.data.activeSubscription,
          'activeSubscription',
          canceledAtPeriodEnd,
        ),
        loaded(active: canceledAtPeriodEnd),
      ],
      verify: (SubscriptionBloc bloc) {
        verify(
          () => api.cancelSubscription(
            subscriptionId: 'sub_123',
            immediately: false,
          ),
        ).called(1);
        final SubscriptionLoaded state = bloc.state as SubscriptionLoaded;
        expect(state.activeSubscription!.isEndingSoon, isTrue);
      },
    );

    blocTest<SubscriptionBloc, SubscriptionState>(
      'forfeits the remainder when the customer cancels immediately',
      build: () {
        when(
          () => api.cancelSubscription(
            subscriptionId: any(named: 'subscriptionId'),
            immediately: any(named: 'immediately'),
          ),
        ).thenAnswer((_) async => canceledAtPeriodEnd);
        return build();
      },
      seed: () => loaded(active: tActiveSubscription),
      act: (SubscriptionBloc bloc) => bloc.add(
        const CancelSubscription(subscriptionId: 'sub_123', immediately: true),
      ),
      expect: () => <dynamic>[
        loaded(active: tActiveSubscription).copyWith(isMutating: true),
        isA<SubscriptionActionSuccess>().having(
          (SubscriptionActionSuccess s) => s.message,
          'message',
          'Your subscription has been canceled.',
        ),
        loaded(active: canceledAtPeriodEnd),
      ],
      verify: (_) {
        verify(
          () => api.cancelSubscription(
            subscriptionId: 'sub_123',
            immediately: true,
          ),
        ).called(1);
      },
    );

    blocTest<SubscriptionBloc, SubscriptionState>(
      'restores the list when the cancellation fails',
      build: () {
        when(
          () => api.cancelSubscription(
            subscriptionId: any(named: 'subscriptionId'),
            immediately: any(named: 'immediately'),
          ),
        ).thenThrow(const ServerFailure(message: 'Could not cancel.'));
        return build();
      },
      seed: () => loaded(active: tActiveSubscription),
      act: (SubscriptionBloc bloc) =>
          bloc.add(const CancelSubscription(subscriptionId: 'sub_123')),
      expect: () => <SubscriptionState>[
        loaded(active: tActiveSubscription).copyWith(isMutating: true),
        SubscriptionError(
          failure: const ServerFailure(message: 'Could not cancel.'),
          previous: loaded(active: tActiveSubscription),
        ),
      ],
    );
  });

  group('PreviewPlanChange', () {
    blocTest<SubscriptionBloc, SubscriptionState>(
      'stores the proration the server quotes',
      build: () {
        when(
          () => api.previewPlanChange(
            subscriptionId: any(named: 'subscriptionId'),
            newPriceId: any(named: 'newPriceId'),
          ),
        ).thenAnswer((_) async => tProration);
        return build();
      },
      seed: () => loaded(active: tActiveSubscription),
      act: (SubscriptionBloc bloc) =>
          bloc.add(const PreviewPlanChange(newPlan: tYearlyPlan)),
      expect: () => <SubscriptionState>[
        loaded(active: tActiveSubscription).copyWith(
          isMutating: true,
          selectedPlan: tYearlyPlan,
          clearProration: true,
        ),
        loaded(active: tActiveSubscription).copyWith(
          selectedPlan: tYearlyPlan,
          proration: tProration,
        ),
      ],
      verify: (SubscriptionBloc bloc) {
        // The client never computes proration; it only displays the quote.
        verify(
          () => api.previewPlanChange(
            subscriptionId: 'sub_123',
            newPriceId: 'price_yearly',
          ),
        ).called(1);
        final SubscriptionLoaded state = bloc.state as SubscriptionLoaded;
        expect(state.proration, tProration);
        expect(state.selectedPlan, tYearlyPlan);
        expect(state.isMutating, isFalse);
      },
    );

    blocTest<SubscriptionBloc, SubscriptionState>(
      'is ignored without an active subscription to prorate against',
      build: build,
      seed: () => loaded(),
      act: (SubscriptionBloc bloc) =>
          bloc.add(const PreviewPlanChange(newPlan: tYearlyPlan)),
      expect: () => <SubscriptionState>[],
      verify: (_) {
        verifyNever(
          () => api.previewPlanChange(
            subscriptionId: any(named: 'subscriptionId'),
            newPriceId: any(named: 'newPriceId'),
          ),
        );
      },
    );
  });

  group('SelectPlan', () {
    blocTest<SubscriptionBloc, SubscriptionState>(
      'invalidates the proration previewed for the old plan',
      build: build,
      seed: () => loaded(active: tActiveSubscription)
          .copyWith(proration: tProration),
      act: (SubscriptionBloc bloc) =>
          bloc.add(const SelectPlan(plan: tYearlyPlan)),
      expect: () => <SubscriptionState>[
        loaded(active: tActiveSubscription).copyWith(selectedPlan: tYearlyPlan),
      ],
    );
  });
}
