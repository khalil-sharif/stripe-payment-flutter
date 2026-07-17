import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:stripe_payment_flutter/shared/models/payment_models.dart';

void main() {
  // The `formatted*` getters route through Intl.getCurrentLocale(); pinning the
  // default keeps the expected strings independent of the host machine.
  setUpAll(() => Intl.defaultLocale = 'en_US');

  const CartItem chair = CartItem(
    id: 'item_chair',
    name: 'Aeron Chair',
    unitAmount: 12500,
    currency: 'usd',
  );
  const CartItem mat = CartItem(
    id: 'item_mat',
    name: 'Desk Mat',
    unitAmount: 2500,
    currency: 'usd',
    quantity: 2,
  );
  const Coupon coupon = Coupon(
    code: 'SAVE20',
    discountAmount: 2500,
    currency: 'usd',
    percentOff: 20,
  );

  group('CartItem', () {
    test('totalAmount is the unit price for a single unit', () {
      expect(chair.totalAmount, 12500);
    });

    test('totalAmount multiplies the unit price by the quantity', () {
      expect(mat.totalAmount, 5000);
    });

    test('formattedTotal renders the line total, not the unit price', () {
      expect(mat.formattedTotal, r'$50.00');
    });

    test('fromJson defaults a missing quantity to 1', () {
      final CartItem item = CartItem.fromJson(<String, dynamic>{
        'id': 'item_x',
        'name': 'Thing',
        'unitAmount': 999,
        'currency': 'usd',
      });
      expect(item.quantity, 1);
      expect(item.totalAmount, 999);
    });
  });

  group('OrderSummary subtotal', () {
    test('sums a single line item', () {
      const OrderSummary order =
          OrderSummary(items: <CartItem>[chair], currency: 'usd');
      expect(order.subtotal, 12500);
    });

    test('sums line totals across quantities', () {
      const OrderSummary order =
          OrderSummary(items: <CartItem>[chair, mat], currency: 'usd');
      expect(order.subtotal, 17500);
    });

    test('is zero for an empty cart', () {
      const OrderSummary order =
          OrderSummary(items: <CartItem>[], currency: 'usd');
      expect(order.subtotal, 0);
      expect(order.total, 0);
    });
  });

  group('OrderSummary total', () {
    test('is the subtotal when there is nothing to add or subtract', () {
      const OrderSummary order =
          OrderSummary(items: <CartItem>[chair], currency: 'usd');
      expect(order.total, 12500);
      expect(order.discountAmount, 0);
    });

    test('is subtotal - discount + tax + shipping', () {
      const OrderSummary order = OrderSummary(
        items: <CartItem>[chair, mat],
        currency: 'usd',
        taxAmount: 1400,
        shippingAmount: 900,
        coupon: coupon,
      );
      // 17500 - 2500 + 1400 + 900
      expect(order.total, 17300);
    });

    test('adds tax and shipping without a coupon', () {
      const OrderSummary order = OrderSummary(
        items: <CartItem>[chair],
        currency: 'usd',
        taxAmount: 1000,
        shippingAmount: 500,
      );
      expect(order.total, 14000);
    });

    test('clamps to zero when the coupon is larger than the order', () {
      // A negative amount would be rejected by Stripe outright.
      const OrderSummary order = OrderSummary(
        items: <CartItem>[mat],
        currency: 'usd',
        coupon: Coupon(
          code: 'HUGE',
          discountAmount: 999999,
          currency: 'usd',
        ),
      );
      expect(order.total, 0);
    });

    test('discountAmount reads through to the coupon', () {
      const OrderSummary order = OrderSummary(
        items: <CartItem>[chair],
        currency: 'usd',
        coupon: coupon,
      );
      expect(order.discountAmount, 2500);
    });
  });

  group('OrderSummary copyWith', () {
    const OrderSummary base = OrderSummary(
      items: <CartItem>[chair],
      currency: 'usd',
      taxAmount: 1000,
      shippingAmount: 500,
    );

    test('attaches a coupon and keeps every other field', () {
      final OrderSummary discounted = base.copyWith(coupon: coupon);
      expect(discounted.coupon, coupon);
      expect(discounted.items, base.items);
      expect(discounted.currency, 'usd');
      expect(discounted.taxAmount, 1000);
      expect(discounted.shippingAmount, 500);
      expect(discounted.total, 12500 - 2500 + 1000 + 500);
    });

    test('keeps the existing coupon when none is passed', () {
      final OrderSummary discounted = base.copyWith(coupon: coupon);
      expect(discounted.copyWith().coupon, coupon);
    });

    test('clearCoupon removes the coupon and restores the full total', () {
      final OrderSummary discounted = base.copyWith(coupon: coupon);
      final OrderSummary cleared = discounted.copyWith(clearCoupon: true);
      expect(cleared.coupon, isNull);
      expect(cleared.discountAmount, 0);
      expect(cleared.total, base.total);
    });

    test('clearCoupon wins over a coupon passed in the same call', () {
      final OrderSummary cleared =
          base.copyWith(coupon: coupon, clearCoupon: true);
      expect(cleared.coupon, isNull);
    });
  });

  group('OrderSummary formatted strings', () {
    const OrderSummary order = OrderSummary(
      items: <CartItem>[chair, mat],
      currency: 'usd',
      taxAmount: 1400,
      shippingAmount: 900,
      coupon: coupon,
    );

    test('renders each line of the summary', () {
      expect(order.formattedSubtotal, r'$175.00');
      expect(order.formattedTax, r'$14.00');
      expect(order.formattedShipping, r'$9.00');
      expect(order.formattedTotal, r'$173.00');
    });

    test('renders the discount with a leading minus sign', () {
      expect(order.formattedDiscount, r'-$25.00');
    });
  });

  group('Coupon', () {
    test('fromJson reads a percentage coupon', () {
      final Coupon parsed = Coupon.fromJson(<String, dynamic>{
        'code': 'SAVE20',
        'discountAmount': 2500,
        'currency': 'usd',
        'percentOff': 20,
        'description': '20% off your first order',
      });
      expect(parsed.code, 'SAVE20');
      expect(parsed.discountAmount, 2500);
      expect(parsed.currency, 'usd');
      expect(parsed.percentOff, 20.0);
      expect(parsed.description, '20% off your first order');
    });

    test('fromJson defaults a missing currency to usd and amount to 0', () {
      final Coupon parsed =
          Coupon.fromJson(<String, dynamic>{'code': 'FREESHIP'});
      expect(parsed.currency, 'usd');
      expect(parsed.discountAmount, 0);
      expect(parsed.percentOff, isNull);
    });

    test('label prefers the percentage when there is one', () {
      expect(coupon.label, '20% off');
    });

    test('label falls back to the resolved amount for a fixed coupon', () {
      const Coupon fixed = Coupon(
        code: 'TENOFF',
        discountAmount: 1000,
        currency: 'usd',
      );
      expect(fixed.label, r'$10.00');
      expect(fixed.formattedDiscount, r'$10.00');
    });
  });
}
