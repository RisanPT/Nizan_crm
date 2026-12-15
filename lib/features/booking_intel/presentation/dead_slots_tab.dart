import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/booking_intel/data/booking_intel_models.dart';
import 'package:nizan_crm/features/booking_intel/presentation/widgets/intel_ui.dart';
import 'package:nizan_crm/features/booking_intel/presentation/widgets/level_style.dart';
import 'package:nizan_crm/features/booking_intel/services/booking_intel_service.dart';

/// The dead slots: artist capacity that will go unsold unless someone acts, as a table grouped by week — each with the money it stands
/// for and the leads who want that date (open a row to call or WhatsApp them). Filter by kind, region and window; tick several rows to
/// mark them offered, put filler work in them or add a note at once. Booked slots close by themselves.
class DeadSlotsTab extends ConsumerStatefulWidget {
  const DeadSlotsTab({super.key, required this.canAct, required this.canSweep, this.onFindLeads, this.today});
  final bool canAct;
  final bool canSweep;

  /// Open the open-dates worklist (for more leads of a slot's date).
  final VoidCallback? onFindLeads;
  final DateTime? today;

  @override
  ConsumerState<DeadSlotsTab> createState() => _DeadSlotsTabState();
}

const _anyRegion = '*';

class _DeadSlotsTabState extends ConsumerState<DeadSlotsTab> {
  String _kind = '';
  bool _all = false;
  bool _busy = false;
  String _region = _anyRegion;
  String _window = 'all'; // week | 30 | all
  final Set<String> _selected = {};
  final Set<String> _open = {};

  ({String status, String kind}) get _key => (status: _all ? 'all' : 'active', kind: _kind);

  DateTime get _today {
    final t = widget.today ?? DateTime.now();
    return DateTime(t.year, t.month, t.day);
  }

  void _refresh() {
    ref.invalidate(deadSlotsProvider);
    ref.invalidate(intelTodayProvider);
    ref.invalidate(intelResultsProvider);
  }

  Future<void> _act(DeadSlotItem s, String action, {String title = '', bool needsNote = false}) async {
    String note = '';
    if (action != 'offered' || needsNote) {
      final text = await askIntelNote(context, title: title, required: needsNote);
      if (text == null) return;
      note = text;
    }
    setState(() => _busy = true);
    try {
      await ref.read(bookingIntelServiceProvider).actOnDeadSlot(s.id, action, note: note);
      _refresh();
      if (mounted) showSuccessSnackBar(context, action == 'filler' ? 'Marked as filler work' : action == 'offered' ? 'Marked as offered' : 'Note saved');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _bulk(String action) async {
    String note = '';
    if (action != 'offered') {
      final text = await askIntelNote(context, title: action == 'filler' ? 'What fills them? (trial, shoot, training…)' : 'A note on all of them', required: true);
      if (text == null) return;
      note = text;
    }
    setState(() => _busy = true);
    try {
      final r = await ref.read(bookingIntelServiceProvider).actOnDeadSlots(_selected.toList(), action, note: note);
      _selected.clear();
      _refresh();
      if (mounted) {
        final what = action == 'filler' ? 'as filler work' : action == 'offered' ? 'as offered' : 'with the note';
        showSuccessSnackBar(context, 'Marked ${r.done} $what${r.skipped.isEmpty ? '' : ' · ${r.skipped.length} skipped (${r.skipped.first})'}');
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sweep() async {
    setState(() => _busy = true);
    try {
      await ref.read(bookingIntelServiceProvider).sweep();
      refreshBookingIntel(ref);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  DateTime _monday(String day) {
    final d = DateTime.parse(day);
    return DateTime(d.year, d.month, d.day - (d.weekday - 1));
  }

  String _weekLabel(DateTime monday) {
    final thisWeek = DateTime(_today.year, _today.month, _today.day - (_today.weekday - 1));
    final sunday = DateTime(monday.year, monday.month, monday.day + 6);
    final span = '${DateFormat('d MMM').format(monday)} – ${DateFormat('d MMM').format(sunday)}';
    if (monday == thisWeek) return 'This week · $span';
    if (monday == DateTime(thisWeek.year, thisWeek.month, thisWeek.day + 7)) return 'Next week · $span';
    if (monday.isBefore(thisWeek)) return 'Earlier · $span';
    return 'Week of $span';
  }

  bool _inWindow(DeadSlotItem s) => switch (_window) {
        'week' => s.daysOut <= 6,
        '30' => s.daysOut <= 30,
        _ => true,
      };

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final async = ref.watch(deadSlotsProvider(_key));
    final list = async.value;
    final counts = list?.counts ?? const {};
    int total() => counts.values.fold(0, (n, v) => n + v);
    final shown = [
      for (final s in list?.items ?? const <DeadSlotItem>[])
        if ((_region == _anyRegion || s.regionId == _region) && _inWindow(s)) s,
    ];
    // ticks only for rows still shown (a filter change drops the rest)
    _selected.retainWhere((id) => shown.any((s) => s.id == id && s.isActive));
    final atRisk = shown.fold<double>(0, (n, s) => n + s.atRisk);
    final open = shown.where((s) => s.isActive).length;
    final wide = MediaQuery.sizeOf(context).width >= 900;

    final groups = <DateTime, List<DeadSlotItem>>{};
    for (final s in shown) {
      (groups[_monday(s.day)] ??= []).add(s);
    }

    return ListView(key: const Key('dead_slots'), padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), children: [
      // the headline: how many, how much
      Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text.rich(
          key: const Key('dead_summary'),
          TextSpan(children: [
            TextSpan(text: '$open open', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: crm.textPrimary)),
            TextSpan(text: '  ·  ', style: TextStyle(fontSize: 18, color: crm.textSecondary)),
            TextSpan(text: '${fmtInr(atRisk)} at risk', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: atRisk > 0 ? crm.destructive : crm.textPrimary)),
          ]),
        ),
        if (list != null) Text(slotValueNote(list.slotValue), style: TextStyle(fontSize: 12, color: crm.textSecondary)),
      ]),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        ChoiceChip(key: const Key('dead_kind_all'), label: Text('All (${total()})'), selected: _kind.isEmpty, onSelected: (_) => setState(() => _kind = '')),
        for (final k in DeadKind.values)
          ChoiceChip(
            key: Key('dead_kind_${k.api}'),
            avatar: Icon(deadKindIcon(k), size: 16, color: deadKindColor(crm, k)),
            label: Text('${k.label} (${counts[k] ?? 0})'),
            selected: _kind == k.api,
            onSelected: (_) => setState(() => _kind = k.api),
          ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: crm.border)),
          child: DropdownButton<String>(
            key: const Key('dead_region'),
            value: (list?.regions ?? const []).any((r) => r.$1 == _region) ? _region : _anyRegion,
            underline: const SizedBox.shrink(),
            isDense: true,
            items: [
              const DropdownMenuItem(value: _anyRegion, child: Text('All regions')),
              for (final r in list?.regions ?? const <(String, String)>[]) DropdownMenuItem(value: r.$1, child: Text(r.$1.isEmpty ? 'Region not known' : r.$2)),
            ],
            onChanged: (v) => setState(() => _region = v ?? _anyRegion),
          ),
        ),
        SegmentedButton<String>(
          key: const Key('dead_window'),
          showSelectedIcon: false,
          style: const ButtonStyle(visualDensity: VisualDensity.compact),
          segments: const [ButtonSegment(value: 'week', label: Text('This week')), ButtonSegment(value: '30', label: Text('30 days')), ButtonSegment(value: 'all', label: Text('All'))],
          selected: {_window},
          onSelectionChanged: (s) => setState(() => _window = s.first),
        ),
        FilterChip(key: const Key('dead_show_closed'), label: const Text('Show closed'), selected: _all, onSelected: (v) => setState(() => _all = v)),
      ]),
      const SizedBox(height: 6),
      Row(children: [
        Expanded(
          child: Text(
            list?.sweptAt == null ? 'Checked when you open this list.' : 'Last checked ${DateFormat('d MMM, h:mm a').format(list!.sweptAt!)}. Booked slots close by themselves.',
            style: TextStyle(fontSize: 12, color: crm.textSecondary),
          ),
        ),
        if (widget.canSweep)
          TextButton.icon(key: const Key('dead_sweep'), onPressed: _busy ? null : _sweep, icon: const Icon(Icons.refresh_rounded, size: 18), label: const Text('Check now')),
      ]),
      if (widget.canAct && _selected.isNotEmpty) _bulkBar(crm),
      const SizedBox(height: 6),
      async.when(
        loading: () => const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
        error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(deadSlotsProvider)),
        data: (_) => shown.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(32),
                child: Text(_all ? 'Nothing here.' : 'No dead slots here — every slot in view is booked or not yet in its selling window.', textAlign: TextAlign.center, style: TextStyle(color: crm.textSecondary)),
              )
            : Column(children: [
                for (final e in groups.entries) _week(crm, e.key, e.value, wide),
              ]),
      ),
    ]);
  }

  Widget _bulkBar(CrmTheme crm) => Container(
        key: const Key('dead_bulk_bar'),
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
        decoration: BoxDecoration(color: crm.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12), border: Border.all(color: crm.primary.withValues(alpha: 0.35))),
        child: Wrap(spacing: 4, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text('${_selected.length} selected', style: TextStyle(fontWeight: FontWeight.w800, color: crm.textPrimary)),
          const SizedBox(width: 8),
          FilledButton.tonal(key: const Key('dead_bulk_offered'), onPressed: _busy ? null : () => _bulk('offered'), child: const Text('Mark offered')),
          TextButton(key: const Key('dead_bulk_filler'), onPressed: _busy ? null : () => _bulk('filler'), child: const Text('Filler work')),
          TextButton(key: const Key('dead_bulk_note'), onPressed: _busy ? null : () => _bulk('note'), child: const Text('Note')),
          TextButton(key: const Key('dead_bulk_clear'), onPressed: () => setState(_selected.clear), child: const Text('Clear')),
        ]),
      );

  Widget _week(CrmTheme crm, DateTime monday, List<DeadSlotItem> rows, bool wide) {
    final risk = rows.fold<double>(0, (n, s) => n + s.atRisk);
    final active = [for (final s in rows) if (s.isActive) s.id];
    final allOn = active.isNotEmpty && active.every(_selected.contains);
    return Container(
      key: Key('dead_week_${DateFormat('yyyy-MM-dd').format(monday)}'),
      margin: const EdgeInsets.only(top: 12),
      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: crm.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 14, 6),
          child: Row(children: [
            if (widget.canAct)
              Checkbox(
                value: allOn,
                onChanged: active.isEmpty ? null : (v) => setState(() => v == true ? _selected.addAll(active) : _selected.removeAll(active)),
              )
            else
              const SizedBox(width: 12),
            Expanded(child: Text(_weekLabel(monday), style: TextStyle(fontWeight: FontWeight.w800, color: crm.textPrimary))),
            Text('${rows.length} slot${rows.length == 1 ? '' : 's'}${risk > 0 ? ' · ${fmtInr(risk, compact: true)} at risk' : ''}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: crm.textSecondary)),
          ]),
        ),
        for (final s in rows) ...[Divider(height: 1, color: crm.border), _row(crm, s, wide)],
      ]),
    );
  }

  Widget _row(CrmTheme crm, DeadSlotItem s, bool wide) {
    final color = deadKindColor(crm, s.kind);
    final open = _open.contains(s.id);
    final last = s.notes.isEmpty ? null : s.notes.last;
    final sub = [deadSlotRegion(s), if (s.waitlisted > 0) '${s.waitlisted} waitlisted'].join(' · ');
    final day = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(DateFormat('EEE d MMM').format(DateTime.parse(s.day)), style: TextStyle(fontWeight: FontWeight.w800, color: crm.textPrimary)),
      Text(daysOutText(s.daysOut), style: TextStyle(fontSize: 12, color: s.daysOut <= 2 ? crm.destructive : crm.textSecondary, fontWeight: s.daysOut <= 2 ? FontWeight.w700 : FontWeight.w400)),
    ]);
    final what = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Icon(deadKindIcon(s.kind), size: 17, color: color),
        const SizedBox(width: 6),
        Flexible(child: Text(deadSlotTitle(s, short: wide), style: TextStyle(fontWeight: FontWeight.w700, color: crm.textPrimary))),
      ]),
      Text(sub, style: TextStyle(fontSize: 12, color: crm.textSecondary)),
      if (last != null) Text('${last.byName.isEmpty ? 'Note' : last.byName}: ${last.text.isEmpty ? last.action : last.text}', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
    ]);
    final money = Text(s.atRisk > 0 ? fmtInr(s.atRisk, compact: true) : '—', style: TextStyle(fontWeight: FontWeight.w800, color: s.atRisk > 0 ? crm.textPrimary : crm.textSecondary));
    final leads = s.leadCount == 0
        ? Text('No leads', style: TextStyle(fontSize: 12.5, color: crm.textSecondary))
        : TextButton.icon(
            key: Key('dead_leads_${s.id}'),
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 8)),
            onPressed: () => setState(() => open ? _open.remove(s.id) : _open.add(s.id)),
            icon: Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 18),
            label: Text('${s.leadCount} lead${s.leadCount == 1 ? '' : 's'}'),
          );
    final actions = widget.canAct && s.isActive
        ? Wrap(spacing: 0, children: [
            TextButton(key: Key('dead_offered_${s.id}'), onPressed: _busy ? null : () => _act(s, 'offered'), style: TextButton.styleFrom(visualDensity: VisualDensity.compact), child: const Text('Offered')),
            TextButton(
              key: Key('dead_filler_${s.id}'),
              onPressed: _busy ? null : () => _act(s, 'filler', title: 'What fills it? (trial, shoot, training…)', needsNote: true),
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              child: const Text('Filler'),
            ),
            IconButton(
              key: Key('dead_note_${s.id}'),
              tooltip: 'Add a note',
              visualDensity: VisualDensity.compact,
              onPressed: _busy ? null : () => _act(s, 'note', title: 'Add a note', needsNote: true),
              icon: const Icon(Icons.sticky_note_2_outlined, size: 19),
            ),
          ])
        : const SizedBox.shrink();
    final check = widget.canAct
        ? Checkbox(
            key: Key('dead_pick_${s.id}'),
            value: _selected.contains(s.id),
            onChanged: s.isActive ? (v) => setState(() => v == true ? _selected.add(s.id) : _selected.remove(s.id)) : null,
          )
        : const SizedBox(width: 12);

    final head = wide
        ? Row(children: [
            check,
            SizedBox(width: 118, child: day),
            Expanded(child: what),
            SizedBox(width: 82, child: Text('${s.free}/${s.planned} free', style: TextStyle(fontSize: 12.5, color: crm.textPrimary))),
            SizedBox(width: 76, child: money),
            SizedBox(width: 104, child: Align(alignment: Alignment.centerLeft, child: leads)),
            SizedBox(width: 96, child: Align(alignment: Alignment.centerLeft, child: DeadStatusChip(status: s.status))),
            SizedBox(width: 184, child: Align(alignment: Alignment.centerRight, child: actions)),
          ])
        : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            check,
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Expanded(child: day), money, const SizedBox(width: 8), DeadStatusChip(status: s.status)]),
                const SizedBox(height: 4),
                what,
                Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [leads, actions]),
              ]),
            ),
          ]);

    return Container(
      key: Key('dead_${s.id}'),
      color: _selected.contains(s.id) ? crm.primary.withValues(alpha: 0.05) : null,
      padding: const EdgeInsets.fromLTRB(4, 6, 8, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        head,
        if (open) ...[
          if (s.anyRegion)
            Padding(
              padding: const EdgeInsets.fromLTRB(52, 2, 8, 2),
              child: Text('This slot\'s region is not known, so leads from every region are shown.', style: TextStyle(fontSize: 11.5, color: crm.warning)),
            ),
          Padding(
            padding: EdgeInsets.only(left: wide ? 160 : 40),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final l in s.leads) SlotLeadLine(slot: s, lead: l, canAct: widget.canAct),
              if (s.leadCount > s.leads.length)
                Align(
                  alignment: Alignment.centerLeft,
                  child: widget.onFindLeads != null && widget.canAct
                      ? TextButton(onPressed: widget.onFindLeads, child: Text('${s.leadCount - s.leads.length} more in Leads for open dates'))
                      : Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text('${s.leadCount} leads want this date. Sales and CRM can see who they are.', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
                        ),
                ),
            ]),
          ),
        ],
      ]),
    );
  }
}
