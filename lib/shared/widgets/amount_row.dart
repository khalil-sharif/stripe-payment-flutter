import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// One label/value line in an order summary (subtotal, tax, discount,
/// total, ...).
class AmountRow extends StatelessWidget {
  const AmountRow({
    super.key,
    required this.label,
    required this.value,
    this.isTotal = false,
    this.isDiscount = false,
  });

  final String label;
  final String value;
  final bool isTotal;
  final bool isDiscount;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    final TextStyle? labelStyle = isTotal
        ? theme.textTheme.titleMedium
        : theme.textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary);

    final TextStyle? valueStyle = isTotal
        ? theme.textTheme.titleLarge
        : theme.textTheme.bodyMedium?.copyWith(
            color: isDiscount ? AppColors.success : AppColors.textPrimary,
          );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(label, style: labelStyle),
          Text(value, style: valueStyle),
        ],
      ),
    );
  }
}
