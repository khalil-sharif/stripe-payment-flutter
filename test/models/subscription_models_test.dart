import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:stripe_payment_flutter/shared/models/subscription_models.dart';

void main() {
  setUpAll(() => Intl.defaultLocale = 'en_US');

  SubscriptionPlan plan({
    int amount = 999,
    BillingInterval interval = BillingInterval.month,
    int? trialDays,
  }) =>
      SubscriptionPlan(
        id: 'plan_pro',
        priceId: 'price_pro',
        name: 'Pro',
        amount: amount,
        currency: 'usd',
        interval: interval,
        trialDays: trialDays,
      );

  group('BillingInterval.fromString', () {
    test('maps the known intervals', () {
      expect(BillingInterval.fromString('day'), BillingInterval.day);
      expect(BillingInterval.fromString('week'), BillingInterval.week);
      expect(BillingInterval.fromString('month'), BillingInterval.month);
      expect(BillingInterval.fromString('year'), BillingInterval.year);
      expect(BillingInterval.fromString('YEAR'), BillingInterval.year);
    });

    test('defaults to month for null or an unrecognised interval', () {
      expect(BillingInterval.fromString(null), BillingInterval.month);
      expect(BillingInterval.fromString('fortnight'), BillingInterval.month);
    });
  });

  group('SubscriptionPlan.monthlyEquivalentAmount', () {
    test('is the amount itself for a monthly plan', () {
      expect(plan(amount: 999).monthlyEquivalentAmount, 999);
    });

    test('divides a yearly plan by twelve', () {
      expect(
        plan(amount: 9900, interval: BillingInterval.year)
            .monthlyEquivalentAmount,
        825,
      );
    });

    test('rounds a yearly plan that does not divide evenly', () {
      // 10000 / 12 = 833.33...
      expect(
        plan(amount: 10000, interval: BillingInterval.year)
            .monthlyEquivalentAmount,
        833,
      );
    });

    test('scales a weekly plan by 52/12', () {
      // 500 * 52 / 12 = 2166.66... -> 2167
      expect(
        plan(amount: 500, interval: BillingInterval.week)
            .monthlyEquivalentAmount,
        2167,
      );
    });

    test('scales a daily plan by 365/12', () {
      // 100 * 365 / 12 = 3041.66... -> 3042
      expect(
        plan(amount: 100, interval: BillingInterval.day).monthlyEquivalentAmount,
        3042,
      );
    });

    test('formats the monthly equivalent for comparison on the plans screen',
        () {
      expect(
        plan(amount: 9900, interval: BillingInterval.year)
            .formattedMonthlyEquivalent,
        r'$8.25',
      );
    });
  });

  group('SubscriptionPlan display', () {
    test('formattedPriceWithInterval joins the price and the interval', () {
      expect(plan(amount: 999).formattedPriceWithInterval, r'$9.99/month');
      expect(
        plan(amount: 9900, interval: BillingInterval.year)
            .formattedPriceWithInterval,
        r'$99.00/year',
      );
    });

    test('formattedPrice renders the raw plan price', () {
      expect(plan(amount: 999).formattedPrice, r'$9.99');
    });
  });

  group('SubscriptionPlan.hasTrial', () {
    test('is true when the plan offers trial days', () {
      expect(plan(trialDays: 14).hasTrial, isTrue);
    });

    test('is false when trialDays is null or zero', () {
      expect(plan().hasTrial, isFalse);
      expect(plan(trialDays: 0).hasTrial, isFalse);
    });
  });

  group('SubscriptionPlan.fromJson', () {
    test('reads a full plan payload', () {
      final SubscriptionPlan parsed = SubscriptionPlan.fromJson(
        <String, dynamic>{
          'id': 'plan_pro',
          'priceId': 'price_pro_monthly',
          'name': 'Pro',
          'amount': 999,
          'currency': 'usd',
          'interval': 'month',
          'description': 'Everything you need.',
          'features': <dynamic>['Unlimited projects', 'Priority support'],
          'isPopular': true,
          'trialDays': 14,
        },
      );
      expect(parsed.priceId, 'price_pro_monthly');
      expect(parsed.interval, BillingInterval.month);
      expect(parsed.features, <String>['Unlimited projects', 'Priority support']);
      expect(parsed.isPopular, isTrue);
      expect(parsed.hasTrial, isTrue);
    });

    test('falls back to the id when the payload omits priceId', () {
      final SubscriptionPlan parsed =
          SubscriptionPlan.fromJson(<String, dynamic>{'id': 'price_only'});
      expect(parsed.priceId, 'price_only');
      expect(parsed.features, isEmpty);
      expect(parsed.isPopular, isFalse);
      expect(parsed.interval, BillingInterval.month);
    });
  });

  group('SubscriptionStatus.fromString', () {
    test('maps the snake_case statuses Stripe sends', () {
      expect(SubscriptionStatus.fromString('active'), SubscriptionStatus.active);
      expect(
        SubscriptionStatus.fromString('trialing'),
        SubscriptionStatus.trialing,
      );
      expect(
        SubscriptionStatus.fromString('past_due'),
        SubscriptionStatus.pastDue,
      );
      expect(
        SubscriptionStatus.fromString('incomplete'),
        SubscriptionStatus.incomplete,
      );
      expect(
        SubscriptionStatus.fromString('incomplete_expired'),
        SubscriptionStatus.incompleteExpired,
      );
      expect(SubscriptionStatus.fromString('unpaid'), SubscriptionStatus.unpaid);
      expect(SubscriptionStatus.fromString('paused'), SubscriptionStatus.paused);
      expect(
        SubscriptionStatus.fromString('canceled'),
        SubscriptionStatus.canceled,
      );
    });

    test('defaults to unknown for null or an unrecognised status', () {
      expect(SubscriptionStatus.fromString(null), SubscriptionStatus.unknown);
      expect(SubscriptionStatus.fromString('lapsed'), SubscriptionStatus.unknown);
    });
  });

  group('SubscriptionStatus.grantsAccess', () {
    test('grants access while active, trialing or past due', () {
      // Past due still has access: the retry window is not a lockout.
      expect(SubscriptionStatus.active.grantsAccess, isTrue);
      expect(SubscriptionStatus.trialing.grantsAccess, isTrue);
      expect(SubscriptionStatus.pastDue.grantsAccess, isTrue);
    });

    test('denies access once canceled, unpaid, incomplete or paused', () {
      expect(SubscriptionStatus.canceled.grantsAccess, isFalse);
      expect(SubscriptionStatus.unpaid.grantsAccess, isFalse);
      expect(SubscriptionStatus.incomplete.grantsAccess, isFalse);
      expect(SubscriptionStatus.incompleteExpired.grantsAccess, isFalse);
      expect(SubscriptionStatus.paused.grantsAccess, isFalse);
      expect(SubscriptionStatus.unknown.grantsAccess, isFalse);
    });
  });

  group('ActiveSubscription', () {
    ActiveSubscription subscription({
      SubscriptionStatus status = SubscriptionStatus.active,
      bool cancelAtPeriodEnd = false,
      Duration periodEndIn = const Duration(days: 20),
    }) =>
        ActiveSubscription(
          id: 'sub_1',
          plan: plan(),
          status: status,
          currentPeriodEnd: DateTime.now().add(periodEndIn),
          cancelAtPeriodEnd: cancelAtPeriodEnd,
        );

    test('isEndingSoon when canceled at period end but still granting access',
        () {
      expect(subscription(cancelAtPeriodEnd: true).isEndingSoon, isTrue);
    });

    test('is not ending soon while renewal is still scheduled', () {
      expect(subscription().isEndingSoon, isFalse);
    });

    test('is not ending soon once access has already lapsed', () {
      expect(
        subscription(
          status: SubscriptionStatus.canceled,
          cancelAtPeriodEnd: true,
        ).isEndingSoon,
        isFalse,
      );
    });

    test('daysUntilRenewal counts whole days to the period end', () {
      expect(
        subscription(periodEndIn: const Duration(days: 20, hours: 1))
            .daysUntilRenewal,
        20,
      );
    });

    test('daysUntilRenewal never goes negative for a lapsed period', () {
      expect(
        subscription(periodEndIn: const Duration(days: -5)).daysUntilRenewal,
        0,
      );
    });

    test('isInTrial only while trialing with a trial end in the future', () {
      final ActiveSubscription trialing = ActiveSubscription(
        id: 'sub_trial',
        plan: plan(trialDays: 14),
        status: SubscriptionStatus.trialing,
        currentPeriodEnd: DateTime.now().add(const Duration(days: 14)),
        trialEnd: DateTime.now().add(const Duration(days: 14)),
      );
      expect(trialing.isInTrial, isTrue);
      expect(subscription().isInTrial, isFalse);
    });

    test('fromJson reads the subscription and its nested plan', () {
      final ActiveSubscription parsed =
          ActiveSubscription.fromJson(<String, dynamic>{
        'id': 'sub_123',
        'status': 'past_due',
        'currentPeriodEnd': '2030-01-31T00:00:00Z',
        'cancelAtPeriodEnd': true,
        'defaultPaymentMethodId': 'pm_1',
        'plan': <String, dynamic>{
          'id': 'plan_pro',
          'priceId': 'price_pro',
          'name': 'Pro',
          'amount': 999,
          'currency': 'usd',
          'interval': 'month',
        },
      });
      expect(parsed.id, 'sub_123');
      expect(parsed.status, SubscriptionStatus.pastDue);
      expect(parsed.plan.name, 'Pro');
      expect(parsed.plan.priceId, 'price_pro');
      expect(parsed.cancelAtPeriodEnd, isTrue);
      expect(parsed.defaultPaymentMethodId, 'pm_1');
      expect(parsed.trialEnd, isNull);
      expect(
        parsed.currentPeriodEnd.toUtc(),
        DateTime.utc(2030, 1, 31),
      );
      // past_due still grants access, so a cancel-at-period-end is "ending".
      expect(parsed.isEndingSoon, isTrue);
    });

    test('fromJson tolerates a missing plan object', () {
      final ActiveSubscription parsed =
          ActiveSubscription.fromJson(<String, dynamic>{
        'id': 'sub_bare',
        'status': 'active',
      });
      expect(parsed.plan.name, '');
      expect(parsed.plan.interval, BillingInterval.month);
      expect(parsed.cancelAtPeriodEnd, isFalse);
    });
  });

  group('ProrationPreview.fromJson', () {
    test('flags a negative amount as a credit', () {
      final ProrationPreview preview =
          ProrationPreview.fromJson(<String, dynamic>{
        'amountDueNow': -1500,
        'currency': 'usd',
        'nextBillingDate': '2030-02-01T00:00:00Z',
      });
      expect(preview.isCredit, isTrue);
      // The absolute value is what the dialog shows.
      expect(preview.formattedAmount, r'$15.00');
    });

    test('does not flag a charge as a credit', () {
      final ProrationPreview preview =
          ProrationPreview.fromJson(<String, dynamic>{
        'amountDueNow': 4500,
        'currency': 'usd',
        'nextBillingDate': '2030-02-01T00:00:00Z',
      });
      expect(preview.isCredit, isFalse);
      expect(preview.formattedAmount, r'$45.00');
    });
  });
}
