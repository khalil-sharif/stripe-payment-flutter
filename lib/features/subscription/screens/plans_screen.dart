import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/utils/currency_formatter.dart';
import '../../../di/service_locator.dart';
import '../../../shared/models/subscription_models.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_overlay.dart';
import '../bloc/subscription_bloc.dart';
import '../bloc/subscription_event.dart';
import '../bloc/subscription_state.dart';
import '../widgets/plan_card.dart';
import 'manage_subscription_screen.dart';

/// Route-level entry point: owns the bloc and kicks off the initial load.
class PlansPage extends StatelessWidget {
  const PlansPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<SubscriptionBloc>(
      create: (_) => sl<SubscriptionBloc>()..add(const LoadPlans()),
      child: const PlansScreen(),
    );
  }
}

/// Expects an ancestor [BlocProvider] of [SubscriptionBloc].
class PlansScreen extends StatelessWidget {
  const PlansScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Choose a plan')),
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
          }
        },
        builder: (BuildContext context, SubscriptionState state) {
          if (state is SubscriptionInitial || state is SubscriptionLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is SubscriptionError && state.previous == null) {
            return ErrorView(
              message: state.failure.message,
              title: 'Could not load plans',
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

          if (data.plans.isEmpty) {
            return const EmptyView(
              icon: Icons.workspace_premium_outlined,
              title: 'No plans available',
              subtitle: 'There are no subscription plans to show right now.',
            );
          }

          return LoadingOverlay(
            isLoading: data.isMutating,
            message: 'Setting up your subscription…',
            child: _PlansView(data: data),
          );
        },
      ),
    );
  }
}

/// The plan list is a [SubscriptionLoaded] projection plus one piece of local
/// UI state — which billing interval the toggle is showing.
class _PlansView extends StatefulWidget {
  const _PlansView({required this.data});

  final SubscriptionLoaded data;

  @override
  State<_PlansView> createState() => _PlansViewState();
}

class _PlansViewState extends State<_PlansView> {
  BillingInterval _interval = BillingInterval.month;

  @override
  Widget build(BuildContext context) {
    final SubscriptionLoaded data = widget.data;
    final ActiveSubscription? active = data.activeSubscription;

    final List<SubscriptionPlan> visible = data.plans
        .where((SubscriptionPlan plan) => plan.interval == _interval)
        .toList(growable: false);
    // Fall back to the whole catalogue when the backend only offers intervals
    // the toggle does not cover (weekly/daily plans).
    final List<SubscriptionPlan> plans = visible.isEmpty ? data.plans : visible;

    final SubscriptionPlan? selected = data.selectedPlan;
    final String? savings = _yearlySavingsLabel(data.plans);

    return Column(
      children: <Widget>[
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: <Widget>[
              if (active != null) ...<Widget>[
                _ManageBanner(subscription: active),
                const SizedBox(height: 16),
              ],
              _IntervalToggle(
                interval: _interval,
                onChanged: (BillingInterval value) =>
                    setState(() => _interval = value),
              ),
              if (savings != null) ...<Widget>[
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    savings,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.success,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              ...plans.map(
                (SubscriptionPlan plan) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: PlanCard(
                    plan: plan,
                    isSelected: selected?.priceId == plan.priceId,
                    isCurrentPlan: active?.plan.priceId == plan.priceId,
                    onTap: () => context
                        .read<SubscriptionBloc>()
                        .add(SelectPlan(plan: plan)),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (selected != null)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: _buildCta(context, data, selected),
            ),
          ),
      ],
    );
  }

  Widget _buildCta(
    BuildContext context,
    SubscriptionLoaded data,
    SubscriptionPlan selected,
  ) {
    final ActiveSubscription? active = data.activeSubscription;

    if (active?.plan.priceId == selected.priceId) {
      return const AppButton(label: 'Your current plan', onPressed: null);
    }

    // With a subscription already running, switching plans is a proration
    // decision — it belongs on the manage screen, not behind a one-tap button.
    if (active != null) {
      return AppButton(
        label: 'Switch to ${selected.name}',
        isLoading: data.isMutating,
        onPressed: () => _openManageScreen(context),
      );
    }

    return AppButton(
      label: selected.hasTrial
          ? 'Start ${selected.trialDays}-day free trial'
          : 'Subscribe for ${selected.formattedPriceWithInterval}',
      isLoading: data.isMutating,
      onPressed: () =>
          context.read<SubscriptionBloc>().add(Subscribe(plan: selected)),
    );
  }

  /// Cheapest yearly plan vs the cheapest monthly one, compared per month.
  String? _yearlySavingsLabel(List<SubscriptionPlan> plans) {
    if (_interval != BillingInterval.year) return null;

    final List<SubscriptionPlan> yearly = plans
        .where((SubscriptionPlan p) => p.interval == BillingInterval.year)
        .toList(growable: false);
    final List<SubscriptionPlan> monthly = plans
        .where((SubscriptionPlan p) => p.interval == BillingInterval.month)
        .toList(growable: false);
    if (yearly.isEmpty || monthly.isEmpty) return null;

    final int bestYearly = yearly
        .map((SubscriptionPlan p) => p.monthlyEquivalentAmount)
        .reduce((int a, int b) => a < b ? a : b);
    final int bestMonthly = monthly
        .map((SubscriptionPlan p) => p.monthlyEquivalentAmount)
        .reduce((int a, int b) => a < b ? a : b);
    if (bestYearly >= bestMonthly || bestMonthly == 0) return null;

    final int savedPerMonth = bestMonthly - bestYearly;
    final int percent = ((savedPerMonth / bestMonthly) * 100).round();
    final String amount =
        CurrencyFormatter.format(savedPerMonth * 12, yearly.first.currency);
    return 'Save $percent% — $amount a year vs monthly billing';
  }
}

void _openManageScreen(BuildContext context) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => BlocProvider<SubscriptionBloc>.value(
        value: context.read<SubscriptionBloc>(),
        child: const ManageSubscriptionScreen(),
      ),
    ),
  );
}

class _IntervalToggle extends StatelessWidget {
  const _IntervalToggle({required this.interval, required this.onChanged});

  final BillingInterval interval;
  final ValueChanged<BillingInterval> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<BillingInterval>(
      segments: const <ButtonSegment<BillingInterval>>[
        ButtonSegment<BillingInterval>(
          value: BillingInterval.month,
          label: Text('Monthly'),
        ),
        ButtonSegment<BillingInterval>(
          value: BillingInterval.year,
          label: Text('Yearly'),
        ),
      ],
      selected: <BillingInterval>{interval},
      showSelectedIcon: false,
      onSelectionChanged: (Set<BillingInterval> selection) =>
          onChanged(selection.first),
    );
  }
}

class _ManageBanner extends StatelessWidget {
  const _ManageBanner({required this.subscription});

  final ActiveSubscription subscription;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Material(
      color: AppColors.primary.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openManageScreen(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: <Widget>[
              const Icon(
                Icons.workspace_premium,
                color: AppColors.primary,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'You are on ${subscription.plan.name}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                'Manage',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Icon(
                Icons.chevron_right,
                size: 18,
                color: AppColors.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Both subscription screens render from the last known [SubscriptionLoaded],
/// including the copy carried by success and error states.
SubscriptionLoaded? subscriptionDataOf(SubscriptionState state) {
  if (state is SubscriptionLoaded) return state;
  if (state is SubscriptionActionSuccess) return state.data;
  if (state is SubscriptionError) return state.previous;
  return null;
}
