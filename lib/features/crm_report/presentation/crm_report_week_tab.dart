import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/utils/file_saver.dart';
import 'package:nizan_crm/features/crm_report/data/crm_report_models.dart';
import 'package:nizan_crm/features/crm_report/presentation/crm_report_registers_tab.dart';
import 'package:nizan_crm/features/crm_report/presentation/crm_report_style.dart';
import 'package:nizan_crm/features/crm_report/services/crm_report_service.dart';

/// "Add Weekly CRM Support Data" (the PDF's pages 4–7): one entry per week, Monday to Sunday. Every count is the registers' rows — the
/// ERP's and the ones the CRM added by hand — never a number typed over it (2026-12-21: the dashboard shows the same numbers). Where the
/// ERP missed something, "Add missing row" adds it (who added it is kept, and why); under a count, how much came from rows added by hand.
/// Totals marked Auto are worked out. The workflow: Save draft → Submit weekly report (Monday, for last week) → the manager approves (the
/// week is locked) or reopens it.
class CrmReportWeekTab extends ConsumerWidget {
  final String day;
  final ValueChanged<String> onWeekChanged;
  final VoidCallback onOpenRegisters;
  const CrmReportWeekTab({super.key, required this.day, required this.onWeekChanged, required this.onOpenRegisters});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(crmWeekProvider(day));
    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(40),
        child: Center(child: CircularProgressIndicator(color: RC.primary)),
      ),
      error: (e, _) => RcCard(
        child: Text(friendlyErrorMessage(e), style: rcText(13, color: RC.red)),
      ),
      data: (v) => _WeekForm(key: ObjectKey(v), view: v, onWeekChanged: onWeekChanged, onOpenRegisters: onOpenRegisters),
    );
  }
}

class _WeekForm extends ConsumerStatefulWidget {
  final CrmWeekView view;
  final ValueChanged<String> onWeekChanged;
  final VoidCallback onOpenRegisters;
  const _WeekForm({super.key, required this.view, required this.onWeekChanged, required this.onOpenRegisters});

  @override
  ConsumerState<_WeekForm> createState() => _WeekFormState();
}

const _noteKeys = [
  'complaintDetails',
  'formsPendingReason',
  'negativeAction',
  'photosPendingDetails',
  'leaveComment',
  'changesReasons',
  'staffWhy',
  'remarks',
];
const _pendingReasons = ['Awaiting reply', 'Travelling', 'Privacy / not willing', 'Waiting for album', 'Other'];

class _WeekFormState extends ConsumerState<_WeekForm> {
  late final Map<String, TextEditingController> _notes = {
    for (final k in _noteKeys) k: TextEditingController(text: widget.view.notes.s(k)),
  };
  late String _mainReason = widget.view.typed.s('mainPendingReason');
  late String _allocated = widget.view.typed.s('staffAllocatedUpTo');
  bool _busy = false;

  CrmWeekView get v => widget.view;
  bool get _edit => v.canEdit;

  @override
  void dispose() {
    for (final c in _notes.values) {
      c.dispose();
    }
    super.dispose();
  }

  int _n(String k) => v.effective.i(k);

  Map<String, dynamic> _typed() => {
    'notes': {for (final k in _noteKeys) k: _notes[k]!.text.trim()},
    'mainPendingReason': _mainReason,
    'staffAllocatedUpTo': _allocated,
  };

  Future<void> _run(Future<CrmWeekView> Function() job, String done) async {
    setState(() => _busy = true);
    try {
      final next = await job();
      ref.invalidate(crmWeekProvider);
      ref.invalidate(crmReportDashboardProvider);
      ref.invalidate(crmRegisterProvider);
      if (mounted) {
        showSuccessSnackBar(
          context,
          next.missing.isNotEmpty && next.status == 'draft' ? '$done — ${next.missing.length} thing(s) to fix before submitting' : done,
        );
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
      ref.invalidate(crmWeekProvider);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() => _run(() => ref.read(crmReportServiceProvider).saveWeek(v.from, _typed()), 'Draft saved');

  Future<void> _submit() => _run(() async {
    final svc = ref.read(crmReportServiceProvider);
    await svc.saveWeek(v.from, _typed());
    return svc.weekAction(v.from, 'submit');
  }, 'Weekly report submitted');

  /// A week is always Monday to Sunday (it is saved, approved and locked as one), so a date is not typed: any day picked on the
  /// calendar opens the week it falls in.
  Future<void> _pickWeek(String current) async {
    final first = DateTime(2020);
    final last = DateTime(DateTime.now().year + 1, 12, 31);
    var initial = DateTime.tryParse(current) ?? DateTime.now();
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      helpText: 'Pick a day',
      confirmText: 'Open week',
    );
    if (picked == null || !mounted) return;
    final monday = DateUtils.dateOnly(picked).subtract(Duration(days: picked.weekday - DateTime.monday));
    final day = '${monday.year}-${monday.month.toString().padLeft(2, '0')}-${monday.day.toString().padLeft(2, '0')}';
    if (day != v.from) widget.onWeekChanged(day);
  }

  /// The week's form as a file. An editable week is saved first, so the file holds what is on the screen.
  Future<void> _download(String format) async {
    setState(() => _busy = true);
    try {
      final svc = ref.read(crmReportServiceProvider);
      if (_edit) {
        await svc.saveWeek(v.from, _typed());
        ref.invalidate(crmReportDashboardProvider);
      }
      final (name, bytes) = await svc.exportWeek(v.from, format);
      await saveFileBytes(
        name,
        bytes,
        mime: format == 'pdf' ? 'application/pdf' : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
      if (mounted) showSuccessSnackBar(context, _edit ? 'Draft saved · downloaded $name' : 'Downloaded $name');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _approve() => _run(() => ref.read(crmReportServiceProvider).weekAction(v.from, 'approve'), 'Week approved and locked');

  Future<void> _reopen() async {
    final text = await askRcText(
      context,
      title: 'Reopen this week?',
      hint: 'Why (optional)',
      confirm: 'Reopen',
      maxLength: 500,
      maxLines: 3,
      fieldKey: const Key('crm_week_reopen_note'),
      confirmKey: const Key('crm_week_reopen_confirm'),
    );
    if (text != null) await _run(() => ref.read(crmReportServiceProvider).weekAction(v.from, 'reopen', note: text), 'Week reopened');
  }

  /// A row added to [key]'s register for this week — what the ERP missed (and a staff request). The counts follow from it.
  Future<void> _addRow(String key) async {
    try {
      final page = await ref.read(crmRegisterProvider(RegisterQuery(key, CrmPeriod.week(DateTime.parse(v.from)))).future);
      if (!mounted) return;
      final saved = await showDialog<bool>(
        context: context,
        builder: (_) => CrmRegisterRowDialog(page: page),
      );
      if (saved == true) {
        // the week reloads with the new row's counts, and the form is built afresh from it: what is typed on it (a reason
        // beside this button) is saved first, or it would be lost
        if (_edit) await ref.read(crmReportServiceProvider).saveWeek(v.from, _typed());
        ref.invalidate(crmWeekProvider);
        ref.invalidate(crmRegisterProvider);
        ref.invalidate(crmReportDashboardProvider);
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    }
  }

  // ── fields ──

  /// A count: the register rows (the ERP's and the ones added by hand) — not typed. Under it, how many came from rows added by hand, and
  /// a number typed over it before 21 Dec 2026 (history: not counted).
  Widget _count(String k, String label) {
    final src = countSource(v.sources, k);
    final old = v.legacy.where((l) => l.s('key') == k).firstOrNull;
    return _Field(
      label: label,
      child: Container(
        key: Key('crm_week_$k'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        // a figure, not a box to type in
        decoration: BoxDecoration(
          color: RC.bg,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: RC.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${v.effective.i(k)}', style: rcText(13, weight: FontWeight.w700)),
            if (src != null && src.hand > 0)
              Text(
                'ERP ${src.erp} · added by hand ${src.hand}',
                key: Key('crm_week_src_$k'),
                style: rcText(10, color: RC.primary, weight: FontWeight.w600),
              ),
            if (old != null)
              Text(
                'Typed earlier: ${old.i('typed')} · not counted',
                key: Key('crm_week_old_$k'),
                style: rcText(10, color: RC.muted),
              ),
          ],
        ),
      ),
    );
  }

  /// Under a section whose register the ERP fills but can miss: add the missing row (it keeps who added it, and why).
  Widget _addMissing(String register) {
    if (!_edit) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        key: Key('crm_week_add_$register'),
        onPressed: _busy ? null : () => _addRow(register),
        icon: const Icon(Icons.playlist_add, size: 16, color: RC.primary),
        label: Text(
          'Add missing row',
          style: rcText(12, weight: FontWeight.w700, color: RC.primary),
        ),
      ),
    );
  }

  /// Under a section only the ERP fills: where a missing one is put right.
  Widget _fromErp(String text, {String? key}) => Text(text, key: key == null ? null : Key(key), style: rcText(11, color: RC.muted));

  /// A note above the form (a coloured box with a title and lines).
  Widget _banner({required Key key, required Color color, required Color soft, required String title, required List<String> lines}) =>
      Container(
        key: key,
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: soft,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: rcText(13, weight: FontWeight.w700)),
            for (final l in lines)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(l, style: rcText(12)),
              ),
          ],
        ),
      );

  Widget _autoField(String label, String value, {String? key}) => _Field(
    label: '$label (Auto)',
    child: Container(
      key: key == null ? null : Key(key),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: RC.panel,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: RC.team),
      ),
      child: Text(value, style: rcText(13, color: RC.muted)),
    ),
  );

  Widget _note(String k, String label) => _Field(
    label: label,
    child: TextField(
      key: Key('crm_week_note_$k'),
      controller: _notes[k],
      enabled: _edit,
      maxLines: 3,
      minLines: 2,
      style: rcText(13),
      decoration: _deco(),
    ),
  );

  InputDecoration _deco({String? helper}) => InputDecoration(
    isDense: true,
    helperText: helper,
    helperStyle: rcText(10, color: RC.primary),
    filled: !_edit,
    fillColor: RC.bg,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(6),
      borderSide: const BorderSide(color: RC.team),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(6),
      borderSide: const BorderSide(color: RC.team),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(6),
      borderSide: const BorderSide(color: RC.primary, width: 1.5),
    ),
  );

  Widget _rows(String listKey, String empty, List<String> Function(RegisterRow) cells) {
    final list = v.list(listKey);
    if (list.isEmpty) return Text(empty, style: rcText(12, color: RC.muted));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final r in list.take(8))
          Container(
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: RC.border)),
            ),
            child: Row(
              children: [
                for (final (i, c) in cells(r).indexed)
                  Expanded(
                    flex: i == 0 ? 3 : 2,
                    child: Text(
                      c.isEmpty ? '-' : c,
                      style: rcText(12, weight: i == 0 ? FontWeight.w700 : FontWeight.w500),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          ),
        if (list.length > 8)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('and ${list.length - 8} more in the register', style: rcText(11, color: RC.muted)),
          ),
      ],
    );
  }

  Widget _openRegisters() => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      onPressed: widget.onOpenRegisters,
      icon: const Icon(Icons.table_rows_outlined, size: 16, color: RC.primary),
      label: Text(
        'Open the registers',
        style: rcText(12, weight: FontWeight.w700, color: RC.primary),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final a = v.auto;
    final statusText = switch (v.status) {
      'approved' => 'Approved · locked',
      'submitted' => 'Submitted · waiting for approval',
      _ => 'Draft',
    };
    final statusColor = switch (v.status) {
      'approved' => RC.green,
      'submitted' => RC.primary,
      _ => RC.muted,
    };
    final formsPending = (_n('formsSent') - _n('formsFilled')).clamp(0, 1 << 30);
    final photosPending = (_n('photosDue') - _n('photosSent')).clamp(0, 1 << 30);
    final allocated = _allocated.isNotEmpty ? _allocated : a.s('staffAllocatedUpTo');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // week, prepared by, reviewed by
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: RC.panel, borderRadius: BorderRadius.circular(12)),
          // one line on a wide screen (the boxes share the room, the week controls at the right); two boxes to a row on a phone
          child: LayoutBuilder(
            builder: (context, c) {
              // the arrows (2 × 48), the status pill (about 7 px a letter) and Download (about 110): one line only if each box keeps 150
              final controlsW = 96 + statusText.length * 7.0 + 24 + 8 + 110;
              final wide = (c.maxWidth - controlsW - 4 * 16) / 4 >= 150;
              final infoW = c.maxWidth < 600 ? (c.maxWidth - 16) / 2 : 200.0;
              final infos = [
                _Info(
                  label: 'Week start date',
                  value: rcDay(v.from, year: true),
                  onTap: _busy ? null : () => _pickWeek(v.from),
                  boxKey: const Key('crm_week_pick_from'),
                ),
                _Info(
                  label: 'Week end date',
                  value: rcDay(v.to, year: true),
                  onTap: _busy ? null : () => _pickWeek(v.to),
                  boxKey: const Key('crm_week_pick_to'),
                ),
                _Info(label: 'Prepared by (CRM)', value: v.preparedBy.isEmpty ? '—' : v.preparedBy),
                _Info(label: 'Reviewed by (manager)', value: v.reviewedBy.isEmpty ? '—' : v.reviewedBy),
              ];
              final arrows = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    key: const Key('crm_week_prev'),
                    tooltip: 'Week before',
                    onPressed: () =>
                        widget.onWeekChanged(DateTime.parse(v.from).subtract(const Duration(days: 7)).toIso8601String().substring(0, 10)),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  // on a phone a long status shrinks to two lines rather than pushing the arrows off the screen
                  Flexible(
                    child: Container(
                      key: const Key('crm_week_status'),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: statusColor),
                      ),
                      child: Text(
                        statusText,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: rcText(12, weight: FontWeight.w700, color: statusColor),
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('crm_week_next'),
                    tooltip: 'Week after',
                    onPressed: () =>
                        widget.onWeekChanged(DateTime.parse(v.from).add(const Duration(days: 7)).toIso8601String().substring(0, 10)),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              );
              final download = PopupMenuButton<String>(
                key: const Key('crm_week_download'),
                tooltip: 'Download this week\'s report',
                enabled: !_busy,
                position: PopupMenuPosition.under,
                onSelected: _download,
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    key: Key('crm_week_download_pdf'),
                    value: 'pdf',
                    child: ListTile(dense: true, leading: Icon(Icons.picture_as_pdf_outlined), title: Text('PDF')),
                  ),
                  PopupMenuItem(
                    key: Key('crm_week_download_xlsx'),
                    value: 'xlsx',
                    child: ListTile(dense: true, leading: Icon(Icons.table_chart_outlined), title: Text('Excel')),
                  ),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: RC.primary, borderRadius: BorderRadius.circular(20)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.download_rounded, size: 16, color: Colors.white),
                      const SizedBox(width: 6),
                      Text(
                        'Download',
                        style: rcText(12, weight: FontWeight.w700, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              );
              if (wide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final i in infos) ...[
                      Expanded(
                        child: _Info(width: double.infinity, label: i.label, value: i.value, onTap: i.onTap, boxKey: i.boxKey),
                      ),
                      const SizedBox(width: 16),
                    ],
                    arrows,
                    const SizedBox(width: 8),
                    Padding(padding: const EdgeInsets.only(bottom: 6), child: download),
                  ],
                );
              }
              return Wrap(
                spacing: 16,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [
                  for (final i in infos) _Info(width: infoW, label: i.label, value: i.value, onTap: i.onTap, boxKey: i.boxKey),
                  // the week controls stay together on a tablet; on a phone Download may take a line of its own
                  if (c.maxWidth >= 600)
                    Row(mainAxisSize: MainAxisSize.min, children: [arrows, const SizedBox(width: 8), download])
                  else ...[
                    arrows,
                    download,
                  ],
                ],
              );
            },
          ),
        ),
        // whether it was checked, by whom and when
        if (v.check.s('line').isNotEmpty) ...[
          const SizedBox(height: 10),
          Row(
            key: const Key('crm_week_check'),
            children: [
              Icon(
                v.check.s('level') == 'approved'
                    ? Icons.verified_outlined
                    : (v.check.s('level') == 'waiting' ? Icons.hourglass_top_rounded : Icons.edit_note),
                size: 16,
                color: statusColor,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(v.check.s('line'), style: rcText(12, weight: FontWeight.w600, color: statusColor)),
              ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        Text(
          'Every count is the register rows — the ERP\'s and the ones added by hand. To change a count, add the missing row.',
          key: const Key('crm_week_rows_rule'),
          style: rcText(11, color: RC.muted),
        ),
        if (v.changed.isNotEmpty) ...[
          const SizedBox(height: 12),
          _banner(
            key: const Key('crm_week_changed'),
            color: RC.warn,
            soft: RC.warnSoft,
            title: 'Changed since it was ${v.status == 'approved' ? 'approved' : 'handed in'}',
            lines: [
              for (final c in v.changed) '${c.s('label')}: ${c.i('was')} → ${c.i('now')}',
              'The form keeps what was ${v.status == 'approved' ? 'approved' : 'handed in'}. Reopen the week to take these in.',
            ],
          ),
        ],
        if (v.legacy.isNotEmpty && v.status == 'draft') ...[
          const SizedBox(height: 12),
          _banner(
            key: const Key('crm_week_legacy'),
            color: RC.team,
            soft: RC.panel,
            title: 'Numbers typed by hand earlier are not counted',
            lines: const [
              'They stay under each count as a note. Add the missing rows instead, so the dashboard shows them too.',
            ],
          ),
        ],
        if (v.status == 'draft' && v.missing.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            key: const Key('crm_week_missing'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: RC.warnSoft,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: RC.warn),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Before you submit', style: rcText(13, weight: FontWeight.w700)),
                for (final m in v.missing)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('• $m', style: rcText(12)),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        _Section(
          n: 1,
          title: 'Clients handled this week',
          hint: 'CRM support count',
          counts: [
            _count('newClients', 'New clients'),
            _count('followUpClients', 'Follow-up clients'),
            _count('supportClients', 'Support / issue clients'),
            _autoField(
              'Total clients handled',
              '${_n('newClients') + _n('followUpClients') + _n('supportClients')}',
              key: 'crm_week_auto_clients',
            ),
          ],
          wide: [_addMissing('support')],
        ),
        _Section(
          n: 2,
          title: 'Trials',
          hint: 'Names and dates go in the Trial register',
          counts: [
            _count('trialsBooked', 'Trials booked this week'),
            _autoField('Trials booked this month', '${a.i('trialsBookedMonth')}'),
            _count('trialsCompleted', 'Trials completed'),
            _count('trialsPostponed', 'Trials postponed'),
            _count('trialsCancelled', 'Trials cancelled'),
            _count('trialComplaints', 'Trial complaints'),
          ],
          wide: [
            _note('complaintDetails', 'Complaint details and action taken'),
            _fromErp('Trials come from the ERP — add a missing trial in Trials.', key: 'crm_week_erp_trials'),
          ],
        ),
        _Section(
          n: 3,
          title: 'Verification forms',
          hint: 'One row per client in the register',
          counts: [
            _count('formsSent', 'Forms sent'),
            _count('formsFilled', 'Forms filled'),
            _autoField('Forms pending', '$formsPending'),
            _autoField('Latest form sent date', a.s('latestFormSentOn').isEmpty ? '—' : rcDay(a.s('latestFormSentOn'), year: true)),
          ],
          wide: [_note('formsPendingReason', 'Reason for pending forms'), _addMissing('verification')],
        ),
        _Section(
          n: 4,
          title: 'Reviews',
          hint: 'Rating and negative comments',
          counts: [
            _count('reviewsReceived', 'Reviews received'),
            _autoField('Average star rating', a.d('averageRating')?.toStringAsFixed(1) ?? '—'),
            _count('negativeComments', 'Negative comments'),
          ],
          wide: [
            _Field(
              label: 'Negative comments by team member',
              child: _rows(
                'negativeReviews',
                'No 1–2 star review this week.',
                (r) => ['${r.cells['client'] ?? ''}', '${r.cells['member'] ?? ''}', '${r.cells['action'] ?? ''}'],
              ),
            ),
            _note('negativeAction', 'Negative comment text and action taken'),
            _addMissing('reviews'),
          ],
        ),
        _Section(
          n: 5,
          title: 'Works completed and booked',
          hint: 'Nizan and Team kept separate',
          counts: [
            _count('completedNizan', 'Completed: Nizan'),
            _count('completedTeam', 'Completed: Team'),
            _autoField('Total completed', '${_n('completedNizan') + _n('completedTeam')}'),
            _count('bookedNizan', 'Booked: Nizan'),
            _count('bookedTeam', 'Booked: Team'),
            _autoField('Total booked', '${_n('bookedNizan') + _n('bookedTeam')}'),
          ],
          wide: [
            _fromErp(
              'Works come from Bookings — add a missing booking there. Mark Nizan or Team on its row in the registers.',
              key: 'crm_week_erp_bookings',
            ),
          ],
        ),
        _Section(
          n: 6,
          title: 'Starting messages sent',
          hint: 'First message to a booked client',
          counts: [
            _count('sentNizan', 'Sent: Nizan'),
            _count('sentTeam', 'Sent: Team'),
            _autoField('Total sent', '${_n('sentNizan') + _n('sentTeam')}'),
          ],
          wide: [_fromErp('Set "Starting message sent" on the booking\'s row in the registers.'), _openRegisters()],
        ),
        _Section(
          n: 7,
          title: 'Photo collection from brides',
          hint: 'Already sent and pending',
          counts: [
            _count('photosDue', 'Brides due to send photos'),
            _count('photosSent', 'Brides who already sent'),
            _autoField('Brides pending', '$photosPending'),
            _Field(
              label: 'Main pending reason',
              child: DropdownButtonFormField<String>(
                key: const Key('crm_week_main_reason'),
                isExpanded: true,
                initialValue: _pendingReasons.contains(_mainReason)
                    ? _mainReason
                    : (_pendingReasons.contains(a.s('mainPendingReason')) ? a.s('mainPendingReason') : null),
                decoration: _deco(),
                hint: Text('Select reason', style: rcText(13, color: RC.muted)),
                items: [
                  for (final r in _pendingReasons)
                    DropdownMenuItem(
                      value: r,
                      child: Text(r, style: rcText(13)),
                    ),
                ],
                onChanged: _edit ? (x) => setState(() => _mainReason = x ?? '') : null,
              ),
            ),
          ],
          wide: [_note('photosPendingDetails', 'Reason for each pending bride'), _addMissing('photos')],
        ),
        _Section(
          n: 8,
          title: 'Outsource artists',
          hint: 'Whole or partial work',
          counts: [
            _count('outsourceWhole', 'Whole works assigned'),
            _count('outsourcePartial', 'Partial works assigned'),
            _autoField('Total outsourced', '${_n('outsourceWhole') + _n('outsourcePartial')}'),
          ],
          wide: [
            _Field(
              label: 'Artist name · part given',
              child: _rows(
                'outsource',
                'No outsource work this week.',
                (r) => ['${r.cells['artist'] ?? ''}', '${r.cells['client'] ?? ''}', '${r.cells['scope'] ?? ''}: ${r.cells['part'] ?? ''}'],
              ),
            ),
            _addMissing('outsource'),
          ],
        ),
        _Section(
          n: 9,
          title: 'Shoots conducted',
          hint: 'Add one line per shoot in the register',
          counts: [_count('shoots', 'Number of shoots')],
          wide: [
            _Field(
              label: 'Shoot date · type / client',
              child: _rows(
                'shoots',
                'No shoot this week.',
                (r) => [rcDay('${r.cells['date'] ?? ''}'), '${r.cells['type'] ?? ''}', '${r.cells['client'] ?? ''}'],
              ),
            ),
            _addMissing('shoots'),
          ],
        ),
        _Section(
          n: 10,
          title: 'Leave applied and HR decision',
          hint: 'HR updates the decision',
          counts: [_autoField('Total applied this week', '${a.i('leaveApplied')}')],
          wide: [
            _Field(
              label: 'Applied by · leave from – to · HR decision',
              child: _rows(
                'leave',
                'No leave applied this week.',
                (r) => [
                  '${r.cells['appliedBy'] ?? ''}',
                  '${rcDay('${r.cells['from'] ?? ''}')} – ${rcDay('${r.cells['to'] ?? ''}')}',
                  '${r.cells['decision'] ?? ''}',
                ],
              ),
            ),
            _note('leaveComment', 'Leave reason / HR comment'),
          ],
        ),
        _Section(
          n: 11,
          title: 'Cancelled and postponed works',
          hint: 'Postponed works need a new date',
          counts: [_count('cancelled', 'Cancelled works'), _count('postponed', 'Postponed works')],
          wide: [
            _Field(
              label: 'Client · original work date · new date (if postponed)',
              child: _rows(
                'changes',
                'No work cancelled or postponed this week.',
                (r) => [
                  '${r.cells['client'] ?? ''} (${r.cells['type'] ?? ''})',
                  rcDay('${r.cells['originalDate'] ?? ''}'),
                  (r.cells['newDate'] ?? '').toString().isNotEmpty
                      ? rcDay('${r.cells['newDate']}')
                      : (r.cells['type'] == 'Postponed' ? (r.cells['dateNotFixed'] == true ? 'Not fixed' : 'New date needed') : '-'),
                ],
              ),
            ),
            _note('changesReasons', 'Reasons'),
            _addMissing('changes'),
            _openRegisters(),
          ],
        ),
        _Section(
          n: 12,
          title: 'Staff allocation and requirement',
          hint: 'How far ahead staff are assigned',
          counts: [
            _Field(
              label: 'Staff allocated up to date',
              child: InkWell(
                key: const Key('crm_week_allocated'),
                onTap: !_edit
                    ? null
                    : () async {
                        final now = DateTime.now();
                        final d = await showDatePicker(
                          context: context,
                          initialDate: DateTime.tryParse(allocated) ?? now,
                          firstDate: DateTime(now.year - 1),
                          lastDate: DateTime(now.year + 2),
                        );
                        if (d != null) setState(() => _allocated = d.toIso8601String().substring(0, 10));
                      },
                child: InputDecorator(
                  decoration: _deco(
                    helper: _allocated.isEmpty ? 'From the bookings' : 'Typed · bookings say ${rcDay(a.s('staffAllocatedUpTo'))}',
                  ),
                  child: Text(allocated.isEmpty ? '—' : rcDay(allocated, year: true), style: rcText(13)),
                ),
              ),
            ),
          ],
          wide: [
            _Field(
              label: 'Role needed · number of staff needed (open requests)',
              child: _rows(
                'staff',
                'No open request.',
                (r) => ['${r.cells['role'] ?? ''}', '${r.cells['count'] ?? ''}', '${r.cells['reason'] ?? ''}'],
              ),
            ),
            if (_edit)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const Key('crm_week_add_staff'),
                  onPressed: () => _addRow('staff'),
                  icon: const Icon(Icons.person_add_alt, size: 16, color: RC.primary),
                  label: Text(
                    'Add a staff request',
                    style: rcText(12, weight: FontWeight.w700, color: RC.primary),
                  ),
                ),
              ),
            _note('staffWhy', 'Why more staff are needed'),
          ],
        ),
        _Section(n: 13, title: 'Remarks', hint: 'Anything management should know', counts: const [], wide: [_note('remarks', 'Remarks')]),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 10,
          runSpacing: 10,
          children: [
            if (v.canReopen)
              OutlinedButton(
                key: const Key('crm_week_reopen'),
                onPressed: _busy ? null : _reopen,
                style: _outline,
                child: Text(
                  'Reopen week',
                  style: rcText(13, weight: FontWeight.w700, color: RC.nizan),
                ),
              ),
            if (v.canApprove)
              FilledButton(
                key: const Key('crm_week_approve'),
                onPressed: _busy ? null : _approve,
                style: _filled,
                child: Text(
                  'Approve and lock',
                  style: rcText(13, weight: FontWeight.w700, color: Colors.white),
                ),
              ),
            if (_edit)
              OutlinedButton(
                key: const Key('crm_week_save'),
                onPressed: _busy ? null : _save,
                style: _outline,
                child: Text(
                  'Save draft',
                  style: rcText(13, weight: FontWeight.w700, color: RC.nizan),
                ),
              ),
            if (v.canSubmit)
              FilledButton(
                key: const Key('crm_week_submit'),
                onPressed: _busy ? null : _submit,
                style: _filled,
                child: Text(
                  'Submit weekly report',
                  style: rcText(13, weight: FontWeight.w700, color: Colors.white),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

final _outline = OutlinedButton.styleFrom(
  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
  side: const BorderSide(color: RC.primary),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
);
final _filled = FilledButton.styleFrom(
  backgroundColor: RC.primary,
  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
);

class _Info extends StatelessWidget {
  final String label;
  final String value;
  final double width;

  /// Set for the week's dates: the box opens a calendar.
  final VoidCallback? onTap;
  final Key? boxKey;
  const _Info({required this.label, required this.value, this.width = 200, this.onTap, this.boxKey});
  @override
  Widget build(BuildContext context) {
    final box = Container(
      key: boxKey,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: RC.team),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(value, style: rcText(13), overflow: TextOverflow.ellipsis),
          ),
          if (onTap != null) const Icon(Icons.calendar_month_outlined, size: 18, color: RC.primary),
        ],
      ),
    );
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: rcText(12, weight: FontWeight.w700)),
          const SizedBox(height: 6),
          if (onTap == null)
            box
          else
            Tooltip(
              message: 'Pick a day: the form opens its week (Monday to Sunday)',
              child: InkWell(borderRadius: BorderRadius.circular(6), onTap: onTap, child: box),
            ),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final String label;
  final Widget child;
  const _Field({required this.label, required this.child});
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label, style: rcText(12, weight: FontWeight.w700)),
      const SizedBox(height: 6),
      child,
    ],
  );
}

/// A numbered section: its counts in a row (wrapping on a narrow screen), then the full-width parts (lists, reasons).
class _Section extends StatelessWidget {
  final int n;
  final String title;
  final String hint;
  final List<Widget> counts;
  final List<Widget> wide;
  const _Section({required this.n, required this.title, required this.hint, required this.counts, this.wide = const []});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Container(
      key: Key('crm_week_section_$n'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: RC.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: RC.primary, shape: BoxShape.circle),
                child: Text(
                  '$n',
                  style: rcText(12, weight: FontWeight.w700, color: Colors.white),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(title, style: rcText(15, weight: FontWeight.w700)),
              ),
              Flexible(
                child: Text(
                  hint,
                  textAlign: TextAlign.right,
                  style: rcText(11, color: RC.muted),
                ),
              ),
            ],
          ),
          if (counts.isNotEmpty) ...[
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, c) {
                final per = c.maxWidth >= 1000 ? counts.length.clamp(1, 6) : (c.maxWidth >= 560 ? 3 : 1);
                final w = (c.maxWidth - (per - 1) * 12) / per;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [for (final ch in counts) SizedBox(width: w, child: ch)],
                );
              },
            ),
          ],
          for (final w in wide) ...[const SizedBox(height: 12), w],
        ],
      ),
    ),
  );
}
