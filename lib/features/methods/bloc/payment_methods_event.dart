import 'package:equatable/equatable.dart';
import 'package:flutter_stripe/flutter_stripe.dart';

abstract class PaymentMethodsEvent extends Equatable {
  const PaymentMethodsEvent();

  @override
  List<Object?> get props => <Object?>[];
}

/// Fetches the customer's saved cards and replaces whatever is on screen.
class LoadMethods extends PaymentMethodsEvent {
  const LoadMethods();
}

/// Runs the SetupIntent -> confirm -> attach flow for the card currently in
/// the Stripe `CardFormField`.
class AddMethod extends PaymentMethodsEvent {
  const AddMethod({this.billingDetails, this.setAsDefault = false});

  final BillingDetails? billingDetails;
  final bool setAsDefault;

  @override
  List<Object?> get props => <Object?>[billingDetails, setAsDefault];
}

class RemoveMethod extends PaymentMethodsEvent {
  const RemoveMethod({required this.paymentMethodId});

  final String paymentMethodId;

  @override
  List<Object?> get props => <Object?>[paymentMethodId];
}

class SetDefaultMethod extends PaymentMethodsEvent {
  const SetDefaultMethod({required this.paymentMethodId});

  final String paymentMethodId;

  @override
  List<Object?> get props => <Object?>[paymentMethodId];
}
