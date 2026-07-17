import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:stripe_payment_flutter/core/errors/failures.dart';
import 'package:stripe_payment_flutter/features/methods/bloc/payment_methods_bloc.dart';
import 'package:stripe_payment_flutter/shared/models/transaction_models.dart';

import '../helpers/mocks.dart';

void main() {
  setUpAll(registerFallbacks);

  late MockStripeService stripe;
  late MockPaymentApiService api;

  PaymentMethodsBloc build() =>
      PaymentMethodsBloc(apiService: api, stripeService: stripe);

  setUp(() {
    stripe = MockStripeService();
    api = MockPaymentApiService();
  });

  group('LoadMethods', () {
    blocTest<PaymentMethodsBloc, PaymentMethodsState>(
      'sorts the default card first and the expired card last',
      build: () {
        when(() => api.fetchPaymentMethods()).thenAnswer(
          (_) async => <SavedPaymentMethod>[
            tExpiredCard,
            tSavedCard,
            tDefaultCard,
          ],
        );
        return build();
      },
      act: (PaymentMethodsBloc bloc) => bloc.add(const LoadMethods()),
      expect: () => <PaymentMethodsState>[
        const PaymentMethodsLoading(),
        PaymentMethodsLoaded(
          methods: <SavedPaymentMethod>[tDefaultCard, tSavedCard, tExpiredCard],
        ),
      ],
    );

    blocTest<PaymentMethodsBloc, PaymentMethodsState>(
      'reports a failure when the cards cannot be fetched',
      build: () {
        when(() => api.fetchPaymentMethods())
            .thenThrow(const NetworkFailure());
        return build();
      },
      act: (PaymentMethodsBloc bloc) => bloc.add(const LoadMethods()),
      expect: () => <PaymentMethodsState>[
        const PaymentMethodsLoading(),
        const PaymentMethodsError(failure: NetworkFailure()),
      ],
    );

    blocTest<PaymentMethodsBloc, PaymentMethodsState>(
      'loads an empty wallet without error',
      build: () {
        when(() => api.fetchPaymentMethods())
            .thenAnswer((_) async => <SavedPaymentMethod>[]);
        return build();
      },
      act: (PaymentMethodsBloc bloc) => bloc.add(const LoadMethods()),
      expect: () => <PaymentMethodsState>[
        const PaymentMethodsLoading(),
        const PaymentMethodsLoaded(methods: <SavedPaymentMethod>[]),
      ],
    );
  });

  group('RemoveMethod', () {
    blocTest<PaymentMethodsBloc, PaymentMethodsState>(
      'drops the card optimistically and keeps it gone once the server agrees',
      build: () {
        when(() => api.removePaymentMethod(any())).thenAnswer((_) async {});
        return build();
      },
      seed: () => PaymentMethodsLoaded(
        methods: <SavedPaymentMethod>[tDefaultCard, tSavedCard],
      ),
      act: (PaymentMethodsBloc bloc) =>
          bloc.add(const RemoveMethod(paymentMethodId: 'pm_visa')),
      expect: () => <PaymentMethodsState>[
        PaymentMethodsLoaded(
          methods: <SavedPaymentMethod>[tDefaultCard],
          isMutating: true,
        ),
        PaymentMethodsLoaded(methods: <SavedPaymentMethod>[tDefaultCard]),
      ],
      verify: (_) {
        verify(() => api.removePaymentMethod('pm_visa')).called(1);
      },
    );

    blocTest<PaymentMethodsBloc, PaymentMethodsState>(
      'puts the card back when the server refuses to detach it',
      build: () {
        when(() => api.removePaymentMethod(any()))
            .thenThrow(const ServerFailure(message: 'Could not remove card.'));
        return build();
      },
      seed: () => PaymentMethodsLoaded(
        methods: <SavedPaymentMethod>[tDefaultCard, tSavedCard],
      ),
      act: (PaymentMethodsBloc bloc) =>
          bloc.add(const RemoveMethod(paymentMethodId: 'pm_visa')),
      expect: () => <PaymentMethodsState>[
        PaymentMethodsLoaded(
          methods: <SavedPaymentMethod>[tDefaultCard],
          isMutating: true,
        ),
        PaymentMethodsError(
          failure: const ServerFailure(message: 'Could not remove card.'),
          // The card is still on the customer at Stripe, so the optimistic
          // removal was a lie and has to be undone.
          previous: PaymentMethodsLoaded(
            methods: <SavedPaymentMethod>[tDefaultCard, tSavedCard],
          ),
        ),
      ],
      verify: (PaymentMethodsBloc bloc) {
        final PaymentMethodsError error = bloc.state as PaymentMethodsError;
        expect(
          error.previous!.methods,
          <SavedPaymentMethod>[tDefaultCard, tSavedCard],
        );
        expect(error.previous!.isMutating, isFalse);
      },
    );

    blocTest<PaymentMethodsBloc, PaymentMethodsState>(
      'is ignored while another mutation is running',
      build: build,
      seed: () => PaymentMethodsLoaded(
        methods: <SavedPaymentMethod>[tDefaultCard, tSavedCard],
        isMutating: true,
      ),
      act: (PaymentMethodsBloc bloc) =>
          bloc.add(const RemoveMethod(paymentMethodId: 'pm_visa')),
      expect: () => <PaymentMethodsState>[],
      verify: (_) {
        verifyNever(() => api.removePaymentMethod(any()));
      },
    );
  });

  group('SetDefaultMethod', () {
    blocTest<PaymentMethodsBloc, PaymentMethodsState>(
      'leaves exactly one default and re-sorts it to the top',
      build: () {
        when(() => api.setDefaultPaymentMethod(any())).thenAnswer((_) async {});
        return build();
      },
      seed: () => PaymentMethodsLoaded(
        methods: <SavedPaymentMethod>[tDefaultCard, tSavedCard],
      ),
      act: (PaymentMethodsBloc bloc) =>
          bloc.add(const SetDefaultMethod(paymentMethodId: 'pm_visa')),
      expect: () => <PaymentMethodsState>[
        PaymentMethodsLoaded(
          methods: <SavedPaymentMethod>[
            tSavedCard.copyWith(isDefault: true),
            tDefaultCard.copyWith(isDefault: false),
          ],
          isMutating: true,
        ),
        PaymentMethodsLoaded(
          methods: <SavedPaymentMethod>[
            tSavedCard.copyWith(isDefault: true),
            tDefaultCard.copyWith(isDefault: false),
          ],
        ),
      ],
      verify: (PaymentMethodsBloc bloc) {
        verify(() => api.setDefaultPaymentMethod('pm_visa')).called(1);
        final PaymentMethodsLoaded state = bloc.state as PaymentMethodsLoaded;
        // Two defaults would mean the UI disagrees with what gets charged.
        expect(
          state.methods.where((SavedPaymentMethod m) => m.isDefault).length,
          1,
        );
        expect(state.methods.first.id, 'pm_visa');
      },
    );

    blocTest<PaymentMethodsBloc, PaymentMethodsState>(
      'rolls the checked row back when the server rejects the change',
      build: () {
        when(() => api.setDefaultPaymentMethod(any()))
            .thenThrow(const ServerFailure(message: 'Could not set default.'));
        return build();
      },
      seed: () => PaymentMethodsLoaded(
        methods: <SavedPaymentMethod>[tDefaultCard, tSavedCard],
      ),
      act: (PaymentMethodsBloc bloc) =>
          bloc.add(const SetDefaultMethod(paymentMethodId: 'pm_visa')),
      expect: () => <PaymentMethodsState>[
        PaymentMethodsLoaded(
          methods: <SavedPaymentMethod>[
            tSavedCard.copyWith(isDefault: true),
            tDefaultCard.copyWith(isDefault: false),
          ],
          isMutating: true,
        ),
        PaymentMethodsError(
          failure: const ServerFailure(message: 'Could not set default.'),
          previous: PaymentMethodsLoaded(
            methods: <SavedPaymentMethod>[tDefaultCard, tSavedCard],
          ),
        ),
      ],
      verify: (PaymentMethodsBloc bloc) {
        final PaymentMethodsError error = bloc.state as PaymentMethodsError;
        expect(error.previous!.methods.first.id, 'pm_amex');
        expect(error.previous!.methods.first.isDefault, isTrue);
      },
    );
  });

  group('AddMethod', () {
    late MockSetupIntent setupIntent;

    setUp(() {
      setupIntent = MockSetupIntent();
      when(() => setupIntent.paymentMethodId).thenReturn('pm_visa');
      when(() => api.createSetupIntent()).thenAnswer((_) async => tSetupIntent);
      when(
        () => stripe.confirmSetupIntent(
          clientSecret: any(named: 'clientSecret'),
          billingDetails: any(named: 'billingDetails'),
        ),
      ).thenAnswer((_) async => setupIntent);
      when(
        () => api.attachPaymentMethod(
          paymentMethodId: any(named: 'paymentMethodId'),
          setAsDefault: any(named: 'setAsDefault'),
        ),
      ).thenAnswer((_) async => tSavedCard);
      when(() => api.fetchPaymentMethods())
          .thenAnswer((_) async => <SavedPaymentMethod>[tSavedCard]);
    });

    blocTest<PaymentMethodsBloc, PaymentMethodsState>(
      'confirms a setup intent, attaches the card and reloads the list',
      build: build,
      seed: () => const PaymentMethodsLoaded(methods: <SavedPaymentMethod>[]),
      act: (PaymentMethodsBloc bloc) => bloc.add(const AddMethod()),
      expect: () => <PaymentMethodsState>[
        const PaymentMethodsLoaded(
          methods: <SavedPaymentMethod>[],
          isMutating: true,
        ),
        PaymentMethodsLoaded(methods: <SavedPaymentMethod>[tSavedCard]),
      ],
      verify: (_) {
        verifyInOrder(<Function()>[
          // A SetupIntent, not a PaymentIntent: the card is being saved, and
          // confirming here runs any 3DS challenge while the customer is
          // present.
          () => api.createSetupIntent(),
          () => stripe.confirmSetupIntent(
                clientSecret: 'seti_123_secret_abc',
                billingDetails: any(named: 'billingDetails'),
              ),
          () => api.attachPaymentMethod(
                paymentMethodId: 'pm_visa',
                setAsDefault: false,
              ),
          () => api.fetchPaymentMethods(),
        ]);
      },
    );

    blocTest<PaymentMethodsBloc, PaymentMethodsState>(
      'never posts a null payment method id to the backend',
      build: () {
        when(() => setupIntent.paymentMethodId).thenReturn(null);
        return build();
      },
      seed: () => const PaymentMethodsLoaded(methods: <SavedPaymentMethod>[]),
      act: (PaymentMethodsBloc bloc) => bloc.add(const AddMethod()),
      expect: () => <PaymentMethodsState>[
        const PaymentMethodsLoaded(
          methods: <SavedPaymentMethod>[],
          isMutating: true,
        ),
        const PaymentMethodsError(
          failure: ValidationFailure(
            message: 'The card could not be saved. Please try again.',
            code: 'missing_payment_method',
          ),
          previous: PaymentMethodsLoaded(methods: <SavedPaymentMethod>[]),
        ),
      ],
      verify: (_) {
        verifyNever(
          () => api.attachPaymentMethod(
            paymentMethodId: any(named: 'paymentMethodId'),
            setAsDefault: any(named: 'setAsDefault'),
          ),
        );
      },
    );

    blocTest<PaymentMethodsBloc, PaymentMethodsState>(
      'returns the list quietly when the card sheet is dismissed',
      build: () {
        when(
          () => stripe.confirmSetupIntent(
            clientSecret: any(named: 'clientSecret'),
            billingDetails: any(named: 'billingDetails'),
          ),
        ).thenThrow(const PaymentCanceledFailure());
        return build();
      },
      seed: () => PaymentMethodsLoaded(
        methods: <SavedPaymentMethod>[tDefaultCard],
      ),
      act: (PaymentMethodsBloc bloc) => bloc.add(const AddMethod()),
      expect: () => <PaymentMethodsState>[
        PaymentMethodsLoaded(
          methods: <SavedPaymentMethod>[tDefaultCard],
          isMutating: true,
        ),
        PaymentMethodsLoaded(methods: <SavedPaymentMethod>[tDefaultCard]),
      ],
      verify: (PaymentMethodsBloc bloc) {
        expect(bloc.state, isNot(isA<PaymentMethodsError>()));
      },
    );
  });
}
