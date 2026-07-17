import 'package:flutter/material.dart';

import '../../../shared/models/transaction_models.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/widgets/status_badge.dart';

/// The single source of truth for how a [TransactionStatus] looks: the badge
/// here and the tile's leading icon both read from [colorFor] / [iconFor].
class TransactionStatusBadge extends StatelessWidget {
  const TransactionStatusBadge({super.key, required this.status});

  final TransactionStatus status;

  static Color colorFor(TransactionStatus status) {
    switch (status) {
      case TransactionStatus.succeeded:
        return AppColors.success;
      case TransactionStatus.pending:
      case TransactionStatus.processing:
        return AppColors.warning;
      case TransactionStatus.failed:
        return AppColors.error;
      case TransactionStatus.refunded:
      case TransactionStatus.partiallyRefunded:
        return const Color(0xFF546E7A);
      case TransactionStatus.canceled:
      case TransactionStatus.unknown:
        return AppColors.textTertiary;
    }
  }

  static IconData iconFor(TransactionStatus status) {
    switch (status) {
      case TransactionStatus.succeeded:
        return Icons.check_rounded;
      case TransactionStatus.pending:
      case TransactionStatus.processing:
        return Icons.schedule_rounded;
      case TransactionStatus.failed:
        return Icons.close_rounded;
      case TransactionStatus.refunded:
      case TransactionStatus.partiallyRefunded:
        return Icons.undo_rounded;
      case TransactionStatus.canceled:
      case TransactionStatus.unknown:
        return Icons.remove_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return StatusBadge(
      label: status.displayName,
      color: colorFor(status),
    );
  }
}
