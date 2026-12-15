import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/sales/controllers/lead_controller.dart';
import 'package:nizan_crm/features/sales/presentation/widgets/lead_advanced_filters.dart';
import 'package:nizan_crm/features/sales/utils/lead_demand_pdf.dart';
import 'package:nizan_crm/features/sales/utils/lead_excel_export.dart';

/// What "Most demanded" answers: the leads of a row (its event dates — a day or a month — or its place), and the Advanced filters
/// changed inside it ([filters]; null = not changed). Closed with no row picked and nothing changed → null.
class LeadDemandPick {
  const LeadDemandPick.dates(DateTime this.from, DateTime this.to, {this.filters}) : place = '';
  const LeadDemandPick.place(this.place, {this.filters})
      : from = null,
        to = null;
  const LeadDemandPick.filtersOnly(AdvancedLeadFilter this.filters)
      : from = null,
        to = null,
        place = '';
  final DateTime? from, to;
  final String place;
  final AdvancedLeadFilter? filters;
}

/// Leads → "Most demanded": the event dates clients ask for most (or the places, or the months), for the list's filters — tap a row
/// to see its leads; ⬇ downloads the list (Excel / PDF); the sliders change the Advanced filters here (and, on the way back, the list's).
/// [listFiltersInWords]: the list's own filters (status, source, staff, month, search) in words, for the downloaded files.
Future<LeadDemandPick?> showLeadDemand(
  BuildContext context, {
  required LeadFilter base,
  List<String> listFiltersInWords = const [],
  List<String> eventTypes = const [],
}) {
  final phone = MediaQuery.sizeOf(context).width < 600;
  return showDialog<LeadDemandPick>(
    context: context,
    builder: (_) => _LeadDemandDialog(base: base, listFiltersInWords: listFiltersInWords, eventTypes: eventTypes, fullScreen: phone),
  );
}

class _LeadDemandDialog extends ConsumerStatefulWidget {
  const _LeadDemandDialog({required this.base, this.listFiltersInWords = const [], this.eventTypes = const [], this.fullScreen = false});
  final LeadFilter base;
  final List<String> listFiltersInWords, eventTypes;
  final bool fullScreen;
  @override
  ConsumerState<_LeadDemandDialog> createState() => _LeadDemandDialogState();
}

const _views = {'date': 'Dates', 'place': 'Places', 'month': 'Months'};
const _viewIcons = {'date': Icons.calendar_today_outlined, 'place': Icons.location_on_outlined, 'month': Icons.calendar_month_outlined};
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "In 65 days", "Tomorrow", "Today", "12 days ago" — from today to [day].
String whenFromToday(DateTime day, [DateTime? now]) {
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  final d = DateTime(day.year, day.month, day.day).difference(today).inDays;
  if (d == 0) return 'Today';
  if (d == 1) return 'Tomorrow';
  if (d == -1) return 'Yesterday';
  return d > 0 ? 'In $d days' : '${-d} days ago';
}

class _LeadDemandDialogState extends ConsumerState<_LeadDemandDialog> {
  String _by = 'date';
  int _window = 1; // Next 90 days
  bool _saving = false;
  bool _showAll = false;
  late LeadFilter _base = widget.base;
  bool _filtersChanged = false;

  AdvancedLeadFilter get _advanced => _base.advanced;
  List<String> get _filtersInWords => [...widget.listFiltersInWords, for (final (k, label) in _advanced.parts) if (k != 'event') label];

  /// The sliders: the Advanced filters, here without the event dates (the window sets them) and without their own download.
  Future<void> _openFilters() async {
    final r = await showLeadAdvancedFilters(context, current: _advanced, eventTypes: widget.eventTypes, showEventDates: false, allowDownload: false);
    if (r == null || !mounted || r.filters == _advanced) return;
    final b = _base;
    setState(() {
      _base = LeadFilter(
        page: b.page,
        limit: b.limit,
        search: b.search,
        status: b.status,
        source: b.source,
        salesperson: b.salesperson,
        month: b.month,
        priority: b.priority,
        advanced: r.filters.withEventDates(b.advanced.eventFrom, b.advanced.eventTo),
      );
      _filtersChanged = true;
      _showAll = false;
    });
  }

  void _close([LeadDemandPick? pick]) => Navigator.of(context).pop(pick ?? (_filtersChanged ? LeadDemandPick.filtersOnly(_advanced) : null));

  /// The list on screen as Excel (two sheets) or a PDF report.
  Future<void> _download(LeadDemand d, String format) async {
    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      final windowLabel = kLeadDemandWindows[_window].$1;
      final name = 'most-demanded-${_views[_by]!.toLowerCase()}-${leadFileTag(now)}.$format';
      if (format == 'pdf') {
        Uint8List? logo;
        try {
          logo = (await rootBundle.load('assets/images/teamn_logo.png')).buffer.asUint8List();
        } catch (_) {
          logo = null; // the report without the mark
        }
        final bytes = await demandPdf(d, filters: _filtersInWords, windowLabel: windowLabel, at: now, logo: logo);
        await ref.read(leadPdfSaverProvider)(name, bytes);
      } else {
        await ref.read(leadXlsxSaverProvider)(name, demandXlsx(d, filters: _filtersInWords, windowLabel: windowLabel, at: now));
      }
      if (mounted) showSuccessSnackBar(context, 'Downloaded $name');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final window = demandWindowOf(_by, kLeadDemandWindows[_window], DateTime.now());
    final key = (base: _base, window: window);
    final async = ref.watch(leadDemandProvider(key));
    final d = async.value;

    final body = Stack(children: [
      // a soft maroon glow at the top right
      Positioned(
        top: -120,
        right: -100,
        child: IgnorePointer(
          child: Container(
            width: 340,
            height: 340,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [crm.primary.withValues(alpha: 0.16), crm.primary.withValues(alpha: 0)]),
            ),
          ),
        ),
      ),
      CustomScrollView(slivers: [
        SliverToBoxAdapter(child: _header(crm, d)),
        SliverToBoxAdapter(child: _tabs(crm)),
        SliverToBoxAdapter(child: _windows(crm)),
        ...async.when(
          loading: () => [const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator())))],
          error: (e, _) => [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: AppErrorView(error: e, compact: true, onRetry: () => ref.invalidate(leadDemandProvider(key))),
              ),
            ),
          ],
          data: (d) => _content(crm, d),
        ),
      ]),
    ]);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: widget.fullScreen
          ? Dialog.fullscreen(backgroundColor: crm.background, child: SafeArea(child: body))
          : Dialog(
              backgroundColor: crm.background,
              clipBehavior: Clip.antiAlias,
              insetPadding: const EdgeInsets.all(20),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720, maxHeight: 900), child: body),
            ),
    );
  }

  // ── the top ────────────────────────────────────────────────────────────────

  Widget _roundButton(CrmTheme crm, {required Widget child, Key? key}) => Container(
        key: key,
        width: widget.fullScreen ? 40 : 44,
        height: widget.fullScreen ? 40 : 44,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: crm.primary.withValues(alpha: 0.10), blurRadius: 12, offset: const Offset(0, 4))],
        ),
        child: Center(child: child),
      );

  Widget _header(CrmTheme crm, LeadDemand? d) {
    final n = _advanced.parts.where((p) => p.$1 != 'event').length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 14, 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: widget.fullScreen ? 44 : 48,
          height: widget.fullScreen ? 44 : 48,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(colors: [crm.primary, Color.lerp(crm.primary, Colors.black, 0.25)!], begin: Alignment.topLeft, end: Alignment.bottomRight),
          ),
          child: const Icon(Icons.local_fire_department_rounded, color: Colors.white, size: 26),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text('Most Demanded', maxLines: 1, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: crm.textPrimary, height: 1.15)),
            ),
            const SizedBox(height: 3),
            Text('The event dates clients ask for most, with the filters you have set.', style: TextStyle(fontSize: 12.5, color: crm.textSecondary, height: 1.35)),
          ]),
        ),
        const SizedBox(width: 8),
        PopupMenuButton<String>(
          key: const Key('demand_download'),
          tooltip: 'Download this list',
          enabled: !_saving && d != null && d.rows.isNotEmpty,
          onSelected: (f) => _download(d!, f),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          itemBuilder: (_) => [
            for (final (fmt, title, about) in const [
              ('xlsx', 'Excel (.xlsx)', 'The list, ready to sort and filter'),
              ('pdf', 'PDF report', 'The totals and the list, ready to share'),
            ])
              PopupMenuItem(
                key: Key('demand_download_$fmt'),
                value: fmt,
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(fmt == 'pdf' ? Icons.picture_as_pdf_outlined : Icons.table_chart_outlined, color: crm.primary),
                  title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(about, style: const TextStyle(fontSize: 11.5)),
                ),
              ),
          ],
          child: _roundButton(
            crm,
            child: _saving
                ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: crm.primary))
                : Icon(Icons.download_rounded, color: d != null && d.rows.isNotEmpty ? crm.textPrimary : crm.textSecondary.withValues(alpha: 0.5)),
          ),
        ),
        const SizedBox(width: 8),
        Tooltip(
          message: 'Advanced filters',
          child: InkWell(
            key: const Key('demand_filters'),
            customBorder: const CircleBorder(),
            onTap: _openFilters,
            child: Badge(
              isLabelVisible: n > 0,
              label: Text('$n'),
              backgroundColor: crm.primary,
              child: _roundButton(crm, child: Icon(Icons.tune_rounded, color: crm.textPrimary)),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Tooltip(
          message: 'Close',
          child: InkWell(
            key: const Key('demand_close'),
            customBorder: const CircleBorder(),
            onTap: _close,
            child: _roundButton(crm, child: Icon(Icons.close_rounded, color: crm.textSecondary, size: 20)),
          ),
        ),
      ]),
    );
  }

  Widget _tabs(CrmTheme crm) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Row(children: [
              for (final (i, e) in _views.entries.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: _Pill(
                    key: Key('demand_by_${e.key}'),
                    selected: _by == e.key,
                    icon: _viewIcons[e.key]!,
                    label: e.value,
                    big: true,
                    onTap: () => setState(() {
                      _by = e.key;
                      _showAll = false;
                    }),
                  ),
                ),
              ],
            ]),
          ),
        ),
      );

  Widget _windows(CrmTheme crm) => SizedBox(
        height: 52,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          children: [
            for (final (i, w) in kLeadDemandWindows.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              _Pill(
                key: Key('demand_window_$i'),
                selected: _window == i,
                icon: _window == i ? Icons.check_rounded : null,
                label: w.$1,
                onTap: () => setState(() {
                  _window = i;
                  _showAll = false;
                }),
              ),
            ],
          ],
        ),
      );

  // ── the content ────────────────────────────────────────────────────────────

  List<Widget> _content(CrmTheme crm, LeadDemand d) {
    final notes = [
      if (d.undated > 0)
        '${d.undated} lead${d.undated == 1 ? '' : 's'} still on the day ${d.undated == 1 ? 'it' : 'they'} came in (no event date chosen) — not counted.',
      if (d.by == 'place' && d.noPlace > 0) '${d.noPlace} lead${d.noPlace == 1 ? '' : 's'} with no district or location — not listed.',
      if (d.by != 'place') '"Works booked" = confirmed works already on that ${d.by == 'month' ? 'month' : 'day'}.',
    ];
    final notesView = SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
      sliver: SliverList.list(children: [for (final n in notes) Text(n, style: TextStyle(fontSize: 11.5, color: crm.textSecondary, height: 1.4))]),
    );
    final summary = SliverToBoxAdapter(child: _summary(crm, d));
    if (d.rows.isEmpty) {
      return [
        summary,
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: Column(children: [
              Icon(Icons.event_busy_outlined, size: 40, color: crm.primary.withValues(alpha: 0.4)),
              const SizedBox(height: 8),
              Text('No lead asks for a date in these days yet.', key: const Key('demand_empty'), textAlign: TextAlign.center, style: TextStyle(color: crm.textSecondary, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
        notesView,
      ];
    }
    final top = d.rows.take(3).toList();
    final rest = d.rows.skip(3).toList();
    final shown = _showAll ? rest : rest.take(5).toList();
    final most = d.rows.first.leads;
    final pastWindow = kLeadDemandWindows[_window].$2 < 0;
    final restTitle = d.by == 'place' ? 'More Places' : d.by == 'month' ? 'More Months' : (pastWindow ? 'Earlier Demand' : 'Upcoming Demand');
    return [
      summary,
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        sliver: SliverList.list(children: [for (final (i, r) in top.indexed) _TopCard(rank: i + 1, row: r, by: d.by, most: most, onTap: () => _pick(r))]),
      ),
      if (rest.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
            child: Row(children: [
              Icon(Icons.bar_chart_rounded, color: crm.textPrimary, size: 22),
              const SizedBox(width: 8),
              Expanded(child: Text(restTitle, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: crm.textPrimary))),
              if (rest.length > 5)
                TextButton(
                  key: const Key('demand_view_all'),
                  onPressed: () => setState(() => _showAll = !_showAll),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(_showAll ? 'Show less' : 'View All', style: TextStyle(color: crm.primary, fontWeight: FontWeight.w700)),
                    const SizedBox(width: 4),
                    Icon(_showAll ? Icons.expand_less_rounded : Icons.arrow_forward_rounded, size: 18, color: crm.primary),
                  ]),
                ),
            ]),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.list(children: [for (final r in shown) _RestRow(row: r, by: d.by, onTap: () => _pick(r))]),
        ),
      ],
      notesView,
    ];
  }

  void _pick(LeadDemandRow r) {
    final days = r.eventDays;
    final f = _filtersChanged ? _advanced : null;
    _close(days != null ? LeadDemandPick.dates(days.$1, days.$2, filters: f) : LeadDemandPick.place(r.label, filters: f));
  }

  Widget _summary(CrmTheme crm, LeadDemand d) {
    final t = d.totals;
    final w = kLeadDemandWindows[_window].$1;
    final headline = w.startsWith('Next ') ? _title(w.substring(5)) : _title(w);
    final parts = [
      '${t.leads} lead${t.leads == 1 ? '' : 's'}',
      '${t.open} open',
      if (t.hot > 0) '${t.hot} hot',
      '${t.works} work${t.works == 1 ? '' : 's'} booked',
    ];
    final line = d.trendLine();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Container(
        key: const Key('demand_summary'),
        padding: const EdgeInsets.fromLTRB(16, 16, 0, 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(colors: [crm.primary.withValues(alpha: 0.10), crm.primary.withValues(alpha: 0.04)]),
          boxShadow: [BoxShadow(color: crm.primary.withValues(alpha: 0.06), blurRadius: 14, offset: const Offset(0, 6))],
        ),
        child: Row(children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.85), shape: BoxShape.circle),
            child: Icon(Icons.local_fire_department_rounded, color: crm.primary, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            flex: 3,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(headline, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: crm.textPrimary, height: 1.1)),
              const SizedBox(height: 4),
              Wrap(
                key: const Key('demand_totals'),
                spacing: 6,
                runSpacing: 2,
                children: [
                  for (final (i, p) in parts.indexed) Text(i == 0 ? p : '•  $p', style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
                ],
              ),
            ]),
          ),
          if (line.length > 1)
            Expanded(
              flex: 2,
              child: SizedBox(height: 56, child: CustomPaint(key: const Key('demand_trend'), painter: _TrendPainter(line, crm.primary))),
            )
          else
            const SizedBox(width: 16),
        ]),
      ),
    );
  }

  static String _title(String s) => s.split(' ').map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}').join(' ');
}

// ── pieces ───────────────────────────────────────────────────────────────────

class _Pill extends StatelessWidget {
  const _Pill({super.key, required this.selected, required this.label, required this.onTap, this.icon, this.big = false});
  final bool selected, big;
  final String label;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final fg = selected ? Colors.white : crm.textPrimary;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: onTap,
        child: Ink(
          padding: EdgeInsets.symmetric(horizontal: big ? 12 : 16, vertical: big ? 13 : 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            color: selected ? null : Colors.white,
            gradient: selected ? LinearGradient(colors: [crm.primary, Color.lerp(crm.primary, Colors.black, 0.22)!]) : null,
            border: selected ? null : Border.all(color: crm.border.withValues(alpha: 0.7)),
            boxShadow: [BoxShadow(color: (selected ? crm.primary : Colors.black).withValues(alpha: selected ? 0.22 : 0.04), blurRadius: selected ? 12 : 8, offset: const Offset(0, 4))],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
            if (icon != null) ...[Icon(icon, size: big ? 19 : 16, color: fg), SizedBox(width: big ? 8 : 6)],
            Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: big ? 14.5 : 13))),
          ]),
        ),
      ),
    );
  }
}

/// "26 open · 🔥 1 hot · ✓ 10 booked · ✓ 11 works booked" — only the parts that say something.
Widget _stats(CrmTheme crm, LeadDemandRow r, {bool icons = true}) {
  Widget part(IconData icon, String text, {Color? color}) => Row(mainAxisSize: MainAxisSize.min, children: [
        if (icons) ...[Icon(icon, size: 14, color: color ?? crm.textSecondary), const SizedBox(width: 3)],
        Text(text, style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
      ]);
  final items = [
    part(Icons.event_available_outlined, '${r.open} open'),
    if (r.hot > 0) part(Icons.local_fire_department_rounded, '${r.hot} hot', color: const Color(0xFFEF4444)),
    if (r.converted > 0) part(Icons.check_rounded, '${r.converted} booked'),
    if (r.lost > 0) part(Icons.close_rounded, '${r.lost} lost'),
    if (r.works != null) part(Icons.check_circle_outline_rounded, '${r.works} work${r.works == 1 ? '' : 's'} booked'),
  ];
  return Wrap(
    spacing: 6,
    runSpacing: 2,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      for (final (i, w) in items.indexed)
        i == 0
            ? w
            : Row(mainAxisSize: MainAxisSize.min, children: [Text('•', style: TextStyle(color: crm.textSecondary.withValues(alpha: 0.6), fontSize: 12)), const SizedBox(width: 6), w]),
    ],
  );
}

Widget _leadsPill(CrmTheme crm, int n) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: crm.primary.withValues(alpha: 0.09), borderRadius: BorderRadius.circular(20)),
      child: Text('$n lead${n == 1 ? '' : 's'}', style: TextStyle(color: crm.primary, fontWeight: FontWeight.w800, fontSize: 13)),
    );

/// One of the three most asked for: a big date (or month, or place) block, its rank's name, the counts, a bar, the places.
class _TopCard extends StatelessWidget {
  const _TopCard({required this.rank, required this.row, required this.by, required this.most, required this.onTap});
  final int rank;
  final LeadDemandRow row;
  final String by;
  final int most;
  final VoidCallback onTap;

  static const _names = {
    'date': ['Most in Demand', 'Popular Date', 'High Demand'],
    'month': ['Most in Demand', 'Popular Month', 'High Demand'],
  };

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final first = rank == 1;
    final days = row.eventDays;
    final title = by == 'place' ? row.label : _names[by]![rank - 1];
    final places = row.topPlaces.isEmpty ? '' : 'Mostly ${row.topPlaces.map((p) => '${p.$1} (${p.$2})').join(', ')}';
    final card = Container(
      key: Key('demand_row_${row.key}'),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: first ? Border(left: BorderSide(color: crm.primary, width: 3)) : null,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 14, offset: const Offset(0, 5))],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                width: 86,
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                decoration: BoxDecoration(
                  color: first ? crm.primary.withValues(alpha: 0.07) : null,
                  border: first ? null : Border(right: BorderSide(color: crm.border.withValues(alpha: 0.6))),
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: _block(crm, days)),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                    Row(children: [
                      Expanded(
                        child: Row(children: [
                          Flexible(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: crm.textPrimary))),
                          if (first) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(color: const Color(0xFFEF4444).withValues(alpha: 0.14), shape: BoxShape.circle),
                              child: const Icon(Icons.local_fire_department_rounded, size: 14, color: Color(0xFFEF4444)),
                            ),
                          ],
                        ]),
                      ),
                      const SizedBox(width: 6),
                      _leadsPill(crm, row.leads),
                      Icon(Icons.chevron_right_rounded, color: crm.textPrimary, size: 22),
                    ]),
                    const SizedBox(height: 6),
                    _stats(crm, row),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: most == 0 ? 0 : row.leads / most,
                        minHeight: 6,
                        backgroundColor: crm.primary.withValues(alpha: 0.08),
                        valueColor: AlwaysStoppedAnimation(crm.primary),
                      ),
                    ),
                    if (places.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(places, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
                    ],
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
    if (!first) return card;
    return Stack(clipBehavior: Clip.none, children: [
      card,
      Positioned(
        left: -8,
        top: -14,
        child: Transform.rotate(angle: -0.35, child: const SizedBox(key: Key('demand_crown'), width: 30, height: 24, child: CustomPaint(painter: _CrownPainter()))),
      ),
    ]);
  }

  List<Widget> _block(CrmTheme crm, (DateTime, DateTime)? days) {
    Widget badge(String s) => Container(
          margin: const EdgeInsets.only(top: 6),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: crm.primary, borderRadius: BorderRadius.circular(8)),
          child: Text(s, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700)),
        );
    if (by == 'date' && days != null) {
      final d = days.$1;
      return [
        Text(_weekdays[d.weekday - 1], style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: crm.textPrimary)),
        Text('${d.day}', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: crm.textPrimary, height: 1.1)),
        Text('${_months[d.month - 1]} ${d.year}', style: TextStyle(fontSize: 12.5, color: crm.primary, fontWeight: FontWeight.w600)),
        badge(whenFromToday(d)),
      ];
    }
    if (by == 'month' && days != null) {
      final d = days.$1;
      return [
        Icon(Icons.calendar_month_rounded, color: crm.primary, size: 22),
        Text(_months[d.month - 1], style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: crm.textPrimary, height: 1.15)),
        Text('${d.year}', style: TextStyle(fontSize: 12.5, color: crm.primary, fontWeight: FontWeight.w600)),
      ];
    }
    return [
      Icon(Icons.location_on_rounded, color: crm.primary, size: 30),
      Text('#$rank', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: crm.textPrimary)),
      badge('Top place'),
    ];
  }
}

/// The rest of the list: one line each.
class _RestRow extends StatelessWidget {
  const _RestRow({required this.row, required this.by, required this.onTap});
  final LeadDemandRow row;
  final String by;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Container(
      key: Key('demand_row_${row.key}'),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
            child: Row(children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: crm.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
                child: Icon(by == 'place' ? Icons.location_on_outlined : by == 'month' ? Icons.calendar_month_outlined : Icons.event_note_outlined, color: crm.primary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(row.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: crm.textPrimary)),
                  const SizedBox(height: 3),
                  _stats(crm, row, icons: false),
                ]),
              ),
              const SizedBox(width: 8),
              _leadsPill(crm, row.leads),
              Icon(Icons.chevron_right_rounded, color: crm.textPrimary),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The summary card's line: a smooth curve through [values] with a soft fill under it.
class _TrendPainter extends CustomPainter {
  _TrendPainter(this.values, this.color);
  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    // a light moving average: the shape of the demand, not each day's ups and downs
    final smooth = [
      for (var i = 0; i < values.length; i++)
        [for (var j = math.max(0, i - 1); j <= math.min(values.length - 1, i + 1); j++) values[j]].fold<double>(0, (a, b) => a + b) /
            (math.min(values.length - 1, i + 1) - math.max(0, i - 1) + 1),
    ];
    final top = smooth.reduce(math.max);
    if (top <= 0) return;
    final pts = [
      for (final (i, v) in smooth.indexed) Offset(size.width * i / (smooth.length - 1), size.height - 4 - (size.height - 8) * (v / top)),
    ];
    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final a = pts[i - 1], b = pts[i];
      final mid = (b.dx - a.dx) / 2;
      line.cubicTo(a.dx + mid, a.dy, b.dx - mid, b.dy, b.dx, b.dy);
    }
    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0)])
            .createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_TrendPainter old) => old.values != values || old.color != color;
}

/// The gold crown on the most demanded card.
class _CrownPainter extends CustomPainter {
  const _CrownPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final crown = Path()
      ..moveTo(w * 0.08, h * 0.38)
      ..lineTo(w * 0.30, h * 0.62)
      ..lineTo(w * 0.50, h * 0.22)
      ..lineTo(w * 0.70, h * 0.62)
      ..lineTo(w * 0.92, h * 0.38)
      ..lineTo(w * 0.84, h * 0.86)
      ..lineTo(w * 0.16, h * 0.86)
      ..close();
    final gold = Paint()
      ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFD54F), Color(0xFFF0A500)])
          .createShader(Offset.zero & size);
    canvas.drawShadow(crown, const Color(0x55000000), 2, false);
    canvas.drawPath(crown, gold);
    final tip = Paint()..color = const Color(0xFFF5B301);
    for (final x in [0.08, 0.50, 0.92]) {
      canvas.drawCircle(Offset(w * x, h * (x == 0.50 ? 0.18 : 0.34)), w * 0.07, tip);
    }
    canvas.drawRect(Rect.fromLTRB(w * 0.16, h * 0.86, w * 0.84, h * 0.96), Paint()..color = const Color(0xFFE09A00));
  }

  @override
  bool shouldRepaint(_CrownPainter old) => false;
}
