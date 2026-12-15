import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/booking_intel/data/booking_intel_models.dart';
import 'package:nizan_crm/features/booking_intel/data/intel_calendar_filter.dart';
import 'package:nizan_crm/features/booking_intel/presentation/widgets/intel_calendar_filters.dart';
import 'package:nizan_crm/features/booking_intel/presentation/widgets/level_style.dart';
import 'package:nizan_crm/features/booking_intel/services/booking_intel_service.dart';

/// The Booking Calendar: every day in the dates shown, coloured by its level (free artist slots of all regions, one region or one
/// artist's team), with the bookings and leads on it. Status cards on top; filters for region, artist, event type, booking status,
/// client type and more (data/intel_calendar_filter.dart). Tap a day for its bookings, regions and teams.
class IntelCalendarTab extends ConsumerStatefulWidget {
  const IntelCalendarTab({super.key, this.today});
  final DateTime? today;

  @override
  ConsumerState<IntelCalendarTab> createState() => _IntelCalendarTabState();
}

class _IntelCalendarTabState extends ConsumerState<IntelCalendarTab> {
  IntelSpan? _span; // null = the next 30 days
  IntelCalendarFilter _filter = const IntelCalendarFilter();

  void _setFilter(IntelCalendarFilter f) => setState(() => _filter = f);

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final now = widget.today ?? DateTime.now();
    final span = _span ?? IntelRange.next30.spanFrom(now)!;
    final before = span.previous;
    final gridAsync = ref.watch(intelGridProvider((from: intelIso(span.from), to: intelIso(span.to))));
    // the bookings of these days and as many days before (for "vs before")
    final worksAsync = ref.watch(intelWorksProvider((from: intelIso(before.from), to: intelIso(span.to))));
    final rule = IntelLevelRule.of(ref.watch(intelSettingsProvider).value);
    final compact = MediaQuery.sizeOf(context).width < 700;

    return gridAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(intelGridProvider)),
      data: (g) {
        final f = _filter;
        final works = worksAsync.value;
        final all = works?.works ?? const <IntelWork>[];
        final options = IntelFilterOptions(
          regions: g.regions,
          works: works ?? const IntelWorks(),
          eventTypes: intelEventTypeOptions(all),
          cultures: intelCultureOptions(all),
        );
        final rows = [for (final d in g.days) (day: d, row: intelAvailability(d, f, works, rule: rule))];
        final shown = {for (final r in rows) r.day.day: intelDayMatches(r.day, r.row, f)};
        final matching = all.where((w) => intelWorkMatches(w, f)).toList();
        final current = [for (final w in matching) if (span.contains(w.day) && (shown[w.day] ?? false)) w];
        final byDay = <String, List<IntelWork>>{};
        for (final w in current) {
          (byDay[w.day] ??= []).add(w);
        }
        // the days before have no grid, so a day filter has nothing to compare with there
        final dayFilterOn = f.levels.isNotEmpty || f.auspiciousOnly;
        final prevTotal = works == null || dayFilterOn ? null : intelCount([for (final w in matching) if (before.contains(w.day)) w]).total;
        final shownRows = [for (final r in rows) if (shown[r.day.day] ?? false) r];
        int count(DayLevel l) => shownRows.where((r) => r.row.level == l).length;
        final personTeam = f.personId.isNotEmpty ? works?.teamOfPerson(f.personId) : null;

        return ListView(key: const Key('intel_calendar'), padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), children: [
          Wrap(spacing: 12, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
            IntelSpanNav(span: span, onChanged: (s) => setState(() => _span = s)),
            if (f.artistOn)
              Text(
                'Free slots of ${options.artistLabel(f)}${personTeam != null ? ' (${personTeam.name})' : ''}',
                style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
              ),
          ]),
          const SizedBox(height: 12),
          IntelStatusCards(
            counts: intelCount(current),
            previousTotal: prevTotal,
            days: span.days,
            selected: f.statuses,
            compact: compact,
            onSelect: (s) => _setFilter(f.copyWith(statuses: s)),
          ),
          const SizedBox(height: 12),
          IntelFilterBar(
            filter: f,
            options: options,
            span: span,
            today: now,
            compact: compact,
            onChanged: _setFilter,
            onSpan: (s) => setState(() => _span = s),
            onReset: () => _setFilter(const IntelCalendarFilter()),
          ),
          const SizedBox(height: 8),
          IntelActiveFilters(filter: f, options: options, onChanged: _setFilter),
          if (worksAsync.hasError)
            Padding(padding: const EdgeInsets.only(top: 8), child: AppErrorView(error: worksAsync.error, compact: true, onRetry: () => ref.invalidate(intelWorksProvider)))
          else if (works == null)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text('Loading the bookings…', style: TextStyle(fontSize: 12, color: crm.textSecondary))),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _Stat(label: 'Free slots', value: shownRows.fold<int>(0, (n, r) => n + r.row.total.free), color: crm.primary),
            _Stat(label: 'Quiet days', value: count(DayLevel.quiet), color: levelColor(crm, DayLevel.quiet)),
            _Stat(label: 'Last-slot days', value: count(DayLevel.lastSlots), color: levelColor(crm, DayLevel.lastSlots)),
            _Stat(label: 'Full days', value: count(DayLevel.full) + count(DayLevel.overflow), color: levelColor(crm, DayLevel.full)),
          ]),
          const SizedBox(height: 12),
          const IntelLevelLegend(),
          const SizedBox(height: 12),
          _MonthGrid(
            rows: rows,
            shown: shown,
            bookings: works == null ? null : {for (final e in byDay.entries) e.key: e.value.length},
            showLeads: !f.artistOn,
            onOpen: (d) => _openDay(context, d, byDay[d.day] ?? const [], works != null),
          ),
        ]);
      },
    );
  }

  void _openDay(BuildContext context, IntelDay d, List<IntelWork> works, bool worksLoaded) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (context, scroll) => _DaySheet(day: d, works: works, worksLoaded: worksLoaded, filtered: !_filter.isClear, scroll: scroll),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.color});
  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Container(
      constraints: const BoxConstraints(minWidth: 120),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: crm.border)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 4, height: 30, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 10),
        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('$value', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: crm.textPrimary)),
          Text(label, style: TextStyle(fontSize: 11.5, color: crm.textSecondary, fontWeight: FontWeight.w600)),
        ]),
      ]),
    );
  }
}

/// Weeks of 7 cells (Monday first): each day coloured by its level with its free slots, its bookings and its leads. Days the day
/// filters leave out are greyed.
class _MonthGrid extends StatelessWidget {
  const _MonthGrid({required this.rows, required this.shown, required this.bookings, required this.showLeads, required this.onOpen});
  final List<({IntelDay day, RegionDay row})> rows;
  final Map<String, bool> shown;

  /// Bookings per day under the filters; null while they load.
  final Map<String, int>? bookings;
  final bool showLeads;
  final ValueChanged<IntelDay> onOpen;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    if (rows.isEmpty) return const SizedBox.shrink();
    final first = rows.first.day.date;
    final lead = first.weekday - 1; // Monday = 0 blanks
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return LayoutBuilder(builder: (context, c) {
      final w = (c.maxWidth - 6 * 6) / 7;
      final compact = w < 90; // a phone: day number, free slots and a bookings badge
      final h = compact ? 56.0 : 88.0;
      final cells = <Widget>[for (var i = 0; i < lead; i++) const SizedBox.shrink(), for (final r in rows) _cell(context, crm, r, compact)];
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          for (final n in names)
            SizedBox(width: w + (n == 'Sun' ? 0 : 6), child: Text(compact ? n.substring(0, 1) : n, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: crm.textSecondary))),
        ]),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [for (final cell in cells) SizedBox(width: w, height: h, child: cell)]),
      ]);
    });
  }

  Widget _cell(BuildContext context, CrmTheme crm, ({IntelDay day, RegionDay row}) r, bool compact) {
    final c = levelColor(crm, r.row.level);
    final d = r.day.date;
    final on = shown[r.day.day] ?? true;
    final n = bookings?[r.day.day] ?? 0;
    final leads = showLeads ? r.row.leads : 0;
    final slots = r.row.level == DayLevel.closed ? (compact ? '–' : 'closed') : '${r.row.total.free}/${r.row.total.planned}';
    final small = TextStyle(fontSize: 10.5, color: crm.textSecondary, fontWeight: FontWeight.w600);
    return Opacity(
      opacity: on ? 1 : 0.32,
      child: Semantics(
        button: true,
        label: '${fmtIntelDayLong(r.day.day)}: ${r.row.level.label}, ${r.row.total.free} of ${r.row.total.planned} free, $n booking${n == 1 ? '' : 's'}',
        child: InkWell(
          key: Key('intel_day_${r.day.day}'),
          borderRadius: BorderRadius.circular(10),
          onTap: () => onOpen(r.day),
          child: Container(
            padding: EdgeInsets.all(compact ? 4 : 7),
            decoration: BoxDecoration(
              color: c.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(compact ? 8 : 10),
              border: Border.all(color: c.withValues(alpha: 0.55)),
            ),
            child: compact
                ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(
                        child: Text(
                          d.day == 1 ? fmtIntelDay(r.day.day).split(' ').last : '${d.day}${r.day.auspicious.isNotEmpty ? '★' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: crm.textPrimary),
                        ),
                      ),
                      if (n > 0)
                        Container(
                          key: Key('intel_day_count_${r.day.day}'),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(color: crm.primary, borderRadius: BorderRadius.circular(8)),
                          child: Text('$n', style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Colors.white)),
                        ),
                    ]),
                    const Spacer(),
                    Text(slots, maxLines: 1, overflow: TextOverflow.clip, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: crm.textPrimary)),
                  ])
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Flexible(
                        child: Text(
                          d.day == 1 || r.day == rows.first.day ? fmtIntelDay(r.day.day) : '${d.day}',
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: crm.textPrimary),
                        ),
                      ),
                      if (r.day.auspicious.isNotEmpty) Text('★', style: TextStyle(fontSize: 12, color: crm.warning)),
                    ]),
                    const Spacer(),
                    Text(slots, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: crm.textPrimary)),
                    Text(r.row.level.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: small),
                    Text(
                      [if (bookings != null) '$n booking${n == 1 ? '' : 's'}', if (leads > 0) '$leads lead${leads == 1 ? '' : 's'}'].join(' · '),
                      key: Key('intel_day_count_${r.day.day}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: small.copyWith(color: crm.textPrimary),
                    ),
                  ]),
          ),
        ),
      ),
    );
  }
}

/// One day: its bookings (under the filters), each region's slots, demand and level, each team's free morning / evening.
class _DaySheet extends StatelessWidget {
  const _DaySheet({required this.day, required this.works, required this.worksLoaded, required this.filtered, required this.scroll});
  final IntelDay day;
  final List<IntelWork> works;
  final bool worksLoaded, filtered;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final head = TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: crm.textSecondary);
    return ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
      Text(fmtIntelDayLong(day.day), key: const Key('intel_day_title'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: crm.textPrimary)),
      Text(
        [
          daysOutText(day.daysOut),
          if (day.auspicious.isNotEmpty) '★ ${day.auspicious}',
          if (day.blocked) 'blocked',
          if (day.trials > 0) '${day.trials} trial${day.trials == 1 ? '' : 's'}',
          if (day.outsourced > 0) '${day.outsourced} outsourced',
        ].join(' · '),
        style: TextStyle(color: crm.textSecondary),
      ),
      if (worksLoaded) ...[
        const SizedBox(height: 12),
        Text('Bookings${filtered ? ' (filtered)' : ''} · ${works.length}', key: const Key('intel_day_bookings'), style: head),
        if (works.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(filtered ? 'None that match the filters.' : 'No bookings on this day.', style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
          ),
        for (final w in works)
          ListTile(
            key: Key('intel_work_${w.id}'),
            contentPadding: EdgeInsets.zero,
            dense: true,
            minLeadingWidth: 10,
            leading: Container(width: 10, height: 10, decoration: BoxDecoration(color: intelStatusColor(crm, w.status), shape: BoxShape.circle)),
            title: Text('${w.client}${w.bookingNumber.isEmpty ? '' : '  ·  ${w.bookingNumber}'}', style: TextStyle(fontWeight: FontWeight.w700, color: crm.textPrimary)),
            subtitle: Text(
              [
                w.eventType.isEmpty ? 'Booking' : w.eventType,
                if (w.half.isNotEmpty) w.half == 'morning' ? 'Morning' : 'Evening',
                w.unassigned ? 'No artist yet' : w.artists.join(', '),
                if (w.influencer) 'Influencer',
                if (w.repeat) 'Repeat client',
                if (w.website) 'Website request',
              ].join(' · '),
              style: TextStyle(fontSize: 12, color: crm.textSecondary),
            ),
            trailing: Text(intelStatusLabel(w.status), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: intelStatusColor(crm, w.status))),
          ),
      ],
      const SizedBox(height: 12),
      Text('Regions', style: head),
      for (final r in [...day.regions, day.all])
        ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(
            identical(r, day.all) ? 'All regions' : (r.regionId.isEmpty ? 'Region not known' : r.regionName),
            style: TextStyle(fontWeight: identical(r, day.all) ? FontWeight.w800 : FontWeight.w600, color: crm.textPrimary),
          ),
          subtitle: Text(
            '${r.total.free} of ${r.total.planned} free (morning ${r.morning.free}, evening ${r.evening.free}) · ${r.leads} open lead${r.leads == 1 ? '' : 's'} · expected ${r.expected.toStringAsFixed(r.expected == r.expected.roundToDouble() ? 0 : 1)} · last year ${r.lastYear}',
            style: TextStyle(fontSize: 12, color: crm.textSecondary),
          ),
          trailing: LevelChip(level: r.level, dense: true),
        ),
      const SizedBox(height: 8),
      Text('Teams', style: head),
      for (final t in day.teams)
        ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(t.name, style: TextStyle(fontWeight: FontWeight.w600, color: crm.textPrimary)),
          subtitle: Text(
            t.leave != null && t.morningOf == 0 && t.eveningOf == 0
                ? 'On leave'
                : 'Morning ${t.morningFree} of ${t.morningOf} free · evening ${t.eveningFree} of ${t.eveningOf} free${t.leave != null ? ' · half-day leave' : ''}',
            style: TextStyle(fontSize: 12, color: crm.textSecondary),
          ),
          trailing: Text(t.regionName, style: TextStyle(fontSize: 12, color: crm.textSecondary)),
        ),
    ]);
  }
}
