import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/allocation/services/allocation_service.dart' show istDayIso, refreshAllocation, teamCandidatesProvider;
import 'package:nizan_crm/features/leave_cover/data/leave_cover.dart';
import 'package:nizan_crm/features/leave_cover/services/leave_cover_service.dart';

/// "Can't come?" — report an emergency leave for today or tomorrow (backend POST /api/leave/emergency). It is approved at once: the
/// artist is blocked for new works and each of her works on those days goes to the Artist Head and CRM to find another artist.
/// [forOthers]: the Artist Head / CRM report it for an artist after her call (an artist picker); else it is the signed-in artist's own.
/// True when it was recorded.
Future<bool> showEmergencyLeaveDialog(BuildContext context, {bool forOthers = false}) async =>
    await showDialog<bool>(context: context, builder: (_) => EmergencyLeaveDialog(forOthers: forOthers)) ?? false;

class EmergencyLeaveDialog extends ConsumerStatefulWidget {
  const EmergencyLeaveDialog({super.key, this.forOthers = false, this.now});
  final bool forOthers;

  /// Tests only: "today".
  final DateTime? now;

  @override
  ConsumerState<EmergencyLeaveDialog> createState() => _EmergencyLeaveDialogState();
}

class _EmergencyLeaveDialogState extends ConsumerState<EmergencyLeaveDialog> {
  String? _employeeId;
  int _start = 0; // 0 = today, 1 = tomorrow
  int _days = 1;
  String _half = 'none';
  final _reason = TextEditingController();
  EmergencyPreview? _preview;
  bool _busy = false;
  String? _error;

  DateTime get _now => widget.now ?? DateTime.now();
  String get _today => istDayIso(_now);
  String get _fromDay => istDayIso(_now.add(Duration(days: _start)));
  String get _toDay => istDayIso(_now.add(Duration(days: _start + _days - 1)));

  Map<String, dynamic> get _body => LeaveCoverService.emergencyBody(
        employeeId: widget.forOthers ? _employeeId : null,
        fromDay: _fromDay,
        toDay: _toDay,
        halfDay: _days == 1 ? _half : 'none',
        reason: _reason.text.trim(),
      );

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    if (widget.forOthers && (_employeeId ?? '').isEmpty) return setState(() => _error = 'Choose the artist.');
    if (_reason.text.trim().length < 3) return setState(() => _error = 'Say briefly what happened.');
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final p = await ref.read(leaveCoverServiceProvider).previewEmergency(_body);
      if (mounted) setState(() => _preview = p);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final message = await ref.read(leaveCoverServiceProvider).raiseEmergency(_body);
      refreshCover(ref);
      refreshAllocation(ref);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = friendlyErrorMessage(e);
          _busy = false;
        });
      }
    }
  }

  /// "tomorrow (morning)" / "today to Wed 9 Dec" — mid-sentence, so today / tomorrow in small letters.
  String get _when {
    String day(String d) {
      final l = coverDayLabel(d, _today);
      return l == 'Today' || l == 'Tomorrow' ? l.toLowerCase() : 'on $l';
    }

    final to = _days == 1 ? '' : ' to ${day(_toDay).replaceFirst('on ', '')}';
    return '${day(_fromDay)}$to${_days == 1 ? halfDayText(_half) : ''}';
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final p = _preview;
    return AlertDialog(
      icon: Icon(Icons.sick_outlined, color: crm.destructive),
      title: Text(p == null ? (widget.forOthers ? 'Report an emergency leave' : "Can't come? Emergency leave") : 'Check before you send'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, minWidth: 300),
        child: SingleChildScrollView(child: p == null ? _form(crm) : _check(crm, p)),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => p == null ? Navigator.pop(context, false) : setState(() => _preview = null),
          child: Text(p == null ? 'Cancel' : 'Back'),
        ),
        if (p == null)
          FilledButton(key: const Key('emergency_next'), onPressed: _busy ? null : _next, child: _busy ? const _Spinner() : const Text('Next'))
        else
          FilledButton(
            key: const Key('emergency_confirm'),
            style: FilledButton.styleFrom(backgroundColor: crm.destructive),
            onPressed: _busy ? null : _send,
            child: _busy ? const _Spinner() : const Text('Report emergency leave'),
          ),
      ],
    );
  }

  Widget _label(CrmTheme crm, String text) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Text(text, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: crm.textSecondary)),
      );

  Widget _form(CrmTheme crm) {
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(
        widget.forOthers
            ? 'For an artist who called in. It is approved at once — her works on those days come to the cover list.'
            : 'For today or tomorrow only. It is approved at once and your works on those days go to the Artist Head to find another artist. For a later day, apply leave in HR → Leave.',
        style: TextStyle(fontSize: 13, color: crm.textSecondary, height: 1.35),
      ),
      if (widget.forOthers) ...[
        _label(crm, 'Artist'),
        _ArtistPicker(value: _employeeId, onChanged: (id) => setState(() => _employeeId = id)),
      ],
      _label(crm, 'From'),
      SegmentedButton<int>(
        segments: const [
          ButtonSegment(value: 0, label: Text('Today', key: Key('emergency_from_today'))),
          ButtonSegment(value: 1, label: Text('Tomorrow', key: Key('emergency_from_tomorrow'))),
        ],
        selected: {_start},
        showSelectedIcon: false,
        onSelectionChanged: (s) => setState(() => _start = s.first),
      ),
      _label(crm, 'For how long'),
      DropdownButtonFormField<int>(
        key: const Key('emergency_days'),
        initialValue: _days,
        isDense: true,
        decoration: const InputDecoration(border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
        items: [for (var i = 1; i <= 7; i++) DropdownMenuItem(value: i, child: Text(i == 1 ? '1 day' : '$i days'))],
        onChanged: (v) => setState(() {
          _days = v ?? 1;
          if (_days > 1) _half = 'none';
        }),
      ),
      if (_days == 1) ...[
        _label(crm, 'Part of the day'),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'none', label: Text('Full day')),
            ButtonSegment(value: 'first', label: Text('Morning')),
            ButtonSegment(value: 'second', label: Text('Evening')),
          ],
          selected: {_half},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() => _half = s.first),
        ),
      ],
      _label(crm, 'What happened'),
      TextField(
        key: const Key('emergency_reason'),
        controller: _reason,
        maxLines: 2,
        maxLength: 300,
        decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'e.g. Fever since last night', isDense: true),
      ),
      if (_error != null) _ErrorLine(text: _error!),
    ]);
  }

  Widget _check(CrmTheme crm, EmergencyPreview p) {
    final who = widget.forOthers ? p.employeeName : 'You';
    final verb = widget.forOthers ? 'is' : 'are';
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('$who $verb on emergency leave $_when.', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: crm.textPrimary)),
      const SizedBox(height: 10),
      if (p.works.isEmpty)
        Text(
          widget.forOthers ? 'She has no works on those days. HR and the Artist Head are told.' : 'You have no works on those days. HR and the Artist Head are told.',
          style: TextStyle(fontSize: 13, color: crm.textSecondary),
        )
      else ...[
        Text(
          '${p.works.length == 1 ? 'This work goes' : 'These ${p.works.length} works go'} to the Artist Head and CRM to find another artist:',
          style: TextStyle(fontSize: 13, color: crm.textSecondary),
        ),
        const SizedBox(height: 8),
        for (final w in p.works)
          Container(
            key: const Key('emergency_work'),
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: crm.background, borderRadius: BorderRadius.circular(10), border: Border.all(color: crm.border)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('#${w.bookingNumber} · ${w.customerName}', style: TextStyle(fontWeight: FontWeight.w700, color: crm.textPrimary)),
              const SizedBox(height: 2),
              Text(
                [w.label, ...w.days.map((d) => d.text), coverRoleText(w.role)].where((x) => x.isNotEmpty).join(' · '),
                style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
              ),
              if (w.otherDays.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text('This package also runs on ${w.otherDays.map(coverDayText).join(', ')} — whoever covers takes that too.', style: TextStyle(fontSize: 12, color: crm.warning)),
                ),
            ]),
          ),
      ],
      if (_error != null) _ErrorLine(text: _error!),
    ]);
  }
}

class _ArtistPicker extends ConsumerWidget {
  const _ArtistPicker({required this.value, required this.onChanged});
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final people = ref.watch(teamCandidatesProvider);
    return people.when(
      loading: () => const LinearProgressIndicator(),
      error: (e, _) => _ErrorLine(text: friendlyErrorMessage(e)),
      // full width without a LayoutBuilder: AlertDialog measures its content (IntrinsicWidth), which a LayoutBuilder can't answer
      data: (list) => DropdownMenu<String>(
        key: const Key('emergency_artist'),
        expandedInsets: EdgeInsets.zero,
        enableFilter: true,
        requestFocusOnTap: true,
        menuHeight: 300,
        hintText: 'Search the artist',
        initialSelection: value,
        onSelected: onChanged,
        dropdownMenuEntries: [
          for (final p in list) DropdownMenuEntry(value: p.id, label: p.name, labelWidget: Text(p.artistRole == 'assistant' ? '${p.name} (assistant)' : p.name)),
        ],
      ),
    );
  }
}

class _ErrorLine extends StatelessWidget {
  const _ErrorLine({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Text(text, key: const Key('emergency_error'), style: TextStyle(color: context.crmColors.destructive, fontSize: 13)),
      );
}

class _Spinner extends StatelessWidget {
  const _Spinner();
  @override
  Widget build(BuildContext context) => const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white));
}
