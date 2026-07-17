import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../shared/models/payment_models.dart';
import '../../../shared/theme/app_colors.dart';

/// Collapsed promo entry that expands into a text field, and collapses back
/// into a chip once a coupon is applied.
class PromoCodeField extends StatefulWidget {
  const PromoCodeField({
    super.key,
    required this.coupon,
    required this.onApply,
    required this.onRemove,
    this.isLoading = false,
  });

  final Coupon? coupon;
  final ValueChanged<String> onApply;
  final VoidCallback onRemove;
  final bool isLoading;

  @override
  State<PromoCodeField> createState() => _PromoCodeFieldState();
}

class _PromoCodeFieldState extends State<PromoCodeField> {
  final TextEditingController _controller = TextEditingController();
  bool _expanded = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final String code = _controller.text.trim();
    if (code.isEmpty) return;
    widget.onApply(code);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Coupon? coupon = widget.coupon;

    if (coupon != null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.only(left: 12, top: 6, bottom: 6, right: 4),
          decoration: BoxDecoration(
            color: AppColors.success.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.local_offer_rounded,
                size: 16,
                color: AppColors.success,
              ),
              const SizedBox(width: 8),
              Text(
                '${coupon.code} · ${coupon.label}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.success,
                  fontWeight: FontWeight.w600,
                ),
              ),
              IconButton(
                onPressed: widget.isLoading ? null : widget.onRemove,
                icon: const Icon(Icons.close_rounded, size: 16),
                color: AppColors.success,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
                tooltip: 'Remove promo code',
              ),
            ],
          ),
        ),
      );
    }

    if (!_expanded) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => setState(() => _expanded = true),
          icon: const Icon(Icons.local_offer_outlined, size: 18),
          label: const Text('Have a promo code?'),
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: TextField(
            controller: _controller,
            autofocus: true,
            enabled: !widget.isLoading,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            inputFormatters: <TextInputFormatter>[_UpperCaseFormatter()],
            decoration: const InputDecoration(hintText: 'Promo code'),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          height: 52,
          child: TextButton(
            onPressed: widget.isLoading ? null : _submit,
            child: const Text('Apply'),
          ),
        ),
      ],
    );
  }
}

/// Promo codes are case-insensitive server side but users expect to see them
/// the way they are printed.
class _UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) =>
      newValue.copyWith(text: newValue.text.toUpperCase());
}
