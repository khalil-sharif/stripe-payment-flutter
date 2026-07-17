import 'package:equatable/equatable.dart';

import '../../core/utils/card_validator.dart';
import '../../core/utils/currency_formatter.dart';
import 'payment_models.dart';

enum TransactionStatus {
  succeeded,
  pending,
  processing,
  failed,
  refunded,
  partiallyRefunded,
  canceled,
  unknown;

  String get displayName {
    switch (this) {
      case TransactionStatus.succeeded:
        return 'Paid';
      case TransactionStatus.pending:
        return 'Pending';
      case TransactionStatus.processing:
        return 'Processing';
      case TransactionStatus.failed:
        return 'Failed';
      case TransactionStatus.refunded:
        return 'Refunded';
      case TransactionStatus.partiallyRefunded:
        return 'Partially refunded';
      case TransactionStatus.canceled:
        return 'Canceled';
      case TransactionStatus.unknown:
        return 'Unknown';
    }
  }

  static TransactionStatus fromString(String? value) {
    switch (value?.toLowerCase()) {
      case 'succeeded':
        return TransactionStatus.succeeded;
      case 'pending':
      case 'requires_action':
      case 'requires_confirmation':
        return TransactionStatus.pending;
      case 'processing':
        return TransactionStatus.processing;
      case 'failed':
      case 'requires_payment_method':
        return TransactionStatus.failed;
      case 'refunded':
        return TransactionStatus.refunded;
      case 'partially_refunded':
        return TransactionStatus.partiallyRefunded;
      case 'canceled':
        return TransactionStatus.canceled;
      default:
        return TransactionStatus.unknown;
    }
  }
}

/// One past payment in the customer's history.
class Transaction extends Equatable {
  const Transaction({
    required this.id,
    required this.amount,
    required this.currency,
    required this.status,
    required this.createdAt,
    this.description,
    this.cardBrand,
    this.cardLast4,
    this.receiptUrl,
    this.refundedAmount = 0,
    this.failureMessage,
  });

  final String id;
  final int amount;
  final String currency;
  final TransactionStatus status;
  final DateTime createdAt;
  final String? description;
  final String? cardBrand;
  final String? cardLast4;
  final String? receiptUrl;
  final int refundedAmount;
  final String? failureMessage;

  String get formattedAmount => CurrencyFormatter.format(amount, currency);

  String get formattedRefundedAmount =>
      CurrencyFormatter.format(refundedAmount, currency);

  /// What the customer actually kept paying after any refund.
  int get netAmount => amount - refundedAmount;

  String get formattedNetAmount =>
      CurrencyFormatter.format(netAmount, currency);

  bool get hasRefund => refundedAmount > 0;

  bool get isFullyRefunded => refundedAmount >= amount && amount > 0;

  String get paymentMethodLabel {
    if (cardLast4 == null) return 'Card';
    return '${CardBrand.fromStripe(cardBrand).displayName} ····$cardLast4';
  }

  factory Transaction.fromJson(Map<String, dynamic> json) {
    final int amount = (json['amount'] as num?)?.toInt() ?? 0;
    final int refunded = (json['refundedAmount'] as num?)?.toInt() ?? 0;
    TransactionStatus status =
        TransactionStatus.fromString(json['status'] as String?);

    // A backend may report `succeeded` with a refund attached rather than a
    // dedicated refund status; derive the truthful status from the amounts.
    if (refunded > 0 && status == TransactionStatus.succeeded) {
      status = refunded >= amount
          ? TransactionStatus.refunded
          : TransactionStatus.partiallyRefunded;
    }

    return Transaction(
      id: (json['id'] as String?) ?? '',
      amount: amount,
      currency: (json['currency'] as String?) ?? 'usd',
      status: status,
      createdAt: parseApiDate(json['createdAt'] ?? json['created']),
      description: json['description'] as String?,
      cardBrand: json['cardBrand'] as String?,
      cardLast4: json['cardLast4'] as String? ?? json['last4'] as String?,
      receiptUrl: json['receiptUrl'] as String?,
      refundedAmount: refunded,
      failureMessage: json['failureMessage'] as String?,
    );
  }

  @override
  List<Object?> get props =>
      <Object?>[id, amount, currency, status, createdAt, refundedAmount];
}

/// Filter state for the transaction list.
class TransactionFilter extends Equatable {
  const TransactionFilter({
    this.statuses = const <TransactionStatus>{},
    this.startDate,
    this.endDate,
  });

  final Set<TransactionStatus> statuses;
  final DateTime? startDate;
  final DateTime? endDate;

  bool get isEmpty =>
      statuses.isEmpty && startDate == null && endDate == null;

  bool matches(Transaction transaction) {
    if (statuses.isNotEmpty && !statuses.contains(transaction.status)) {
      return false;
    }
    if (startDate != null && transaction.createdAt.isBefore(startDate!)) {
      return false;
    }
    if (endDate != null && transaction.createdAt.isAfter(endDate!)) {
      return false;
    }
    return true;
  }

  Map<String, dynamic> toQueryParameters() => <String, dynamic>{
        if (statuses.isNotEmpty)
          'status': statuses.map((TransactionStatus s) => s.name).join(','),
        if (startDate != null) 'startDate': startDate!.toIso8601String(),
        if (endDate != null) 'endDate': endDate!.toIso8601String(),
      };

  TransactionFilter copyWith({
    Set<TransactionStatus>? statuses,
    DateTime? startDate,
    DateTime? endDate,
    bool clearDates = false,
  }) =>
      TransactionFilter(
        statuses: statuses ?? this.statuses,
        startDate: clearDates ? null : (startDate ?? this.startDate),
        endDate: clearDates ? null : (endDate ?? this.endDate),
      );

  @override
  List<Object?> get props => <Object?>[statuses, startDate, endDate];
}

/// A card saved on the Stripe customer.
///
/// Only the network-safe fragments (brand, last 4, expiry) ever reach the
/// app — full PANs never leave Stripe.
class SavedPaymentMethod extends Equatable {
  const SavedPaymentMethod({
    required this.id,
    required this.brand,
    required this.last4,
    required this.expMonth,
    required this.expYear,
    this.isDefault = false,
    this.billingName,
  });

  final String id;
  final CardBrand brand;
  final String last4;
  final int expMonth;
  final int expYear;
  final bool isDefault;
  final String? billingName;

  String get displayLabel => '${brand.displayName} ····$last4';

  String get formattedExpiry =>
      '${expMonth.toString().padLeft(2, '0')}/${expYear.toString().substring(expYear.toString().length - 2)}';

  bool get isExpired {
    final DateTime now = DateTime.now();
    if (expYear < now.year) return true;
    return expYear == now.year && expMonth < now.month;
  }

  /// Cards expiring within 60 days are worth warning about before a
  /// subscription renewal silently fails.
  bool get isExpiringSoon {
    if (isExpired) return false;
    final DateTime expiry = DateTime(expYear, expMonth + 1, 0);
    return expiry.difference(DateTime.now()).inDays <= 60;
  }

  factory SavedPaymentMethod.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> card =
        (json['card'] as Map<String, dynamic>?) ?? json;
    return SavedPaymentMethod(
      id: (json['id'] as String?) ?? '',
      brand: CardBrand.fromStripe(card['brand'] as String?),
      last4: (card['last4'] as String?) ?? '••••',
      expMonth: (card['expMonth'] as num?)?.toInt() ??
          (card['exp_month'] as num?)?.toInt() ??
          1,
      expYear: (card['expYear'] as num?)?.toInt() ??
          (card['exp_year'] as num?)?.toInt() ??
          DateTime.now().year,
      isDefault: (json['isDefault'] as bool?) ?? false,
      billingName: json['billingName'] as String?,
    );
  }

  SavedPaymentMethod copyWith({bool? isDefault}) => SavedPaymentMethod(
        id: id,
        brand: brand,
        last4: last4,
        expMonth: expMonth,
        expYear: expYear,
        isDefault: isDefault ?? this.isDefault,
        billingName: billingName,
      );

  @override
  List<Object?> get props =>
      <Object?>[id, brand, last4, expMonth, expYear, isDefault];
}
