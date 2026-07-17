import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../shared/models/transaction_models.dart';
import '../../../shared/theme/app_colors.dart';
import 'status_indicator.dart';

class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.transaction,
    required this.onTap,
  });

  final Transaction transaction;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color statusColor =
        TransactionStatusBadge.colorFor(transaction.status);

    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: statusColor.withValues(alpha: 0.12),
          shape: BoxShape.circle,
        ),
        child: Icon(
          TransactionStatusBadge.iconFor(transaction.status),
          size: 20,
          color: statusColor,
        ),
      ),
      title: Text(
        transaction.description ?? 'Payment',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.titleSmall,
      ),
      subtitle: Text(
        '${transaction.paymentMethodLabel} · '
        '${DateFormat.jm().format(transaction.createdAt)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodySmall?.copyWith(
          color: AppColors.textSecondary,
        ),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          // The struck-through figure is the original charge, never the amount
          // the customer is out — the net (0 here) is spelled out beneath it.
          Text(
            transaction.formattedAmount,
            style: theme.textTheme.titleSmall?.copyWith(
              decoration: transaction.isFullyRefunded
                  ? TextDecoration.lineThrough
                  : null,
              color: transaction.isFullyRefunded
                  ? AppColors.textTertiary
                  : AppColors.textPrimary,
            ),
          ),
          if (transaction.isFullyRefunded)
            Text(
              transaction.formattedNetAmount,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          if (transaction.status != TransactionStatus.succeeded) ...<Widget>[
            const SizedBox(height: 4),
            TransactionStatusBadge(status: transaction.status),
          ],
        ],
      ),
    );
  }
}
