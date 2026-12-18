import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/sales/data/sales_overview.dart';
import 'package:nizan_crm/features/sales/presentation/widgets/sales_overview_widgets.dart';
import 'package:nizan_crm/features/sales/services/sales_overview_service.dart';
import 'package:nizan_crm/core/config/work_type.dart';

// The bookings behind the Sales Dashboard's "Bookings made" figure: every booking made in the period, the ones it counts first,
// then the ones it leaves out with the reason — so the figure can be checked booking by booking, and against Sales → Monthly
// Bookings by booking date, which lists all of them.

const _bucketOrder = ['counted', 'waiting', 'cancelled', 'non_paying', 'not_counted'];

({String title, String why, Color color}) _bucketInfo(String bucket) => switch (bucket) {
      'waiting' => (
          title: 'Waiting to be confirmed',
          why: 'A booking request (or draft) not confirmed yet — it is counted once it is confirmed.',
          color: const Color(0xFFB45309),
        ),
      'cancelled' => (
          title: 'Cancelled, rejected or lost',
          why: 'Never a sale.',
          color: const Color(0xFFDC2626),
        ),
      'non_paying' => (
          title: 'Free works (not sales)',
          why: 'Influencer collaborations, marketing shoots and complimentary works — charged nothing. '
              'The amount is the value given; their costs count as marketing cost.',
          color: const Color(0xFF7C3AED),
        ),
      'not_counted' => (
          title: 'Not in sales totals',
          why: 'Entered by a user switched out of sales totals (Settings → Users).',
          color: const Color(0xFF64748B),
        ),
      _ => (
          title: 'Counted',
          why: 'The bookings in the figure.',
          color: const Color(0xFF16A34A),
        ),
    };

String _day(String ymd) {
  final d = DateTime.tryParse(ymd);
  return d == null ? '—' : DateFormat('d MMM yyyy').format(d);
}

/// Opens the list for the dashboard's window [q]. [onOpenMonthly] (when the user may open Monthly Bookings) opens that screen on
/// booking date for the same days.
Future<void> showSalesBookingsCheck(
  BuildContext context, {
  required SalesOverviewQuery q,
  String salespersonName = '',
  VoidCallback? onOpenMonthly,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _BookingsCheckDialog(q: q, salespersonName: salespersonName, onOpenMonthly: onOpenMonthly),
  );
}

class _BookingsCheckDialog extends ConsumerWidget {
  const _BookingsCheckDialog({required this.q, required this.salespersonName, this.onOpenMonthly});
  final SalesOverviewQuery q;
  final String salespersonName;
  final VoidCallback? onOpenMonthly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final async = ref.watch(salesBookingCheckProvider(q));
    final size = MediaQuery.sizeOf(context);
    final narrow = size.width < 600;
    return Dialog(
      key: const ValueKey('sales-bookings-check'),
      insetPadding: EdgeInsets.symmetric(horizontal: narrow ? 10 : 40, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 680, maxHeight: size.height * 0.86),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(
                  child: Text('Bookings made ${rangeLabel(q.from, q.to)}',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: crm.textPrimary)),
                ),
                IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ]),
              Text(
                'Counted on the day each booking was made (not its event date)'
                '${salespersonName.isEmpty ? '' : ', credited to $salespersonName'}. '
                'Monthly Bookings → Booking date lists the same bookings.',
                style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: async.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(salesBookingCheckProvider(q))),
                  data: (list) => _body(context, crm, list),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (onOpenMonthly != null)
                    OutlinedButton.icon(
                      key: const ValueKey('sales-bookings-check-monthly'),
                      onPressed: () {
                        Navigator.of(context).pop();
                        onOpenMonthly!();
                      },
                      icon: const Icon(Icons.calendar_month_outlined, size: 18),
                      label: const Text('Open in Monthly Bookings'),
                    ),
                  FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, CrmTheme crm, BookingCheckList list) {
    final c = list.check;
    if (list.bookings.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Center(child: Text('No bookings were made in this period.', style: TextStyle(color: crm.textSecondary))),
      );
    }
    final groups = {for (final k in _bucketOrder) k: list.bookings.where((b) => b.bucket == k).toList()};
    final counts = {
      'counted': c.counted,
      'waiting': c.waiting,
      'cancelled': c.cancelled,
      'non_paying': c.nonPaying,
      'not_counted': c.notCounted,
    };
    return ListView(
      shrinkWrap: true,
      children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final k in _bucketOrder)
            if (k == 'counted' || (counts[k] ?? 0) > 0) _chip(k, counts[k] ?? 0),
          _plain(crm, 'Made in all: ${c.total}'),
        ]),
        if (list.truncated)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Showing the newest ${list.bookings.length} — pick a shorter period to see every one.',
                style: TextStyle(fontSize: 12, color: crm.textSecondary)),
          ),
        for (final k in _bucketOrder)
          if (groups[k]!.isNotEmpty) ...[
            const SizedBox(height: 14),
            _sectionHeader(crm, k, groups[k]!),
            for (final b in groups[k]!) _row(crm, b),
          ],
      ],
    );
  }

  Widget _chip(String bucket, int n) {
    final info = _bucketInfo(bucket);
    return Container(
      key: ValueKey('check-chip-$bucket'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: info.color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
      child: Text('${info.title}: $n', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: info.color)),
    );
  }

  Widget _plain(CrmTheme crm, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(border: Border.all(color: crm.border), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(fontSize: 12, color: crm.textSecondary)),
      );

  Widget _sectionHeader(CrmTheme crm, String bucket, List<CheckBooking> rows) {
    final info = _bucketInfo(bucket);
    // a free work's amount is its value given (it is charged nothing)
    final value = rows.fold<double>(0, (s, b) => s + (b.bucket == 'non_paying' ? b.valueGiven : b.orderValue));
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(width: 4, height: 16, decoration: BoxDecoration(color: info.color, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 8),
            Expanded(
              child: Text('${info.title} · ${rows.length}',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: crm.textPrimary)),
            ),
            Text(fullMoney(value), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: crm.textSecondary)),
          ]),
          Padding(
            padding: const EdgeInsets.only(left: 12, top: 2),
            child: Text(info.why, style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
          ),
        ],
      ),
    );
  }

  Widget _row(CrmTheme crm, CheckBooking b) {
    final name = b.customerName.isEmpty ? 'Booking' : b.customerName;
    final meta = [
      'Booked ${_day(b.bookedOn)}',
      if (b.eventOn.isNotEmpty) 'Event ${_day(b.eventOn)}',
      if (b.salesperson.isNotEmpty) b.salesperson,
      if (b.status.isNotEmpty) b.status[0].toUpperCase() + b.status.substring(1),
      if (isNonPayingWorkType(b.workType)) workTypeLabel(b.workType),
    ].join(' · ');
    final free = b.bucket == 'non_paying';
    return Container(
      key: ValueKey('check-row-${b.id}'),
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(border: Border.all(color: crm.border), borderRadius: BorderRadius.circular(10)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(b.bookingNumber.isEmpty ? name : '${b.bookingNumber} · $name',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: crm.textPrimary)),
                const SizedBox(height: 2),
                Text(meta, style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(free ? fullMoney(b.valueGiven) : fullMoney(b.orderValue),
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: crm.textPrimary)),
              if (free) Text('value given', style: TextStyle(fontSize: 11, color: crm.textSecondary)),
              if (b.advance > 0)
                Text('adv ${fullMoney(b.advance)}', style: TextStyle(fontSize: 11, color: crm.textSecondary)),
            ],
          ),
        ],
      ),
    );
  }
}
