import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/booking_intel/data/booking_intel_models.dart';
import 'package:nizan_crm/features/booking_intel/data/intel_calendar_filter.dart';
import 'package:nizan_crm/features/booking_intel/presentation/widgets/level_style.dart';

// Booking Intelligence → Calendar: the status cards, the dates control, the filter bar, the chips of what is on and the Filters dialog.
// The rules are in data/intel_calendar_filter.dart; these only show and change an [IntelCalendarFilter].

/// A booking status's colour (the dots on the cards and the day sheet).
Color intelStatusColor(CrmTheme crm, String status) => switch (status) {
      'confirmed' => crm.success,
      'pending' => crm.warning,
      'completed' => const Color(0xFF6699CC),
      'postponed' => const Color(0xFFDDA05F),
      'cancelled' => crm.textSecondary,
      _ => crm.textSecondary,
    };

/// "Dec 1 – 31, 2026", "Dec 14, 2026 – Jan 12, 2027".
String intelSpanLabel(IntelSpan s) {
  if (s.from == s.to) return DateFormat('EEE, d MMM yyyy').format(s.from);
  if (s.from.year != s.to.year) return '${DateFormat('MMM d, yyyy').format(s.from)} – ${DateFormat('MMM d, yyyy').format(s.to)}';
  if (s.from.month != s.to.month) return '${DateFormat('MMM d').format(s.from)} – ${DateFormat('MMM d, yyyy').format(s.to)}';
  return '${DateFormat('MMM d').format(s.from)} – ${s.to.day}, ${s.to.year}';
}

String _rupees(double v) => NumberFormat.decimalPattern('en_IN').format(v.round());

/// What the menus offer: from the works and the grid themselves.
class IntelFilterOptions {
  const IntelFilterOptions({this.regions = const [], this.works = const IntelWorks(), this.eventTypes = const [], this.cultures = const []});
  final List<IntelRegion> regions;
  final IntelWorks works;
  final List<(String, String, int)> eventTypes, cultures;

  String regionLabel(String key) {
    for (final r in regionChoices(regions)) {
      if (r.key == key) return r.label;
    }
    return key == kUnknownRegion ? 'Region not known' : 'Region';
  }

  String eventLabel(String key) => eventTypes.firstWhere((e) => e.$1 == key, orElse: () => (key, key, 0)).$2;
  String cultureLabel(String key) => cultures.firstWhere((e) => e.$1 == key, orElse: () => (key, key, 0)).$2;
  String artistLabel(IntelCalendarFilter f) =>
      f.teamId.isNotEmpty ? (works.team(f.teamId)?.name ?? 'Team') : (f.personId.isNotEmpty ? works.personName(f.personId) : 'All artists');
}

// ── status cards ────────────────────────────────────────────────────────────

/// Total / Confirmed / Pending / Cancelled bookings in the dates shown, under the filters. A card filters by its status; Total takes
/// that off. The total is compared with the same number of days just before.
class IntelStatusCards extends StatelessWidget {
  const IntelStatusCards({super.key, required this.counts, required this.selected, required this.onSelect, this.previousTotal, this.days = 0, this.compact = false});
  final IntelCounts counts;
  final int? previousTotal;
  final int days;
  final Set<String> selected;
  final ValueChanged<Set<String>> onSelect;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    bool isOn(Set<String> s) => s.length == selected.length && s.every(selected.contains);
    void toggle(Set<String> s) => onSelect(isOn(s) ? const {} : s);
    final postponed = counts.of('postponed');
    final cards = <Widget>[
      _Card(
        key: const Key('intel_kpi_total'),
        icon: Icons.event_note_rounded,
        color: crm.primary,
        value: counts.total,
        label: 'Total bookings',
        trend: _trend(crm),
        selected: selected.isEmpty,
        compact: compact,
        onTap: () => onSelect(const {}),
      ),
      for (final (k, l) in const [('confirmed', 'Confirmed'), ('pending', 'Pending')])
        _Card(key: Key('intel_kpi_$k'), color: intelStatusColor(crm, k), value: counts.of(k), label: l, selected: isOn({k}), compact: compact, onTap: () => toggle({k})),
      _Card(
        key: const Key('intel_kpi_cancelled'),
        color: intelStatusColor(crm, 'cancelled'),
        value: counts.of('cancelled') + postponed,
        label: 'Cancelled',
        note: postponed > 0 ? 'incl. $postponed postponed' : null,
        selected: isOn({'cancelled', 'postponed'}),
        compact: compact,
        onTap: () => toggle({'cancelled', 'postponed'}),
      ),
    ];
    if (compact) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [for (final c in cards) Padding(padding: const EdgeInsets.only(right: 8), child: c)]),
      );
    }
    return Wrap(spacing: 12, runSpacing: 12, children: cards);
  }

  Widget? _trend(CrmTheme crm) {
    final prev = previousTotal;
    if (prev == null) return null;
    final now = counts.total;
    final tip = 'vs the $days day${days == 1 ? '' : 's'} before ($prev booking${prev == 1 ? '' : 's'})';
    if (prev == 0) {
      return now == 0 ? null : Tooltip(message: tip, child: Text('new', key: const Key('intel_kpi_trend'), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: crm.success)));
    }
    final pct = ((now - prev) / prev * 100).round();
    final color = pct == 0 ? crm.textSecondary : (pct > 0 ? crm.success : crm.destructive);
    return Tooltip(
      message: tip,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (pct != 0) Icon(pct > 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded, size: 13, color: color),
        Text(pct == 0 ? 'same' : '${pct.abs()}%', key: const Key('intel_kpi_trend'), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: color)),
      ]),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({super.key, required this.color, required this.value, required this.label, required this.selected, required this.onTap, required this.compact, this.icon, this.trend, this.note});
  final Color color;
  final int value;
  final String label;
  final bool selected, compact;
  final VoidCallback onTap;
  final IconData? icon;
  final Widget? trend;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final size = compact ? 30.0 : 40.0;
    return Material(
      color: selected ? color.withValues(alpha: 0.08) : crm.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          width: compact ? 150 : 200,
          padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 14, vertical: compact ? 8 : 12),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: selected ? color.withValues(alpha: 0.55) : crm.border)),
          child: Row(children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.13), shape: BoxShape.circle),
              alignment: Alignment.center,
              child: icon != null ? Icon(icon, size: size * 0.5, color: color) : Container(width: 11, height: 11, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            ),
            SizedBox(width: compact ? 8 : 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  Text('$value', style: TextStyle(fontSize: compact ? 18 : 24, height: 1.1, fontWeight: FontWeight.w800, color: crm.textPrimary)),
                  if (trend != null) ...[const SizedBox(width: 8), Flexible(child: trend!)],
                ]),
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
                if (note != null) Text(note!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10.5, color: crm.textSecondary)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

// ── the dates ───────────────────────────────────────────────────────────────

Future<IntelSpan?> pickIntelSpan(BuildContext context, DateTime today, IntelSpan current) async {
  final picked = await showDateRangePicker(
    context: context,
    firstDate: DateTime(today.year - 2),
    lastDate: DateTime(today.year + 3, 12, 31),
    initialDateRange: DateTimeRange(start: current.from, end: current.to),
    helpText: 'Pick up to $kIntelMaxDays days',
  );
  return picked == null ? null : IntelSpan(picked.start, picked.end).capped;
}

/// ‹ Dec 14 – Jan 12, 2027 › — the days shown; the arrows move them back / on by their own length (a month by a month).
class IntelSpanNav extends StatelessWidget {
  const IntelSpanNav({super.key, required this.span, required this.onChanged});
  final IntelSpan span;
  final ValueChanged<IntelSpan> onChanged;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Container(
      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: crm.border)),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(key: const Key('intel_span_back'), tooltip: 'Earlier', visualDensity: VisualDensity.compact, icon: const Icon(Icons.chevron_left), onPressed: () => onChanged(span.shifted(-1))),
        Icon(Icons.calendar_month_rounded, size: 18, color: crm.primary),
        const SizedBox(width: 6),
        Flexible(
          child: Text(intelSpanLabel(span), key: const Key('intel_span_label'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, color: crm.textPrimary)),
        ),
        IconButton(key: const Key('intel_span_next'), tooltip: 'Later', visualDensity: VisualDensity.compact, icon: const Icon(Icons.chevron_right), onPressed: () => onChanged(span.shifted(1))),
      ]),
    );
  }
}

// ── quick filters ───────────────────────────────────────────────────────────

typedef _Quick = (String, String, bool Function(IntelCalendarFilter), IntelCalendarFilter Function(IntelCalendarFilter, bool));

final List<_Quick> _quick = [
  ('quiet', 'Quiet days', (f) => f.levels.length == 1 && f.levels.contains(DayLevel.quiet), (f, on) => f.copyWith(levels: on ? {DayLevel.quiet} : const {})),
  ('last', 'Last slots', (f) => f.levels.length == 1 && f.levels.contains(DayLevel.lastSlots), (f, on) => f.copyWith(levels: on ? {DayLevel.lastSlots} : const {})),
  ('full', 'Full days', (f) => f.levels.length == 2 && f.levels.containsAll({DayLevel.full, DayLevel.overflow}), (f, on) => f.copyWith(levels: on ? {DayLevel.full, DayLevel.overflow} : const {})),
  ('auspicious', 'Auspicious days', (f) => f.auspiciousOnly, (f, on) => f.copyWith(auspiciousOnly: on)),
  ('noartist', 'No artist yet', (f) => f.staffing == IntelStaffing.noArtist, (f, on) => f.copyWith(staffing: on ? IntelStaffing.noArtist : IntelStaffing.any)),
  ('pending', 'Pending', (f) => f.statuses.length == 1 && f.statuses.contains('pending'), (f, on) => f.copyWith(statuses: on ? {'pending'} : const {})),
  ('influencer', 'Influencer', (f) => f.clientTypes.length == 1 && f.clientTypes.contains(IntelClientType.influencer), (f, on) => f.copyWith(clientTypes: on ? {IntelClientType.influencer} : const {})),
  ('website', 'Website requests', (f) => f.clientTypes.length == 1 && f.clientTypes.contains(IntelClientType.website), (f, on) => f.copyWith(clientTypes: on ? {IntelClientType.website} : const {})),
];

Widget _quickChips(BuildContext context, IntelCalendarFilter f, ValueChanged<IntelCalendarFilter> onChanged) {
  final crm = context.crmColors;
  return Wrap(spacing: 8, runSpacing: 8, children: [
    for (final q in _quick)
      FilterChip(
        key: Key('intel_quick_${q.$1}'),
        label: Text(q.$2),
        selected: q.$3(f),
        showCheckmark: false,
        visualDensity: VisualDensity.compact,
        labelStyle: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: q.$3(f) ? Colors.white : crm.textPrimary),
        selectedColor: crm.primary,
        backgroundColor: crm.surface,
        side: BorderSide(color: q.$3(f) ? crm.primary : crm.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        onSelected: (on) => onChanged(q.$4(f, on)),
      ),
  ]);
}

// ── the bar ─────────────────────────────────────────────────────────────────

/// Desktop: quick filters with Advanced filters and Reset, then Search · Date range · Region · Artist · Event type · Booking status ·
/// Client type. Phone ([compact]): search and a Filters button (everything in one dialog), then the quick filters.
class IntelFilterBar extends StatefulWidget {
  const IntelFilterBar({
    super.key,
    required this.filter,
    required this.options,
    required this.span,
    required this.today,
    required this.onChanged,
    required this.onSpan,
    required this.onReset,
    this.compact = false,
  });

  final IntelCalendarFilter filter;
  final IntelFilterOptions options;
  final IntelSpan span;
  final DateTime today;
  final ValueChanged<IntelCalendarFilter> onChanged;
  final ValueChanged<IntelSpan> onSpan;
  final VoidCallback onReset;
  final bool compact;

  @override
  State<IntelFilterBar> createState() => _IntelFilterBarState();
}

class _IntelFilterBarState extends State<IntelFilterBar> {
  late final _search = TextEditingController(text: widget.filter.search);
  Timer? _typing;

  @override
  void didUpdateWidget(covariant IntelFilterBar old) {
    super.didUpdateWidget(old);
    if (_typing?.isActive != true && widget.filter.search != _search.text) _search.text = widget.filter.search;
  }

  @override
  void dispose() {
    _typing?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onType(String v) {
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 250), () => widget.onChanged(widget.filter.copyWith(search: v)));
  }

  Future<void> _openAll() async {
    final next = await showIntelFilters(context, current: widget.filter, options: widget.options, withMain: widget.compact);
    if (next != null) widget.onChanged(next);
  }

  Widget _searchField(CrmTheme crm, {double? width}) {
    final field = TextField(
      key: const Key('intel_search'),
      controller: _search,
      onChanged: _onType,
      style: const TextStyle(fontSize: 13.5),
      decoration: InputDecoration(
        isDense: true,
        hintText: 'Client, booking no., artist, event…',
        prefixIcon: const Icon(Icons.search, size: 19),
        suffixIcon: _search.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close, size: 17),
                onPressed: () {
                  _typing?.cancel();
                  _search.clear();
                  widget.onChanged(widget.filter.copyWith(search: ''));
                },
              ),
        filled: true,
        fillColor: crm.surface,
        contentPadding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: crm.border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: crm.border)),
      ),
    );
    return width == null ? field : SizedBox(width: width, child: field);
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final f = widget.filter;
    final o = widget.options;

    if (widget.compact) {
      final count = [f.region.isNotEmpty, f.artistOn, f.eventTypes.isNotEmpty, f.statuses.isNotEmpty, f.clientTypes.isNotEmpty].where((x) => x).length + f.advancedCount;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: _searchField(crm)),
          const SizedBox(width: 8),
          _CountButton(key: const Key('intel_filters_all'), label: 'Filters', count: count, onTap: _openAll),
        ]),
        const SizedBox(height: 8),
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: _quickChips(context, f, widget.onChanged)),
      ]);
    }

    final regionChoicesList = regionChoices(o.regions);
    return Container(
      key: const Key('intel_filter_bar'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: crm.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: _quickChips(context, f, widget.onChanged)),
          const SizedBox(width: 8),
          _CountButton(key: const Key('intel_filters_advanced'), label: 'Advanced filters', count: f.advancedCount, onTap: _openAll),
          const SizedBox(width: 4),
          TextButton.icon(
            key: const Key('intel_filters_reset'),
            onPressed: f.isClear ? null : widget.onReset,
            icon: const Icon(Icons.restart_alt_rounded, size: 18),
            label: const Text('Reset filters'),
            style: TextButton.styleFrom(foregroundColor: crm.primary),
          ),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 12, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.end, children: [
          _Labelled('Search', _searchField(crm, width: 240)),
          _Labelled(
            'Date range',
            _MenuField(
              id: 'range',
              icon: Icons.date_range_rounded,
              text: rangeOfSpan(widget.span, widget.today) == IntelRange.custom ? 'Custom dates' : rangeOfSpan(widget.span, widget.today).label,
              active: false,
              items: [
                for (final r in IntelRange.values)
                  (
                    r.name,
                    r.label,
                    rangeOfSpan(widget.span, widget.today) == r,
                    () async {
                      final s = r == IntelRange.custom ? await pickIntelSpan(context, widget.today, widget.span) : r.spanFrom(widget.today);
                      if (s != null) widget.onSpan(s);
                    },
                  ),
              ],
            ),
          ),
          _Labelled(
            'Region',
            _FieldShell(
              active: f.region.isNotEmpty,
              child: DropdownButton<String>(
                key: const Key('intel_region'),
                value: regionChoicesList.any((r) => r.key == f.region) ? f.region : '',
                isDense: true,
                isExpanded: true,
                underline: const SizedBox.shrink(),
                icon: Icon(Icons.keyboard_arrow_down_rounded, size: 19, color: crm.textSecondary),
                items: [
                  const DropdownMenuItem(value: '', child: Text('All regions', overflow: TextOverflow.ellipsis)),
                  for (final r in regionChoicesList) DropdownMenuItem(value: r.key, child: Text(r.label, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => widget.onChanged(f.copyWith(region: v ?? '', districtId: '')),
              ),
            ),
          ),
          _Labelled(
            'Artist',
            _MenuField(
              id: 'artist',
              icon: Icons.person_rounded,
              text: o.artistLabel(f),
              active: f.artistOn,
              items: [
                ('all', 'All artists', !f.artistOn, () => widget.onChanged(f.copyWith(teamId: '', personId: ''))),
                for (final t in o.works.teams) ...[
                  ('team_${t.id}', t.name, f.teamId == t.id, () => widget.onChanged(f.copyWith(teamId: t.id, personId: ''))),
                  for (final p in t.people) ('person_${p.$1}', '    ${p.$2}', f.personId == p.$1, () => widget.onChanged(f.copyWith(personId: p.$1, teamId: ''))),
                ],
              ],
            ),
          ),
          _Labelled(
            'Event type',
            _MultiMenu(
              id: 'event',
              icon: Icons.star_rounded,
              allLabel: 'All events',
              options: [for (final e in o.eventTypes) (e.$1, '${e.$2}  (${e.$3})')],
              selected: f.eventTypes,
              shortLabel: o.eventLabel,
              onChanged: (s) => widget.onChanged(f.copyWith(eventTypes: s)),
            ),
          ),
          _Labelled(
            'Booking status',
            _MultiMenu(
              id: 'status',
              icon: Icons.circle,
              iconColor: f.statuses.length == 1 ? intelStatusColor(crm, f.statuses.first) : null,
              allLabel: 'All statuses',
              options: kIntelStatuses,
              selected: f.statuses,
              shortLabel: intelStatusLabel,
              onChanged: (s) => widget.onChanged(f.copyWith(statuses: s)),
            ),
          ),
          _Labelled(
            'Client type',
            _MultiMenu(
              id: 'client',
              icon: Icons.groups_rounded,
              allLabel: 'All clients',
              options: [for (final c in IntelClientType.values) (c.name, c.label)],
              selected: {for (final c in f.clientTypes) c.name},
              shortLabel: (k) => IntelClientType.values.byName(k).label,
              onChanged: (s) => widget.onChanged(f.copyWith(clientTypes: {for (final k in s) IntelClientType.values.byName(k)})),
            ),
          ),
        ]),
      ]),
    );
  }
}

class _Labelled extends StatelessWidget {
  const _Labelled(this.label, this.child);
  final String label;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: crm.textSecondary)),
      const SizedBox(height: 5),
      child,
    ]);
  }
}

class _CountButton extends StatelessWidget {
  const _CountButton({super.key, required this.label, required this.count, required this.onTap});
  final String label;
  final int count;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final on = count > 0;
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(Icons.tune_rounded, size: 18, color: crm.primary),
      label: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(label),
        if (on) ...[
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(color: crm.primary, borderRadius: BorderRadius.circular(10)),
            child: Text('$count', style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800)),
          ),
        ],
      ]),
      style: OutlinedButton.styleFrom(
        foregroundColor: crm.primary,
        backgroundColor: on ? crm.primary.withValues(alpha: 0.07) : null,
        side: BorderSide(color: on ? crm.primary.withValues(alpha: 0.5) : crm.border),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}

/// The bordered box every field sits in.
class _FieldShell extends StatelessWidget {
  const _FieldShell({required this.child, required this.active});
  final Widget child;
  final bool active;
  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Container(
      width: 190,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: active ? crm.primary.withValues(alpha: 0.07) : crm.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: active ? crm.primary.withValues(alpha: 0.5) : crm.border),
      ),
      child: child,
    );
  }
}

Widget _boxText(CrmTheme crm, IconData icon, String text, bool active, {Color? iconColor}) => Row(children: [
      Icon(icon, size: 17, color: iconColor ?? (active ? crm.primary : crm.textSecondary)),
      const SizedBox(width: 8),
      Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: active ? crm.primary : crm.textPrimary))),
      Icon(Icons.keyboard_arrow_down_rounded, size: 19, color: crm.textSecondary),
    ]);

/// A one-choice menu: (key, label, is it the current one, what picking it does).
class _MenuField extends StatelessWidget {
  const _MenuField({required this.id, required this.icon, required this.text, required this.active, required this.items});
  final String id;
  final IconData icon;
  final String text;
  final bool active;
  final List<(String, String, bool, VoidCallback)> items;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return MenuAnchor(
      menuChildren: [
        for (final (key, label, on, pick) in items)
          MenuItemButton(
            key: Key('intel_f_${id}_$key'),
            leadingIcon: Icon(on ? Icons.radio_button_checked : Icons.radio_button_off, size: 16),
            onPressed: pick,
            child: Text(label),
          ),
      ],
      builder: (context, controller, _) => InkWell(
        key: Key('intel_f_$id'),
        borderRadius: BorderRadius.circular(10),
        onTap: () => controller.isOpen ? controller.close() : controller.open(),
        child: _FieldShell(active: active, child: _boxText(crm, icon, text, active)),
      ),
    );
  }
}

/// A menu of tick boxes that stays open while ticking.
class _MultiMenu extends StatelessWidget {
  const _MultiMenu({required this.id, required this.icon, required this.allLabel, required this.options, required this.selected, required this.shortLabel, required this.onChanged, this.iconColor});
  final String id;
  final IconData icon;
  final Color? iconColor;
  final String allLabel;
  final List<(String, String)> options;
  final Set<String> selected;
  final String Function(String) shortLabel;
  final ValueChanged<Set<String>> onChanged;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final text = selected.isEmpty ? allLabel : (selected.length == 1 ? shortLabel(selected.first) : '${selected.length} selected');
    return MenuAnchor(
      menuChildren: [
        if (options.isEmpty) const MenuItemButton(child: Text('None in these dates')),
        for (final (key, label) in options)
          CheckboxMenuButton(
            key: Key('intel_f_${id}_$key'),
            value: selected.contains(key),
            closeOnActivate: false,
            onChanged: (on) => onChanged(on == true ? {...selected, key} : ({...selected}..remove(key))),
            child: Text(label),
          ),
        if (selected.isNotEmpty) ...[
          const Divider(height: 1),
          MenuItemButton(key: Key('intel_f_${id}_clear'), onPressed: () => onChanged(const {}), child: Text(allLabel)),
        ],
      ],
      builder: (context, controller, _) => InkWell(
        key: Key('intel_f_$id'),
        borderRadius: BorderRadius.circular(10),
        onTap: () => controller.isOpen ? controller.close() : controller.open(),
        child: _FieldShell(active: selected.isNotEmpty, child: _boxText(crm, icon, text, selected.isNotEmpty, iconColor: iconColor)),
      ),
    );
  }
}

// ── what is on ──────────────────────────────────────────────────────────────

/// (key, label, the filter without it) for every filter that is on.
List<(String, String, IntelCalendarFilter)> intelActiveFilters(IntelCalendarFilter f, IntelFilterOptions o) => [
      if (f.search.trim().isNotEmpty) ('search', 'Search: “${f.search.trim()}”', f.copyWith(search: '')),
      if (f.region.isNotEmpty) ('region', 'Region: ${o.regionLabel(f.region)}', f.copyWith(region: '')),
      if (f.districtId.isNotEmpty) ('district', 'District: ${o.works.districtName(f.districtId)}', f.copyWith(districtId: '')),
      if (f.artistOn) ('artist', 'Artist: ${o.artistLabel(f)}', f.copyWith(teamId: '', personId: '')),
      if (f.eventTypes.isNotEmpty) ('event', 'Event: ${f.eventTypes.map(o.eventLabel).join(', ')}', f.copyWith(eventTypes: const {})),
      if (f.statuses.isNotEmpty) ('status', 'Status: ${f.statuses.map(intelStatusLabel).join(', ')}', f.copyWith(statuses: const {})),
      if (f.clientTypes.isNotEmpty) ('client', 'Client: ${f.clientTypes.map((c) => c.label).join(', ')}', f.copyWith(clientTypes: const {})),
      if (f.halves.isNotEmpty) ('slot', 'Slot: ${[if (f.halves.contains('morning')) 'Morning', if (f.halves.contains('evening')) 'Evening'].join(', ')}', f.copyWith(halves: const {})),
      if (f.levels.isNotEmpty) ('level', 'Day: ${[for (final l in kIntelFilterLevels) if (f.levels.contains(l)) l.label].join(', ')}', f.copyWith(levels: const {})),
      if (f.auspiciousOnly) ('auspicious', 'Auspicious days only', f.copyWith(auspiciousOnly: false)),
      if (f.staffing != IntelStaffing.any) ('team', 'Team: ${f.staffing.label}', f.copyWith(staffing: IntelStaffing.any)),
      if (f.payment != IntelPayment.any) ('payment', 'Payment: ${f.payment.label}', f.copyWith(payment: IntelPayment.any)),
      if (f.salesPersonId.isNotEmpty) ('sales', 'Sold by: ${o.works.salespersonName(f.salesPersonId)}', f.copyWith(salesPersonId: '')),
      if (f.cultures.isNotEmpty) ('culture', 'Culture: ${f.cultures.map(o.cultureLabel).join(', ')}', f.copyWith(cultures: const {})),
      if (f.amountMin != null || f.amountMax != null)
        (
          'amount',
          'Amount: ${f.amountMin == null ? 'up to' : '₹${_rupees(f.amountMin!)}'}${f.amountMin != null && f.amountMax != null ? ' – ' : ' '}${f.amountMax == null ? 'and above' : '₹${_rupees(f.amountMax!)}'}',
          f.copyWith(amountMin: null, amountMax: null),
        ),
    ];

class IntelActiveFilters extends StatelessWidget {
  const IntelActiveFilters({super.key, required this.filter, required this.options, required this.onChanged});
  final IntelCalendarFilter filter;
  final IntelFilterOptions options;
  final ValueChanged<IntelCalendarFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final chips = intelActiveFilters(filter, options);
    if (chips.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: 6, runSpacing: 6, children: [
      for (final (key, label, without) in chips)
        InputChip(
          key: Key('intel_chip_$key'),
          label: Text(label, style: TextStyle(fontSize: 12, color: crm.textPrimary)),
          visualDensity: VisualDensity.compact,
          backgroundColor: crm.primary.withValues(alpha: 0.06),
          side: BorderSide(color: crm.primary.withValues(alpha: 0.25)),
          deleteIcon: const Icon(Icons.close, size: 15),
          onDeleted: () => onChanged(without),
        ),
    ]);
  }
}

// ── the Filters dialog ──────────────────────────────────────────────────────

/// Every filter in one place, applied together. [withMain]: also region, artist, event type, status and client type (the phone,
/// where the bar has only search).
Future<IntelCalendarFilter?> showIntelFilters(BuildContext context, {required IntelCalendarFilter current, required IntelFilterOptions options, bool withMain = false}) =>
    showDialog<IntelCalendarFilter>(context: context, builder: (_) => _FiltersDialog(current: current, options: options, withMain: withMain));

class _FiltersDialog extends StatefulWidget {
  const _FiltersDialog({required this.current, required this.options, required this.withMain});
  final IntelCalendarFilter current;
  final IntelFilterOptions options;
  final bool withMain;
  @override
  State<_FiltersDialog> createState() => _FiltersDialogState();
}

class _FiltersDialogState extends State<_FiltersDialog> {
  late IntelCalendarFilter _f = widget.current;
  late final _min = TextEditingController(text: _f.amountMin == null ? '' : _f.amountMin!.round().toString());
  late final _max = TextEditingController(text: _f.amountMax == null ? '' : _f.amountMax!.round().toString());

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  void _set(IntelCalendarFilter f) => setState(() => _f = f);
  Set<T> _toggle<T>(Set<T> s, T v, bool on) => on ? {...s, v} : ({...s}..remove(v));

  IntelCalendarFilter _withAmounts() {
    double? n(String s) => s.trim().isEmpty ? null : double.tryParse(s.trim());
    var lo = n(_min.text), hi = n(_max.text);
    if (lo != null && hi != null && hi < lo) (lo, hi) = (hi, lo);
    return _f.copyWith(amountMin: lo, amountMax: hi);
  }

  Widget _section(String title, Widget child, {String? hint}) {
    final crm = context.crmColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: crm.textPrimary)),
          if (hint != null) ...[const SizedBox(width: 8), Flexible(child: Text(hint, style: TextStyle(fontSize: 11.5, color: crm.textSecondary)))],
        ]),
        const SizedBox(height: 8),
        child,
      ]),
    );
  }

  Widget _chip(String key, String label, bool on, ValueChanged<bool> onSelected) =>
      FilterChip(key: Key('intel_dlg_$key'), label: Text(label), selected: on, visualDensity: VisualDensity.compact, onSelected: onSelected);

  Widget _choice(String key, String label, bool on, VoidCallback pick) =>
      ChoiceChip(key: Key('intel_dlg_$key'), label: Text(label), selected: on, visualDensity: VisualDensity.compact, onSelected: (_) => pick());

  Widget _dropdown(String key, String value, List<(String, String)> items, String anyLabel, ValueChanged<String> onChanged) => DropdownButtonFormField<String>(
        key: Key('intel_dlg_$key'),
        initialValue: items.any((i) => i.$1 == value) ? value : '',
        isExpanded: true,
        decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
        items: [DropdownMenuItem(value: '', child: Text(anyLabel)), for (final (id, name) in items) DropdownMenuItem(value: id, child: Text(name))],
        onChanged: (v) => onChanged(v ?? ''),
      );

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final f = _f;
    final o = widget.options;
    final w = o.works;
    final regionId = f.region == kUnknownRegion ? '' : f.region;
    final districts = [for (final d in w.districts) if (regionId.isEmpty || d.$3 == regionId) (d.$1, d.$2)];

    final body = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (widget.withMain) ...[
          _section('Region', _dropdown('region', f.region, [for (final r in regionChoices(o.regions)) (r.key, r.label)], 'All regions', (v) => _set(f.copyWith(region: v, districtId: '')))),
          _section(
            'Artist',
            _dropdown(
              'artist',
              f.teamId.isNotEmpty ? 'team:${f.teamId}' : (f.personId.isNotEmpty ? 'person:${f.personId}' : ''),
              [
                for (final t in w.teams) ...[('team:${t.id}', t.name), for (final p in t.people) ('person:${p.$1}', '   ${p.$2}')],
              ],
              'All artists',
              (v) => _set(f.copyWith(teamId: v.startsWith('team:') ? v.substring(5) : '', personId: v.startsWith('person:') ? v.substring(7) : '')),
            ),
          ),
          if (o.eventTypes.isNotEmpty)
            _section('Event type', Wrap(spacing: 6, runSpacing: 6, children: [
              for (final (k, l, n) in o.eventTypes) _chip('event_$k', '$l ($n)', f.eventTypes.contains(k), (on) => _set(f.copyWith(eventTypes: _toggle(f.eventTypes, k, on)))),
            ])),
          _section('Booking status', Wrap(spacing: 6, runSpacing: 6, children: [
            for (final (k, l) in kIntelStatuses) _chip('status_$k', l, f.statuses.contains(k), (on) => _set(f.copyWith(statuses: _toggle(f.statuses, k, on)))),
          ])),
          _section('Client type', Wrap(spacing: 6, runSpacing: 6, children: [
            for (final c in IntelClientType.values) _chip('client_${c.name}', c.label, f.clientTypes.contains(c), (on) => _set(f.copyWith(clientTypes: _toggle(f.clientTypes, c, on)))),
          ]), hint: 'repeat = the same phone booked before'),
        ],
        if (districts.isNotEmpty)
          _section('District', _dropdown('district', f.districtId, districts, 'Any district', (v) => _set(f.copyWith(districtId: v))), hint: 'where the work is'),
        _section('Slot', Wrap(spacing: 6, runSpacing: 6, children: [
          for (final (k, l) in const [('morning', 'Morning'), ('evening', 'Evening')]) _chip('slot_$k', l, f.halves.contains(k), (on) => _set(f.copyWith(halves: _toggle(f.halves, k, on)))),
        ])),
        _section('Day level', Wrap(spacing: 6, runSpacing: 6, children: [
          for (final l in kIntelFilterLevels) _chip('level_${l.name}', l.label, f.levels.contains(l), (on) => _set(f.copyWith(levels: _toggle(f.levels, l, on)))),
        ]), hint: 'the other days are greyed out'),
        CheckboxListTile(
          key: const Key('intel_dlg_auspicious'),
          contentPadding: EdgeInsets.zero,
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          value: f.auspiciousOnly,
          onChanged: (v) => _set(f.copyWith(auspiciousOnly: v ?? false)),
          title: const Text('Only auspicious days ★'),
        ),
        _section('Team', Wrap(spacing: 6, runSpacing: 6, children: [
          for (final s in IntelStaffing.values) _choice('team_${s.name}', s.label, f.staffing == s, () => _set(f.copyWith(staffing: s))),
        ])),
        _section('Payment', Wrap(spacing: 6, runSpacing: 6, children: [
          for (final p in IntelPayment.values) _choice('pay_${p.name}', p.label, f.payment == p, () => _set(f.copyWith(payment: p))),
        ])),
        if (w.salespeople.isNotEmpty) _section('Sold by', _dropdown('sales', f.salesPersonId, w.salespeople, 'Anyone', (v) => _set(f.copyWith(salesPersonId: v)))),
        if (o.cultures.isNotEmpty)
          _section('Culture', Wrap(spacing: 6, runSpacing: 6, children: [
            for (final (k, l, n) in o.cultures) _chip('culture_$k', '$l ($n)', f.cultures.contains(k), (on) => _set(f.copyWith(cultures: _toggle(f.cultures, k, on)))),
          ])),
        _section(
          'Amount (₹, after discount)',
          Row(children: [
            Expanded(
              child: TextField(
                key: const Key('intel_dlg_min'),
                controller: _min,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(isDense: true, labelText: 'From', prefixText: '₹ ', border: OutlineInputBorder()),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                key: const Key('intel_dlg_max'),
                controller: _max,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(isDense: true, labelText: 'To', prefixText: '₹ ', border: OutlineInputBorder()),
              ),
            ),
          ]),
        ),
      ]),
    );

    final content = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 12, 8),
        child: Row(children: [
          Icon(Icons.tune_rounded, color: crm.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(widget.withMain ? 'Filters' : 'Advanced filters', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: crm.textPrimary))),
          IconButton(tooltip: 'Close', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
        ]),
      ),
      Flexible(child: body),
      const Divider(height: 1),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: Wrap(alignment: WrapAlignment.end, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 8, children: [
          TextButton(
            key: const Key('intel_dlg_clear'),
            onPressed: () {
              _min.clear();
              _max.clear();
              _set(widget.withMain
                  ? IntelCalendarFilter(search: f.search)
                  : IntelCalendarFilter(
                      search: f.search,
                      region: f.region,
                      teamId: f.teamId,
                      personId: f.personId,
                      eventTypes: f.eventTypes,
                      statuses: f.statuses,
                      clientTypes: f.clientTypes,
                    ));
            },
            child: const Text('Clear all'),
          ),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton.icon(
            key: const Key('intel_dlg_apply'),
            onPressed: () => Navigator.pop(context, _withAmounts()),
            icon: const Icon(Icons.tune_rounded, size: 18),
            label: const Text('Apply filters'),
            style: FilledButton.styleFrom(backgroundColor: crm.primary),
          ),
        ]),
      ),
    ]);

    if (MediaQuery.sizeOf(context).width < 600) {
      return Dialog.fullscreen(key: const Key('intel_filters_dialog'), backgroundColor: crm.surface, child: SafeArea(child: content));
    }
    return Dialog(
      key: const Key('intel_filters_dialog'),
      backgroundColor: crm.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640, maxHeight: 760), child: content),
    );
  }
}

/// The level legend, shared by the calendar.
class IntelLevelLegend extends StatelessWidget {
  const IntelLevelLegend({super.key});
  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
      for (final l in kIntelFilterLevels) LevelChip(level: l, dense: true),
      Text('  ★ auspicious day', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
    ]);
  }
}
