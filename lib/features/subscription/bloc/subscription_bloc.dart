import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../core/errors/failures.dart';
import '../../../services/payment_api_service.dart';
import '../../../services/stripe_service.dart';
import '../../../shared/models/payment_models.dart';
import '../../../shared/models/subscription_models.dart';
import 'subscription_event.dart';
import 'subscription_state.dart';

class SubscriptionBloc extends Bloc<SubscriptionEvent, SubscriptionState> {
  SubscriptionBloc({
    required PaymentApiService apiService,
    required StripeService stripeService,
  })  : _apiService = apiService,
        _stripeService = stripeService,
        super(const SubscriptionInitial()) {
    on<LoadPlans>(_onLoadPlans);
    on<LoadActiveSubscription>(_onLoadActiveSubscription);
    on<SelectPlan>(_onSelectPlan);
    on<Subscribe>(_onSubscribe);
    on<CancelSubscription>(_onCancelSubscription);
    on<ResumeSubscription>(_onResumeSubscription);
    on<PreviewPlanChange>(_onPreviewPlanChange);
    on<ChangePlan>(_onChangePlan);
  }

  final PaymentApiService _apiService;
  final StripeService _stripeService;

  SubscriptionLoaded? _lastLoaded;

  /// The most recent successfully loaded snapshot, regardless of whether the
  /// bloc is currently sitting on an error or success state.
  SubscriptionLoaded? get _loaded {
    final SubscriptionState current = state;
    if (current is SubscriptionLoaded) return current;
    if (current is SubscriptionActionSuccess) return current.data;
    if (current is SubscriptionError) return current.previous ?? _lastLoaded;
    return _lastLoaded;
  }

  void _emitLoaded(Emitter<SubscriptionState> emit, SubscriptionLoaded data) {
    _lastLoaded = data;
    emit(data);
  }

  Future<void> _onLoadPlans(
    LoadPlans event,
    Emitter<SubscriptionState> emit,
  ) async {
    emit(const SubscriptionLoading());
    try {
      // Both are needed up front: the plan list cannot mark the customer's
      // current plan without knowing which subscription they already hold.
      final List<Object?> results = await Future.wait<Object?>(<Future<Object?>>[
        _apiService.fetchPlans(),
        _apiService.fetchActiveSubscription(),
      ]);

      final List<SubscriptionPlan> plans = results[0]! as List<SubscriptionPlan>;
      final ActiveSubscription? active = results[1] as ActiveSubscription?;

      _emitLoaded(
        emit,
        SubscriptionLoaded(
          plans: plans,
          activeSubscription: active,
          selectedPlan: _defaultSelection(plans, active),
        ),
      );
    } on Failure catch (failure) {
      emit(SubscriptionError(failure: failure, previous: _loaded));
    } catch (_) {
      emit(SubscriptionError(failure: const UnknownFailure(), previous: _loaded));
    }
  }

  Future<void> _onLoadActiveSubscription(
    LoadActiveSubscription event,
    Emitter<SubscriptionState> emit,
  ) async {
    final SubscriptionLoaded? data = _loaded;
    if (data == null) {
      add(const LoadPlans());
      return;
    }
    try {
      final ActiveSubscription? active =
          await _apiService.fetchActiveSubscription();
      _emitLoaded(
        emit,
        data.copyWith(
          activeSubscription: active,
          clearActiveSubscription: active == null,
          isMutating: false,
        ),
      );
    } on Failure catch (failure) {
      emit(SubscriptionError(failure: failure, previous: data));
    } catch (_) {
      emit(SubscriptionError(failure: const UnknownFailure(), previous: data));
    }
  }

  void _onSelectPlan(SelectPlan event, Emitter<SubscriptionState> emit) {
    final SubscriptionLoaded? data = _loaded;
    if (data == null) return;
    // A different plan invalidates any proration we previewed for the old one.
    _emitLoaded(
      emit,
      data.copyWith(selectedPlan: event.plan, clearProration: true),
    );
  }

  Future<void> _onSubscribe(
    Subscribe event,
    Emitter<SubscriptionState> emit,
  ) async {
    final SubscriptionLoaded? data = _loaded;
    if (data == null) return;
    // Double-tap guard: a mutation is already in flight, so ignore this one
    // rather than opening a second Payment Sheet for the same plan.
    if (data.isMutating) return;

    _emitLoaded(emit, data.copyWith(isMutating: true, selectedPlan: event.plan));

    try {
      final PaymentIntentResponse? intent = await _apiService.subscribe(
        priceId: event.plan.priceId,
        couponCode: event.couponCode,
      );

      if (intent != null) {
        await _stripeService.initPaymentSheet(intent: intent);
        await _stripeService.presentPaymentSheet();
      }
      // A null intent means the plan started on a trial with nothing to pay
      // today — there is no sheet to present, the subscription is already live.

      final ActiveSubscription? active =
          await _apiService.fetchActiveSubscription();
      final SubscriptionLoaded next = data.copyWith(
        activeSubscription: active,
        clearActiveSubscription: active == null,
        selectedPlan: event.plan,
        clearProration: true,
        isMutating: false,
      );
      _lastLoaded = next;
      emit(
        SubscriptionActionSuccess(message: 'Subscription started', data: next),
      );
      emit(next);
    } on PaymentCanceledFailure {
      // Dismissing the sheet is a choice, not an error — restore the list.
      _emitLoaded(emit, data.copyWith(isMutating: false));
    } on Failure catch (failure) {
      final SubscriptionLoaded restored = data.copyWith(isMutating: false);
      _lastLoaded = restored;
      emit(SubscriptionError(failure: failure, previous: restored));
    } catch (_) {
      final SubscriptionLoaded restored = data.copyWith(isMutating: false);
      _lastLoaded = restored;
      emit(
        SubscriptionError(failure: const UnknownFailure(), previous: restored),
      );
    }
  }

  Future<void> _onCancelSubscription(
    CancelSubscription event,
    Emitter<SubscriptionState> emit,
  ) async {
    final SubscriptionLoaded? data = _loaded;
    if (data == null) return;
    // Double-tap guard.
    if (data.isMutating) return;

    _emitLoaded(emit, data.copyWith(isMutating: true));

    try {
      // Period-end is the default: the customer already paid for the remainder
      // of the current period, so revoking access immediately would take back
      // something they are owed. Immediate cancellation forfeits it.
      final ActiveSubscription updated = await _apiService.cancelSubscription(
        subscriptionId: event.subscriptionId,
        immediately: event.immediately,
      );

      final SubscriptionLoaded next = data.copyWith(
        activeSubscription: updated,
        isMutating: false,
      );
      _lastLoaded = next;
      emit(
        SubscriptionActionSuccess(
          message: event.immediately
              ? 'Your subscription has been canceled.'
              : 'Subscription canceled. You keep access until '
                  '${_formatDate(updated.currentPeriodEnd)}.',
          data: next,
        ),
      );
      emit(next);
    } on Failure catch (failure) {
      final SubscriptionLoaded restored = data.copyWith(isMutating: false);
      _lastLoaded = restored;
      emit(SubscriptionError(failure: failure, previous: restored));
    } catch (_) {
      final SubscriptionLoaded restored = data.copyWith(isMutating: false);
      _lastLoaded = restored;
      emit(
        SubscriptionError(failure: const UnknownFailure(), previous: restored),
      );
    }
  }

  Future<void> _onResumeSubscription(
    ResumeSubscription event,
    Emitter<SubscriptionState> emit,
  ) async {
    final SubscriptionLoaded? data = _loaded;
    if (data == null) return;
    // Double-tap guard.
    if (data.isMutating) return;

    _emitLoaded(emit, data.copyWith(isMutating: true));

    try {
      final ActiveSubscription updated = await _apiService.resumeSubscription(
        subscriptionId: event.subscriptionId,
      );
      final SubscriptionLoaded next = data.copyWith(
        activeSubscription: updated,
        isMutating: false,
      );
      _lastLoaded = next;
      emit(
        SubscriptionActionSuccess(
          message: 'Subscription resumed. Renews on '
              '${_formatDate(updated.currentPeriodEnd)}.',
          data: next,
        ),
      );
      emit(next);
    } on Failure catch (failure) {
      final SubscriptionLoaded restored = data.copyWith(isMutating: false);
      _lastLoaded = restored;
      emit(SubscriptionError(failure: failure, previous: restored));
    } catch (_) {
      final SubscriptionLoaded restored = data.copyWith(isMutating: false);
      _lastLoaded = restored;
      emit(
        SubscriptionError(failure: const UnknownFailure(), previous: restored),
      );
    }
  }

  Future<void> _onPreviewPlanChange(
    PreviewPlanChange event,
    Emitter<SubscriptionState> emit,
  ) async {
    final SubscriptionLoaded? data = _loaded;
    final ActiveSubscription? active = data?.activeSubscription;
    if (data == null || active == null) return;
    // Double-tap guard.
    if (data.isMutating) return;

    _emitLoaded(
      emit,
      data.copyWith(
        isMutating: true,
        selectedPlan: event.newPlan,
        clearProration: true,
      ),
    );

    try {
      // Proration is Stripe's arithmetic over unused time and credits. The
      // client must never compute it — we only display what the server quotes,
      // so the confirm dialog shows the amount that will actually be charged.
      final ProrationPreview preview = await _apiService.previewPlanChange(
        subscriptionId: active.id,
        newPriceId: event.newPlan.priceId,
      );
      _emitLoaded(
        emit,
        data.copyWith(
          selectedPlan: event.newPlan,
          proration: preview,
          isMutating: false,
        ),
      );
    } on Failure catch (failure) {
      final SubscriptionLoaded restored = data.copyWith(isMutating: false);
      _lastLoaded = restored;
      emit(SubscriptionError(failure: failure, previous: restored));
    } catch (_) {
      final SubscriptionLoaded restored = data.copyWith(isMutating: false);
      _lastLoaded = restored;
      emit(
        SubscriptionError(failure: const UnknownFailure(), previous: restored),
      );
    }
  }

  Future<void> _onChangePlan(
    ChangePlan event,
    Emitter<SubscriptionState> emit,
  ) async {
    final SubscriptionLoaded? data = _loaded;
    final ActiveSubscription? active = data?.activeSubscription;
    if (data == null || active == null) return;
    // Double-tap guard.
    if (data.isMutating) return;

    _emitLoaded(emit, data.copyWith(isMutating: true));

    try {
      await _apiService.changePlan(
        subscriptionId: active.id,
        newPriceId: event.newPlan.priceId,
      );
      // Re-read rather than trusting the mutation response: the change may
      // shift the billing period and status as well as the plan.
      final ActiveSubscription? refreshed =
          await _apiService.fetchActiveSubscription();

      final SubscriptionLoaded next = data.copyWith(
        activeSubscription: refreshed,
        clearActiveSubscription: refreshed == null,
        selectedPlan: event.newPlan,
        clearProration: true,
        isMutating: false,
      );
      _lastLoaded = next;
      emit(
        SubscriptionActionSuccess(
          message: 'Your plan has been changed to ${event.newPlan.name}.',
          data: next,
        ),
      );
      emit(next);
    } on Failure catch (failure) {
      final SubscriptionLoaded restored = data.copyWith(isMutating: false);
      _lastLoaded = restored;
      emit(SubscriptionError(failure: failure, previous: restored));
    } catch (_) {
      final SubscriptionLoaded restored = data.copyWith(isMutating: false);
      _lastLoaded = restored;
      emit(
        SubscriptionError(failure: const UnknownFailure(), previous: restored),
      );
    }
  }

  static SubscriptionPlan? _defaultSelection(
    List<SubscriptionPlan> plans,
    ActiveSubscription? active,
  ) {
    if (plans.isEmpty) return null;
    if (active != null) {
      for (final SubscriptionPlan plan in plans) {
        if (plan.priceId == active.plan.priceId) return plan;
      }
    }
    for (final SubscriptionPlan plan in plans) {
      if (plan.isPopular) return plan;
    }
    return plans.first;
  }

  static String _formatDate(DateTime date) => DateFormat.yMMMd().format(date);
}
