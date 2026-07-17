import 'package:flutter/material.dart';

import '../../../shared/models/payment_models.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/widgets/amount_row.dart';

/// The cart line items plus the resolved totals.
class OrderSummaryCard extends StatelessWidget {
  const OrderSummaryCard({super.key, required this.order});

  final OrderSummary order;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text('Order summary', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            for (final CartItem item in order.items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(item.name, style: theme.textTheme.bodyMedium),
                          if (item.quantity > 1)
                            Text(
                              'Qty ${item.quantity}',
                              style: theme.textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(item.formattedTotal, style: theme.textTheme.bodyMedium),
                  ],
                ),
              ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(),
            ),
            AmountRow(label: 'Subtotal', value: order.formattedSubtotal),
            if (order.discountAmount > 0)
              AmountRow(
                label: order.coupon != null
                    ? 'Discount (${order.coupon!.code})'
                    : 'Discount',
                value: order.formattedDiscount,
                isDiscount: true,
              ),
            if (order.taxAmount > 0)
              AmountRow(label: 'Tax', value: order.formattedTax),
            if (order.shippingAmount > 0)
              AmountRow(label: 'Shipping', value: order.formattedShipping),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Divider(color: AppColors.border),
            ),
            AmountRow(
              label: 'Total',
              value: order.formattedTotal,
              isTotal: true,
            ),
          ],
        ),
      ),
    );
  }
}
