import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/card_validator.dart';
import '../../../shared/models/transaction_models.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/widgets/amount_row.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/card_brand_icon.dart';
import '../widgets/status_indicator.dart';

class TransactionDetailScreen extends StatelessWidget {
  const TransactionDetailScreen({super.key, required this.transaction});

  final Transaction transaction;

  Future<void> _copy(BuildContext context, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!context.mounted) return;
    AppSnackbar.showSuccess(context, 'Copied');
  }

  /// url_launcher is not a dependency of this project, so there is no way to
  /// hand the receipt URL to the browser from here. Copying it is the honest
  /// fallback: the user can paste it themselves.
  Future<void> _openReceipt(BuildContext context) async {
    final String? receiptUrl = transaction.receiptUrl;
    if (receiptUrl == null) return;

    final Uri uri = Uri.parse(receiptUrl);
    await Clipboard.setData(ClipboardData(text: uri.toString()));
    if (!context.mounted) return;
    AppSnackbar.showInfo(
      context,
      'Receipt link copied — paste it into your browser to view it.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DateTime createdAt = transaction.createdAt.toLocal();

    return Scaffold(
      appBar: AppBar(title: const Text('Transaction')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: <Widget>[
          _ReceiptCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Column(
                    children: <Widget>[
                      Text(
                        transaction.formattedAmount,
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TransactionStatusBadge(status: transaction.status),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const Divider(height: 1),
                const SizedBox(height: 12),
                _DetailRow(
                  label: 'Description',
                  value: transaction.description ?? 'Payment',
                ),
                _DetailRow(
                  label: 'Date',
                  value: '${DateFormat.yMMMMd().format(createdAt)} · '
                      '${DateFormat.jm().format(createdAt)}',
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        'Payment method',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          CardBrandIcon(
                            brand: CardBrand.fromStripe(transaction.cardBrand),
                            size: 28,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            transaction.paymentMethodLabel,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        'Transaction ID',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      Flexible(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                transaction.id,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontFamily: 'monospace',
                                  fontFamilyFallback: const <String>[
                                    'Courier',
                                  ],
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Copy transaction ID',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.copy_rounded, size: 18),
                              onPressed: () => _copy(context, transaction.id),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (transaction.hasRefund) ...<Widget>[
            const SizedBox(height: 16),
            _ReceiptCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.undo_rounded,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        // A refund smaller than the charge is a partial one;
                        // calling it "Refunded" would tell the customer they
                        // got all their money back.
                        transaction.isFullyRefunded
                            ? 'Refunded'
                            : 'Partially refunded',
                        style: theme.textTheme.titleSmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  AmountRow(
                    label: 'Original amount',
                    value: transaction.formattedAmount,
                  ),
                  AmountRow(
                    label: 'Refunded',
                    value: '-${transaction.formattedRefundedAmount}',
                    isDiscount: true,
                  ),
                  const Divider(height: 20),
                  AmountRow(
                    label: 'Net charged',
                    value: transaction.formattedNetAmount,
                    isTotal: true,
                  ),
                ],
              ),
            ),
          ],
          if (transaction.status == TransactionStatus.failed &&
              transaction.failureMessage != null) ...<Widget>[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.error.withValues(alpha: 0.24),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Icon(
                    Icons.error_outline,
                    size: 20,
                    color: AppColors.error,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Payment failed',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: AppColors.error,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          transaction.failureMessage!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (transaction.receiptUrl != null) ...<Widget>[
            const SizedBox(height: 24),
            AppButton(
              label: 'View receipt',
              icon: Icons.receipt_long_outlined,
              isPrimary: false,
              onPressed: () => _openReceipt(context),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReceiptCard extends StatelessWidget {
  const _ReceiptCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: 16),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}
