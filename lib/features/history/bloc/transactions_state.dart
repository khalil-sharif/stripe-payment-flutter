import 'package:equatable/equatable.dart';

import '../../../core/errors/failures.dart';
import '../../../shared/models/transaction_models.dart';

abstract class TransactionsState extends Equatable {
  const TransactionsState();

  @override
  List<Object?> get props => <Object?>[];
}

class TransactionsInitial extends TransactionsState {
  const TransactionsInitial();
}

class TransactionsLoading extends TransactionsState {
  const TransactionsLoading();
}

class TransactionsLoaded extends TransactionsState {
  const TransactionsLoaded({
    required this.transactions,
    required this.filter,
    this.hasMore = true,
    this.isLoadingMore = false,
  });

  final List<Transaction> transactions;
  final TransactionFilter filter;
  final bool hasMore;
  final bool isLoadingMore;

  TransactionsLoaded copyWith({
    List<Transaction>? transactions,
    TransactionFilter? filter,
    bool? hasMore,
    bool? isLoadingMore,
  }) =>
      TransactionsLoaded(
        transactions: transactions ?? this.transactions,
        filter: filter ?? this.filter,
        hasMore: hasMore ?? this.hasMore,
        isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      );

  @override
  List<Object?> get props =>
      <Object?>[transactions, filter, hasMore, isLoadingMore];
}

/// A load failed. [previous] carries the last good page so the UI can keep
/// showing it and report the failure without wiping the screen.
class TransactionsError extends TransactionsState {
  const TransactionsError({required this.failure, this.previous});

  final Failure failure;
  final TransactionsLoaded? previous;

  @override
  List<Object?> get props => <Object?>[failure, previous];
}
