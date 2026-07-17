import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:stripe_payment_flutter/features/payment/widgets/order_summary_card.dart';
import 'package:stripe_payment_flutter/shared/models/payment_models.dart';

void main() {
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

  Future<void> pump(WidgetTester tester, OrderSummary order) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: OrderSummaryCard(order: order)),
      ),
    );
  }

  testWidgets('renders every line item by name', (WidgetTester tester) async {
    await pump(
      tester,
      const OrderSummary(items: <CartItem>[chair, mat], currency: 'usd'),
    );

    expect(find.text('Aeron Chair'), findsOneWidget);
    expect(find.text('Desk Mat'), findsOneWidget);
    expect(find.text('Order summary'), findsOneWidget);
  });

  testWidgets('shows a quantity only for a multi-unit line',
      (WidgetTester tester) async {
    await pump(
      tester,
      const OrderSummary(items: <CartItem>[chair, mat], currency: 'usd'),
    );

    expect(find.text('Qty 2'), findsOneWidget);
    expect(find.text('Qty 1'), findsNothing);
  });

  testWidgets('renders each line total and the order total',
      (WidgetTester tester) async {
    await pump(
      tester,
      const OrderSummary(items: <CartItem>[chair, mat], currency: 'usd'),
    );

    expect(find.text(r'$125.00'), findsOneWidget); // chair line
    expect(find.text(r'$50.00'), findsOneWidget); // mat line, 2 x $25
    expect(find.text('Total'), findsOneWidget);
    expect(find.text(r'$175.00'), findsNWidgets(2)); // subtotal and total
  });

  testWidgets('hides the discount, tax and shipping rows when they are zero',
      (WidgetTester tester) async {
    await pump(
      tester,
      const OrderSummary(items: <CartItem>[chair], currency: 'usd'),
    );

    expect(find.text('Subtotal'), findsOneWidget);
    expect(find.text('Total'), findsOneWidget);
    expect(find.textContaining('Discount'), findsNothing);
    expect(find.text('Tax'), findsNothing);
    expect(find.text('Shipping'), findsNothing);
  });

  testWidgets('shows the tax and shipping rows once they are non-zero',
      (WidgetTester tester) async {
    await pump(
      tester,
      const OrderSummary(
        items: <CartItem>[chair],
        currency: 'usd',
        taxAmount: 1000,
        shippingAmount: 500,
      ),
    );

    expect(find.text('Tax'), findsOneWidget);
    expect(find.text(r'$10.00'), findsOneWidget);
    expect(find.text('Shipping'), findsOneWidget);
    expect(find.text(r'$5.00'), findsOneWidget);
    expect(find.text(r'$140.00'), findsOneWidget); // total
  });

  testWidgets('names the coupon on the discount row and signs the amount',
      (WidgetTester tester) async {
    await pump(
      tester,
      const OrderSummary(
        items: <CartItem>[chair],
        currency: 'usd',
        coupon: coupon,
      ),
    );

    expect(find.text('Discount (SAVE20)'), findsOneWidget);
    expect(find.text(r'-$25.00'), findsOneWidget);
    expect(find.text(r'$100.00'), findsOneWidget); // total after the discount
  });

  testWidgets('renders a zero-decimal currency without cents',
      (WidgetTester tester) async {
    await pump(
      tester,
      const OrderSummary(
        items: <CartItem>[
          CartItem(
            id: 'item_jp',
            name: 'Kotatsu',
            unitAmount: 12000,
            currency: 'jpy',
          ),
        ],
        currency: 'jpy',
      ),
    );

    expect(find.text('¥12,000'), findsNWidgets(3)); // line, subtotal, total
  });
}
