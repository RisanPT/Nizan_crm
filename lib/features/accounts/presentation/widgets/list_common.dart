import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/core/widgets/date_pickers.dart';

// Pieces shared by the Accounts lists (Fleet Expenses, Artist Finance, Finance &
// Invoices): the month / period bar, the sort options, and small helpers.

const kListSortLabels = <String, String>{
  'date_desc': 'Newest first',
  'date_asc': 'Oldest first',
  'amount_desc': 'Highest amount',
  'amount_asc': 'Lowest amount',
};

/// A driver / vehicle / artist for a dropdown.
typedef NameOption = ({String id, String name});

/// ₹1,23,456 — whole rupees, Indian grouping.
String rupeesWhole(double v) =>
    NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0).format(v);

// ── period ───────────────────────────────────────────────────────────────────

enum FinancePeriod { month, range, all }

/// ◀ October 2026 ▶  plus This month / Last month / All time / Custom range.
class FinancePeriodBar extends StatelessWidget {
  final FinancePeriod period;

  /// The month shown (any day in it) when [period] is [FinancePeriod.month].
  final DateTime month;
  final DateTimeRange? range;
  final ValueChanged<DateTime> onMonth;
  final ValueChanged<DateTimeRange> onRange;
  final VoidCallback onAll;

  /// Offer "All time" (a report that can only cover a limited period turns it off).
  final bool allowAll;

  /// One line for a phone: ◀ October 2026 ▾ ▶ — the month opens This month / Last month / All time / Pick a month / Custom
  /// range in a sheet, instead of a second line of chips.
  final bool compact;

  const FinancePeriodBar({
    super.key,
    required this.period,
    required this.month,
    required this.range,
    required this.onMonth,
    required this.onRange,
    required this.onAll,
    this.allowAll = true,
    this.compact = false,
  });

  static DateTime thisMonth([DateTime? now]) {
    final n = now ?? DateTime.now();
    return DateTime(n.year, n.month);
  }

  bool get _isCurrent => period == FinancePeriod.month && _sameMonth(month, thisMonth());
  bool get _isLast =>
      period == FinancePeriod.month && _sameMonth(month, DateTime(thisMonth().year, thisMonth().month - 1));

  static bool _sameMonth(DateTime a, DateTime b) => a.year == b.year && a.month == b.month;

  String get _label => switch (period) {
        FinancePeriod.all => 'All time',
        FinancePeriod.range => range == null
            ? 'Custom range'
            : '${DateFormat('d MMM yyyy').format(range!.start)} – ${DateFormat('d MMM yyyy').format(range!.end)}',
        FinancePeriod.month => DateFormat('MMMM yyyy').format(month),
      };

  Future<void> _pickMonth(BuildContext context) async {
    final picked = await showMonthPicker(context, initial: month, minYear: 2020, maxYear: DateTime.now().year);
    if (picked != null) onMonth(DateTime(picked.year, picked.month));
  }

  Future<void> _pickRange(BuildContext context) async {
    final picked = await showBrandedDateRangePicker(
      context,
      initialDateRange: range,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      helpText: 'Show entries between',
    );
    if (picked != null) onRange(picked);
  }

  /// The compact bar's choices, in a sheet.
  Future<void> _choose(BuildContext context) async {
    final c = context.crmColors;
    Widget option(String key, IconData icon, String label, bool selected, String choice) => ListTile(
          key: Key(key),
          leading: Icon(icon, color: selected ? c.primary : c.textSecondary),
          title: Text(label, style: TextStyle(fontWeight: selected ? FontWeight.w800 : FontWeight.w500, color: selected ? c.primary : c.textPrimary)),
          trailing: selected ? Icon(Icons.check_rounded, color: c.primary) : null,
          onTap: () => Navigator.pop(context, choice),
        );
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      // over the whole app — not under the phone's bottom bar
      useRootNavigator: true,
      builder: (_) => SafeArea(
        child: Column(key: const Key('periodSheet'), mainAxisSize: MainAxisSize.min, children: [
          option('periodThis', Icons.today_outlined, 'This month', _isCurrent, 'this'),
          option('periodLast', Icons.history_rounded, 'Last month', _isLast, 'last'),
          if (allowAll) option('periodAll', Icons.all_inclusive_rounded, 'All time', period == FinancePeriod.all, 'all'),
          option('periodPickMonth', Icons.calendar_month_outlined, 'Pick a month…', period == FinancePeriod.month && !_isCurrent && !_isLast, 'month'),
          option('periodRange', Icons.date_range_outlined, 'Custom range…', period == FinancePeriod.range, 'range'),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (!context.mounted) return;
    switch (choice) {
      case 'this':
        onMonth(thisMonth());
      case 'last':
        onMonth(DateTime(thisMonth().year, thisMonth().month - 1));
      case 'all':
        onAll();
      case 'month':
        await _pickMonth(context);
      case 'range':
        await _pickRange(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.crmColors;
    final canStep = period == FinancePeriod.month;
    final canGoNext = canStep && !_isCurrent && month.isBefore(thisMonth());

    if (compact) {
      return Container(
        key: const Key('periodBarCompact'),
        padding: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.border)),
        child: Row(children: [
          IconButton(
            key: const Key('periodPrev'),
            tooltip: 'Previous month',
            onPressed: () => onMonth(DateTime((canStep ? month : thisMonth()).year, (canStep ? month : thisMonth()).month - 1)),
            icon: Icon(Icons.chevron_left_rounded, color: c.textPrimary),
          ),
          Expanded(
            child: InkWell(
              key: const Key('periodLabel'),
              borderRadius: BorderRadius.circular(10),
              onTap: () => _choose(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.calendar_month_outlined, size: 17, color: c.primary),
                  const SizedBox(width: 7),
                  Flexible(child: Text(_label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: c.textPrimary))),
                  Icon(Icons.arrow_drop_down_rounded, color: c.textSecondary),
                ]),
              ),
            ),
          ),
          IconButton(
            key: const Key('periodNext'),
            tooltip: 'Next month',
            onPressed: canGoNext ? () => onMonth(DateTime(month.year, month.month + 1)) : null,
            icon: Icon(Icons.chevron_right_rounded, color: canGoNext ? c.textPrimary : c.border),
          ),
        ]),
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton.outlined(
                key: const Key('periodPrev'),
                tooltip: 'Previous month',
                visualDensity: VisualDensity.compact,
                onPressed: () => onMonth(DateTime(
                  (canStep ? month : thisMonth()).year,
                  (canStep ? month : thisMonth()).month - 1,
                )),
                icon: const Icon(Icons.chevron_left),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: InkWell(
                  key: const Key('periodLabel'),
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _pickMonth(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.calendar_month_outlined, size: 18, color: c.primary),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            _label,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: c.textPrimary),
                          ),
                        ),
                        Icon(Icons.arrow_drop_down, color: c.textSecondary),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                key: const Key('periodNext'),
                tooltip: 'Next month',
                visualDensity: VisualDensity.compact,
                onPressed: canGoNext ? () => onMonth(DateTime(month.year, month.month + 1)) : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: const Text('This month'),
                selected: _isCurrent,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => onMonth(thisMonth()),
              ),
              ChoiceChip(
                label: const Text('Last month'),
                selected: _isLast,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => onMonth(DateTime(thisMonth().year, thisMonth().month - 1)),
              ),
              if (allowAll)
                ChoiceChip(
                  key: const Key('periodAll'),
                  label: const Text('All time'),
                  selected: period == FinancePeriod.all,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => onAll(),
                ),
              ChoiceChip(
                key: const Key('periodRange'),
                label: const Text('Custom range…'),
                selected: period == FinancePeriod.range,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => _pickRange(context),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

