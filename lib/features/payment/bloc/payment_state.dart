import 'package:equatable/equatable.dart';

import '../../../core/errors/failures.dart';
import '../../../shared/models/payment_models.dart';

abstract class PaymentState extends Equatable {
  const PaymentState();

  /// The order the flow is working on, when one is known. Exposed on the base
  /// type so the checkout screen can keep rendering totals through loading,
  /// processing and failure states instead of blanking out.
  OrderSummary? get order => null;

  @override
  List<Object?> get props => <Object?>[];
}

class PaymentInitial extends PaymentState {
  const PaymentInitial();
}

/// Creating or re-creating the intent. Carries the order so totals stay on
/// screen while the network call is in flight.
class PaymentLoading extends PaymentState {
  const PaymentLoading({this.order});

  @override
  final OrderSummary? order;

  @override
  List<Object?> get props => <Object?>[order];
}

class PaymentSheetReady extends PaymentState {
  const PaymentSheetReady({required this.intent, required this.order});

  final PaymentIntentResponse intent;

  @override
  final OrderSummary order;

  @override
  List<Object?> get props => <Object?>[intent, order];
}

/// A charge is being confirmed. While in this state the BLoC ignores further
/// submit events.
class PaymentProcessing extends PaymentState {
  const PaymentProcessing({required this.intent, this.order});

  final PaymentIntentResponse intent;

  @override
  final OrderSummary? order;

  @override
  List<Object?> get props => <Object?>[intent, order];
}

class PaymentSuccess extends PaymentState {
  const PaymentSuccess({required this.receipt});

  final Receipt receipt;

  @override
  List<Object?> get props => <Object?>[receipt];
}

class PaymentFailed extends PaymentState {
  const PaymentFailed({required this.failure, this.order});

  final Failure failure;

  @override
  final OrderSummary? order;

  @override
  List<Object?> get props => <Object?>[failure, order];
}

/// The user dismissed the sheet. Distinct from [PaymentFailed] so the UI can
/// return to checkout quietly rather than showing an error banner.
class PaymentCanceled extends PaymentState {
  const PaymentCanceled({required this.order});

  @override
  final OrderSummary order;

  @override
  List<Object?> get props => <Object?>[order];
}
