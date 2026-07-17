import 'package:flutter/material.dart';

import '../../../shared/models/subscription_models.dart';
import '../../../shared/theme/app_colors.dart';

/// Bottom sheet for switching plans. Lists everything except the plan the
/// customer is already on, labelled as an upgrade or a downgrade.
class PlanSelectorSheet extends StatelessWidget {
  const PlanSelectorSheet({
    super.key,
    required this.plans,
    required this.currentPlan,
    required this.onSelected,
  });

  final List<SubscriptionPlan> plans;
  final SubscriptionPlan currentPlan;
  final ValueChanged<SubscriptionPlan> onSelected;

  static Future<void> show(
    BuildContext context, {
    required List<SubscriptionPlan> plans,
    required SubscriptionPlan currentPlan,
    required ValueChanged<SubscriptionPlan> onSelected,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) => PlanSelectorSheet(
        plans: plans,
        currentPlan: currentPlan,
        onSelected: onSelected,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<SubscriptionPlan> options = plans
        .where((SubscriptionPlan plan) => plan.priceId != currentPlan.priceId)
        .toList(growable: false);

    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.35,
      maxChildSize: 0.92,
      expand: false,
      builder: (BuildContext context, ScrollController controller) {
        return Container(
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(20),
            ),
          ),
          child: Column(
            children: <Widget>[
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.textTertiary.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Change plan', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Text(
                      'You are currently on ${currentPlan.name}.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: options.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'There are no other plans available right now.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        controller: controller,
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                        itemCount: options.length,
                        separatorBuilder: (BuildContext _, int __) =>
                            const SizedBox(height: 10),
                        itemBuilder: (BuildContext context, int index) =>
                            _PlanOptionTile(
                          plan: options[index],
                          currentPlan: currentPlan,
                          onTap: () {
                            Navigator.of(context).pop();
                            onSelected(options[index]);
                          },
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PlanOptionTile extends StatelessWidget {
  const _PlanOptionTile({
    required this.plan,
    required this.currentPlan,
    required this.onTap,
  });

  final SubscriptionPlan plan;
  final SubscriptionPlan currentPlan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    // Compare on the monthly-equivalent, so a yearly plan is not mislabelled
    // an "upgrade" purely because its sticker price is 12x a monthly one.
    final bool isUpgrade =
        plan.monthlyEquivalentAmount > currentPlan.monthlyEquivalentAmount;
    final bool isSameValue =
        plan.monthlyEquivalentAmount == currentPlan.monthlyEquivalentAmount;

    final Color accent = isSameValue
        ? AppColors.info
        : isUpgrade
            ? AppColors.primary
            : AppColors.success;
    final String label = isSameValue
        ? 'Switch'
        : isUpgrade
            ? 'Upgrade'
            : 'Downgrade';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            plan.name,
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            label,
                            style: TextStyle(
                              color: accent,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      plan.formattedPriceWithInterval,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (plan.interval != BillingInterval.month) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        '${plan.formattedMonthlyEquivalent}/month equivalent',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right,
                color: AppColors.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
