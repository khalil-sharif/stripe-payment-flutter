import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:stripe_payment_flutter/features/history/widgets/transaction_tile.dart';
import 'package:stripe_payment_flutter/shared/models/transaction_models.dart';

void main() {
  setUpAll(() => Intl.defaultLocale = 'en_US');

  Transaction transaction({
    TransactionStatus status = TransactionStatus.succeeded,
    int amount = 4999,
    int refundedAmount = 0,
    String? description = 'Aeron Chair',
    String? last4 = '4242',
  }) =>
      Transaction(
        id: 'tx_1',
        amount: amount,
        currency: 'usd',
        status: status,
        createdAt: DateTime(2024, 3, 14, 10, 30),
        description: description,
        cardBrand: 'visa',
        cardLast4: last4,
        refundedAmount: refundedAmount,
      );

  late int taps;

  setUp(() => taps = 0);

  Future<void> pump(WidgetTester tester, Transaction value) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TransactionTile(
            transaction: value,
            onTap: () => taps++,
          ),
        ),
      ),
    );
  }

  /// The style the framework actually resolved for [text].
  TextStyle styleOf(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style!;

  testWidgets('renders the description, the amount and the card used',
      (WidgetTester tester) async {
    await pump(tester, transaction());

    expect(find.text('Aeron Chair'), findsOneWidget);
    expect(find.text(r'$49.99'), findsOneWidget);
    expect(find.textContaining('Visa ····4242'), findsOneWidget);
  });

  testWidgets('falls back to a generic title when there is no description',
      (WidgetTester tester) async {
    await pump(tester, transaction(description: null));

    expect(find.text('Payment'), findsOneWidget);
  });

  testWidgets('shows no status badge for a plain successful payment',
      (WidgetTester tester) async {
    await pump(tester, transaction());

    expect(find.text('Paid'), findsNothing);
  });

  testWidgets('reports the tap', (WidgetTester tester) async {
    await pump(tester, transaction());

    await tester.tap(find.byType(ListTile));
    await tester.pump();

    expect(taps, 1);
  });

  testWidgets('strikes the original charge and spells out the net when fully '
      'refunded', (WidgetTester tester) async {
    await pump(
      tester,
      transaction(
        status: TransactionStatus.refunded,
        amount: 5000,
        refundedAmount: 5000,
      ),
    );

    // The struck figure is the original charge; it is never what the customer
    // is out, so the net has to be spelled out beside it.
    expect(
      styleOf(tester, r'$50.00').decoration,
      TextDecoration.lineThrough,
    );
    expect(find.text(r'$0.00'), findsOneWidget);
    expect(find.text('Refunded'), findsOneWidget);
  });

  testWidgets('does not strike a partially refunded charge',
      (WidgetTester tester) async {
    await pump(
      tester,
      transaction(
        status: TransactionStatus.partiallyRefunded,
        amount: 5000,
        refundedAmount: 2000,
      ),
    );

    expect(styleOf(tester, r'$50.00').decoration, isNot(TextDecoration.lineThrough));
    // Only a full refund gets the net spelled out underneath.
    expect(find.text(r'$30.00'), findsNothing);
    expect(find.text('Partially refunded'), findsOneWidget);
  });

  testWidgets('badges a failed payment', (WidgetTester tester) async {
    await pump(tester, transaction(status: TransactionStatus.failed));

    expect(find.text('Failed'), findsOneWidget);
    expect(find.text(r'$49.99'), findsOneWidget);
  });

  testWidgets('badges a pending payment', (WidgetTester tester) async {
    await pump(tester, transaction(status: TransactionStatus.pending));

    expect(find.text('Pending'), findsOneWidget);
  });
}
