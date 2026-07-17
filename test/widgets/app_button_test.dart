import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stripe_payment_flutter/shared/widgets/app_button.dart';

void main() {
  late int presses;

  setUp(() => presses = 0);

  Future<void> pump(
    WidgetTester tester, {
    bool isLoading = false,
    bool isPrimary = true,
    bool withHandler = true,
    IconData? icon,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppButton(
            label: 'Pay now',
            isLoading: isLoading,
            isPrimary: isPrimary,
            icon: icon,
            onPressed: withHandler ? () => presses++ : null,
          ),
        ),
      ),
    );
  }

  testWidgets('renders its label', (WidgetTester tester) async {
    await pump(tester);

    expect(find.text('Pay now'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('renders an icon alongside the label when given one',
      (WidgetTester tester) async {
    await pump(tester, icon: Icons.lock_outline);

    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    expect(find.text('Pay now'), findsOneWidget);
  });

  testWidgets('reports the press', (WidgetTester tester) async {
    await pump(tester);

    await tester.tap(find.text('Pay now'));
    await tester.pump();

    expect(presses, 1);
  });

  testWidgets('renders a secondary button with the same label',
      (WidgetTester tester) async {
    await pump(tester, isPrimary: false);

    expect(find.byType(OutlinedButton), findsOneWidget);
    expect(find.byType(ElevatedButton), findsNothing);
    expect(find.text('Pay now'), findsOneWidget);
  });

  testWidgets('swaps the label for a spinner while loading',
      (WidgetTester tester) async {
    await pump(tester, isLoading: true);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Pay now'), findsNothing);
  });

  testWidgets('does not fire while loading, even with a handler attached',
      (WidgetTester tester) async {
    // This is the double-charge guard: a second tap on a pay button whose
    // first charge has not resolved must not reach onPressed.
    await pump(tester, isLoading: true);

    await tester.tap(find.byType(ElevatedButton));
    await tester.pump();

    expect(presses, 0);
    expect(tester.widget<ElevatedButton>(find.byType(ElevatedButton)).enabled,
        isFalse);
  });

  testWidgets('does not fire while loading on a secondary button',
      (WidgetTester tester) async {
    await pump(tester, isLoading: true, isPrimary: false);

    await tester.tap(find.byType(OutlinedButton));
    await tester.pump();

    expect(presses, 0);
  });

  testWidgets('is disabled when no handler is attached',
      (WidgetTester tester) async {
    await pump(tester, withHandler: false);

    expect(tester.widget<ElevatedButton>(find.byType(ElevatedButton)).enabled,
        isFalse);
  });
}
