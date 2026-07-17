import '../core/constants/app_constants.dart';
import '../core/network/api_client.dart';
import '../shared/models/payment_models.dart';
import '../shared/models/subscription_models.dart';
import '../shared/models/transaction_models.dart';

/// Every backend call the payment layer makes.
///
/// Amounts are sent as minor units, and the backend is the authority on the
/// real total — see [createPaymentIntent].
class PaymentApiService {
  PaymentApiService({required ApiClient client}) : _client = client;

  final ApiClient _client;

  /// Asks the backend to open a PaymentIntent.
  ///
  /// [amount] is advisory. The backend recomputes the charge from the cart and
  /// coupon it holds server side; a client that could dictate its own total
  /// could buy anything for a cent. We send it so the backend can reject a
  /// mismatch loudly rather than silently charging a different number than the
  /// user just saw.
  Future<PaymentIntentResponse> createPaymentIntent({
    required int amount,
    required String currency,
    String? couponCode,
    String? paymentMethodId,
    List<CartItem> items = const <CartItem>[],
    bool savePaymentMethod = false,
  }) async {
    final Map<String, dynamic> json = await _client.post(
      ApiEndpoints.createPaymentIntent,
      body: <String, dynamic>{
        'amount': amount,
        'currency': currency,
        if (couponCode != null) 'couponCode': couponCode,
        if (paymentMethodId != null) 'paymentMethodId': paymentMethodId,
        if (items.isNotEmpty)
          'items': items
              .map((CartItem i) => <String, dynamic>{
                    'id': i.id,
                    'quantity': i.quantity,
                  })
              .toList(growable: false),
        'savePaymentMethod': savePaymentMethod,
      },
    );
    return PaymentIntentResponse.fromJson(json);
  }

  /// Confirms an intent server side after the SDK created a PaymentMethod.
  /// Returns the intent so the caller can detect `requires_action` and run the
  /// 3D Secure challenge.
  Future<PaymentIntentResponse> confirmPaymentIntent({
    required String paymentIntentId,
    required String paymentMethodId,
  }) async {
    final Map<String, dynamic> json = await _client.post(
      ApiEndpoints.confirmPaymentIntent,
      body: <String, dynamic>{
        'paymentIntentId': paymentIntentId,
        'paymentMethodId': paymentMethodId,
      },
    );
    return PaymentIntentResponse.fromJson(json);
  }

  Future<SetupIntentResponse> createSetupIntent() async {
    final Map<String, dynamic> json =
        await _client.post(ApiEndpoints.createSetupIntent);
    return SetupIntentResponse.fromJson(json);
  }

  /// Validates a promo code against the current order.
  ///
  /// The backend returns a resolved discount amount; the client never derives
  /// money from a percentage itself.
  Future<Coupon> validateCoupon({
    required String code,
    required int subtotal,
    required String currency,
  }) async {
    final Map<String, dynamic> json = await _client.post(
      ApiEndpoints.validateCoupon,
      body: <String, dynamic>{
        'code': code.trim().toUpperCase(),
        'subtotal': subtotal,
        'currency': currency,
      },
    );
    return Coupon.fromJson(json);
  }

  Future<Receipt> fetchReceipt(String paymentIntentId) async {
    final Map<String, dynamic> json =
        await _client.get('${ApiEndpoints.transactions}/$paymentIntentId');
    return Receipt.fromJson(json);
  }

  // ---------------------------------------------------------------- plans

  Future<List<SubscriptionPlan>> fetchPlans() async {
    final List<dynamic> data = await _client.getList(ApiEndpoints.plans);
    return data
        .whereType<Map<String, dynamic>>()
        .map(SubscriptionPlan.fromJson)
        .toList(growable: false);
  }

  /// Returns null when the customer has no subscription at all.
  Future<ActiveSubscription?> fetchActiveSubscription() async {
    final Map<String, dynamic> json =
        await _client.get(ApiEndpoints.activeSubscription);
    final Object? subscription = json['subscription'];
    if (subscription == null) return null;
    if (subscription is! Map<String, dynamic>) return null;
    return ActiveSubscription.fromJson(subscription);
  }

  /// Starts a subscription. Returns a PaymentIntent when the first invoice
  /// needs confirmation (the usual case), so the caller can present the
  /// Payment Sheet.
  Future<PaymentIntentResponse?> subscribe({
    required String priceId,
    String? couponCode,
    String? paymentMethodId,
  }) async {
    final Map<String, dynamic> json = await _client.post(
      ApiEndpoints.subscribe,
      body: <String, dynamic>{
        'priceId': priceId,
        if (couponCode != null) 'couponCode': couponCode,
        if (paymentMethodId != null) 'paymentMethodId': paymentMethodId,
      },
    );
    // A plan with a free trial activates with nothing to pay today.
    if (json['clientSecret'] == null) return null;
    return PaymentIntentResponse.fromJson(json);
  }

  /// Cancels at period end by default — the customer keeps access to what they
  /// already paid for. Immediate cancellation forfeits the remainder.
  Future<ActiveSubscription> cancelSubscription({
    required String subscriptionId,
    bool immediately = false,
  }) async {
    final Map<String, dynamic> json = await _client.post(
      ApiEndpoints.cancelSubscription,
      body: <String, dynamic>{
        'subscriptionId': subscriptionId,
        'cancelAtPeriodEnd': !immediately,
      },
    );
    return ActiveSubscription.fromJson(json);
  }

  Future<ActiveSubscription> resumeSubscription({
    required String subscriptionId,
  }) async {
    final Map<String, dynamic> json = await _client.post(
      '${ApiEndpoints.cancelSubscription}/undo',
      body: <String, dynamic>{'subscriptionId': subscriptionId},
    );
    return ActiveSubscription.fromJson(json);
  }

  /// Proration is computed by Stripe on the backend; the client only displays
  /// the preview.
  Future<ProrationPreview> previewPlanChange({
    required String subscriptionId,
    required String newPriceId,
  }) async {
    final Map<String, dynamic> json = await _client.post(
      '${ApiEndpoints.changePlan}/preview',
      body: <String, dynamic>{
        'subscriptionId': subscriptionId,
        'newPriceId': newPriceId,
      },
    );
    return ProrationPreview.fromJson(json);
  }

  Future<ActiveSubscription> changePlan({
    required String subscriptionId,
    required String newPriceId,
  }) async {
    final Map<String, dynamic> json = await _client.post(
      ApiEndpoints.changePlan,
      body: <String, dynamic>{
        'subscriptionId': subscriptionId,
        'newPriceId': newPriceId,
      },
    );
    return ActiveSubscription.fromJson(json);
  }

  // ------------------------------------------------------- payment methods

  Future<List<SavedPaymentMethod>> fetchPaymentMethods() async {
    final List<dynamic> data =
        await _client.getList(ApiEndpoints.paymentMethods);
    return data
        .whereType<Map<String, dynamic>>()
        .map(SavedPaymentMethod.fromJson)
        .toList(growable: false);
  }

  Future<void> removePaymentMethod(String paymentMethodId) =>
      _client.delete('${ApiEndpoints.paymentMethods}/$paymentMethodId');

  Future<void> setDefaultPaymentMethod(String paymentMethodId) =>
      _client.post(
        ApiEndpoints.defaultPaymentMethod,
        body: <String, dynamic>{'paymentMethodId': paymentMethodId},
      );

  /// Attaches a PaymentMethod confirmed via a SetupIntent to the customer.
  Future<SavedPaymentMethod> attachPaymentMethod({
    required String paymentMethodId,
    bool setAsDefault = false,
  }) async {
    final Map<String, dynamic> json = await _client.post(
      ApiEndpoints.paymentMethods,
      body: <String, dynamic>{
        'paymentMethodId': paymentMethodId,
        'setAsDefault': setAsDefault,
      },
    );
    return SavedPaymentMethod.fromJson(json);
  }

  // --------------------------------------------------------- transactions

  Future<List<Transaction>> fetchTransactions({
    TransactionFilter filter = const TransactionFilter(),
    int limit = 25,
    String? startingAfter,
  }) async {
    final List<dynamic> data = await _client.getList(
      ApiEndpoints.transactions,
      queryParameters: <String, dynamic>{
        ...filter.toQueryParameters(),
        'limit': limit,
        if (startingAfter != null) 'startingAfter': startingAfter,
      },
    );
    return data
        .whereType<Map<String, dynamic>>()
        .map(Transaction.fromJson)
        .toList(growable: false);
  }

  Future<Transaction> fetchTransaction(String id) async {
    final Map<String, dynamic> json =
        await _client.get('${ApiEndpoints.transactions}/$id');
    return Transaction.fromJson(json);
  }
}
