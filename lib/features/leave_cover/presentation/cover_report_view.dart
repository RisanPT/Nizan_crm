import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/allocation/services/allocation_service.dart' show istDayIso;
import 'package:nizan_crm/features/leave_cover/data/leave_cover.dart';
import 'package:nizan_crm/features/leave_cover/services/leave_cover_service.dart';

/// EMERGENCY LEAVE REPORT (Emergency cover → Report): per artist for a month — how many emergency leaves (by the day they start), the
/// days and the loss of pay HR settled, the works they hit and how those went (covered / handled / missed), the time to find cover, and
/// whether the clients were told. The 5-Pillar evaluation shows the same numbers for one person (Commitment / Responsibility).
class CoverReportView extends ConsumerStatefulWidget {
  const CoverReportView({super.key, this.now});

  /// Tests only: "today".
  final DateTime? now;

  @override
  ConsumerState<CoverReportView> createState() => _CoverReportViewState();
}

class _CoverReportViewState extends ConsumerState<CoverReportView> {
  late DateTime _month = () {
    final t = DateTime.parse(istDayIso(widget.now ?? DateTime.now()));
    return DateTime(t.year, t.month);
  }();

  (String, String) get _range {
    String iso(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
    return (iso(_month), iso(DateTime(_month.year, _month.month + 1, 0)));
  }

  void _shift(int by) => setState(() => _month = DateTime(_month.year, _month.month + by));

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final r = ref.watch(coverReportProvider(_range));
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        IconButton(key: const Key('cover_report_prev'), tooltip: 'Previous month', onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left_rounded)),
        Text(DateFormat('MMMM yyyy').format(_month), key: const Key('cover_report_month'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: crm.textPrimary)),
        IconButton(key: const Key('cover_report_next'), tooltip: 'Next month', onPressed: () => _shift(1), icon: const Icon(Icons.chevron_right_rounded)),
        const Spacer(),
        if (wide) Text('By the day the leave starts', style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
      ]),
      const SizedBox(height: 8),
      r.when(
        loading: () => const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
        error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(coverReportProvider(_range))),
        data: (d) => d.artists.isEmpty
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Center(child: Text('No emergency leave in ${DateFormat('MMMM yyyy').format(_month)}.', style: TextStyle(fontSize: 14, color: crm.textSecondary))),
              )
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _Totals(t: d.totals),
                const SizedBox(height: 14),
                if (wide) _Table(rows: d.artists) else for (final a in d.artists) _ArtistCard(r: a),
                const SizedBox(height: 10),
                Text(
                  'Covered: another artist was put on. Handled: sorted without a swap (the note says how). Missed: the day passed with nobody on it. '
                  'Loss of pay: as HR settled it ("pay to review" until then).',
                  style: TextStyle(fontSize: 12, color: crm.textSecondary),
                ),
              ]),
      ),
    ]);
  }
}

/// Loss of pay as HR settled it — "Pay to review" while none is settled yet, "1 + 1 to review" when some is.
String _lopText(CoverReportRow r) {
  if (r.payPending == 0) return coverNum(r.lopDays);
  if (r.lopDays == 0) return 'Pay to review';
  return '${coverNum(r.lopDays)} + ${r.payPending} to review';
}

class _Totals extends StatelessWidget {
  const _Totals({required this.t});
  final CoverReportRow t;
  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    Widget tile(String key, String label, String value, {String sub = '', Color? color}) => Container(
          key: Key('cover_report_total_$key'),
          width: 150,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: crm.border)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(fontSize: 12, color: crm.textSecondary)),
            const SizedBox(height: 2),
            Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color ?? crm.textPrimary)),
            if (sub.isNotEmpty) Text(sub, style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
          ]),
        );
    return Wrap(spacing: 10, runSpacing: 10, children: [
      tile('leaves', 'Emergency leaves', '${t.leaves}', sub: '${t.artists} ${t.artists == 1 ? 'artist' : 'artists'}'),
      tile('days', 'Days', coverNum(t.days), sub: [if (t.lopDays > 0 || t.payPending == 0) '${coverNum(t.lopDays)} loss of pay', if (t.payPending > 0) '${t.payPending} pay to review'].join(' · ')),
      tile('works', 'Works hit', '${t.works}', sub: '${t.covered} covered · ${t.handled} handled'),
      tile('missed', 'Missed', '${t.missed}', color: t.missed > 0 ? crm.destructive : null, sub: t.open > 0 ? '${t.open} still open' : ''),
      tile('time', 'Time to cover', coverMinutesText(t.avgCoverMinutes), sub: 'average'),
      tile('told', 'Clients told', '${t.clientTold}', sub: 'of ${t.covered} covered'),
    ]);
  }
}

class _Table extends StatelessWidget {
  const _Table({required this.rows});
  final List<CoverReportRow> rows;
  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    const cols = ['Artist', 'Leaves', 'Days', 'Loss of pay', 'Works', 'Covered', 'Handled', 'Missed', 'Time to cover', 'Clients told'];
    const flex = [3, 1, 1, 2, 1, 1, 1, 1, 2, 2];
    Widget cell(int i, Widget child) => Expanded(flex: flex[i], child: Align(alignment: i == 0 ? Alignment.centerLeft : Alignment.centerRight, child: child));
    TextStyle num0 = TextStyle(fontSize: 13.5, color: crm.textPrimary);
    return Container(
      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: crm.border)),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        Container(
          color: crm.background,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(children: [for (var i = 0; i < cols.length; i++) cell(i, Text(cols[i], style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: crm.textSecondary)))]),
        ),
        for (final r in rows)
          Container(
            key: Key('cover_report_row_${r.employeeId}'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: crm.border.withValues(alpha: 0.6)))),
            child: Row(children: [
              cell(0, Text(r.name, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: crm.textPrimary))),
              cell(1, Text('${r.leaves}', style: num0)),
              cell(2, Text(coverNum(r.days), style: num0)),
              cell(3, Text(_lopText(r), style: TextStyle(fontSize: 13.5, color: r.payPending > 0 ? crm.warning : crm.textPrimary))),
              cell(4, Text('${r.works}', style: num0)),
              cell(5, Text('${r.covered}', style: num0)),
              cell(6, Text('${r.handled}', style: num0)),
              cell(7, Text('${r.missed}', style: TextStyle(fontSize: 13.5, fontWeight: r.missed > 0 ? FontWeight.w800 : FontWeight.w400, color: r.missed > 0 ? crm.destructive : crm.textPrimary))),
              cell(8, Text(coverMinutesText(r.avgCoverMinutes), style: num0)),
              cell(9, Text('${r.clientTold} of ${r.covered}', style: num0)),
            ]),
          ),
      ]),
    );
  }
}

class _ArtistCard extends StatelessWidget {
  const _ArtistCard({required this.r});
  final CoverReportRow r;
  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final lines = [
      '${r.leaves} ${r.leaves == 1 ? 'leave' : 'leaves'} · ${coverNum(r.days)} ${r.days == 1 ? 'day' : 'days'} · ${_lopText(r)}${r.payPending > 0 || r.lopDays == 0 ? '' : ' loss of pay'}',
      '${r.works} ${r.works == 1 ? 'work' : 'works'}: ${r.covered} covered, ${r.handled} handled, ${r.missed} missed${r.open > 0 ? ', ${r.open} open' : ''}',
      'Time to cover ${coverMinutesText(r.avgCoverMinutes)} · clients told ${r.clientTold} of ${r.covered}',
    ];
    return Container(
      key: Key('cover_report_row_${r.employeeId}'),
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: r.missed > 0 ? crm.destructive.withValues(alpha: 0.5) : crm.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(r.name, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: crm.textPrimary)),
        for (final l in lines) Text(l, style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
      ]),
    );
  }
}
