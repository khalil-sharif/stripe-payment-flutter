import 'package:equatable/equatable.dart';
import 'package:flutter_stripe/flutter_stripe.dart';

import '../../../shared/models/payment_models.dart';

abstract class PaymentEvent extends Equatable {
  const PaymentEvent();

  @override
  List<Object?> get props => <Object?>[];
}

/// Opens a PaymentIntent for [order] and prepares the Payment Sheet.
class InitializePayment extends PaymentEvent {
  const InitializePayment({required this.order});

  final OrderSummary order;

  @override
  List<Object?> get props => <Object?>[order];
}

/// Shows the prebuilt Stripe Payment Sheet for the ready intent.
class PresentPaymentSheet extends PaymentEvent {
  const PresentPaymentSheet();
}

/// Custom card form path: tokenize the card fields, then confirm server side.
class ProcessCardPayment extends PaymentEvent {
  const ProcessCardPayment({required this.billingDetails});

  final BillingDetails? billingDetails;

  @override
  List<Object?> get props => <Object?>[billingDetails];
}

/// Apple Pay / Google Pay path.
class ProcessPlatformPay extends PaymentEvent {
  const ProcessPlatformPay();
}

class ApplyPromoCode extends PaymentEvent {
  const ApplyPromoCode({required this.code});

  final String code;

  @override
  List<Object?> get props => <Object?>[code];
}

class RemovePromoCode extends PaymentEvent {
  const RemovePromoCode();
}

class RetryPayment extends PaymentEvent {
  const RetryPayment();
}
