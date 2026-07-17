import 'package:flutter/material.dart';

import '../../core/errors/failures.dart';
import '../theme/app_colors.dart';

/// Single entry point for transient user-facing messages. Keeping this here
/// stops individual screens from hand-rolling `SnackBar`s and forgetting to
/// clear the previous one first.
class AppSnackbar {
  const AppSnackbar._();

  static void showFailure(
    BuildContext context,
    Failure failure, {
    VoidCallback? onRetry,
  }) {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: AppColors.error,
        content: Text(
          // failure.code is a machine-readable string for logs, not for
          // display, so it never appears here.
          failure.message,
          style: const TextStyle(color: Colors.white),
        ),
        action: failure.isRetryable && onRetry != null
            ? SnackBarAction(
                label: 'Retry',
                textColor: Colors.white,
                onPressed: onRetry,
              )
            : null,
      ),
    );
  }

  static void showSuccess(BuildContext context, String message) {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: AppColors.success,
        content: Text(message, style: const TextStyle(color: Colors.white)),
      ),
    );
  }

  static void showInfo(BuildContext context, String message) {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: AppColors.info,
        content: Text(message, style: const TextStyle(color: Colors.white)),
      ),
    );
  }
}
