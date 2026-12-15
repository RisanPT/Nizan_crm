import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/allocation/data/allocation_models.dart';
import 'package:nizan_crm/features/allocation/presentation/widgets/alloc_candidate_tile.dart';
import 'package:nizan_crm/features/allocation/presentation/widgets/allocation_sheet.dart' show kOverrideReasons;
import 'package:nizan_crm/features/allocation/services/allocation_service.dart';

// ADD BOOKING — STEP 2: THE ARTIST. The booking executive filled in the booking (step 1, not saved yet); here every in-house team is
// ranked for each package (the same ranking as confirming: her route, her slots, her leave, the drive, the base), with the ERP's clean
// pick already chosen. The executive keeps it, changes it (a reason is asked for a team other than the suggestion), or leaves it for
// CRM. The choice rides along with the save; the server checks it again at that moment (a team taken meanwhile → choose again).
// The user's rule (2026-12-01): a salesperson chooses the artist only here, at booking time — after that, CRM.

/// What the Artist step chose — sent with the booking as `artistAllocation`.
class ArtistChoice {
  const ArtistChoice({this.picks = const [], this.leave = const [], this.confirmConflicts = false});
  final List<Map<String, dynamic>> picks;
  final List<String> leave;
  final bool confirmConflicts;
  Map<String, dynamic> toJson() => {'picks': picks, 'leave': leave, if (confirmConflicts) 'confirmConflicts': true};
}

class ArtistStep extends ConsumerStatefulWidget {
  const ArtistStep({super.key, required this.draft, required this.initial, required this.onBack, required this.onSave, this.saving = false, this.saveLabel = 'Create booking', this.summary = ''});

  /// The booking being made, as the ranking reads it ({ pincode, districtId, selectedDates, bookingItems }).
  final Map<String, dynamic> draft;
  /// What "Next" loaded for [draft] — a new value (after Back → edit → Next) starts the choices afresh.
  final DraftCandidates initial;
  final VoidCallback onBack;
  final Future<void> Function(ArtistChoice choice) onSave;
  final bool saving;
  final String saveLabel;
  /// "Amina K · 12 Dec · 673631" — what is being booked, for the header.
  final String summary;

  @override
  ConsumerState<ArtistStep> createState() => _ArtistStepState();
}

class _ArtistStepState extends ConsumerState<ArtistStep> {
  late DraftCandidates _data;
  final _picked = <String, String>{}; // unitKey → teamId
  final _touched = <String>{}; // packages the executive chose for (the ERP's later picks never overwrite them)
  final _left = <String>{}; // packages left for CRM
  final _reason = <String, String>{}; // unitKey → why another team than the suggestion
  final _dropped = <String, Set<String>>{}; // unitKey → assistants taken off
  final _forced = <String>{}; // a team that is not free, chosen anyway (CRM only)
  final _open = <String>{}; // packages whose team list is open
  final _showAll = <String>{};
  Timer? _debounce;
  bool _refreshing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  @override
  void didUpdateWidget(covariant ArtistStep old) {
    super.didUpdateWidget(old);
    if (!identical(old.initial, widget.initial)) setState(_reset);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _reset() {
    _data = widget.initial;
    for (final s in [_picked, _reason, _dropped]) {
      s.clear();
    }
    for (final s in [_touched, _left, _forced, _open, _showAll]) {
      s.clear();
    }
    _error = null;
    _seed();
    // no clean pick: the list is open at once
    for (final u in _data.units) {
      if (_picked[u.unitKey] == null) _open.add(u.unitKey);
    }
  }

  /// The ERP's own choice for each package the executive has not touched: the 4th-work fit on a full date (CRM may book it), else the
  /// clean automatic pick.
  void _seed() {
    for (final u in _data.units) {
      if (_touched.contains(u.unitKey) || _left.contains(u.unitKey)) continue;
      final fit = _data.day?.full == true && _data.day!.canBook ? _data.day!.units.where((x) => x.unitKey == u.unitKey && x.fit != null && x.fit!.teamId.isNotEmpty).firstOrNull?.fit : null;
      final id = fit?.teamId ?? (u.autoOk ? u.autoTeamId : null);
      if (id != null && u.candidates.any((c) => c.teamId == id)) {
        _picked[u.unitKey] = id;
      } else {
        _picked.remove(u.unitKey);
      }
    }
  }

  /// The team the ERP suggests for [u] (its clean pick, else its top-ranked free team).
  String? _suggestedFor(AllocUnit u) => u.autoOk ? u.autoTeamId : u.recommended?.teamId;

  AllocCandidate? _cand(AllocUnit u) => u.candidates.where((c) => c.teamId == _picked[u.unitKey]).firstOrNull;

  /// After a choice: the packages after it are ranked again counting it (two packages of one booking share the artists' day).
  void _refreshSoon() {
    if (_data.units.length < 2) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _refresh);
  }

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    try {
      final assume = [for (final e in _picked.entries) {'unitKey': e.key, 'teamId': e.value}];
      final d = await ref.read(allocationServiceProvider).draftCandidates({...widget.draft, 'assume': assume});
      if (!mounted) return;
      setState(() {
        _data = d;
        _seed();
      });
    } catch (_) {
      // the choices stand; the server checks them again on save
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _choose(AllocUnit u, AllocCandidate c) async {
    if (c.blocked) {
      if (!_data.canForce) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('${c.teamName} is not free'),
          content: Text('${c.reason}\n\nChoose this team anyway?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(key: const Key('as_force_yes'), onPressed: () => Navigator.pop(ctx, true), child: const Text('Assign anyway')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      _forced.add(u.unitKey);
    } else {
      _forced.remove(u.unitKey);
    }
    setState(() {
      _picked[u.unitKey] = c.teamId;
      _touched.add(u.unitKey);
      _left.remove(u.unitKey);
      _open.remove(u.unitKey);
      _dropped.remove(u.unitKey);
      _error = null;
    });
    _refreshSoon();
  }

  void _leave(AllocUnit u) {
    setState(() {
      _left.add(u.unitKey);
      _picked.remove(u.unitKey);
      _touched.add(u.unitKey);
      _open.remove(u.unitKey);
      _forced.remove(u.unitKey);
      _error = null;
    });
    _refreshSoon();
  }

  void _unleave(AllocUnit u) => setState(() {
        _left.remove(u.unitKey);
        _touched.remove(u.unitKey);
        _seed();
        if (_picked[u.unitKey] == null) _open.add(u.unitKey);
      });

  bool get _dayRefused => _data.day?.full == true && (_data.day!.blocked || !_data.day!.canBook);

  Future<void> _save({bool leaveAll = false}) async {
    if (widget.saving) return;
    if (_dayRefused && !leaveAll) {
      setState(() => _error = _data.day!.message.isNotEmpty ? _data.day!.message : 'That date is fully booked — go back and choose another date.');
      return;
    }
    if (!leaveAll) {
      for (final u in _data.units) {
        if (_left.contains(u.unitKey)) continue;
        final c = _cand(u);
        if (c == null) {
          setState(() => _error = 'Choose a team for ${u.label}, or leave it for CRM.');
          return;
        }
        if (c.blocked && !_forced.contains(u.unitKey)) {
          setState(() => _error = '${c.teamName} is not free for ${u.label} — choose another team or leave it for CRM.');
          return;
        }
        if (c.teamId != _suggestedFor(u) && (_reason[u.unitKey] ?? '').isEmpty) {
          setState(() => _error = 'Say why ${c.teamName} for ${u.label} rather than the suggestion — pick a reason.');
          return;
        }
      }
    }
    final picks = <Map<String, dynamic>>[];
    final leave = <String>[];
    for (final u in _data.units) {
      final c = leaveAll ? null : _cand(u);
      if (c == null || _left.contains(u.unitKey)) {
        leave.add(u.unitKey);
        continue;
      }
      final dropped = _dropped[u.unitKey] ?? const <String>{};
      picks.add({
        'unitKey': u.unitKey,
        'fingerprint': u.fingerprint,
        'teamId': c.teamId,
        if (dropped.isNotEmpty) 'assistantIds': [for (final a in c.assistants) if (!dropped.contains(a.id)) a.id],
        if (c.teamId != _suggestedFor(u)) 'overrideReason': _reason[u.unitKey] ?? '',
      });
    }
    setState(() => _error = null);
    try {
      await widget.onSave(ArtistChoice(picks: picks, leave: leave, confirmConflicts: picks.isNotEmpty && _forced.isNotEmpty));
    } catch (e) {
      if (mounted) setState(() => _error = friendlyErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final day = _data.day;
    return Material(
      key: const Key('artist_step'),
      color: Colors.transparent,
      child: Column(children: [
        Expanded(
          child: AbsorbPointer(
            absorbing: widget.saving,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 920),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      IconButton(key: const Key('as_back_top'), tooltip: 'Back to the booking', onPressed: widget.saving ? null : widget.onBack, icon: const Icon(Icons.arrow_back)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Choose the artist', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                          Text('Step 2 of 2${widget.summary.isEmpty ? '' : ' · ${widget.summary}'}', style: TextStyle(fontSize: 13, color: crm.textSecondary)),
                        ]),
                      ),
                      if (_refreshing) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                    ]),
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 10),
                      child: Text(
                        'The ERP ranked the teams for each package — her route that day, her free slots, leave and the drive. Keep its choice, change it, or leave it for CRM.',
                        style: TextStyle(fontSize: 13, color: crm.textSecondary),
                      ),
                    ),
                    // that day's artists: every team's slots and where each booked work is (time · place · package — never the client)
                    _DayArtists(draft: widget.draft),
                    const SizedBox(height: 12),
                    if (day != null && day.full) _fullDay(crm, day),
                    if (_data.units.isEmpty)
                      Padding(padding: const EdgeInsets.all(12), child: Text(_data.message.isNotEmpty ? _data.message : 'Nothing to allocate.', style: TextStyle(color: crm.textSecondary))),
                    for (final u in _data.units) _unit(crm, u),
                  ]),
                ),
              ),
            ),
          ),
        ),
        _footer(crm),
      ]),
    );
  }

  Widget _fullDay(CrmTheme crm, FullDay day) {
    final refused = day.blocked || !day.canBook;
    final color = refused ? crm.destructive : crm.warning;
    return Container(
      key: const Key('as_fullday'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12), border: Border.all(color: color.withValues(alpha: 0.4))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(refused ? Icons.event_busy_rounded : Icons.info_outline_rounded, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(child: Text(day.message.isNotEmpty ? day.message : 'That date is fully booked.', style: TextStyle(fontSize: 13, color: crm.textPrimary))),
      ]),
    );
  }

  Widget _unit(CrmTheme crm, AllocUnit u) {
    final chosen = _cand(u);
    final left = _left.contains(u.unitKey);
    final open = _open.contains(u.unitKey);
    final suggested = _suggestedFor(u);
    final free = u.candidates.where((c) => !c.blocked).toList();
    final shown = _showAll.contains(u.unitKey) ? u.candidates.where((c) => !c.blocked || _data.canForce).toList() : free.take(4).toList();
    final hidden = (_data.canForce ? u.candidates.length : free.length) - shown.length;
    return Container(
      key: Key('as_unit_${u.unitKey}'),
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: crm.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(u.label, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: crm.textPrimary)),
        for (final d in u.days) Text(allocDayLine(d), style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
        if (u.days.any((d) => !d.timeSet)) AllocNote(key: Key('as_time_not_set_${u.unitKey}'), icon: Icons.schedule_rounded, text: 'Start time not set — go back and add it for a proper route check.'),
        if (u.days.any((d) => d.precision == 'unknown')) AllocNote(key: Key('as_no_place_${u.unitKey}'), icon: Icons.location_off_outlined, text: 'The venue can\'t be placed (no pincode or map pin) — "same area" can\'t be checked.'),
        const SizedBox(height: 10),
        // the ERP's word
        Container(
          key: Key('as_auto_note_${u.unitKey}'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(color: (u.autoOk ? crm.success : crm.warning).withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(u.autoOk ? Icons.auto_awesome_rounded : Icons.help_outline_rounded, size: 16, color: u.autoOk ? crm.success : crm.warning),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                u.autoOk
                    ? 'The ERP chose ${u.candidates.where((c) => c.teamId == u.autoTeamId).firstOrNull?.teamName ?? 'a team'} — ${u.autoReason}'
                    : 'No automatic choice: ${u.autoReason}. Choose a team below, or leave it for CRM.',
                style: TextStyle(fontSize: 12.5, color: crm.textPrimary),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 10),
        if (left)
          _leftCard(crm, u)
        else ...[
          if (chosen != null && !open) _chosenCard(crm, u, chosen, suggested),
          if (open || chosen == null) ...[
            if (u.candidates.every((c) => c.blocked)) AllocNote(key: Key('as_none_${u.unitKey}'), icon: Icons.block_rounded, text: 'No team is free for this work — every slot is taken or clashes. Leave it for CRM${_data.canForce ? ', or assign one anyway' : ''}.'),
            for (final c in shown)
              AllocCandidateTile(
                unitKey: u.unitKey,
                candidate: c,
                selected: _picked[u.unitKey] == c.teamId,
                suggested: c.teamId == suggested,
                forceable: c.blocked && _data.canForce,
                onTap: widget.saving || (c.blocked && !_data.canForce) ? null : () => _choose(u, c),
              ),
            if (hidden > 0 || _showAll.contains(u.unitKey))
              TextButton(
                key: Key('as_show_all_${u.unitKey}'),
                onPressed: () => setState(() => _showAll.contains(u.unitKey) ? _showAll.remove(u.unitKey) : _showAll.add(u.unitKey)),
                child: Text(_showAll.contains(u.unitKey) ? 'Show fewer' : 'Show every team ($hidden more)'),
              ),
          ],
          Wrap(spacing: 8, runSpacing: 4, children: [
            if (chosen != null && open) TextButton(key: Key('as_keep_${u.unitKey}'), onPressed: () => setState(() => _open.remove(u.unitKey)), child: Text('Keep ${chosen.teamName}')),
            TextButton.icon(key: Key('as_leave_${u.unitKey}'), onPressed: widget.saving ? null : () => _leave(u), icon: const Icon(Icons.support_agent_rounded, size: 18), label: const Text('Leave for CRM')),
          ]),
        ],
      ]),
    );
  }

  Widget _chosenCard(CrmTheme crm, AllocUnit u, AllocCandidate c, String? suggested) {
    final dropped = _dropped[u.unitKey] ?? const <String>{};
    final isOverride = c.teamId != suggested;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        key: Key('as_chosen_${u.unitKey}'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: crm.primary.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(12), border: Border.all(color: crm.primary, width: 1.4)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.check_circle_rounded, color: crm.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(c.teamName, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: crm.textPrimary)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: allocTierStyle(crm, c.tier).color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
                  child: Text(allocTierStyle(crm, c.tier).label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: allocTierStyle(crm, c.tier).color)),
                ),
                if (c.needsApproval) Text("Needs the Artist Head's OK", style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: crm.warning)),
                if (_forced.contains(u.unitKey)) Text('Assigned anyway', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: crm.destructive)),
              ]),
              const SizedBox(height: 2),
              Text(
                [c.lead?.name ?? '', if (c.assistants.where((a) => !dropped.contains(a.id)).isNotEmpty) 'with ${c.assistants.where((a) => !dropped.contains(a.id)).map((a) => a.name).join(', ')}'].where((x) => x.isNotEmpty).join(' '),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: crm.textPrimary),
              ),
              Text(c.reason, style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
              for (final w in c.warnings) Text(w, style: TextStyle(fontSize: 11.5, color: crm.warning)),
            ]),
          ),
          TextButton(key: Key('as_change_${u.unitKey}'), onPressed: widget.saving ? null : () => setState(() => _open.add(u.unitKey)), child: const Text('Change')),
        ]),
      ),
      if (c.assistants.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text('Assistants with ${c.lead?.name ?? c.teamName}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: crm.textSecondary)),
        const SizedBox(height: 4),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final a in c.assistants)
            FilterChip(
              key: Key('as_asst_${u.unitKey}_${a.id}'),
              label: Text(a.name),
              selected: !dropped.contains(a.id),
              onSelected: (on) => setState(() => on ? _dropped[u.unitKey]?.remove(a.id) : (_dropped[u.unitKey] ??= {}).add(a.id)),
            ),
        ]),
      ],
      if (isOverride) ...[
        const SizedBox(height: 8),
        Text('Why ${c.teamName} rather than the suggestion?', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: crm.textSecondary)),
        const SizedBox(height: 4),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final (i, r) in kOverrideReasons.indexed)
            ChoiceChip(key: Key('as_reason_${u.unitKey}_$i'), label: Text(r), selected: _reason[u.unitKey] == r, onSelected: (_) => setState(() => _reason[u.unitKey] = r)),
        ]),
      ],
    ]);
  }

  Widget _leftCard(CrmTheme crm, AllocUnit u) => Container(
        key: Key('as_left_${u.unitKey}'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: crm.background, borderRadius: BorderRadius.circular(12), border: Border.all(color: crm.border)),
        child: Row(children: [
          Icon(Icons.support_agent_rounded, color: crm.textSecondary),
          const SizedBox(width: 10),
          Expanded(child: Text('Left for CRM — CRM chooses the artist after you save (they are told).', style: TextStyle(fontSize: 13, color: crm.textPrimary))),
          TextButton(key: Key('as_unleave_${u.unitKey}'), onPressed: widget.saving ? null : () => _unleave(u), child: const Text('Choose a team')),
        ]),
      );

  Widget _footer(CrmTheme crm) {
    final ready = _data.units.every((u) => _left.contains(u.unitKey) || _picked[u.unitKey] != null) && !_dayRefused;
    return Material(
      color: crm.surface,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_error!, key: const Key('as_error'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: crm.destructive))),
            Wrap(alignment: WrapAlignment.end, crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, runSpacing: 8, children: [
              OutlinedButton.icon(key: const Key('as_back'), onPressed: widget.saving ? null : widget.onBack, icon: const Icon(Icons.arrow_back, size: 18), label: const Text('Back')),
              if (_data.units.isNotEmpty)
                OutlinedButton(key: const Key('as_save_without'), onPressed: widget.saving || _dayRefused ? null : () => _save(leaveAll: true), child: const Text('Save without artist')),
              FilledButton.icon(
                key: const Key('as_save'),
                style: FilledButton.styleFrom(backgroundColor: crm.primary, padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16)),
                onPressed: widget.saving || !ready ? null : () => _save(),
                icon: widget.saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.check_circle_outline),
                label: Text(widget.saving ? 'Saving…' : widget.saveLabel, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// THAT DAY'S ARTISTS (2026-12-02, the user: "the sales person can see that day complete artist slots and booked location"): for each event
/// day of the booking being made, every team — the venue's region first — with her slots: booked ones show the time, the place and the
/// package (never the client), free ones say so.
class _DayArtists extends ConsumerStatefulWidget {
  const _DayArtists({required this.draft});
  final Map<String, dynamic> draft;
  @override
  ConsumerState<_DayArtists> createState() => _DayArtistsState();
}

class _DayArtistsState extends ConsumerState<_DayArtists> {
  int _dayIndex = 0;
  bool? _open; // open on a wide screen; on a phone the one-line summary shows and a tap opens it (the choice stays in view)

  List<String> get _days => [for (final d in (widget.draft['selectedDates'] as List? ?? const [])) '$d'].where((d) => RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(d)).map((d) => d.substring(0, 10)).toSet().toList()..sort();

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final days = _days;
    if (days.isEmpty) return const SizedBox.shrink();
    final day = days[_dayIndex.clamp(0, days.length - 1)];
    final async = ref.watch(dayViewProvider((day: day, districtId: '${widget.draft['districtId'] ?? ''}', pincode: '${widget.draft['pincode'] ?? ''}')));
    final view = async.value;
    final open = _open ??= MediaQuery.sizeOf(context).width >= 600;
    return Container(
      key: const Key('as_day_view'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: crm.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(
          key: const Key('as_day_view_toggle'),
          onTap: () => setState(() => _open = !open),
          child: Row(children: [
            Icon(Icons.calendar_view_day_rounded, size: 18, color: crm.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                view == null || !view.on ? 'Artists on ${allocDay(day)}' : 'Artists on ${allocDay(day)} · ${view.booked} of ${view.planned} slots booked, ${view.free} free',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: crm.textPrimary),
              ),
            ),
            Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: crm.textSecondary),
          ]),
        ),
        if (open) ...[
          if (days.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(spacing: 6, runSpacing: 6, children: [
                for (final (i, d) in days.indexed) ChoiceChip(key: Key('as_day_$d'), label: Text(allocDay(d)), selected: i == _dayIndex, onSelected: (_) => setState(() => _dayIndex = i)),
              ]),
            ),
          const SizedBox(height: 8),
          async.when(
            loading: () => const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator()),
            error: (e, _) => Text(friendlyErrorMessage(e), style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
            data: (v) {
              if (!v.on || v.teams.isEmpty) return Text('No artist teams to show for this day.', style: TextStyle(fontSize: 12.5, color: crm.textSecondary));
              final inRegion = v.teams.where((t) => t.sameRegion).toList();
              final others = v.teams.where((t) => !t.sameRegion).toList();
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (inRegion.isNotEmpty && v.regionName.isNotEmpty) _groupTitle(crm, '${v.regionName} region (the venue\'s)'),
                for (final t in inRegion) _team(crm, t),
                if (inRegion.isNotEmpty && others.isNotEmpty) _groupTitle(crm, 'Other teams'),
                for (final t in others) _team(crm, t),
              ]);
            },
          ),
        ],
      ]),
    );
  }

  Widget _groupTitle(CrmTheme crm, String text) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 4),
        child: Text(text.toUpperCase(), style: TextStyle(fontSize: 10.5, letterSpacing: 0.8, fontWeight: FontWeight.w800, color: crm.textSecondary)),
      );

  ({String text, Color color}) _status(CrmTheme crm, DayViewTeam t) => switch (t.status) {
        'free' => (text: 'Free all day', color: crm.success),
        'full' => (text: 'Full', color: crm.destructive),
        'on_leave' => (text: 'On leave', color: crm.textSecondary),
        'half_leave' => (text: 'Half-day leave · ${t.used} of ${t.of}', color: crm.warning),
        _ => (text: '${t.used} of ${t.of} booked', color: crm.warning),
      };

  Widget _team(CrmTheme crm, DayViewTeam t) {
    final st = _status(crm, t);
    return Container(
      key: Key('as_dv_team_${t.id}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: crm.background, borderRadius: BorderRadius.circular(10), border: Border.all(color: crm.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(t.name, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: crm.textPrimary)),
          if (t.regionName.isNotEmpty) Text(t.regionName, style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: st.color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
            child: Text(st.text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: st.color)),
          ),
        ]),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [for (final sl in t.slots) _slot(crm, t, sl)]),
      ]),
    );
  }

  Widget _slot(CrmTheme crm, DayViewTeam t, DayViewSlot sl) {
    final label = sl.extra ? 'Extra' : sl.key;
    final color = !sl.booked ? crm.success : sl.extra || sl.over ? crm.warning : crm.textSecondary;
    final text = sl.booked
        ? [label, '${fmtHHMM(sl.start)}–${fmtHHMM(sl.end)}', if (sl.place.isNotEmpty) sl.place, if (sl.package.isNotEmpty) sl.package].join(' · ')
        : '$label · Free';
    return Container(
      key: Key('as_dv_slot_${t.id}_${sl.key}'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: sl.booked ? color.withValues(alpha: 0.08) : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: sl.booked ? 0.25 : 0.6)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(sl.booked ? Icons.place_rounded : Icons.check_circle_outline_rounded, size: 13, color: color),
        const SizedBox(width: 4),
        Flexible(child: Text(text, style: TextStyle(fontSize: 11.5, fontWeight: sl.booked ? FontWeight.w600 : FontWeight.w700, color: sl.booked ? crm.textPrimary : color))),
      ]),
    );
  }
}
