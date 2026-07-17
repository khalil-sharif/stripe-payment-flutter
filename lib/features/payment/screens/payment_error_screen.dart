import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/failures.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/error_view.dart';

class PaymentErrorScreen extends StatelessWidget {
  const PaymentErrorScreen({super.key, required this.failure, this.onRetry});

  final Failure failure;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Payment failed')),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: ErrorView(
                title: 'Payment failed',
                message: failure.message,
                icon: Icons.credit_card_off_outlined,
                // A non-retryable failure (lost card, amount out of range)
                // cannot succeed on a second identical attempt, so no retry.
                onRetry: failure.isRetryable ? onRetry : null,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: AppButton(
                label: 'Back to Home',
                isPrimary: false,
                onPressed: () => context.go('/'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
