import 'package:equatable/equatable.dart';

import '../../core/utils/currency_formatter.dart';
import 'payment_models.dart';

enum BillingInterval {
  day,
  week,
  month,
  year;

  String get displayName {
    switch (this) {
      case BillingInterval.day:
        return 'day';
      case BillingInterval.week:
        return 'week';
      case BillingInterval.month:
        return 'month';
      case BillingInterval.year:
        return 'year';
    }
  }

  static BillingInterval fromString(String? value) {
    switch (value?.toLowerCase()) {
      case 'day':
        return BillingInterval.day;
      case 'week':
        return BillingInterval.week;
      case 'year':
        return BillingInterval.year;
      case 'month':
      default:
        return BillingInterval.month;
    }
  }
}

/// A plan the customer can subscribe to, backed by a Stripe Price.
class SubscriptionPlan extends Equatable {
  const SubscriptionPlan({
    required this.id,
    required this.priceId,
    required this.name,
    required this.amount,
    required this.currency,
    required this.interval,
    this.description,
    this.features = const <String>[],
    this.isPopular = false,
    this.trialDays,
  });

  final String id;
  final String priceId;
  final String name;
  final int amount;
  final String currency;
  final BillingInterval interval;
  final String? description;
  final List<String> features;
  final bool isPopular;
  final int? trialDays;

  String get formattedPrice => CurrencyFormatter.format(amount, currency);

  String get formattedPriceWithInterval =>
      '$formattedPrice/${interval.displayName}';

  bool get hasTrial => (trialDays ?? 0) > 0;

  /// Monthly-equivalent cost, so a yearly plan can be compared against a
  /// monthly one on the plans screen.
  int get monthlyEquivalentAmount {
    switch (interval) {
      case BillingInterval.year:
        return (amount / 12).round();
      case BillingInterval.week:
        return (amount * 52 / 12).round();
      case BillingInterval.day:
        return (amount * 365 / 12).round();
      case BillingInterval.month:
        return amount;
    }
  }

  String get formattedMonthlyEquivalent =>
      CurrencyFormatter.format(monthlyEquivalentAmount, currency);

  factory SubscriptionPlan.fromJson(Map<String, dynamic> json) =>
      SubscriptionPlan(
        id: (json['id'] as String?) ?? '',
        priceId: (json['priceId'] as String?) ?? (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? '',
        amount: (json['amount'] as num?)?.toInt() ?? 0,
        currency: (json['currency'] as String?) ?? 'usd',
        interval: BillingInterval.fromString(json['interval'] as String?),
        description: json['description'] as String?,
        features: (json['features'] as List<dynamic>?)
                ?.map((dynamic e) => e.toString())
                .toList(growable: false) ??
            const <String>[],
        isPopular: (json['isPopular'] as bool?) ?? false,
        trialDays: (json['trialDays'] as num?)?.toInt(),
      );

  @override
  List<Object?> get props =>
      <Object?>[id, priceId, name, amount, currency, interval, isPopular];
}

enum SubscriptionStatus {
  active,
  trialing,
  pastDue,
  canceled,
  unpaid,
  incomplete,
  incompleteExpired,
  paused,
  unknown;

  /// True while the customer still has access, including a subscription that
  /// is canceled but has not yet reached the end of the paid period.
  bool get grantsAccess =>
      this == SubscriptionStatus.active ||
      this == SubscriptionStatus.trialing ||
      this == SubscriptionStatus.pastDue;

  String get displayName {
    switch (this) {
      case SubscriptionStatus.active:
        return 'Active';
      case SubscriptionStatus.trialing:
        return 'Free trial';
      case SubscriptionStatus.pastDue:
        return 'Past due';
      case SubscriptionStatus.canceled:
        return 'Canceled';
      case SubscriptionStatus.unpaid:
        return 'Unpaid';
      case SubscriptionStatus.incomplete:
        return 'Incomplete';
      case SubscriptionStatus.incompleteExpired:
        return 'Expired';
      case SubscriptionStatus.paused:
        return 'Paused';
      case SubscriptionStatus.unknown:
        return 'Unknown';
    }
  }

  static SubscriptionStatus fromString(String? value) {
    switch (value?.toLowerCase()) {
      case 'active':
        return SubscriptionStatus.active;
      case 'trialing':
        return SubscriptionStatus.trialing;
      case 'past_due':
        return SubscriptionStatus.pastDue;
      case 'canceled':
        return SubscriptionStatus.canceled;
      case 'unpaid':
        return SubscriptionStatus.unpaid;
      case 'incomplete':
        return SubscriptionStatus.incomplete;
      case 'incomplete_expired':
        return SubscriptionStatus.incompleteExpired;
      case 'paused':
        return SubscriptionStatus.paused;
      default:
        return SubscriptionStatus.unknown;
    }
  }
}

/// The customer's current subscription.
class ActiveSubscription extends Equatable {
  const ActiveSubscription({
    required this.id,
    required this.plan,
    required this.status,
    required this.currentPeriodEnd,
    this.cancelAtPeriodEnd = false,
    this.trialEnd,
    this.defaultPaymentMethodId,
  });

  final String id;
  final SubscriptionPlan plan;
  final SubscriptionStatus status;
  final DateTime currentPeriodEnd;
  final bool cancelAtPeriodEnd;
  final DateTime? trialEnd;
  final String? defaultPaymentMethodId;

  /// Canceled-but-still-running: access continues until [currentPeriodEnd].
  bool get isEndingSoon => cancelAtPeriodEnd && status.grantsAccess;

  bool get isInTrial =>
      status == SubscriptionStatus.trialing &&
      trialEnd != null &&
      trialEnd!.isAfter(DateTime.now());

  int get daysUntilRenewal {
    final int days = currentPeriodEnd.difference(DateTime.now()).inDays;
    return days < 0 ? 0 : days;
  }

  factory ActiveSubscription.fromJson(Map<String, dynamic> json) =>
      ActiveSubscription(
        id: (json['id'] as String?) ?? '',
        plan: SubscriptionPlan.fromJson(
          (json['plan'] as Map<String, dynamic>?) ?? const <String, dynamic>{},
        ),
        status: SubscriptionStatus.fromString(json['status'] as String?),
        currentPeriodEnd: parseApiDate(json['currentPeriodEnd']),
        cancelAtPeriodEnd: (json['cancelAtPeriodEnd'] as bool?) ?? false,
        trialEnd: json['trialEnd'] == null
            ? null
            : parseApiDate(json['trialEnd']),
        defaultPaymentMethodId: json['defaultPaymentMethodId'] as String?,
      );

  @override
  List<Object?> get props =>
      <Object?>[id, plan, status, currentPeriodEnd, cancelAtPeriodEnd];
}

/// What a plan change costs right now, after Stripe's proration.
class ProrationPreview extends Equatable {
  const ProrationPreview({
    required this.amountDueNow,
    required this.currency,
    required this.nextBillingDate,
    this.isCredit = false,
  });

  final int amountDueNow;
  final String currency;
  final DateTime nextBillingDate;
  final bool isCredit;

  String get formattedAmount =>
      CurrencyFormatter.format(amountDueNow.abs(), currency);

  factory ProrationPreview.fromJson(Map<String, dynamic> json) {
    final int amount = (json['amountDueNow'] as num?)?.toInt() ?? 0;
    return ProrationPreview(
      amountDueNow: amount,
      currency: (json['currency'] as String?) ?? 'usd',
      nextBillingDate: parseApiDate(json['nextBillingDate']),
      isCredit: amount < 0,
    );
  }

  @override
  List<Object?> get props =>
      <Object?>[amountDueNow, currency, nextBillingDate, isCredit];
}
