import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:stripe_payment_flutter/features/payment/widgets/promo_code_field.dart';
import 'package:stripe_payment_flutter/shared/models/payment_models.dart';

void main() {
  setUpAll(() => Intl.defaultLocale = 'en_US');

  const Coupon coupon = Coupon(
    code: 'SAVE20',
    discountAmount: 2500,
    currency: 'usd',
    percentOff: 20,
  );

  late List<String> applied;
  late int removeCount;

  setUp(() {
    applied = <String>[];
    removeCount = 0;
  });

  Future<void> pump(
    WidgetTester tester, {
    Coupon? coupon,
    bool isLoading = false,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PromoCodeField(
            coupon: coupon,
            isLoading: isLoading,
            onApply: applied.add,
            onRemove: () => removeCount++,
          ),
        ),
      ),
    );
  }

  group('collapsed', () {
    testWidgets('shows only the prompt', (WidgetTester tester) async {
      await pump(tester);

      expect(find.text('Have a promo code?'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Apply'), findsNothing);
    });

    testWidgets('expands into a field when tapped', (WidgetTester tester) async {
      await pump(tester);

      await tester.tap(find.text('Have a promo code?'));
      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Apply'), findsOneWidget);
      expect(find.text('Have a promo code?'), findsNothing);
    });
  });

  group('expanded', () {
    Future<void> expand(WidgetTester tester) async {
      await pump(tester);
      await tester.tap(find.text('Have a promo code?'));
      await tester.pumpAndSettle();
    }

    testWidgets('applies the code uppercased', (WidgetTester tester) async {
      await expand(tester);

      // Promo codes are case-insensitive server side, but the field prints
      // them the way they appear on the voucher.
      await tester.enterText(find.byType(TextField), 'save20');
      await tester.tap(find.text('Apply'));
      await tester.pump();

      expect(applied, <String>['SAVE20']);
    });

    testWidgets('applies the code when the keyboard action is used',
        (WidgetTester tester) async {
      await expand(tester);

      await tester.enterText(find.byType(TextField), 'save20');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(applied, <String>['SAVE20']);
    });

    testWidgets('does nothing when Apply is tapped with an empty field',
        (WidgetTester tester) async {
      await expand(tester);

      await tester.tap(find.text('Apply'));
      await tester.pump();

      expect(applied, isEmpty);
    });

    testWidgets('disables Apply while a code is being validated',
        (WidgetTester tester) async {
      await pump(tester);
      await tester.tap(find.text('Have a promo code?'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'save20');

      await pump(tester, isLoading: true);
      await tester.pump();

      await tester.tap(find.text('Apply'));
      await tester.pump();

      expect(applied, isEmpty);
    });
  });

  group('with a coupon applied', () {
    testWidgets('collapses into a chip naming the code and the discount',
        (WidgetTester tester) async {
      await pump(tester, coupon: coupon);

      expect(find.text('SAVE20 · 20% off'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Have a promo code?'), findsNothing);
    });

    testWidgets('labels a fixed-amount coupon with the amount',
        (WidgetTester tester) async {
      await pump(
        tester,
        coupon: const Coupon(
          code: 'TENOFF',
          discountAmount: 1000,
          currency: 'usd',
        ),
      );

      expect(find.text(r'TENOFF · $10.00'), findsOneWidget);
    });

    testWidgets('removes the coupon when the chip close button is tapped',
        (WidgetTester tester) async {
      await pump(tester, coupon: coupon);

      await tester.tap(find.byTooltip('Remove promo code'));
      await tester.pump();

      expect(removeCount, 1);
    });

    testWidgets('cannot be removed while a change is in flight',
        (WidgetTester tester) async {
      await pump(tester, coupon: coupon, isLoading: true);

      await tester.tap(find.byTooltip('Remove promo code'));
      await tester.pump();

      expect(removeCount, 0);
    });
  });
}
