import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:stripe_payment_flutter/core/errors/failures.dart';
import 'package:stripe_payment_flutter/features/history/bloc/transactions_bloc.dart';
import 'package:stripe_payment_flutter/shared/models/transaction_models.dart';

import '../helpers/mocks.dart';

void main() {
  setUpAll(registerFallbacks);

  late MockPaymentApiService api;

  /// The bloc's page size. A page of exactly this length means there is more.
  const int pageSize = 25;

  const TransactionFilter noFilter = TransactionFilter();
  const TransactionFilter failedOnly = TransactionFilter(
    statuses: <TransactionStatus>{TransactionStatus.failed},
  );

  final List<Transaction> shortPage = <Transaction>[
    tTransaction,
    tRefundedTransaction,
  ];
  final List<Transaction> fullPage = buildTransactionPage(pageSize);

  TransactionsBloc build() => TransactionsBloc(apiService: api);

  void stubFetch(List<Transaction> page) {
    when(
      () => api.fetchTransactions(
        filter: any(named: 'filter'),
        limit: any(named: 'limit'),
        startingAfter: any(named: 'startingAfter'),
      ),
    ).thenAnswer((_) async => page);
  }

  setUp(() {
    api = MockPaymentApiService();
    stubFetch(shortPage);
  });

  group('LoadTransactions', () {
    blocTest<TransactionsBloc, TransactionsState>(
      'loads the first page with no filter applied',
      build: build,
      act: (TransactionsBloc bloc) => bloc.add(const LoadTransactions()),
      expect: () => <TransactionsState>[
        const TransactionsLoading(),
        TransactionsLoaded(
          transactions: shortPage,
          filter: noFilter,
          hasMore: false,
        ),
      ],
      verify: (_) {
        verify(
          () => api.fetchTransactions(
            filter: noFilter,
            limit: pageSize,
            startingAfter: any(named: 'startingAfter'),
          ),
        ).called(1);
      },
    );

    blocTest<TransactionsBloc, TransactionsState>(
      'a short page means the cursor reached the end of the collection',
      build: build,
      act: (TransactionsBloc bloc) => bloc.add(const LoadTransactions()),
      verify: (TransactionsBloc bloc) {
        expect((bloc.state as TransactionsLoaded).hasMore, isFalse);
      },
    );

    blocTest<TransactionsBloc, TransactionsState>(
      'a full page means there may be more to fetch',
      build: () {
        stubFetch(fullPage);
        return build();
      },
      act: (TransactionsBloc bloc) => bloc.add(const LoadTransactions()),
      expect: () => <TransactionsState>[
        const TransactionsLoading(),
        TransactionsLoaded(
          transactions: fullPage,
          filter: noFilter,
          hasMore: true,
        ),
      ],
    );

    blocTest<TransactionsBloc, TransactionsState>(
      'keeps the list on screen during a pull-to-refresh',
      build: build,
      // The RefreshIndicator is already spinning; a full-screen loading state
      // would flash the content away underneath it.
      seed: () => TransactionsLoaded(
        transactions: fullPage,
        filter: noFilter,
        hasMore: true,
      ),
      act: (TransactionsBloc bloc) =>
          bloc.add(const LoadTransactions(refresh: true)),
      expect: () => <TransactionsState>[
        // No TransactionsLoading in between.
        TransactionsLoaded(
          transactions: shortPage,
          filter: noFilter,
          hasMore: false,
        ),
      ],
    );

    blocTest<TransactionsBloc, TransactionsState>(
      'reports a failure when the first page cannot be fetched',
      build: () {
        when(
          () => api.fetchTransactions(
            filter: any(named: 'filter'),
            limit: any(named: 'limit'),
            startingAfter: any(named: 'startingAfter'),
          ),
        ).thenThrow(const NetworkFailure());
        return build();
      },
      act: (TransactionsBloc bloc) => bloc.add(const LoadTransactions()),
      expect: () => <TransactionsState>[
        const TransactionsLoading(),
        const TransactionsError(failure: NetworkFailure()),
      ],
    );
  });

  group('LoadMoreTransactions', () {
    blocTest<TransactionsBloc, TransactionsState>(
      'pages from the last loaded transaction and appends the result',
      build: () {
        stubFetch(<Transaction>[tFailedTransaction]);
        return build();
      },
      seed: () => TransactionsLoaded(
        transactions: shortPage,
        filter: noFilter,
        hasMore: true,
      ),
      act: (TransactionsBloc bloc) => bloc.add(const LoadMoreTransactions()),
      expect: () => <TransactionsState>[
        TransactionsLoaded(
          transactions: shortPage,
          filter: noFilter,
          hasMore: true,
          isLoadingMore: true,
        ),
        TransactionsLoaded(
          transactions: <Transaction>[...shortPage, tFailedTransaction],
          filter: noFilter,
          hasMore: false,
        ),
      ],
      verify: (_) {
        verify(
          () => api.fetchTransactions(
            filter: noFilter,
            limit: pageSize,
            startingAfter: 'tx_2',
          ),
        ).called(1);
      },
    );

    blocTest<TransactionsBloc, TransactionsState>(
      'is ignored once the end of the collection is reached',
      build: build,
      seed: () => TransactionsLoaded(
        transactions: shortPage,
        filter: noFilter,
        hasMore: false,
      ),
      act: (TransactionsBloc bloc) => bloc.add(const LoadMoreTransactions()),
      expect: () => <TransactionsState>[],
      verify: (_) {
        verifyNever(
          () => api.fetchTransactions(
            filter: any(named: 'filter'),
            limit: any(named: 'limit'),
            startingAfter: any(named: 'startingAfter'),
          ),
        );
      },
    );

    blocTest<TransactionsBloc, TransactionsState>(
      'is ignored while a page is already in flight',
      build: build,
      // A fast scroller trips the near-the-bottom threshold on consecutive
      // frames; without the guard each one appends the same page again.
      seed: () => TransactionsLoaded(
        transactions: shortPage,
        filter: noFilter,
        hasMore: true,
        isLoadingMore: true,
      ),
      act: (TransactionsBloc bloc) => bloc.add(const LoadMoreTransactions()),
      expect: () => <TransactionsState>[],
      verify: (_) {
        verifyNever(
          () => api.fetchTransactions(
            filter: any(named: 'filter'),
            limit: any(named: 'limit'),
            startingAfter: any(named: 'startingAfter'),
          ),
        );
      },
    );

    blocTest<TransactionsBloc, TransactionsState>(
      'is ignored before a first page exists',
      build: build,
      act: (TransactionsBloc bloc) => bloc.add(const LoadMoreTransactions()),
      expect: () => <TransactionsState>[],
    );

    blocTest<TransactionsBloc, TransactionsState>(
      'keeps the loaded page behind the error when the next page fails',
      build: () {
        when(
          () => api.fetchTransactions(
            filter: any(named: 'filter'),
            limit: any(named: 'limit'),
            startingAfter: any(named: 'startingAfter'),
          ),
        ).thenThrow(const NetworkFailure());
        return build();
      },
      seed: () => TransactionsLoaded(
        transactions: shortPage,
        filter: noFilter,
        hasMore: true,
      ),
      act: (TransactionsBloc bloc) => bloc.add(const LoadMoreTransactions()),
      expect: () => <TransactionsState>[
        TransactionsLoaded(
          transactions: shortPage,
          filter: noFilter,
          hasMore: true,
          isLoadingMore: true,
        ),
        TransactionsError(
          failure: const NetworkFailure(),
          previous: TransactionsLoaded(
            transactions: shortPage,
            filter: noFilter,
            hasMore: true,
          ),
        ),
      ],
    );
  });

  group('FilterTransactions', () {
    blocTest<TransactionsBloc, TransactionsState>(
      'sends the filter to the backend and restarts from page one',
      build: build,
      // Filtering happens server side, so the old cursor points into a
      // differently-shaped result set and must be dropped.
      seed: () => TransactionsLoaded(
        transactions: fullPage,
        filter: noFilter,
        hasMore: true,
      ),
      act: (TransactionsBloc bloc) =>
          bloc.add(const FilterTransactions(filter: failedOnly)),
      expect: () => <TransactionsState>[
        const TransactionsLoading(),
        TransactionsLoaded(
          transactions: shortPage,
          filter: failedOnly,
          hasMore: false,
        ),
      ],
      verify: (_) {
        verify(
          () => api.fetchTransactions(
            filter: failedOnly,
            limit: pageSize,
            startingAfter: any(named: 'startingAfter'),
          ),
        ).called(1);
      },
    );

    blocTest<TransactionsBloc, TransactionsState>(
      'keeps using the filter for the pages that follow',
      build: () {
        stubFetch(fullPage);
        return build();
      },
      act: (TransactionsBloc bloc) async {
        bloc.add(const FilterTransactions(filter: failedOnly));
        await Future<void>.delayed(Duration.zero);
        bloc.add(const LoadMoreTransactions());
      },
      verify: (_) {
        verify(
          () => api.fetchTransactions(
            filter: failedOnly,
            limit: pageSize,
            startingAfter: 'tx_24',
          ),
        ).called(1);
      },
    );
  });

  group('ClearFilters', () {
    blocTest<TransactionsBloc, TransactionsState>(
      'resets to an empty filter and reloads',
      build: build,
      seed: () => TransactionsLoaded(
        transactions: shortPage,
        filter: failedOnly,
        hasMore: false,
      ),
      act: (TransactionsBloc bloc) => bloc.add(const ClearFilters()),
      expect: () => <TransactionsState>[
        const TransactionsLoading(),
        TransactionsLoaded(
          transactions: shortPage,
          filter: noFilter,
          hasMore: false,
        ),
      ],
      verify: (TransactionsBloc bloc) {
        verify(
          () => api.fetchTransactions(
            filter: noFilter,
            limit: pageSize,
            startingAfter: any(named: 'startingAfter'),
          ),
        ).called(1);
        expect((bloc.state as TransactionsLoaded).filter.isEmpty, isTrue);
      },
    );
  });
}
