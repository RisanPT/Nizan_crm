import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/extensions/space_extension.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/core/utils/report_range.dart';
import 'package:nizan_crm/core/widgets/date_pickers.dart';
import 'package:nizan_crm/core/widgets/report_range_dialog.dart';
import 'package:nizan_crm/features/bookings/data/booking.dart';
import 'package:nizan_crm/core/config/sales_rules.dart';
import 'package:nizan_crm/features/bookings/controllers/booking_provider.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/sales/utils/second_look.dart';
import 'package:nizan_crm/core/config/work_type.dart';

const _months = [
  '', 'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

String _money(num v) =>
    NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0).format(v);

String _fmtDate(DateTime d) => DateFormat('d MMM yyyy').format(d);

bool _isCancelled(String status) {
  final s = status.toLowerCase();
  return s == 'cancelled' || s == 'rejected' || s == 'canceled';
}

double _balanceOf(Booking b) {
  final v = b.totalPrice - b.advanceAmount - b.discountAmount;
  return v > 0 ? v : 0.0;
}

/// "1 – 17 Dec 2026" — a range of days that is not whole months.
String _dayRangeLabel(DateTimeRange r) {
  final a = r.start, b = r.end;
  if (a.year == b.year && a.month == b.month) {
    return a.day == b.day ? DateFormat('d MMM yyyy').format(a) : '${a.day} – ${DateFormat('d MMM yyyy').format(b)}';
  }
  return '${DateFormat('d MMM').format(a)} – ${DateFormat('d MMM yyyy').format(b)}';
}

bool _wholeMonths(DateTimeRange r) => r.start.day == 1 && r.end.day == DateTime(r.end.year, r.end.month + 1, 0).day;

/// Sales → Monthly Bookings. Shows every booking that falls in the selected
/// month, switchable between EVENT-date basis (`bookingDate`) and BOOKING-date
/// basis (`createdAt`), with month totals and a searchable list.
///
/// The totals (Bookings, Revenue, Advance, Balance) follow the Sales Dashboard's
/// rule (core/config/sales_rules.dart saleBucketOf): confirmed sales only — a
/// request still waiting, a cancelled booking and one entered by a user out of
/// sales totals are listed and counted in their own tiles. So by booking date,
/// for the same days, the Bookings tile equals the dashboard's "Bookings made".
class MonthlyBookingsScreen extends HookConsumerWidget {
  const MonthlyBookingsScreen({super.key, this.initialBasis, this.initialFrom, this.initialTo});

  /// 'booked' opens on the booking (created) date; anything else on the event date.
  final String? initialBasis;

  /// Opens on these days (the Sales Dashboard's period) instead of this month.
  final DateTime? initialFrom, initialTo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final crm = context.crmColors;
    final now = DateTime.now();

    final from = initialFrom, to = initialTo;
    final opened = from != null && to != null && !to.isBefore(from)
        ? DateTimeRange(start: DateTime(from.year, from.month, from.day), end: DateTime(to.year, to.month, to.day))
        : null;
    final month = useState<DateTime>(opened == null ? DateTime(now.year, now.month) : DateTime(opened.start.year, opened.start.month));
    final eventBasis = useState<bool>(initialBasis != 'booked'); // true = event date, false = booking date
    final query = useState<String>('');
    // When set, the screen shows a MONTH RANGE (e.g. Mar–Aug) — or the days it was opened on — instead of one month.
    final range = useState<DateTimeRange?>(opened);
    // Only bookings that include a second-look add-on (Hindu extra look / Christian Manthrakodi look).
    final secondLookOnly = useState<bool>(false);

    final bookingsAsync = ref.watch(bookingProvider);
    // Recompute sales totals once the "doesn't count toward sales" list loads.
    ref.watch(salesExcludedCreatorsProvider);

    DateTime basisDate(Booking b) =>
        eventBasis.value ? b.bookingDate : (b.createdAt ?? b.bookingDate);

    Future<void> pickRange() async {
      final picked = await showMonthRangePicker(context, initial: range.value);
      if (picked != null) range.value = picked; // already whole-month bounds
    }

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text('Monthly Bookings'),
        backgroundColor: crm.sidebar,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(bookingProvider),
          ),
        ],
      ),
      body: bookingsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.cloud_off_outlined, size: 48, color: crm.destructive),
              12.h,
              Text(friendlyErrorMessage(e), textAlign: TextAlign.center, style: TextStyle(color: crm.textSecondary)),
              16.h,
              FilledButton.icon(
                onPressed: () => ref.invalidate(bookingProvider),
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ]),
          ),
        ),
        data: (all) {
          final m = month.value;
          final r = range.value;
          final useRange = r != null;
          final rStart = useRange ? DateTime(r.start.year, r.start.month, r.start.day) : null;
          final rEnd = useRange ? DateTime(r.end.year, r.end.month, r.end.day, 23, 59, 59) : null;
          String mon3(DateTime d) => _months[d.month].substring(0, 3);
          final periodLabel = useRange
              ? (_wholeMonths(r) ? '${mon3(r.start)} ${r.start.year} – ${mon3(r.end)} ${r.end.year}' : _dayRangeLabel(r))
              : '${_months[m.month]} ${m.year}';

          // Bookings whose chosen-basis date lands in the selected month OR range.
          var inMonth = all.where((b) {
            final d = basisDate(b);
            if (useRange) return !d.isBefore(rStart!) && !d.isAfter(rEnd!);
            return d.year == m.year && d.month == m.month;
          }).toList()
            ..sort((a, b) => basisDate(b).compareTo(basisDate(a)));

          final secondLookCount = inMonth.where(tookSecondLook).length;
          final byLook = secondLookOnly.value ? inMonth.where(tookSecondLook).toList() : inMonth;

          final q = query.value.trim().toLowerCase();
          final visible = q.isEmpty
              ? byLook
              : byLook.where((b) =>
                  b.customerName.toLowerCase().contains(q) ||
                  b.phone.toLowerCase().contains(q) ||
                  b.service.toLowerCase().contains(q) ||
                  b.displayBookingNumber.toLowerCase().contains(q)).toList();

          // Totals from the whole month (not the search subset), by the Sales Dashboard's rule: sales only. The rest are listed
          // and counted in their own tiles, so the figures add up to the list.
          SaleBucket bucketOf(Booking b) => saleBucketOf(b.status, counts: b.countsTowardSales, workType: b.workType);
          final sales = inMonth.where((b) => bucketOf(b) == SaleBucket.counted).toList();
          int howMany(SaleBucket k) => inMonth.where((b) => bucketOf(b) == k).length;
          final revenue = sales.fold<double>(0, (s, b) => s + b.totalPrice);
          final advance = sales.fold<double>(0, (s, b) => s + b.advanceAmount);
          final balance = sales.fold<double>(0, (s, b) => s + _balanceOf(b));
          final waiting = howMany(SaleBucket.waiting);
          final cancelled = howMany(SaleBucket.cancelled);
          final notCounted = howMany(SaleBucket.notCounted);
          // free works (influencer / marketing shoot / complimentary): charged nothing — counted apart, with their value given
          final freeWorks = inMonth.where((b) => bucketOf(b) == SaleBucket.nonPaying).toList();
          final valueGiven = freeWorks.fold<double>(0, (s, b) => s + b.valueGiven);

          return Column(
            children: [
              _Controls(
                month: m,
                crm: crm,
                eventBasis: eventBasis.value,
                range: r,
                periodLabel: periodLabel,
                onMonth: (v) => month.value = v,
                onBasis: (v) => eventBasis.value = v,
                onSearch: (v) => query.value = v,
                onPickRange: pickRange,
                onClearRange: () => range.value = null,
                secondLookOnly: secondLookOnly.value,
                secondLookCount: secondLookCount,
                onSecondLook: (v) => secondLookOnly.value = v,
              ),
              const Divider(height: 1),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async => ref.invalidate(bookingProvider),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
                    children: [
                      _Stats(
                        count: sales.length,
                        revenue: revenue,
                        advance: advance,
                        balance: balance,
                        waiting: waiting,
                        cancelled: cancelled,
                        notCounted: notCounted,
                        freeWorks: freeWorks.length,
                        valueGiven: valueGiven,
                        crm: crm,
                      ),
                      if (sales.length != inMonth.length)
                        Padding(
                          key: const Key('monthly_totals_note'),
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            'Bookings, Revenue, Advance and Balance count sales only — the Sales Dashboard\'s rule. '
                            'The list shows all ${inMonth.length}.',
                            style: TextStyle(fontSize: 11.5, color: crm.textSecondary),
                          ),
                        ),
                      12.h,
                      Row(
                        children: [
                          // Expanded + ellipsis so the label gives way on narrow
                          // screens instead of pushing Export CSV off the edge.
                          Expanded(
                            child: Text(
                              eventBasis.value ? 'By event date' : 'By booking (created) date',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.5, color: crm.textSecondary, fontWeight: FontWeight.w600),
                            ),
                          ),
                          Text('${visible.length} shown', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
                          8.w,
                          OutlinedButton.icon(
                            key: const Key('monthly_export_csv'),
                            onPressed: () async {
                              // which dates: the month (or months) on screen to begin with, or any days
                              final onScreen = useRange ? ReportRange(from: r.start, to: r.end) : monthRange(m);
                              final chosen = await showReportRangeDialog(
                                context,
                                title: 'Export bookings for which dates?',
                                subtitle: eventBasis.value ? 'By the event date.' : 'By the booking date.',
                                initial: onScreen,
                              );
                              if (chosen == null || !context.mounted) return;
                              final sameAsScreen = chosen == onScreen;
                              // the dates on screen: what is shown. Other days: every booking on those days, with the same
                              // second-look and search filters.
                              final rows = sameAsScreen
                                  ? visible
                                  : filterByRange(all, basisDate, chosen).where((b) {
                                      if (secondLookOnly.value && !tookSecondLook(b)) return false;
                                      return q.isEmpty ||
                                          b.customerName.toLowerCase().contains(q) ||
                                          b.phone.toLowerCase().contains(q) ||
                                          b.service.toLowerCase().contains(q) ||
                                          b.displayBookingNumber.toLowerCase().contains(q);
                                    }).toList()
                                    ..sort((a, b) => basisDate(b).compareTo(basisDate(a)));
                              if (rows.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No bookings for ${chosen.label}.')));
                                return;
                              }
                              try {
                                await exportBookingsCsv(
                                  rows,
                                  periodLabel: sameAsScreen ? periodLabel : chosen.label,
                                  secondLookOnly: secondLookOnly.value,
                                );
                              } catch (e) {
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(friendlyErrorMessage(e))),
                                );
                              }
                            },
                            icon: const Icon(Icons.download_rounded, size: 16),
                            label: const Text('Export CSV'),
                          ),
                        ],
                      ),
                      10.h,
                      if (visible.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 40),
                          child: Center(
                            child: Column(children: [
                              Icon(Icons.event_busy_outlined, size: 48, color: crm.textSecondary.withValues(alpha: 0.5)),
                              10.h,
                              Text('No bookings for $periodLabel.',
                                  style: TextStyle(color: crm.textSecondary)),
                            ]),
                          ),
                        )
                      else
                        ...visible.map((b) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _BookingCard(booking: b, eventBasis: eventBasis.value, crm: crm),
                            )),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.month,
    required this.crm,
    required this.eventBasis,
    required this.range,
    required this.periodLabel,
    required this.onMonth,
    required this.onBasis,
    required this.onSearch,
    required this.onPickRange,
    required this.onClearRange,
    required this.secondLookOnly,
    required this.secondLookCount,
    required this.onSecondLook,
  });
  final bool secondLookOnly;
  final int secondLookCount;
  final ValueChanged<bool> onSecondLook;
  final DateTime month;
  final CrmTheme crm;
  final bool eventBasis;
  final DateTimeRange? range;
  final String periodLabel;
  final ValueChanged<DateTime> onMonth;
  final ValueChanged<bool> onBasis;
  final ValueChanged<String> onSearch;
  final VoidCallback onPickRange;
  final VoidCallback onClearRange;

  @override
  Widget build(BuildContext context) {
    final inRange = range != null;
    final monthBar = Container(
      decoration: BoxDecoration(
        color: crm.sidebar.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: crm.border.faded(0.5)),
      ),
      child: Row(
        children: [
          if (inRange)
            IconButton(
              tooltip: 'Change range',
              icon: Icon(Icons.date_range_rounded, color: crm.accent),
              onPressed: onPickRange,
            )
          else
            IconButton(
              icon: Icon(Icons.keyboard_arrow_left_rounded, color: crm.accent),
              onPressed: () => onMonth(DateTime(month.year, month.month - 1)),
            ),
          Expanded(
            child: Center(
              child: GestureDetector(
                onTap: inRange ? onPickRange : null,
                child: Text(periodLabel,
                    style: TextStyle(fontWeight: FontWeight.w800, color: crm.primary, fontSize: 15)),
              ),
            ),
          ),
          if (inRange)
            IconButton(
              tooltip: 'Clear range — back to single month',
              icon: Icon(Icons.close_rounded, color: crm.accent),
              onPressed: onClearRange,
            )
          else ...[
            IconButton(
              icon: Icon(Icons.keyboard_arrow_right_rounded, color: crm.accent),
              onPressed: () => onMonth(DateTime(month.year, month.month + 1)),
            ),
            IconButton(
              tooltip: 'Pick a month range (e.g. Mar–Aug)',
              icon: Icon(Icons.date_range_rounded, color: crm.accent),
              onPressed: onPickRange,
            ),
          ],
        ],
      ),
    );

    final basisToggle = Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: crm.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: crm.border.faded(0.6)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        _seg('Event date', eventBasis, crm, () => onBasis(true)),
        _seg('Booking date', !eventBasis, crm, () => onBasis(false)),
      ]),
    );

    final search = SizedBox(
      height: 44,
      child: TextField(
        onChanged: onSearch,
        style: const TextStyle(fontSize: 13),
        decoration: InputDecoration(
          hintText: 'Search customer, phone, package, no…',
          hintStyle: TextStyle(fontSize: 13, color: crm.textSecondary),
          prefixIcon: Icon(Icons.search_rounded, size: 18, color: crm.textSecondary),
          contentPadding: EdgeInsets.zero,
          filled: true,
          fillColor: crm.surface,
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: crm.border.faded(0.7))),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: crm.accent)),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(children: [
        LayoutBuilder(builder: (ctx, c) {
        if (c.maxWidth >= 720) {
          return Row(children: [
            Expanded(flex: 2, child: monthBar),
            10.w,
            basisToggle,
            10.w,
            Expanded(flex: 2, child: search),
          ]);
        }
        return Column(children: [
          monthBar,
          10.h,
          Row(children: [Expanded(child: basisToggle)]),
          10.h,
          search,
        ]);
      }),
        10.h,
        Align(
          alignment: Alignment.centerLeft,
          child: FilterChip(
            avatar: Icon(Icons.auto_awesome_rounded, size: 16, color: secondLookOnly ? crm.primary : crm.textSecondary),
            label: Text('Took second look ($secondLookCount)'),
            selected: secondLookOnly,
            onSelected: onSecondLook,
          ),
        ),
      ]),
    );
  }

  Widget _seg(String label, bool selected, CrmTheme crm, VoidCallback onTap) {
    // Content-sized (no Expanded) so it can live inside a mainAxisSize.min Row
    // without triggering an unbounded-constraints RenderFlex error.
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 16),
        decoration: BoxDecoration(
          color: selected ? crm.primary.withValues(alpha: 0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: selected ? crm.primary.withValues(alpha: 0.5) : Colors.transparent),
        ),
        child: Text(label,
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: selected ? crm.primary : crm.textSecondary)),
      ),
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats({
    required this.count,
    required this.revenue,
    required this.advance,
    required this.balance,
    required this.cancelled,
    required this.crm,
    this.waiting = 0,
    this.notCounted = 0,
    this.freeWorks = 0,
    this.valueGiven = 0,
  });
  final int count;
  final double revenue;
  final double advance;
  final double balance;
  final int cancelled;
  final int waiting;
  final int notCounted;
  final int freeWorks;
  final double valueGiven;
  final CrmTheme crm;

  @override
  Widget build(BuildContext context) {
    final tiles = <Widget>[
      _tile('Bookings', '$count', Icons.event_note_rounded, crm.accent),
      _tile('Revenue', _money(revenue), Icons.payments_rounded, crm.success),
      _tile('Advance', _money(advance), Icons.savings_rounded, crm.primary),
      _tile('Balance', _money(balance), Icons.account_balance_wallet_rounded, crm.warning),
      if (waiting > 0) _tile('Waiting to confirm', '$waiting', Icons.hourglass_top_rounded, crm.warning),
      if (cancelled > 0) _tile('Cancelled', '$cancelled', Icons.cancel_outlined, crm.destructive),
      if (freeWorks > 0)
        _tile('Free works · value ${_money(valueGiven)}', '$freeWorks', Icons.volunteer_activism_outlined, const Color(0xFF7C3AED)),
      if (notCounted > 0) _tile('Not in sales totals', '$notCounted', Icons.person_off_outlined, crm.textSecondary),
    ];
    return LayoutBuilder(builder: (ctx, c) {
      final perRow = c.maxWidth >= 900 ? tiles.length : (c.maxWidth >= 520 ? 3 : 2);
      const gap = 10.0;
      final w = (c.maxWidth - gap * (perRow - 1)) / perRow;
      return Wrap(spacing: gap, runSpacing: gap, children: tiles.map((t) => SizedBox(width: w, child: t)).toList());
    });
  }

  Widget _tile(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: crm.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: crm.border.faded(0.6)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 16, color: color),
          ),
          10.h,
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: crm.textPrimary, letterSpacing: -0.4)),
          ),
          3.h,
          Text(label, style: TextStyle(fontSize: 11, color: crm.textSecondary, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({required this.booking, required this.eventBasis, required this.crm});
  final Booking booking;
  final bool eventBasis;
  final CrmTheme crm;

  Color get _statusColor {
    final s = booking.status.toLowerCase();
    if (_isCancelled(s)) return crm.destructive;
    if (s == 'completed' || s == 'confirmed') return crm.success;
    return crm.warning;
  }

  @override
  Widget build(BuildContext context) {
    final balance = _balanceOf(booking);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: crm.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: crm.border.faded(0.8)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.customerName.trim().isEmpty ? 'Unknown' : booking.customerName.trim(),
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    2.h,
                    Text(
                      '${booking.displayBookingNumber} · ${booking.service.isEmpty ? 'Package' : booking.service}',
                      style: TextStyle(fontSize: 12, color: crm.textSecondary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              8.w,
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: _statusColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
                child: Text(booking.status.toUpperCase(),
                    style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: _statusColor)),
              ),
            ],
          ),
          10.h,
          Wrap(spacing: 8, runSpacing: 8, children: [
            _chip(Icons.celebration_outlined, 'Event: ${_fmtDate(booking.bookingDate)}', crm.accent, highlight: eventBasis),
            _chip(Icons.bookmark_added_outlined, 'Booked: ${_fmtDate(booking.createdAt ?? booking.bookingDate)}', crm.primary, highlight: !eventBasis),
          ]),
          10.h,
          _Details(booking: booking, crm: crm),
          const Divider(height: 22),
          // a free work is charged nothing: its value given, not a total / advance / balance
          if (booking.isNonPaying)
            Row(
              key: ValueKey('monthly_free_${booking.id}'),
              children: [
                Expanded(child: _kv(workTypeTag(booking.workType), 'Charged ₹0', const Color(0xFF7C3AED))),
                Expanded(child: _kv('Value given', _money(booking.valueGiven), crm.textPrimary)),
              ],
            )
          else
            Row(
              children: [
                Expanded(child: _kv('Total', _money(booking.totalPrice), crm.textPrimary)),
                Expanded(child: _kv('Advance', _money(booking.advanceAmount), crm.success)),
                Expanded(child: _kv('Balance', _money(balance), balance > 0 ? crm.warning : crm.textSecondary)),
              ],
            ),
        ],
      ),
    );
  }

  Widget _chip(IconData icon, String label, Color color, {bool highlight = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: highlight ? 0.14 : 0.06),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: color.withValues(alpha: highlight ? 0.5 : 0.2)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 12, color: color),
        5.w,
        Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
      ]),
    );
  }

  Widget _kv(String k, String v, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(k, style: TextStyle(fontSize: 10.5, color: crm.textSecondary)),
        2.h,
        Text(v, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: color)),
      ],
    );
  }
}

/// Package(s) taken and every add-on on the booking; second-look add-ons are
/// highlighted so they stand out from the rest.
class _Details extends StatelessWidget {
  const _Details({required this.booking, required this.crm});
  final Booking booking;
  final CrmTheme crm;

  @override
  Widget build(BuildContext context) {
    final packages = bookingPackages(booking);
    final addons = bookingAddons(booking);
    final style = TextStyle(fontSize: 12, color: crm.textPrimary);
    final label = TextStyle(fontSize: 10.5, color: crm.textSecondary, fontWeight: FontWeight.w700);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(packages.length > 1 ? 'PACKAGES' : 'PACKAGE', style: label),
        4.h,
        for (final p in packages)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text(packageLabel(p), style: style),
          ),
        if (addons.isNotEmpty) ...[
          8.h,
          Text('ADD-ONS', style: label),
          4.h,
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final a in addons)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: (isSecondLookAddon(a) ? crm.accent : crm.textSecondary).withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: (isSecondLookAddon(a) ? crm.accent : crm.textSecondary).withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    addonLabel(a),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: isSecondLookAddon(a) ? FontWeight.w800 : FontWeight.w600,
                      color: isSecondLookAddon(a) ? crm.accent : crm.textSecondary,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
