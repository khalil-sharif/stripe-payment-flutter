import 'package:flutter/material.dart';

import '../../../shared/models/subscription_models.dart';
import '../../../shared/theme/app_colors.dart';

/// Side-by-side feature matrix: one row per feature across every plan.
class PlanComparisonTable extends StatelessWidget {
  const PlanComparisonTable({super.key, required this.plans});

  final List<SubscriptionPlan> plans;

  static const double _featureColumnWidth = 180;
  static const double _planColumnWidth = 120;

  @override
  Widget build(BuildContext context) {
    if (plans.isEmpty) return const SizedBox.shrink();

    final ThemeData theme = Theme.of(context);
    final List<String> features = _unionOfFeatures();
    if (features.isEmpty) return const SizedBox.shrink();

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      // Three or more plan columns overflow a phone, so the whole matrix
      // scrolls sideways instead of squeezing the labels.
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _buildHeader(theme),
            ...features.asMap().entries.map(
                  (MapEntry<int, String> entry) => _buildRow(
                    theme,
                    entry.value,
                    isStriped: entry.key.isOdd,
                  ),
                ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(ThemeData theme) {
    return Container(
      color: AppColors.surfaceVariant,
      child: Row(
        children: <Widget>[
          SizedBox(
            width: _featureColumnWidth,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
              child: Text(
                'Features',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ),
          ...plans.map(
            (SubscriptionPlan plan) => SizedBox(
              width: _planColumnWidth,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 12,
                ),
                child: Column(
                  children: <Widget>[
                    Text(
                      plan.name,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: plan.isPopular
                            ? AppColors.primary
                            : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      plan.formattedPriceWithInterval,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(ThemeData theme, String feature, {required bool isStriped}) {
    return Container(
      decoration: BoxDecoration(
        color: isStriped
            ? AppColors.surfaceVariant.withValues(alpha: 0.4)
            : Colors.transparent,
        border: const Border(top: BorderSide(color: AppColors.border)),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(
              width: _featureColumnWidth,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                child: Text(feature, style: theme.textTheme.bodySmall),
              ),
            ),
            ...plans.map(
              (SubscriptionPlan plan) => SizedBox(
                width: _planColumnWidth,
                child: Center(
                  child: plan.features.contains(feature)
                      ? const Icon(
                          Icons.check,
                          size: 18,
                          color: AppColors.success,
                        )
                      : const Icon(
                          Icons.remove,
                          size: 18,
                          color: AppColors.textTertiary,
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Preserves first-seen order so the richest plan's ordering drives the
  /// rows, rather than sorting alphabetically.
  List<String> _unionOfFeatures() {
    final List<String> ordered = <String>[];
    final Set<String> seen = <String>{};
    for (final SubscriptionPlan plan in plans) {
      for (final String feature in plan.features) {
        if (seen.add(feature)) ordered.add(feature);
      }
    }
    return ordered;
  }
}
