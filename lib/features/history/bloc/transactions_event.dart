import 'package:equatable/equatable.dart';

import '../../../shared/models/transaction_models.dart';

abstract class TransactionsEvent extends Equatable {
  const TransactionsEvent();

  @override
  List<Object?> get props => <Object?>[];
}

/// Loads the first page with the filter currently held in state.
///
/// [refresh] marks a pull-to-refresh: the list already on screen stays
/// visible while the request is in flight.
class LoadTransactions extends TransactionsEvent {
  const LoadTransactions({this.refresh = false});

  final bool refresh;

  @override
  List<Object?> get props => <Object?>[refresh];
}

/// Appends the next page using the last loaded transaction as the cursor.
class LoadMoreTransactions extends TransactionsEvent {
  const LoadMoreTransactions();
}

/// Applies [filter] and reloads from the first page.
class FilterTransactions extends TransactionsEvent {
  const FilterTransactions({required this.filter});

  final TransactionFilter filter;

  @override
  List<Object?> get props => <Object?>[filter];
}

/// Drops every active filter and reloads.
class ClearFilters extends TransactionsEvent {
  const ClearFilters();
}
