import 'package:equatable/equatable.dart';

import '../../core/errors/failures.dart';
import '../../core/utils/card_validator.dart';
import '../../core/utils/currency_formatter.dart';

/// Backend response to POST /create-payment-intent.
///
/// The `ephemeralKey` + `customerId` pair is what lets the Payment Sheet show
/// the customer's saved cards. Both are short-lived and scoped to one customer
/// by the backend.
class PaymentIntentResponse extends Equatable {
  const PaymentIntentResponse({
    required this.clientSecret,
    required this.paymentIntentId,
    required this.amount,
    required this.currency,
    this.ephemeralKey,
    this.customerId,
    this.status,
  });

  final String clientSecret;
  final String paymentIntentId;
  final int amount;
  final String currency;
  final String? ephemeralKey;
  final String? customerId;
  final String? status;

  bool get requiresAction => status == 'requires_action';
  bool get isSucceeded => status == 'succeeded';

  factory PaymentIntentResponse.fromJson(Map<String, dynamic> json) {
    final String? clientSecret = json['clientSecret'] as String?;
    final String? id = json['paymentIntentId'] as String?;
    if (clientSecret == null || clientSecret.isEmpty) {
      throw const ParsingFailure(
        message: 'The server did not return a valid payment session.',
      );
    }
    return PaymentIntentResponse(
      clientSecret: clientSecret,
      // Stripe client secrets are `<intent_id>_secret_<random>`; deriving the
      // id keeps us working with backends that omit it.
      paymentIntentId: id ?? clientSecret.split('_secret_').first,
      amount: (json['amount'] as num?)?.toInt() ?? 0,
      currency: (json['currency'] as String?) ?? 'usd',
      ephemeralKey: json['ephemeralKey'] as String?,
      customerId: json['customerId'] as String?,
      status: json['status'] as String?,
    );
  }

  @override
  List<Object?> get props =>
      <Object?>[clientSecret, paymentIntentId, amount, currency, status];
}

/// Backend response to POST /create-setup-intent — used when saving a card
/// without charging it.
class SetupIntentResponse extends Equatable {
  const SetupIntentResponse({
    required this.clientSecret,
    required this.setupIntentId,
    this.customerId,
    this.ephemeralKey,
  });

  final String clientSecret;
  final String setupIntentId;
  final String? customerId;
  final String? ephemeralKey;

  factory SetupIntentResponse.fromJson(Map<String, dynamic> json) {
    final String? clientSecret = json['clientSecret'] as String?;
    if (clientSecret == null || clientSecret.isEmpty) {
      throw const ParsingFailure(
        message: 'The server did not return a valid setup session.',
      );
    }
    return SetupIntentResponse(
      clientSecret: clientSecret,
      setupIntentId:
          (json['setupIntentId'] as String?) ?? clientSecret.split('_secret_').first,
      customerId: json['customerId'] as String?,
      ephemeralKey: json['ephemeralKey'] as String?,
    );
  }

  @override
  List<Object?> get props => <Object?>[clientSecret, setupIntentId];
}

/// A completed payment, shown on the success screen.
class Receipt extends Equatable {
  const Receipt({
    required this.paymentIntentId,
    required this.amount,
    required this.currency,
    required this.createdAt,
    this.orderNumber,
    this.cardBrand,
    this.cardLast4,
    this.receiptUrl,
    this.description,
  });

  final String paymentIntentId;
  final int amount;
  final String currency;
  final DateTime createdAt;
  final String? orderNumber;
  final String? cardBrand;
  final String? cardLast4;
  final String? receiptUrl;
  final String? description;

  String get formattedAmount => CurrencyFormatter.format(amount, currency);

  String get paymentMethodLabel {
    if (cardLast4 == null) return 'Card';
    final CardBrand brand = CardBrand.fromStripe(cardBrand);
    return '${brand.displayName} ····$cardLast4';
  }

  factory Receipt.fromJson(Map<String, dynamic> json) => Receipt(
        paymentIntentId: (json['paymentIntentId'] as String?) ??
            (json['id'] as String?) ??
            '',
        amount: (json['amount'] as num?)?.toInt() ?? 0,
        currency: (json['currency'] as String?) ?? 'usd',
        createdAt: _parseDate(json['createdAt'] ?? json['created']),
        orderNumber: json['orderNumber'] as String?,
        cardBrand: json['cardBrand'] as String?,
        cardLast4: json['cardLast4'] as String? ?? json['last4'] as String?,
        receiptUrl: json['receiptUrl'] as String?,
        description: json['description'] as String?,
      );

  @override
  List<Object?> get props =>
      <Object?>[paymentIntentId, amount, currency, createdAt, orderNumber];
}

/// A validated promo code and the discount it produces.
class Coupon extends Equatable {
  const Coupon({
    required this.code,
    required this.discountAmount,
    required this.currency,
    this.percentOff,
    this.description,
  });

  final String code;

  /// Discount in minor units, already resolved by the backend against the
  /// order subtotal — a percentage coupon arrives here as a concrete amount so
  /// the client never recomputes money.
  final int discountAmount;
  final String currency;
  final double? percentOff;
  final String? description;

  String get formattedDiscount =>
      CurrencyFormatter.format(discountAmount, currency);

  String get label => percentOff != null
      ? '${percentOff!.toStringAsFixed(0)}% off'
      : formattedDiscount;

  factory Coupon.fromJson(Map<String, dynamic> json) => Coupon(
        code: (json['code'] as String?) ?? '',
        discountAmount: (json['discountAmount'] as num?)?.toInt() ?? 0,
        currency: (json['currency'] as String?) ?? 'usd',
        percentOff: (json['percentOff'] as num?)?.toDouble(),
        description: json['description'] as String?,
      );

  @override
  List<Object?> get props =>
      <Object?>[code, discountAmount, currency, percentOff];
}

/// A single line item in the cart.
class CartItem extends Equatable {
  const CartItem({
    required this.id,
    required this.name,
    required this.unitAmount,
    required this.currency,
    this.quantity = 1,
    this.imageUrl,
  });

  final String id;
  final String name;
  final int unitAmount;
  final String currency;
  final int quantity;
  final String? imageUrl;

  int get totalAmount => unitAmount * quantity;

  String get formattedTotal =>
      CurrencyFormatter.format(totalAmount, currency);

  factory CartItem.fromJson(Map<String, dynamic> json) => CartItem(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? '',
        unitAmount: (json['unitAmount'] as num?)?.toInt() ?? 0,
        currency: (json['currency'] as String?) ?? 'usd',
        quantity: (json['quantity'] as num?)?.toInt() ?? 1,
        imageUrl: json['imageUrl'] as String?,
      );

  @override
  List<Object?> get props =>
      <Object?>[id, name, unitAmount, currency, quantity];
}

/// The order totals shown on the checkout screen.
///
/// These figures are for **display only**. The backend recomputes the true
/// charge from the cart and coupon; a client that could set its own total
/// could pay one cent for anything.
class OrderSummary extends Equatable {
  const OrderSummary({
    required this.items,
    required this.currency,
    this.taxAmount = 0,
    this.shippingAmount = 0,
    this.coupon,
  });

  final List<CartItem> items;
  final String currency;
  final int taxAmount;
  final int shippingAmount;
  final Coupon? coupon;

  int get subtotal =>
      items.fold(0, (int sum, CartItem item) => sum + item.totalAmount);

  int get discountAmount => coupon?.discountAmount ?? 0;

  /// Clamped at zero so an over-large coupon can never produce a negative
  /// total, which Stripe would reject.
  int get total =>
      (subtotal - discountAmount + taxAmount + shippingAmount)
          .clamp(0, 1 << 62);

  String get formattedSubtotal =>
      CurrencyFormatter.format(subtotal, currency);
  String get formattedDiscount =>
      '-${CurrencyFormatter.format(discountAmount, currency)}';
  String get formattedTax => CurrencyFormatter.format(taxAmount, currency);
  String get formattedShipping =>
      CurrencyFormatter.format(shippingAmount, currency);
  String get formattedTotal => CurrencyFormatter.format(total, currency);

  OrderSummary copyWith({Coupon? coupon, bool clearCoupon = false}) =>
      OrderSummary(
        items: items,
        currency: currency,
        taxAmount: taxAmount,
        shippingAmount: shippingAmount,
        coupon: clearCoupon ? null : (coupon ?? this.coupon),
      );

  @override
  List<Object?> get props =>
      <Object?>[items, currency, taxAmount, shippingAmount, coupon];
}

DateTime _parseDate(Object? value) {
  if (value is String) {
    return DateTime.tryParse(value)?.toLocal() ?? DateTime.now();
  }
  if (value is num) {
    // Stripe emits Unix seconds; DateTime wants milliseconds.
    return DateTime.fromMillisecondsSinceEpoch(value.toInt() * 1000).toLocal();
  }
  return DateTime.now();
}

/// Shared date parsing for models in other files.
DateTime parseApiDate(Object? value) => _parseDate(value);
