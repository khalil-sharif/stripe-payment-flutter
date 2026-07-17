import 'package:flutter/material.dart';

import '../../core/utils/card_validator.dart';

/// Renders a card brand as a color-coded badge rather than an asset image —
/// no brand artwork ships with this app, and a text badge never goes stale.
class CardBrandIcon extends StatelessWidget {
  const CardBrandIcon({
    super.key,
    required this.brand,
    this.size = 32,
  });

  final CardBrand brand;
  final double size;

  static const double _aspectRatio = 1.586;

  Color get _color {
    switch (brand) {
      case CardBrand.visa:
        return const Color(0xFF1A1F71);
      case CardBrand.mastercard:
        return const Color(0xFFEB001B);
      case CardBrand.amex:
        return const Color(0xFF2E77BC);
      case CardBrand.discover:
        return const Color(0xFFFF6000);
      case CardBrand.dinersClub:
        return const Color(0xFF0079BE);
      case CardBrand.jcb:
        return const Color(0xFF0B4EA2);
      case CardBrand.unionPay:
        return const Color(0xFFE21836);
      case CardBrand.unknown:
        return const Color(0xFF6B7280);
    }
  }

  String get _label {
    switch (brand) {
      case CardBrand.visa:
        return 'VISA';
      case CardBrand.mastercard:
        return 'MC';
      case CardBrand.amex:
        return 'AMEX';
      case CardBrand.discover:
        return 'DISC';
      case CardBrand.dinersClub:
        return 'DINERS';
      case CardBrand.jcb:
        return 'JCB';
      case CardBrand.unionPay:
        return 'UP';
      case CardBrand.unknown:
        return 'CARD';
    }
  }

  @override
  Widget build(BuildContext context) {
    final double width = size;
    final double height = width / _aspectRatio;

    return Container(
      width: width,
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _color,
        borderRadius: BorderRadius.circular(4),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Text(
            _label,
            maxLines: 1,
            style: TextStyle(
              color: Colors.white,
              fontSize: height * 0.36,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
            ),
          ),
        ),
      ),
    );
  }
}
