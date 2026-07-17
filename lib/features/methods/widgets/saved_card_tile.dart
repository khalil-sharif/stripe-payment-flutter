import 'package:flutter/material.dart';

import '../../../shared/models/transaction_models.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/widgets/card_brand_icon.dart';
import '../../../shared/widgets/status_badge.dart';

enum _CardAction { setDefault, remove }

/// One saved card: brand, label, expiry, status badges and an overflow menu.
class SavedCardTile extends StatelessWidget {
  const SavedCardTile({
    super.key,
    required this.method,
    required this.onSetDefault,
    required this.onRemove,
  });

  final SavedPaymentMethod method;
  final VoidCallback onSetDefault;
  final VoidCallback onRemove;

  Future<void> _confirmRemove(BuildContext context) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Remove card?'),
        content: Text(
          '${method.displayLabel} will be removed from your account. '
          'Any subscription billed to it will need a new card.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed ?? false) onRemove();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    // An expired card can never be made the default: the backend would accept
    // it and every renewal afterwards would decline.
    final bool canSetDefault = !method.isDefault && !method.isExpired;

    final List<Widget> badges = <Widget>[
      if (method.isDefault)
        const StatusBadge(label: 'Default', color: AppColors.primary),
      if (method.isExpired)
        const StatusBadge(label: 'Expired', color: AppColors.error),
      if (method.isExpiringSoon)
        const StatusBadge(label: 'Expires soon', color: AppColors.warning),
    ];

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: <Widget>[
            CardBrandIcon(brand: method.brand, size: 40),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    method.displayLabel,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Expires ${method.formattedExpiry}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: method.isExpired
                          ? AppColors.error
                          : AppColors.textSecondary,
                    ),
                  ),
                  if (badges.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    Wrap(spacing: 6, runSpacing: 6, children: badges),
                  ],
                ],
              ),
            ),
            PopupMenuButton<_CardAction>(
              icon: const Icon(Icons.more_vert),
              onSelected: (_CardAction action) {
                switch (action) {
                  case _CardAction.setDefault:
                    onSetDefault();
                  case _CardAction.remove:
                    _confirmRemove(context);
                }
              },
              itemBuilder: (BuildContext context) =>
                  <PopupMenuEntry<_CardAction>>[
                if (canSetDefault)
                  const PopupMenuItem<_CardAction>(
                    value: _CardAction.setDefault,
                    child: Text('Set as default'),
                  ),
                const PopupMenuItem<_CardAction>(
                  value: _CardAction.remove,
                  child: Text(
                    'Remove',
                    style: TextStyle(color: AppColors.error),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
