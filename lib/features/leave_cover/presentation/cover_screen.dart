import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/allocation/data/allocation_models.dart' show AllocationRefusal;
import 'package:nizan_crm/features/allocation/presentation/widgets/artist_conflict_dialog.dart' show showArtistConflictDialog;
import 'package:nizan_crm/features/allocation/services/allocation_service.dart' show istDayIso, refreshAllocation;
import 'package:nizan_crm/features/leave_cover/data/leave_cover.dart';
import 'package:nizan_crm/features/leave_cover/presentation/cover_report_view.dart';
import 'package:nizan_crm/features/leave_cover/presentation/cover_widgets.dart';
import 'package:nizan_crm/features/leave_cover/presentation/emergency_leave_dialog.dart';
import 'package:nizan_crm/features/leave_cover/services/leave_cover_service.dart';

/// EMERGENCY COVER (/booking/cover) — works that need another artist because hers is on leave (an emergency one at once, a planned one
/// when approved). The soonest first, today and tomorrow marked; "Find cover" lists the teams ranked as the allocation ranks them and
/// every other artist with how free she is; the pick swaps her for the new person on that work and both are told. The Artist Head, CRM
/// and managers act here; leadership reads. Report: emergency leaves per artist per month (the 5-Pillar evaluation reads the same).
class CoverScreen extends ConsumerStatefulWidget {
  const CoverScreen({super.key, this.now});

  /// Tests only: "today".
  final DateTime? now;

  @override
  ConsumerState<CoverScreen> createState() => _CoverScreenState();
}

class _CoverScreenState extends ConsumerState<CoverScreen> {
  /// 'open' | 'done' | 'report'
  String _tab = 'open';
  bool get _done => _tab == 'done';

  String get _today => istDayIso(widget.now ?? DateTime.now());

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final list = ref.watch(coverListProvider(_done ? 'done' : 'open'));
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final pad = wide ? 24.0 : 14.0;
    final canAssign = list.value?.canAssign ?? false;
    return Scaffold(
      backgroundColor: crm.background,
      body: RefreshIndicator(
        onRefresh: () async => refreshCover(ref),
        child: ListView(padding: EdgeInsets.fromLTRB(pad, 16, pad, 28), children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 980),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _header(crm, wide, canAssign),
                const SizedBox(height: 14),
                _tabs(crm, list.value),
                const SizedBox(height: 12),
                if (_tab == 'report')
                  CoverReportView(now: widget.now)
                else
                  list.when(
                    loading: () => const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
                    error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(coverListProvider)),
                    data: (l) => _done ? _doneList(crm, l) : _openList(crm, l),
                  ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _header(CrmTheme crm, bool wide, bool canAssign) {
    final report = FilledButton.tonalIcon(
      key: const Key('cover_report_emergency'),
      onPressed: () async {
        if (await showEmergencyLeaveDialog(context, forOthers: true)) refreshCover(ref);
      },
      icon: const Icon(Icons.sick_outlined, size: 18),
      label: const Text('Report emergency leave'),
    );
    final title = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        width: wide ? 44 : 38,
        height: wide ? 44 : 38,
        decoration: BoxDecoration(color: crm.destructive.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
        child: Icon(Icons.person_off_outlined, color: crm.destructive, size: wide ? 24 : 21),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Emergency cover', style: TextStyle(fontSize: wide ? 21 : 18, fontWeight: FontWeight.w800, color: crm.textPrimary)),
          const SizedBox(height: 2),
          Text('Works that need another artist because hers is on leave', style: TextStyle(fontSize: 13, color: crm.textSecondary)),
        ]),
      ),
      if (canAssign && wide) ...[const SizedBox(width: 8), report],
    ]);
    // a phone: the button under the title, so the title keeps the width
    if (wide || !canAssign) return title;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [title, const SizedBox(height: 10), report]);
  }

  Widget _tabs(CrmTheme crm, CoverList? l) {
    final open = l?.open ?? 0;
    return SegmentedButton<String>(
      segments: [
        ButtonSegment(value: 'open', label: Text(open > 0 ? 'Needs cover ($open)' : 'Needs cover', key: const Key('cover_tab_open'))),
        const ButtonSegment(value: 'done', label: Text('Done', key: Key('cover_tab_done'))),
        const ButtonSegment(value: 'report', label: Text('Report', key: Key('cover_tab_report'))),
      ],
      selected: {_tab},
      showSelectedIcon: false,
      onSelectionChanged: (s) => setState(() => _tab = s.first),
    );
  }

  Widget _openList(CrmTheme crm, CoverList l) {
    if (l.cases.isEmpty) {
      return _Empty(icon: Icons.verified_outlined, title: 'Nothing to cover', text: 'When an artist is on leave on a day she has a work, it shows here.');
    }
    final byDay = <String, List<CoverCase>>{};
    for (final c in l.cases) {
      byDay.putIfAbsent(c.firstDay, () => []).add(c);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final e in byDay.entries) ...[
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 8),
          child: Text(
            '${coverDayLabel(e.key, _today)}${coverDayLabel(e.key, _today) == coverDayText(e.key) ? '' : ' · ${coverDayText(e.key)}'}  ·  ${e.value.length} ${e.value.length == 1 ? 'work' : 'works'}',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: crm.textSecondary, letterSpacing: 0.2),
          ),
        ),
        for (final c in e.value) _CaseCard(kase: c, canAssign: l.canAssign, onChanged: () => refreshCover(ref), onCovered: _covered),
      ],
    ]);
  }

  Widget _doneList(CrmTheme crm, CoverList l) {
    if (l.cases.isEmpty) return _Empty(icon: Icons.history_rounded, title: 'Nothing yet', text: 'Covered and closed works of the last 30 days show here.');
    return Column(children: [for (final c in l.cases) _CaseCard(kase: c, canAssign: l.canAssign, onChanged: () => refreshCover(ref), onCovered: _covered)]);
  }

  /// A pick went through: say so, with "Tell the client" at hand (the screen stays while the sheet and the card go).
  void _covered(CoverCase c) {
    refreshCover(ref);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('${c.coverName} covers #${c.bookingNumber}. Both are told.'),
      duration: const Duration(seconds: 8),
      action: c.clientPhone.isEmpty
          ? null
          : SnackBarAction(
              label: 'Tell the client',
              onPressed: () async {
                if (mounted && await showTellClientDialog(context, c) && mounted) refreshCover(ref);
              },
            ),
    ));
  }
}

class _CaseCard extends ConsumerWidget {
  const _CaseCard({required this.kase, required this.canAssign, required this.onChanged, required this.onCovered});
  final CoverCase kase;
  final bool canAssign;
  final VoidCallback onChanged;
  final ValueChanged<CoverCase> onCovered;

  Future<void> _close(BuildContext context, WidgetRef ref) async {
    final text = await showDialog<String>(context: context, builder: (_) => const _HandledDialog());
    if (text == null || !context.mounted) return;
    try {
      await ref.read(leaveCoverServiceProvider).close(kase.id, text);
      onChanged();
    } catch (e) {
      if (context.mounted) showErrorSnackBar(context, e);
      onChanged();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final accent = !kase.isOpen ? (kase.missed ? crm.destructive : crm.success) : kase.urgent ? crm.destructive : crm.warning;
    final place = kase.days.map((d) => d.place).firstWhere((p) => p.isNotEmpty, orElse: () => '');
    return Container(
      key: Key('cover_case_${kase.id}'),
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: crm.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: crm.border.withValues(alpha: 0.8)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      clipBehavior: Clip.antiAlias,
      // the stripe on the left: red for today / tomorrow, amber later, green when covered (a Stack, not an IntrinsicHeight row)
      child: Stack(children: [
        Positioned(left: 0, top: 0, bottom: 0, width: 4, child: ColoredBox(color: accent)),
        Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text('#${kase.bookingNumber} · ${kase.customerName}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: crm.textPrimary)),
                  if (kase.isOpen && kase.urgent) _Chip(text: 'Urgent', color: crm.destructive),
                  _Chip(text: kase.emergency ? 'Emergency leave' : 'Leave', color: kase.emergency ? crm.destructive : crm.textSecondary),
                ]),
                const SizedBox(height: 4),
                Text([kase.label, ...kase.days.map((d) => d.text)].where((x) => x.isNotEmpty).join(' · '), style: TextStyle(fontSize: 13, color: crm.textPrimary)),
                if (place.isNotEmpty) Text(place, style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
                const SizedBox(height: 6),
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: kase.employeeName, style: const TextStyle(fontWeight: FontWeight.w700)),
                    TextSpan(text: ' (${coverRoleText(kase.role)}) is on leave'),
                    if (kase.leaveReason.isNotEmpty) TextSpan(text: ' — ${kase.leaveReason}', style: TextStyle(color: crm.textSecondary)),
                  ]),
                  style: TextStyle(fontSize: 13, color: crm.textPrimary),
                ),
                if (kase.otherDays.isNotEmpty && kase.isOpen)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('The package also runs on ${kase.otherDays.map(coverDayText).join(', ')} — whoever covers takes that too.', style: TextStyle(fontSize: 12, color: crm.warning)),
                  ),
                if (!kase.isOpen || kase.missed)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(children: [
                      Icon(kase.missed ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded, size: 16, color: accent),
                      const SizedBox(width: 6),
                      Expanded(child: Text(kase.outcomeText, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: crm.textPrimary))),
                    ]),
                  ),
                if (kase.fleet.involved) _FleetLine(kase: kase),
                if (kase.canTellClient) _ClientLine(kase: kase, canAssign: canAssign, onChanged: onChanged),
                if (canAssign && kase.isOpen && !kase.missed) ...[
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    FilledButton.icon(
                      key: Key('cover_find_${kase.id}'),
                      onPressed: () async {
                        final covered = await showCoverPicker(context, kase);
                        if (covered != null) onCovered(covered);
                      },
                      icon: const Icon(Icons.person_search_outlined, size: 18),
                      label: const Text('Find cover'),
                    ),
                    TextButton(key: Key('cover_close_${kase.id}'), onPressed: () => _close(context, ref), child: const Text('Mark handled')),
                  ]),
                ],
              ]),
            ),
      ]),
    );
  }
}

/// The trip on the work (a driver / vehicle): fleet is told and re-checks the pickup once a new artist is on.
class _FleetLine extends StatelessWidget {
  const _FleetLine({required this.kase});
  final CoverCase kase;
  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final f = kase.fleet;
    final trip = f.tripText.isEmpty ? 'A driver / vehicle is on this work' : 'Trip: ${f.tripText}';
    final String state;
    final Color color;
    if (f.checked) {
      state = 'fleet re-checked it${f.checkedByName.isEmpty ? '' : ' (${f.checkedByName})'}';
      color = crm.success;
    } else if (kase.isCovered) {
      state = 'fleet to re-check the pickup';
      color = crm.warning;
    } else {
      state = 'fleet is told';
      color = crm.textSecondary;
    }
    return Padding(
      key: Key('cover_fleet_${kase.id}'),
      padding: const EdgeInsets.only(top: 6),
      child: Row(children: [
        Icon(Icons.local_shipping_outlined, size: 16, color: color),
        const SizedBox(width: 6),
        Expanded(child: Text('$trip — $state', style: TextStyle(fontSize: 12.5, color: crm.textSecondary))),
      ]),
    );
  }
}

/// A covered work: tell the client of the new artist on WhatsApp (and whether someone did).
class _ClientLine extends ConsumerWidget {
  const _ClientLine({required this.kase, required this.canAssign, required this.onChanged});
  final CoverCase kase;
  final bool canAssign;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final told = kase.clientTold;
    final when = kase.clientToldAt == null ? '' : MaterialLocalizations.of(context).formatShortMonthDay(kase.clientToldAt!);
    final VoidCallback? tell = kase.clientPhone.isEmpty
        ? null
        : () async {
            if (await showTellClientDialog(context, kase)) onChanged();
          };
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        if (told)
          Text('Client told${kase.clientToldByName.isEmpty ? '' : ' by ${kase.clientToldByName}'}${when.isEmpty ? '' : ' · $when'}', key: Key('cover_client_told_${kase.id}'), style: TextStyle(fontSize: 12.5, color: crm.success, fontWeight: FontWeight.w600))
        else if (!canAssign)
          Text('Client not told yet', style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
        if (canAssign)
          Tooltip(
            message: kase.clientPhone.isEmpty ? 'No phone number on the booking' : 'Opens WhatsApp with a ready message',
            child: told
                ? TextButton.icon(key: Key('cover_tell_${kase.id}'), onPressed: tell, icon: const Icon(Icons.chat_outlined, size: 16), label: const Text('Message again'))
                : OutlinedButton.icon(key: Key('cover_tell_${kase.id}'), onPressed: tell, icon: const Icon(Icons.chat_outlined, size: 16), label: const Text('Tell the client')),
          ),
      ]),
    );
  }
}

/// "Mark it handled": how it was handled (the dialog owns its text field — it is still drawn while it closes). → the note, or null.
class _HandledDialog extends StatefulWidget {
  const _HandledDialog();
  @override
  State<_HandledDialog> createState() => _HandledDialogState();
}

class _HandledDialogState extends State<_HandledDialog> {
  final _note = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final text = _note.text.trim();
    if (text.length < 3) return setState(() => _error = 'Say how it was handled.');
    Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Mark it handled'),
        content: SizedBox(
          width: 420,
          child: TextField(
            key: const Key('cover_close_note'),
            controller: _note,
            autofocus: true,
            maxLines: 2,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              labelText: 'How was it handled?',
              hintText: 'e.g. The client moved the event to next week',
              errorText: _error,
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(key: const Key('cover_close_save'), onPressed: _save, child: const Text('Save')),
        ],
      );
}

/// "Who covers it?" — the teams ranked and every other artist; the pick (after a yes) swaps her out. → the covered case, or null.
Future<CoverCase?> showCoverPicker(BuildContext context, CoverCase kase) => showModalBottomSheet<CoverCase>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 760),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => FractionallySizedBox(heightFactor: 0.88, child: CoverPicker(kase: kase)),
    );

class CoverPicker extends ConsumerStatefulWidget {
  const CoverPicker({super.key, required this.kase});
  final CoverCase kase;

  @override
  ConsumerState<CoverPicker> createState() => _CoverPickerState();
}

class _CoverPickerState extends ConsumerState<CoverPicker> {
  String _query = '';
  bool _busy = false;
  String? _error;

  Future<void> _pick(String employeeId, String name, {bool confirmConflicts = false}) async {
    final k = widget.kase;
    if (!confirmConflicts) {
      final when = k.days.map((d) => d.text).join(', ');
      final yes = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Put $name on #${k.bookingNumber}?'),
          content: Text('$name works it as ${coverRoleText(k.role)} in place of ${k.employeeName} ($when). Both are told.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(key: const Key('cover_pick_yes'), onPressed: () => Navigator.pop(context, true), child: Text('Put $name on')),
          ],
        ),
      );
      if (yes != true || !mounted) return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final covered = await ref.read(leaveCoverServiceProvider).assign(k.id, employeeId, confirmConflicts: confirmConflicts);
      refreshAllocation(ref);
      // the screen says so, with "Tell the client" at hand
      if (mounted) Navigator.pop(context, covered);
    } on AllocationRefusal catch (r) {
      if (!mounted) return;
      setState(() => _busy = false);
      if (r.isConflict && !confirmConflicts) {
        if (await showArtistConflictDialog(context, r) && mounted) await _pick(employeeId, name, confirmConflicts: true);
        return;
      }
      setState(() => _error = r.message);
      ref.invalidate(coverCandidatesProvider(k.id));
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = friendlyErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final k = widget.kase;
    final c = ref.watch(coverCandidatesProvider(k.id));
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Who covers #${k.bookingNumber}?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: crm.textPrimary)),
              const SizedBox(height: 2),
              Text(
                'In place of ${k.employeeName} (${coverRoleText(k.role)}) · ${[k.label, ...k.days.map((d) => d.text)].where((x) => x.isNotEmpty).join(' · ')}',
                style: TextStyle(fontSize: 13, color: crm.textSecondary),
              ),
            ]),
          ),
          IconButton(tooltip: 'Close', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
        ]),
      ),
      if (_busy) const LinearProgressIndicator(minHeight: 2) else const Divider(height: 2),
      Expanded(
        child: c.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(coverCandidatesProvider(k.id))),
          data: (d) {
            final q = _query.trim().toLowerCase();
            final people = q.isEmpty ? d.people : d.people.where((p) => p.name.toLowerCase().contains(q)).toList();
            final teams = q.isEmpty ? d.teams : d.teams.where((t) => t.name.toLowerCase().contains(q) || t.teamName.toLowerCase().contains(q)).toList();
            final others = d.staff.where((s) => s.employeeId != k.employeeId).toList();
            return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
              if (_error != null)
                Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(_error!, key: const Key('cover_pick_error'), style: TextStyle(color: crm.destructive, fontSize: 13))),
              if (others.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text('Also on it: ${others.map((s) => '${s.name} (${coverRoleText(s.roleType)})').join(', ')}', style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
                ),
              TextField(
                key: const Key('cover_search'),
                onChanged: (v) => setState(() => _query = v),
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded), hintText: 'Search a name', isDense: true, border: OutlineInputBorder()),
              ),
              if (teams.isNotEmpty) ...[
                _Section(text: 'Teams — ranked as the allocation ranks them'),
                for (final t in teams)
                  _OptionRow(
                    key: Key('cover_team_${t.employeeId}'),
                    title: t.name,
                    subtitle: t.teamName,
                    chip: _tierChip(crm, t),
                    reason: t.reason,
                    warnings: t.warnings,
                    dim: t.blocked,
                    enabled: d.canAssign && !_busy,
                    onPick: () => _pick(t.employeeId, t.name),
                  ),
              ],
              _Section(text: k.role == 'lead' ? (d.teams.isEmpty ? 'Artists' : 'Other artists') : 'Artists and assistants'),
              if (people.isEmpty) Text('No one else found.', style: TextStyle(color: crm.textSecondary, fontSize: 13)),
              for (final p in people)
                _OptionRow(
                  key: Key('cover_person_${p.employeeId}'),
                  title: p.name,
                  subtitle: [if (p.artistRole == 'assistant') 'Assistant', if (p.associate) 'Associate (outsource)'].join(' · '),
                  chip: _statusChip(crm, p),
                  reason: p.reason,
                  dim: p.blocked,
                  phone: p.phone,
                  enabled: d.canAssign && !_busy,
                  onPick: () => _pick(p.employeeId, p.name),
                ),
            ]);
          },
        ),
      ),
    ]);
  }

  Widget _tierChip(CrmTheme crm, CoverTeamOption t) {
    if (t.recommended) return _Chip(text: 'Best fit', color: crm.success);
    return switch (t.tier) {
      'continue' => _Chip(text: 'On her route', color: crm.success),
      'new_route' => _Chip(text: 'Free', color: crm.primary),
      'far' => _Chip(text: 'Far', color: crm.warning),
      'extra' => _Chip(text: 'Extra slot', color: const Color(0xFFD99A06)),
      _ => _Chip(text: 'Busy', color: crm.destructive),
    };
  }

  Widget _statusChip(CrmTheme crm, CoverPerson p) => switch (p.status) {
        'free' => _Chip(text: 'Free', color: crm.success),
        'busy_day' => _Chip(text: 'Busy that day', color: crm.warning),
        'on_leave' => _Chip(text: 'On leave', color: crm.destructive),
        _ => _Chip(text: 'Clash', color: crm.destructive),
      };
}

class _Section extends StatelessWidget {
  const _Section({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text(text.toUpperCase(), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 0.6, color: context.crmColors.textSecondary)),
      );
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({super.key, required this.title, this.subtitle = '', required this.chip, this.reason = '', this.warnings = const [], this.dim = false, this.phone = '', required this.enabled, required this.onPick});
  final String title, subtitle, reason, phone;
  final Widget chip;
  final List<String> warnings;
  final bool dim, enabled;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(color: dim ? crm.background : crm.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: crm.border)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(title, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: dim ? crm.textSecondary : crm.textPrimary)),
              chip,
            ]),
            if (subtitle.isNotEmpty) Text(subtitle, style: TextStyle(fontSize: 12, color: crm.textSecondary)),
            if (reason.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(reason, style: TextStyle(fontSize: 12.5, color: crm.textSecondary))),
            for (final w in warnings) Text(w, style: TextStyle(fontSize: 12, color: crm.warning)),
          ]),
        ),
        if (phone.isNotEmpty)
          IconButton(
            tooltip: 'Call $title',
            onPressed: () => launchUrl(Uri(scheme: 'tel', path: phone)),
            icon: Icon(Icons.call_outlined, size: 20, color: crm.primary),
          ),
        const SizedBox(width: 4),
        dim
            ? OutlinedButton(onPressed: enabled ? onPick : null, child: const Text('Choose'))
            : FilledButton.tonal(onPressed: enabled ? onPick : null, child: const Text('Choose')),
      ]),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.color});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: color)),
      );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.title, required this.text});
  final IconData icon;
  final String title, text;
  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Column(children: [
          Icon(icon, size: 40, color: crm.textSecondary.withValues(alpha: 0.6)),
          const SizedBox(height: 10),
          Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: crm.textPrimary)),
          const SizedBox(height: 4),
          Text(text, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: crm.textSecondary)),
        ]),
      ),
    );
  }
}
