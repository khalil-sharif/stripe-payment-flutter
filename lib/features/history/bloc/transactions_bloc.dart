import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/failures.dart';
import '../../../services/payment_api_service.dart';
import '../../../shared/models/transaction_models.dart';
import 'transactions_event.dart';
import 'transactions_state.dart';

export 'transactions_event.dart';
export 'transactions_state.dart';

const int _pageSize = 25;

class TransactionsBloc extends Bloc<TransactionsEvent, TransactionsState> {
  TransactionsBloc({required PaymentApiService apiService})
      : _apiService = apiService,
        super(const TransactionsInitial()) {
    on<LoadTransactions>(_onLoad);
    on<LoadMoreTransactions>(_onLoadMore);
    on<FilterTransactions>(_onFilter);
    on<ClearFilters>(_onClearFilters);
  }

  final PaymentApiService _apiService;

  /// The filter the last successful request used. Survives an error state,
  /// which carries no filter of its own.
  TransactionFilter _filter = const TransactionFilter();

  Future<void> _onLoad(
    LoadTransactions event,
    Emitter<TransactionsState> emit,
  ) async {
    final TransactionsLoaded? current = _loadedState;

    // On pull-to-refresh the RefreshIndicator is already spinning, so emitting
    // TransactionsLoading would swap the list for a full-screen spinner and
    // flash the content away underneath it.
    if (!(event.refresh && current != null)) {
      emit(const TransactionsLoading());
    }

    await _fetchFirstPage(emit, previous: current);
  }

  Future<void> _onLoadMore(
    LoadMoreTransactions event,
    Emitter<TransactionsState> emit,
  ) async {
    final TransactionsLoaded? current = _loadedState;
    if (current == null) return;

    // A fast scroller can trip the "near the bottom" threshold on several
    // consecutive frames; without this guard each one would append the same
    // page again.
    if (current.isLoadingMore || !current.hasMore) return;

    emit(current.copyWith(isLoadingMore: true));

    try {
      final List<Transaction> page = await _apiService.fetchTransactions(
        filter: _filter,
        limit: _pageSize,
        startingAfter: current.transactions.last.id,
      );

      emit(
        current.copyWith(
          transactions: <Transaction>[...current.transactions, ...page],
          // A short page means the cursor reached the end of the collection.
          hasMore: page.length == _pageSize,
          isLoadingMore: false,
        ),
      );
    } on Failure catch (failure) {
      emit(
        TransactionsError(
          failure: failure,
          previous: current.copyWith(isLoadingMore: false),
        ),
      );
    }
  }

  Future<void> _onFilter(
    FilterTransactions event,
    Emitter<TransactionsState> emit,
  ) async {
    _filter = event.filter;

    // Filtering happens server side via filter.toQueryParameters(), so the old
    // cursor points into a differently-shaped result set. The only correct move
    // is to drop it and request page one again.
    emit(const TransactionsLoading());
    await _fetchFirstPage(emit);
  }

  Future<void> _onClearFilters(
    ClearFilters event,
    Emitter<TransactionsState> emit,
  ) async {
    _filter = const TransactionFilter();
    emit(const TransactionsLoading());
    await _fetchFirstPage(emit);
  }

  Future<void> _fetchFirstPage(
    Emitter<TransactionsState> emit, {
    TransactionsLoaded? previous,
  }) async {
    try {
      final List<Transaction> page = await _apiService.fetchTransactions(
        filter: _filter,
        limit: _pageSize,
      );

      emit(
        TransactionsLoaded(
          transactions: page,
          filter: _filter,
          hasMore: page.length == _pageSize,
        ),
      );
    } on Failure catch (failure) {
      emit(TransactionsError(failure: failure, previous: previous));
    }
  }

  TransactionsLoaded? get _loadedState {
    final TransactionsState current = state;
    if (current is TransactionsLoaded) return current;
    if (current is TransactionsError) return current.previous;
    return null;
  }
}
