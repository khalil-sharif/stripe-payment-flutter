import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:stripe_payment_flutter/features/subscription/widgets/plan_card.dart';
import 'package:stripe_payment_flutter/shared/models/subscription_models.dart';

void main() {
  setUpAll(() => Intl.defaultLocale = 'en_US');

  const SubscriptionPlan plan = SubscriptionPlan(
    id: 'plan_pro',
    priceId: 'price_pro',
    name: 'Pro',
    amount: 999,
    currency: 'usd',
    interval: BillingInterval.month,
    description: 'Everything you need to ship.',
    features: <String>['Unlimited projects', 'Priority support'],
  );

  late int taps;

  setUp(() => taps = 0);

  Future<void> pump(
    WidgetTester tester, {
    SubscriptionPlan value = plan,
    bool isSelected = false,
    bool isCurrentPlan = false,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlanCard(
            plan: value,
            isSelected: isSelected,
            isCurrentPlan: isCurrentPlan,
            onTap: () => taps++,
          ),
        ),
      ),
    );
  }

  testWidgets('renders the name, the price and the billing interval',
      (WidgetTester tester) async {
    await pump(tester);

    expect(find.text('Pro'), findsOneWidget);
    expect(find.text(r'$9.99'), findsOneWidget);
    expect(find.text('/ month'), findsOneWidget);
    expect(find.text('Everything you need to ship.'), findsOneWidget);
  });

  testWidgets('renders a yearly plan with its own interval',
      (WidgetTester tester) async {
    await pump(
      tester,
      value: const SubscriptionPlan(
        id: 'plan_pro_yearly',
        priceId: 'price_yearly',
        name: 'Pro Annual',
        amount: 9900,
        currency: 'usd',
        interval: BillingInterval.year,
      ),
    );

    expect(find.text(r'$99.00'), findsOneWidget);
    expect(find.text('/ year'), findsOneWidget);
  });

  testWidgets('lists every feature', (WidgetTester tester) async {
    await pump(tester);

    expect(find.text('Unlimited projects'), findsOneWidget);
    expect(find.text('Priority support'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsNWidgets(2));
  });

  testWidgets('shows the trial only when the plan offers one',
      (WidgetTester tester) async {
    await pump(tester);
    expect(find.textContaining('free trial'), findsNothing);

    await pump(
      tester,
      value: const SubscriptionPlan(
        id: 'plan_trial',
        priceId: 'price_trial',
        name: 'Pro',
        amount: 999,
        currency: 'usd',
        interval: BillingInterval.month,
        trialDays: 14,
      ),
    );
    expect(find.text('14-day free trial'), findsOneWidget);
  });

  testWidgets('shows the POPULAR ribbon only for a popular plan',
      (WidgetTester tester) async {
    await pump(tester);
    expect(find.text('POPULAR'), findsNothing);

    await pump(
      tester,
      value: const SubscriptionPlan(
        id: 'plan_pro',
        priceId: 'price_pro',
        name: 'Pro',
        amount: 999,
        currency: 'usd',
        interval: BillingInterval.month,
        isPopular: true,
      ),
    );
    expect(find.text('POPULAR'), findsOneWidget);
  });

  testWidgets('shows the CURRENT PLAN badge only for the subscribed plan',
      (WidgetTester tester) async {
    await pump(tester);
    expect(find.text('CURRENT PLAN'), findsNothing);

    await pump(tester, isCurrentPlan: true);
    expect(find.text('CURRENT PLAN'), findsOneWidget);
  });

  testWidgets('marks the selected plan with a checked radio',
      (WidgetTester tester) async {
    await pump(tester);
    expect(find.byIcon(Icons.radio_button_unchecked), findsOneWidget);
    expect(find.byIcon(Icons.radio_button_checked), findsNothing);

    await pump(tester, isSelected: true);
    expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);
  });

  testWidgets('reports the tap', (WidgetTester tester) async {
    await pump(tester);

    await tester.tap(find.text('Pro'));
    await tester.pump();

    expect(taps, 1);
  });
}
