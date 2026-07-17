import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/failures.dart';
import '../../../services/payment_api_service.dart';
import '../../../services/stripe_service.dart';
import '../../../shared/models/payment_models.dart';
import 'payment_event.dart';
import 'payment_state.dart';

export 'payment_event.dart';
export 'payment_state.dart';

class PaymentBloc extends Bloc<PaymentEvent, PaymentState> {
  PaymentBloc({
    required StripeService stripeService,
    required PaymentApiService apiService,
  })  : _stripe = stripeService,
        _api = apiService,
        super(const PaymentInitial()) {
    on<InitializePayment>(_onInitialize);
    on<PresentPaymentSheet>(_onPresentSheet);
    on<ProcessCardPayment>(_onProcessCard);
    on<ProcessPlatformPay>(_onProcessPlatformPay);
    on<ApplyPromoCode>(_onApplyPromo);
    on<RemovePromoCode>(_onRemovePromo);
    on<RetryPayment>(_onRetry);
  }

  final StripeService _stripe;
  final PaymentApiService _api;

  /// Last order we opened an intent for. Kept so retry and promo edits have a
  /// baseline even from a failed state.
  OrderSummary? _lastOrder;

  /// True while a charge is being confirmed. A double tap on the pay button
  /// must never confirm the same intent twice — a second confirm can produce a
  /// second charge — so every submit path checks this before doing any work.
  bool get _isSubmitting => state is PaymentProcessing;

  Future<void> _onInitialize(
    InitializePayment event,
    Emitter<PaymentState> emit,
  ) async {
    if (_isSubmitting) return;

    _lastOrder = event.order;
    emit(PaymentLoading(order: event.order));

    try {
      final PaymentIntentResponse intent = await _createIntentFor(event.order);
      await _stripe.initPaymentSheet(intent: intent);
      emit(PaymentSheetReady(intent: intent, order: event.order));
    } on Failure catch (failure) {
      emit(PaymentFailed(failure: failure, order: event.order));
    }
  }

  Future<void> _onPresentSheet(
    PresentPaymentSheet event,
    Emitter<PaymentState> emit,
  ) async {
    // Guard: ignore a second tap while the first sheet is still resolving.
    if (_isSubmitting) return;

    final PaymentState current = state;
    if (current is! PaymentSheetReady) return;

    final PaymentIntentResponse intent = current.intent;
    final OrderSummary order = current.order;
    emit(PaymentProcessing(intent: intent, order: order));

    try {
      await _stripe.presentPaymentSheet();
      await _emitReceipt(intent.paymentIntentId, emit);
    } on PaymentCanceledFailure {
      emit(PaymentCanceled(order: order));
    } on Failure catch (failure) {
      emit(PaymentFailed(failure: failure, order: order));
    }
  }

  Future<void> _onProcessCard(
    ProcessCardPayment event,
    Emitter<PaymentState> emit,
  ) async {
    if (_isSubmitting) return;

    final PaymentState current = state;
    if (current is! PaymentSheetReady) return;

    final PaymentIntentResponse intent = current.intent;
    final OrderSummary order = current.order;
    emit(PaymentProcessing(intent: intent, order: order));

    try {
      final String paymentMethodId = await _stripe.createPaymentMethod(
        billingDetails: event.billingDetails,
      );

      final PaymentIntentResponse confirmed = await _api.confirmPaymentIntent(
        paymentIntentId: intent.paymentIntentId,
        paymentMethodId: paymentMethodId,
      );

      if (confirmed.requiresAction) {
        // 3D Secure / SCA. The bank's challenge is a UI flow (a webview or an
        // app redirect) that only the SDK on the device can present — the
        // backend cannot complete it, which is why `requires_action` has to
        // come back to the client. handleNextAction throws a Failure if the
        // customer fails or dismisses the challenge; returning normally means
        // the intent moved past the challenge and the backend's webhook is the
        // authority on the final state.
        await _stripe.handleNextAction(confirmed.clientSecret);
      }

      await _emitReceipt(confirmed.paymentIntentId, emit);
    } on PaymentCanceledFailure {
      emit(PaymentCanceled(order: order));
    } on Failure catch (failure) {
      emit(PaymentFailed(failure: failure, order: order));
    }
  }

  Future<void> _onProcessPlatformPay(
    ProcessPlatformPay event,
    Emitter<PaymentState> emit,
  ) async {
    if (_isSubmitting) return;

    final PaymentState current = state;
    if (current is! PaymentSheetReady) return;

    final PaymentIntentResponse intent = current.intent;
    final OrderSummary order = current.order;
    emit(PaymentProcessing(intent: intent, order: order));

    try {
      final String paymentIntentId = await _stripe.payWithPlatformPay(
        intent: intent,
        label: _platformPayLabel(order),
      );
      await _emitReceipt(paymentIntentId, emit);
    } on PaymentCanceledFailure {
      emit(PaymentCanceled(order: order));
    } on Failure catch (failure) {
      emit(PaymentFailed(failure: failure, order: order));
    }
  }

  Future<void> _onApplyPromo(
    ApplyPromoCode event,
    Emitter<PaymentState> emit,
  ) async {
    if (_isSubmitting) return;

    final OrderSummary? baseOrder = state.order ?? _lastOrder;
    if (baseOrder == null) return;

    final String code = event.code.trim().toUpperCase();
    if (code.isEmpty) {
      emit(
        PaymentFailed(
          failure: const ValidationFailure(message: 'Enter a promo code.'),
          order: baseOrder,
        ),
      );
      return;
    }

    emit(PaymentLoading(order: baseOrder));

    try {
      final Coupon coupon = await _api.validateCoupon(
        code: code,
        subtotal: baseOrder.subtotal,
        currency: baseOrder.currency,
      );
      // The coupon changes the total, and a PaymentIntent's amount is fixed at
      // creation — the existing intent is now stale and would charge the
      // pre-discount price. Re-initialize so the sheet confirms the new amount.
      add(InitializePayment(order: baseOrder.copyWith(coupon: coupon)));
    } on Failure catch (failure) {
      // Keep the order attached: an invalid code must not tear down checkout,
      // the user should be able to correct it and pay.
      emit(PaymentFailed(failure: failure, order: baseOrder));
    }
  }

  Future<void> _onRemovePromo(
    RemovePromoCode event,
    Emitter<PaymentState> emit,
  ) async {
    if (_isSubmitting) return;

    final OrderSummary? baseOrder = state.order ?? _lastOrder;
    if (baseOrder == null) return;

    // Same staleness reason as applying: the total moved, so the intent must be
    // recreated rather than reused.
    add(InitializePayment(order: baseOrder.copyWith(clearCoupon: true)));
  }

  Future<void> _onRetry(RetryPayment event, Emitter<PaymentState> emit) async {
    if (_isSubmitting) return;

    final OrderSummary? order = state.order ?? _lastOrder;
    if (order == null) return;
    add(InitializePayment(order: order));
  }

  Future<PaymentIntentResponse> _createIntentFor(OrderSummary order) =>
      _api.createPaymentIntent(
        amount: order.total,
        currency: order.currency,
        couponCode: order.coupon?.code,
        items: order.items,
      );

  Future<void> _emitReceipt(
    String paymentIntentId,
    Emitter<PaymentState> emit,
  ) async {
    final Receipt receipt = await _api.fetchReceipt(paymentIntentId);
    emit(PaymentSuccess(receipt: receipt));
  }

  String _platformPayLabel(OrderSummary order) {
    if (order.items.length == 1) return order.items.first.name;
    return 'Order total';
  }
}
