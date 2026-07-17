import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../di/service_locator.dart';
import '../../../shared/models/transaction_models.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/error_view.dart';
import '../bloc/transactions_bloc.dart';
import '../widgets/transaction_filter_sheet.dart';
import '../widgets/transaction_tile.dart';

/// Route-level entry point: owns the BLoC and kicks off the first load.
class TransactionsPage extends StatelessWidget {
  const TransactionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<TransactionsBloc>(
      create: (_) => sl<TransactionsBloc>()..add(const LoadTransactions()),
      child: const TransactionsScreen(),
    );
  }
}

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  final ScrollController _scrollController = ScrollController();

  static const double _loadMoreThreshold = 300;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final double remaining = _scrollController.position.maxScrollExtent -
        _scrollController.position.pixels;
    if (remaining <= _loadMoreThreshold) {
      // The BLoC drops the event when a page is already in flight or the list
      // is exhausted, so firing it on every qualifying frame is safe.
      context.read<TransactionsBloc>().add(const LoadMoreTransactions());
    }
  }

  Future<void> _openFilterSheet(TransactionFilter filter) async {
    final TransactionsBloc bloc = context.read<TransactionsBloc>();
    final TransactionFilter? result = await TransactionFilterSheet.show(
      context,
      initialFilter: filter,
    );
    if (result == null) return;
    bloc.add(FilterTransactions(filter: result));
  }

  Future<void> _onRefresh() async {
    context.read<TransactionsBloc>().add(const LoadTransactions(refresh: true));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Transactions'),
        actions: <Widget>[
          BlocBuilder<TransactionsBloc, TransactionsState>(
            builder: (BuildContext context, TransactionsState state) {
              final TransactionFilter filter = _filterOf(state);
              return IconButton(
                tooltip: 'Filter',
                onPressed: () => _openFilterSheet(filter),
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    const Icon(Icons.filter_list),
                    if (!filter.isEmpty)
                      Positioned(
                        right: -1,
                        top: -1,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      body: BlocBuilder<TransactionsBloc, TransactionsState>(
        builder: (BuildContext context, TransactionsState state) {
          if (state is TransactionsInitial || state is TransactionsLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state is TransactionsError && state.previous == null) {
            return ErrorView(
              message: state.failure.message,
              onRetry: () => context
                  .read<TransactionsBloc>()
                  .add(const LoadTransactions()),
            );
          }

          final TransactionsLoaded? loaded = state is TransactionsLoaded
              ? state
              : (state as TransactionsError).previous;
          if (loaded == null) return const SizedBox.shrink();

          return RefreshIndicator(
            onRefresh: _onRefresh,
            child: loaded.transactions.isEmpty
                ? _EmptyState(filter: loaded.filter)
                : _TransactionList(
                    state: loaded,
                    controller: _scrollController,
                  ),
          );
        },
      ),
    );
  }

  TransactionFilter _filterOf(TransactionsState state) {
    if (state is TransactionsLoaded) return state.filter;
    if (state is TransactionsError && state.previous != null) {
      return state.previous!.filter;
    }
    return const TransactionFilter();
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.filter});

  final TransactionFilter filter;

  @override
  Widget build(BuildContext context) {
    // "No transactions yet" is a lie when a filter is hiding them, and it
    // leaves the user with no way back — so a filtered empty list says so and
    // hands them the escape hatch.
    final bool filtered = !filter.isEmpty;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return SingleChildScrollView(
          // Always scrollable, otherwise the RefreshIndicator has nothing to
          // pull on when the list is empty.
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: EmptyView(
              icon: Icons.receipt_long,
              title: filtered ? 'No matching transactions' : 'No transactions',
              subtitle: filtered
                  ? 'No payments match the filters you applied. Try widening '
                      'the date range or clearing them.'
                  : 'Payments you make will show up here.',
              action: filtered
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: AppButton(
                        label: 'Clear filters',
                        isPrimary: false,
                        onPressed: () => context
                            .read<TransactionsBloc>()
                            .add(const ClearFilters()),
                      ),
                    )
                  : null,
            ),
          ),
        );
      },
    );
  }
}

class _TransactionList extends StatelessWidget {
  const _TransactionList({required this.state, required this.controller});

  final TransactionsLoaded state;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final List<_ListItem> items = _buildItems(state.transactions);

    return ListView.builder(
      controller: controller,
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: items.length + (state.isLoadingMore ? 1 : 0),
      itemBuilder: (BuildContext context, int index) {
        if (index >= items.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }

        final _ListItem item = items[index];
        if (item is _HeaderItem) {
          return _DateHeader(label: item.label);
        }

        final Transaction transaction = (item as _TransactionItem).transaction;
        return TransactionTile(
          transaction: transaction,
          onTap: () => context.push(
            '/transactions/${transaction.id}',
            extra: transaction,
          ),
        );
      },
    );
  }

  static List<_ListItem> _buildItems(List<Transaction> transactions) {
    final List<_ListItem> items = <_ListItem>[];
    DateTime? currentDay;

    for (final Transaction transaction in transactions) {
      final DateTime day = _dayOf(transaction.createdAt);
      if (currentDay == null || day != currentDay) {
        currentDay = day;
        items.add(_HeaderItem(_labelFor(day)));
      }
      items.add(_TransactionItem(transaction));
    }

    return items;
  }

  /// Grouping is by local midnight: a payment at 23:50 UTC can legitimately
  /// belong to a different day than the API's own bucketing.
  static DateTime _dayOf(DateTime dateTime) {
    final DateTime local = dateTime.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  static String _labelFor(DateTime day) {
    final DateTime today = _dayOf(DateTime.now());
    final DateTime yesterday = today.subtract(const Duration(days: 1));
    if (day == today) return 'Today';
    if (day == yesterday) return 'Yesterday';
    return DateFormat.yMMMMd().format(day);
  }
}

class _DateHeader extends StatelessWidget {
  const _DateHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Theme.of(context).scaffoldBackgroundColor,
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

sealed class _ListItem {
  const _ListItem();
}

class _HeaderItem extends _ListItem {
  const _HeaderItem(this.label);

  final String label;
}

class _TransactionItem extends _ListItem {
  const _TransactionItem(this.transaction);

  final Transaction transaction;
}
