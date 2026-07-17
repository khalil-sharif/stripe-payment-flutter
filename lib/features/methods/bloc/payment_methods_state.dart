import 'package:equatable/equatable.dart';

import '../../../core/errors/failures.dart';
import '../../../shared/models/transaction_models.dart';

abstract class PaymentMethodsState extends Equatable {
  const PaymentMethodsState();

  @override
  List<Object?> get props => <Object?>[];
}

class PaymentMethodsInitial extends PaymentMethodsState {
  const PaymentMethodsInitial();
}

class PaymentMethodsLoading extends PaymentMethodsState {
  const PaymentMethodsLoading();
}

/// The card list, plus whether a mutation (add/remove/set-default) is running.
class PaymentMethodsLoaded extends PaymentMethodsState {
  const PaymentMethodsLoaded({
    required this.methods,
    this.isMutating = false,
  });

  final List<SavedPaymentMethod> methods;
  final bool isMutating;

  PaymentMethodsLoaded copyWith({
    List<SavedPaymentMethod>? methods,
    bool? isMutating,
  }) =>
      PaymentMethodsLoaded(
        methods: methods ?? this.methods,
        isMutating: isMutating ?? this.isMutating,
      );

  @override
  List<Object?> get props => <Object?>[methods, isMutating];
}

/// A load or mutation failed. [previous] carries the last good list so the UI
/// can keep showing it and report the failure without wiping the screen.
class PaymentMethodsError extends PaymentMethodsState {
  const PaymentMethodsError({required this.failure, this.previous});

  final Failure failure;
  final PaymentMethodsLoaded? previous;

  @override
  List<Object?> get props => <Object?>[failure, previous];
}
