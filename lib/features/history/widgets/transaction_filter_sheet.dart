import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../shared/models/transaction_models.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/widgets/app_button.dart';

class TransactionFilterSheet extends StatefulWidget {
  const TransactionFilterSheet({super.key, required this.initialFilter});

  final TransactionFilter initialFilter;

  /// Returns the built filter, or null when the sheet is dismissed.
  static Future<TransactionFilter?> show(
    BuildContext context, {
    required TransactionFilter initialFilter,
  }) {
    return showModalBottomSheet<TransactionFilter>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) =>
          TransactionFilterSheet(initialFilter: initialFilter),
    );
  }

  @override
  State<TransactionFilterSheet> createState() => _TransactionFilterSheetState();
}

class _TransactionFilterSheetState extends State<TransactionFilterSheet> {
  /// `unknown` is a parser fallback for a status string we do not recognise,
  /// not something a customer would ever choose to filter by.
  static const List<TransactionStatus> _selectableStatuses =
      <TransactionStatus>[
    TransactionStatus.succeeded,
    TransactionStatus.pending,
    TransactionStatus.processing,
    TransactionStatus.failed,
    TransactionStatus.refunded,
    TransactionStatus.partiallyRefunded,
    TransactionStatus.canceled,
  ];

  late Set<TransactionStatus> _statuses;
  DateTime? _startDate;
  DateTime? _endDate;

  @override
  void initState() {
    super.initState();
    _statuses = <TransactionStatus>{...widget.initialFilter.statuses};
    _startDate = widget.initialFilter.startDate;
    _endDate = widget.initialFilter.endDate;
  }

  Future<void> _pickDateRange() async {
    final DateTime now = DateTime.now();
    final DateTime lastDate = DateTime(now.year, now.month, now.day);
    final DateTime firstDate = DateTime(now.year - 5, now.month, now.day);

    final DateTimeRange? range = await showDateRangePicker(
      context: context,
      firstDate: firstDate,
      lastDate: lastDate,
      initialDateRange: _startDate != null && _endDate != null
          ? DateTimeRange(start: _startDate!, end: _endDate!)
          : null,
    );

    if (range == null) return;

    setState(() {
      _startDate = DateTime(
        range.start.year,
        range.start.month,
        range.start.day,
      );
      // The picker hands back midnight for the end day, which would exclude
      // every transaction made during that day. Push it to the last instant.
      _endDate = DateTime(
        range.end.year,
        range.end.month,
        range.end.day,
        23,
        59,
        59,
        999,
      );
    });
  }

  void _clearAll() {
    setState(() {
      _statuses = <TransactionStatus>{};
      _startDate = null;
      _endDate = null;
    });
  }

  void _apply() {
    Navigator.of(context).pop(
      TransactionFilter(
        statuses: _statuses,
        startDate: _startDate,
        endDate: _endDate,
      ),
    );
  }

  String get _dateRangeLabel {
    if (_startDate == null || _endDate == null) return 'Any date';
    final DateFormat format = DateFormat.yMMMd();
    return '${format.format(_startDate!)} – ${format.format(_endDate!)}';
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool hasDateRange = _startDate != null && _endDate != null;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text('Filter', style: theme.textTheme.titleLarge),
                  TextButton(
                    onPressed: _clearAll,
                    child: const Text('Clear all'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text('Status', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _selectableStatuses.map((TransactionStatus status) {
                  final bool selected = _statuses.contains(status);
                  return FilterChip(
                    label: Text(status.displayName),
                    selected: selected,
                    onSelected: (bool value) {
                      setState(() {
                        if (value) {
                          _statuses.add(status);
                        } else {
                          _statuses.remove(status);
                        }
                      });
                    },
                  );
                }).toList(growable: false),
              ),
              const SizedBox(height: 20),
              Text('Date range', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              InkWell(
                onTap: _pickDateRange,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.border),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.calendar_today_outlined,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _dateRangeLabel,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: hasDateRange
                                ? AppColors.textPrimary
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                      if (hasDateRange)
                        IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () => setState(() {
                            _startDate = null;
                            _endDate = null;
                          }),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              AppButton(label: 'Apply', onPressed: _apply),
            ],
          ),
        ),
      ),
    );
  }
}
