import 'package:equatable/equatable.dart';

import '../../../core/errors/failures.dart';
import '../../../shared/models/subscription_models.dart';

abstract class SubscriptionState extends Equatable {
  const SubscriptionState();

  @override
  List<Object?> get props => <Object?>[];
}

class SubscriptionInitial extends SubscriptionState {
  const SubscriptionInitial();
}

class SubscriptionLoading extends SubscriptionState {
  const SubscriptionLoading();
}

class SubscriptionLoaded extends SubscriptionState {
  const SubscriptionLoaded({
    required this.plans,
    this.activeSubscription,
    this.selectedPlan,
    this.proration,
    this.isMutating = false,
  });

  final List<SubscriptionPlan> plans;
  final ActiveSubscription? activeSubscription;
  final SubscriptionPlan? selectedPlan;
  final ProrationPreview? proration;

  /// A mutation (subscribe/cancel/resume/change) is in flight. The plan list
  /// stays on screen; only the action controls are disabled.
  final bool isMutating;

  SubscriptionLoaded copyWith({
    List<SubscriptionPlan>? plans,
    ActiveSubscription? activeSubscription,
    SubscriptionPlan? selectedPlan,
    ProrationPreview? proration,
    bool? isMutating,
    bool clearActiveSubscription = false,
    bool clearSelectedPlan = false,
    bool clearProration = false,
  }) {
    return SubscriptionLoaded(
      plans: plans ?? this.plans,
      activeSubscription: clearActiveSubscription
          ? null
          : activeSubscription ?? this.activeSubscription,
      selectedPlan:
          clearSelectedPlan ? null : selectedPlan ?? this.selectedPlan,
      proration: clearProration ? null : proration ?? this.proration,
      isMutating: isMutating ?? this.isMutating,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        plans,
        activeSubscription,
        selectedPlan,
        proration,
        isMutating,
      ];
}

class SubscriptionActionSuccess extends SubscriptionState {
  const SubscriptionActionSuccess({
    required this.message,
    required this.data,
  });

  final String message;
  final SubscriptionLoaded data;

  @override
  List<Object?> get props => <Object?>[message, data];
}

class SubscriptionError extends SubscriptionState {
  const SubscriptionError({required this.failure, this.previous});

  final Failure failure;

  /// The last good state, when there was one, so the UI can keep rendering the
  /// list behind a snackbar instead of collapsing to a full-screen error.
  final SubscriptionLoaded? previous;

  @override
  List<Object?> get props => <Object?>[failure, previous];
}
