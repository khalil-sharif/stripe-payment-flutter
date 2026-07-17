import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_stripe/flutter_stripe.dart';

import '../../../core/errors/failures.dart';
import '../../../services/payment_api_service.dart';
import '../../../services/stripe_service.dart';
import '../../../shared/models/payment_models.dart';
import '../../../shared/models/transaction_models.dart';
import 'payment_methods_event.dart';
import 'payment_methods_state.dart';

export 'payment_methods_event.dart';
export 'payment_methods_state.dart';

class PaymentMethodsBloc
    extends Bloc<PaymentMethodsEvent, PaymentMethodsState> {
  PaymentMethodsBloc({
    required PaymentApiService apiService,
    required StripeService stripeService,
  })  : _apiService = apiService,
        _stripeService = stripeService,
        super(const PaymentMethodsInitial()) {
    on<LoadMethods>(_onLoad);
    on<AddMethod>(_onAdd);
    on<RemoveMethod>(_onRemove);
    on<SetDefaultMethod>(_onSetDefault);
  }

  final PaymentApiService _apiService;
  final StripeService _stripeService;

  /// The last known good list. Survives an error state, which the UI may be
  /// showing on top of the same cards.
  PaymentMethodsLoaded? get _loadedState {
    final PaymentMethodsState current = state;
    if (current is PaymentMethodsLoaded) return current;
    if (current is PaymentMethodsError) return current.previous;
    return null;
  }

  bool get _isBusy => _loadedState?.isMutating ?? false;

  Future<void> _onLoad(
    LoadMethods event,
    Emitter<PaymentMethodsState> emit,
  ) async {
    emit(const PaymentMethodsLoading());
    await _reload(emit);
  }

  Future<void> _reload(Emitter<PaymentMethodsState> emit) async {
    try {
      final List<SavedPaymentMethod> methods =
          await _apiService.fetchPaymentMethods();
      emit(PaymentMethodsLoaded(methods: _sorted(methods)));
    } on Failure catch (failure) {
      emit(PaymentMethodsError(failure: failure));
    }
  }

  /// Default first, then usable cards, then expired ones — the order the user
  /// wants to act in.
  List<SavedPaymentMethod> _sorted(List<SavedPaymentMethod> methods) {
    final List<SavedPaymentMethod> sorted =
        List<SavedPaymentMethod>.of(methods);
    sorted.sort((SavedPaymentMethod a, SavedPaymentMethod b) {
      final int rankA = _rank(a);
      final int rankB = _rank(b);
      return rankA.compareTo(rankB);
    });
    return List<SavedPaymentMethod>.unmodifiable(sorted);
  }

  int _rank(SavedPaymentMethod method) {
    if (method.isDefault) return 0;
    if (!method.isExpired) return 1;
    return 2;
  }

  Future<void> _onAdd(
    AddMethod event,
    Emitter<PaymentMethodsState> emit,
  ) async {
    if (_isBusy) return;

    final PaymentMethodsLoaded? current = _loadedState;
    if (current != null) emit(current.copyWith(isMutating: true));

    try {
      // A SetupIntent, not a PaymentIntent: we are saving a card for later
      // rather than charging it now, and confirming it here runs the 3DS/SCA
      // challenge up front while the customer is present — so the eventual
      // off-session charge is already authenticated and will not be declined
      // for `authentication_required`.
      final SetupIntentResponse intent = await _apiService.createSetupIntent();

      final SetupIntent setupIntent = await _stripeService.confirmSetupIntent(
        clientSecret: intent.clientSecret,
        billingDetails: event.billingDetails,
      );

      final String? paymentMethodId = setupIntent.paymentMethodId;
      if (paymentMethodId == null || paymentMethodId.isEmpty) {
        // Never post a null id to the backend — it would attach nothing and
        // return a confusing server error instead of a clear local one.
        emit(
          PaymentMethodsError(
            failure: const ValidationFailure(
              message: 'The card could not be saved. Please try again.',
              code: 'missing_payment_method',
            ),
            previous: current?.copyWith(isMutating: false),
          ),
        );
        return;
      }

      await _apiService.attachPaymentMethod(
        paymentMethodId: paymentMethodId,
        setAsDefault: event.setAsDefault,
      );

      await _reload(emit);
    } on PaymentCanceledFailure {
      // The customer dismissed the card sheet. That is a choice, not an
      // error, so the list returns quietly to its previous state.
      if (current != null) {
        emit(current.copyWith(isMutating: false));
      } else {
        await _reload(emit);
      }
    } on Failure catch (failure) {
      emit(
        PaymentMethodsError(
          failure: failure,
          previous: current?.copyWith(isMutating: false),
        ),
      );
    }
  }

  Future<void> _onRemove(
    RemoveMethod event,
    Emitter<PaymentMethodsState> emit,
  ) async {
    final PaymentMethodsLoaded? current = _loadedState;
    if (current == null || current.isMutating) return;

    final List<SavedPaymentMethod> optimistic = current.methods
        .where((SavedPaymentMethod m) => m.id != event.paymentMethodId)
        .toList(growable: false);

    emit(PaymentMethodsLoaded(methods: optimistic, isMutating: true));

    try {
      await _apiService.removePaymentMethod(event.paymentMethodId);
      emit(PaymentMethodsLoaded(methods: optimistic));
    } on Failure catch (failure) {
      // The card is still on the customer at Stripe, so the optimistic
      // removal was a lie — put the original list back before reporting.
      emit(
        PaymentMethodsError(
          failure: failure,
          previous: current.copyWith(isMutating: false),
        ),
      );
    }
  }

  Future<void> _onSetDefault(
    SetDefaultMethod event,
    Emitter<PaymentMethodsState> emit,
  ) async {
    final PaymentMethodsLoaded? current = _loadedState;
    if (current == null || current.isMutating) return;

    // Exactly one default: the chosen card gains the flag and every other card
    // loses it, mirroring what the backend will do.
    final List<SavedPaymentMethod> optimistic = current.methods
        .map(
          (SavedPaymentMethod m) =>
              m.copyWith(isDefault: m.id == event.paymentMethodId),
        )
        .toList(growable: false);

    emit(
      PaymentMethodsLoaded(methods: _sorted(optimistic), isMutating: true),
    );

    try {
      await _apiService.setDefaultPaymentMethod(event.paymentMethodId);
      emit(PaymentMethodsLoaded(methods: _sorted(optimistic)));
    } on Failure catch (failure) {
      // The backend still points at the old default — roll the list back so
      // the checked row matches what would actually be charged.
      emit(
        PaymentMethodsError(
          failure: failure,
          previous: current.copyWith(isMutating: false),
        ),
      );
    }
  }
}
