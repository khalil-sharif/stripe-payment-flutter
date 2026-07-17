import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../shared/models/subscription_models.dart';
import '../../../shared/theme/app_colors.dart';

/// Confirmation step for cancelling. Spells out what the customer keeps, so
/// "cancel" is never mistaken for "lose access now".
class CancelSubscriptionDialog extends StatelessWidget {
  const CancelSubscriptionDialog({super.key, required this.subscription});

  final ActiveSubscription subscription;

  /// Resolves to true only when the customer confirms; a dismissed dialog
  /// resolves to null.
  static Future<bool?> show(
    BuildContext context,
    ActiveSubscription subscription,
  ) {
    return showDialog<bool>(
      context: context,
      builder: (BuildContext context) =>
          CancelSubscriptionDialog(subscription: subscription),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String endDate =
        DateFormat.yMMMd().format(subscription.currentPeriodEnd);

    return AlertDialog(
      title: const Text('Cancel subscription?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'You will keep full access to ${subscription.plan.name} until '
            '$endDate.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          Text(
            'You will not be charged again, and your subscription will not '
            'renew after that date.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(foregroundColor: AppColors.error),
          child: const Text('Cancel subscription'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Keep subscription'),
        ),
      ],
    );
  }
}
