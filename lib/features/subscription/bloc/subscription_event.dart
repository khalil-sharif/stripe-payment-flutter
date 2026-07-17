import 'package:equatable/equatable.dart';

import '../../../shared/models/subscription_models.dart';

abstract class SubscriptionEvent extends Equatable {
  const SubscriptionEvent();

  @override
  List<Object?> get props => <Object?>[];
}

/// Loads the plan catalogue together with the current subscription.
class LoadPlans extends SubscriptionEvent {
  const LoadPlans();
}

class LoadActiveSubscription extends SubscriptionEvent {
  const LoadActiveSubscription();
}

class Subscribe extends SubscriptionEvent {
  const Subscribe({required this.plan, this.couponCode});

  final SubscriptionPlan plan;
  final String? couponCode;

  @override
  List<Object?> get props => <Object?>[plan, couponCode];
}

class CancelSubscription extends SubscriptionEvent {
  const CancelSubscription({
    required this.subscriptionId,
    this.immediately = false,
  });

  final String subscriptionId;
  final bool immediately;

  @override
  List<Object?> get props => <Object?>[subscriptionId, immediately];
}

class ResumeSubscription extends SubscriptionEvent {
  const ResumeSubscription({required this.subscriptionId});

  final String subscriptionId;

  @override
  List<Object?> get props => <Object?>[subscriptionId];
}

class PreviewPlanChange extends SubscriptionEvent {
  const PreviewPlanChange({required this.newPlan});

  final SubscriptionPlan newPlan;

  @override
  List<Object?> get props => <Object?>[newPlan];
}

class ChangePlan extends SubscriptionEvent {
  const ChangePlan({required this.newPlan});

  final SubscriptionPlan newPlan;

  @override
  List<Object?> get props => <Object?>[newPlan];
}

class SelectPlan extends SubscriptionEvent {
  const SelectPlan({required this.plan});

  final SubscriptionPlan plan;

  @override
  List<Object?> get props => <Object?>[plan];
}
