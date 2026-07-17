import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../di/service_locator.dart';
import '../../../shared/models/subscription_models.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/widgets/amount_row.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_overlay.dart';
import '../../../shared/widgets/status_badge.dart';
import '../bloc/subscription_bloc.dart';
import '../bloc/subscription_event.dart';
import '../bloc/subscription_state.dart';
import '../widgets/cancel_subscription_dialog.dart';
import '../widgets/plan_selector_sheet.dart';
import 'plans_screen.dart';

/// Route-level entry point: owns the bloc and kicks off the initial load.
class ManageSubscriptionPage extends StatelessWidget {
  const ManageSubscriptionPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<SubscriptionBloc>(
      create: (_) => sl<SubscriptionBloc>()..add(const LoadPlans()),
      child: const ManageSubscriptionScreen(),
    );
  }
}

/// Expects an ancestor [BlocProvider] of [SubscriptionBloc].
class ManageSubscriptionScreen extends StatelessWidget {
  const ManageSubscriptionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Subscription')),
      body: BlocConsumer<SubscriptionBloc, SubscriptionState>(
        listener: (BuildContext context, SubscriptionState state) {
          if (state is SubscriptionActionSuccess) {
            AppSnackbar.showSuccess(context, state.message);
          } else if (state is SubscriptionError) {
            AppSnackbar.showFailure(
              context,
              state.failure,
              onRetry: () =>
                  context.read<SubscriptionBloc>().add(const LoadPlans()),
            );
          } else if (state is SubscriptionLoaded &&
              state.proration != null &&
              state.selectedPlan != null &&
              !state.isMutating) {
            // The preview has landed — only now can we quote a real number.
            unawaited(_confirmPlanChange(context, state));
          }
        },
        builder: (BuildContext context, SubscriptionState state) {
          if (state is SubscriptionInitial || state is SubscriptionLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is SubscriptionError && state.previous == null) {
            return ErrorView(
              message: state.failure.message,
              title: 'Could not load your subscription',
              onRetry: () =>
                  context.read<SubscriptionBloc>().add(const LoadPlans()),
            );
          }

          final SubscriptionLoaded? data = subscriptionDataOf(state);
          if (data == null) {
            return ErrorView(
              message: 'Something went wrong. Please try again.',
              onRetry: () =>
                  context.read<SubscriptionBloc>().add(const LoadPlans()),
            );
          }

          final ActiveSubscription? subscription = data.activeSubscription;
          if (subscription == null) {
            return EmptyView(
              icon: Icons.workspace_premium_outlined,
              title: 'No active subscription',
              subtitle:
                  'Subscribe to a plan to unlock everything in the app.',
              action: AppButton(
                label: 'View plans',
                onPressed: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute<void>(
                    builder: (_) => BlocProvider<SubscriptionBloc>.value(
                      value: context.read<SubscriptionBloc>(),
                      child: const PlansScreen(),
                    ),
                  ),
                ),
              ),
            );
          }

          return LoadingOverlay(
            isLoading: data.isMutating,
            message: 'Updating your subscription…',
            child: _ManageView(data: data, subscription: subscription),
          );
        },
      ),
    );
  }
}

/// Shows the server-quoted proration and, on confirmation, commits the change.
Future<void> _confirmPlanChange(
  BuildContext context,
  SubscriptionLoaded state,
) async {
  final SubscriptionBloc bloc = context.read<SubscriptionBloc>();
  final SubscriptionPlan newPlan = state.selectedPlan!;
  final ProrationPreview proration = state.proration!;

  final bool? confirmed = await showDialog<bool>(
    context: context,
    builder: (BuildContext context) {
      final ThemeData theme = Theme.of(context);
      return AlertDialog(
        title: Text('Switch to ${newPlan.name}?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            AmountRow(
              label: proration.isCredit ? 'Credit applied' : 'Due today',
              value: proration.formattedAmount,
              isTotal: true,
              isDiscount: proration.isCredit,
            ),
            const SizedBox(height: 8),
            Text(
              proration.isCredit
                  ? 'The unused time on your current plan is credited to your '
                      'account. Your next bill is on '
                      '${DateFormat.yMMMd().format(proration.nextBillingDate)}.'
                  : 'This covers the rest of the current period. Your next '
                      'bill is on '
                      '${DateFormat.yMMMd().format(proration.nextBillingDate)}.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Not now'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Confirm change'),
          ),
        ],
      );
    },
  );

  if (confirmed == true) {
    bloc.add(ChangePlan(newPlan: newPlan));
  } else {
    // Drop the stale quote so reopening the sheet re-previews from scratch.
    final ActiveSubscription? active = state.activeSubscription;
    if (active != null) bloc.add(SelectPlan(plan: active.plan));
  }
}

class _ManageView extends StatelessWidget {
  const _ManageView({required this.data, required this.subscription});

  final SubscriptionLoaded data;
  final ActiveSubscription subscription;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final SubscriptionPlan plan = subscription.plan;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: <Widget>[
        if (subscription.isInTrial) ...<Widget>[
          _TrialBanner(trialEnd: subscription.trialEnd!),
          const SizedBox(height: 16),
        ],
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(plan.name, style: theme.textTheme.titleLarge),
                  ),
                  StatusBadge(
                    label: subscription.status.displayName,
                    color: _statusColor(subscription.status),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                plan.formattedPriceWithInterval,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const Divider(height: 28),
              if (subscription.isEndingSoon)
                AmountRow(
                  label: 'Access ends on',
                  value: DateFormat.yMMMd()
                      .format(subscription.currentPeriodEnd),
                )
              else
                AmountRow(
                  label: 'Next billing date',
                  value: DateFormat.yMMMd()
                      .format(subscription.currentPeriodEnd),
                ),
              AmountRow(
                label: subscription.isEndingSoon
                    ? 'Days remaining'
                    : 'Renews in',
                value: '${subscription.daysUntilRenewal} days',
              ),
            ],
          ),
        ),
        if (subscription.isEndingSoon) ...<Widget>[
          const SizedBox(height: 16),
          _NoticeCard(
            icon: Icons.event_busy,
            color: AppColors.warning,
            message: 'Your subscription is set to end on '
                '${DateFormat.yMMMd().format(subscription.currentPeriodEnd)}. '
                'You will not be charged again.',
          ),
        ],
        const SizedBox(height: 24),
        AppButton(
          label: 'Change plan',
          isPrimary: false,
          icon: Icons.swap_horiz,
          onPressed: data.isMutating
              ? null
              : () => _openPlanSelector(context, data, subscription),
        ),
        const SizedBox(height: 12),
        if (subscription.isEndingSoon)
          AppButton(
            label: 'Resume subscription',
            icon: Icons.refresh,
            isLoading: data.isMutating,
            onPressed: () => context.read<SubscriptionBloc>().add(
                  ResumeSubscription(subscriptionId: subscription.id),
                ),
          )
        else
          AppButton(
            label: 'Cancel subscription',
            isPrimary: false,
            isDestructive: true,
            isLoading: data.isMutating,
            onPressed: () => _confirmCancel(context, subscription),
          ),
      ],
    );
  }

  Future<void> _confirmCancel(
    BuildContext context,
    ActiveSubscription subscription,
  ) async {
    final SubscriptionBloc bloc = context.read<SubscriptionBloc>();
    final bool? confirmed =
        await CancelSubscriptionDialog.show(context, subscription);
    if (confirmed != true) return;
    // Period-end cancellation: the remainder of the period is already paid for.
    bloc.add(CancelSubscription(subscriptionId: subscription.id));
  }

  Future<void> _openPlanSelector(
    BuildContext context,
    SubscriptionLoaded data,
    ActiveSubscription subscription,
  ) async {
    final SubscriptionBloc bloc = context.read<SubscriptionBloc>();
    await PlanSelectorSheet.show(
      context,
      plans: data.plans,
      currentPlan: subscription.plan,
      onSelected: (SubscriptionPlan plan) =>
          bloc.add(PreviewPlanChange(newPlan: plan)),
    );
  }

  static Color _statusColor(SubscriptionStatus status) {
    switch (status) {
      case SubscriptionStatus.active:
      case SubscriptionStatus.trialing:
        return AppColors.success;
      case SubscriptionStatus.pastDue:
        return AppColors.warning;
      case SubscriptionStatus.unpaid:
        return AppColors.error;
      case SubscriptionStatus.canceled:
      case SubscriptionStatus.incomplete:
      case SubscriptionStatus.incompleteExpired:
      case SubscriptionStatus.paused:
      case SubscriptionStatus.unknown:
        return AppColors.textTertiary;
    }
  }
}

class _TrialBanner extends StatelessWidget {
  const _TrialBanner({required this.trialEnd});

  final DateTime trialEnd;

  @override
  Widget build(BuildContext context) {
    return _NoticeCard(
      icon: Icons.card_giftcard,
      color: AppColors.info,
      message: 'You are on a free trial until '
          '${DateFormat.yMMMd().format(trialEnd)}. Billing starts after that.',
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({
    required this.icon,
    required this.color,
    required this.message,
  });

  final IconData icon;
  final Color color;
  final String message;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
