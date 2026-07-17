import 'package:flutter_stripe/flutter_stripe.dart' as stripe;
import 'package:mocktail/mocktail.dart';
import 'package:stripe_payment_flutter/core/utils/card_validator.dart';
import 'package:stripe_payment_flutter/services/payment_api_service.dart';
import 'package:stripe_payment_flutter/services/stripe_service.dart';
import 'package:stripe_payment_flutter/shared/models/payment_models.dart';
import 'package:stripe_payment_flutter/shared/models/subscription_models.dart';
import 'package:stripe_payment_flutter/shared/models/transaction_models.dart';

// ---------------------------------------------------------------- mocks

/// The only two seams the BLoCs talk to. Nothing below ever reaches the
/// network or `Stripe.instance`.
class MockStripeService extends Mock implements StripeService {}

class MockPaymentApiService extends Mock implements PaymentApiService {}

/// `confirmSetupIntent` returns an SDK `SetupIntent`, which cannot be built by
/// hand here — only `paymentMethodId` is ever read, so a mock is enough.
class MockSetupIntent extends Mock implements stripe.SetupIntent {}

/// `handleNextAction` returns an SDK `PaymentIntent` the BLoC discards.
class MockPaymentIntent extends Mock implements stripe.PaymentIntent {}

class _FakeBillingDetails extends Fake implements stripe.BillingDetails {}

/// Fallbacks for every non-primitive type used with `any()`.
///
/// Nullable parameters (`BillingDetails?`, `String?`) do not strictly need one,
/// but registering the fake keeps `any(named: 'billingDetails')` safe if a
/// signature ever loses its `?`.
void registerFallbacks() {
  registerFallbackValue(tOrder);
  registerFallbackValue(tIntent);
  registerFallbackValue(tPlan);
  registerFallbackValue(const TransactionFilter());
  registerFallbackValue(_FakeBillingDetails());
  registerFallbackValue(<CartItem>[]);
}

// ------------------------------------------------------------- fixtures

const CartItem tCartItem = CartItem(
  id: 'item_chair',
  name: 'Aeron Chair',
  unitAmount: 12500,
  currency: 'usd',
);

const CartItem tSecondCartItem = CartItem(
  id: 'item_mat',
  name: 'Desk Mat',
  unitAmount: 2500,
  currency: 'usd',
  quantity: 2,
);

/// A single-item, tax-free, shipping-free order: subtotal == total == 12500.
const OrderSummary tOrder = OrderSummary(
  items: <CartItem>[tCartItem],
  currency: 'usd',
);

const PaymentIntentResponse tIntent = PaymentIntentResponse(
  clientSecret: 'pi_123_secret_abc',
  paymentIntentId: 'pi_123',
  amount: 12500,
  currency: 'usd',
  ephemeralKey: 'ek_test_123',
  customerId: 'cus_123',
);

/// Same intent, but the backend says the bank wants a 3DS challenge.
const PaymentIntentResponse tRequiresActionIntent = PaymentIntentResponse(
  clientSecret: 'pi_123_secret_abc',
  paymentIntentId: 'pi_123',
  amount: 12500,
  currency: 'usd',
  status: 'requires_action',
);

const SetupIntentResponse tSetupIntent = SetupIntentResponse(
  clientSecret: 'seti_123_secret_abc',
  setupIntentId: 'seti_123',
  customerId: 'cus_123',
);

final Receipt tReceipt = Receipt(
  paymentIntentId: 'pi_123',
  amount: 12500,
  currency: 'usd',
  createdAt: DateTime.utc(2024, 3, 14, 10, 30),
  orderNumber: 'ORD-1001',
  cardBrand: 'visa',
  cardLast4: '4242',
);

const Coupon tCoupon = Coupon(
  code: 'SAVE20',
  discountAmount: 2500,
  currency: 'usd',
  percentOff: 20,
);

const SubscriptionPlan tPlan = SubscriptionPlan(
  id: 'plan_pro_monthly',
  priceId: 'price_monthly',
  name: 'Pro',
  amount: 999,
  currency: 'usd',
  interval: BillingInterval.month,
  description: 'Everything you need to ship.',
  features: <String>['Unlimited projects', 'Priority support'],
  isPopular: true,
);

const SubscriptionPlan tYearlyPlan = SubscriptionPlan(
  id: 'plan_pro_yearly',
  priceId: 'price_yearly',
  name: 'Pro Annual',
  amount: 9900,
  currency: 'usd',
  interval: BillingInterval.year,
  trialDays: 14,
);

/// Renews 20 days out, so `daysUntilRenewal` and `isExpiringSoon` are stable
/// no matter when the suite runs.
final ActiveSubscription tActiveSubscription = ActiveSubscription(
  id: 'sub_123',
  plan: tPlan,
  status: SubscriptionStatus.active,
  currentPeriodEnd: DateTime.now().add(const Duration(days: 20)),
);

final ProrationPreview tProration = ProrationPreview(
  amountDueNow: 4500,
  currency: 'usd',
  nextBillingDate: DateTime.utc(2024, 5, 1),
);

final SavedPaymentMethod tSavedCard = SavedPaymentMethod(
  id: 'pm_visa',
  brand: CardBrand.visa,
  last4: '4242',
  expMonth: 12,
  expYear: DateTime.now().year + 3,
);

final SavedPaymentMethod tDefaultCard = SavedPaymentMethod(
  id: 'pm_amex',
  brand: CardBrand.amex,
  last4: '0005',
  expMonth: 6,
  expYear: DateTime.now().year + 2,
  isDefault: true,
);

final SavedPaymentMethod tExpiredCard = SavedPaymentMethod(
  id: 'pm_expired',
  brand: CardBrand.mastercard,
  last4: '4444',
  expMonth: 1,
  expYear: DateTime.now().year - 2,
);

final Transaction tTransaction = Transaction(
  id: 'tx_1',
  amount: 4999,
  currency: 'usd',
  status: TransactionStatus.succeeded,
  createdAt: DateTime(2024, 3, 14, 10, 30),
  description: 'Aeron Chair',
  cardBrand: 'visa',
  cardLast4: '4242',
);

final Transaction tRefundedTransaction = Transaction(
  id: 'tx_2',
  amount: 5000,
  currency: 'usd',
  status: TransactionStatus.refunded,
  createdAt: DateTime(2024, 3, 10, 9),
  description: 'Desk Mat',
  cardBrand: 'visa',
  cardLast4: '4242',
  refundedAmount: 5000,
);

final Transaction tFailedTransaction = Transaction(
  id: 'tx_3',
  amount: 2500,
  currency: 'usd',
  status: TransactionStatus.failed,
  createdAt: DateTime(2024, 3, 9, 8),
  description: 'Monitor Arm',
  cardBrand: 'visa',
  cardLast4: '0002',
  failureMessage: 'Your card was declined.',
);

/// [count] distinct transactions — used to build a full page for pagination.
List<Transaction> buildTransactionPage(int count, {String prefix = 'tx'}) =>
    List<Transaction>.generate(
      count,
      (int i) => Transaction(
        id: '${prefix}_$i',
        amount: 1000 + i,
        currency: 'usd',
        status: TransactionStatus.succeeded,
        createdAt: DateTime(2024, 3, 1).add(Duration(days: i)),
        description: 'Order $i',
        cardBrand: 'visa',
        cardLast4: '4242',
      ),
      growable: false,
    );
