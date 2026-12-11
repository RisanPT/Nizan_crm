import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/marketing/presentation/kit/mkt_kit.dart';
import '../../data/daily_report_models.dart';
import '../../data/marketing_eod_models.dart' show MarketingEodAccess;
import '../../services/marketing_eod_service.dart';
import '../../utils/marketing_daily_report_pdf.dart';
import 'daily_eod_form.dart';
import 'daily_eod_view.dart';

/// The "Daily EOD" tab: a day, then either my report (or the member a manager opened) or — for the Marketing Manager and
/// management — the team's reports for that day. Opens on [initialDate] / [initialMemberId] from a link (a blocker notice).
class DailyEodPanel extends ConsumerStatefulWidget {
  const DailyEodPanel({super.key, this.initialDate, this.initialMemberId});
  final String? initialDate;
  final String? initialMemberId;

  @override
  ConsumerState<DailyEodPanel> createState() => _DailyEodPanelState();
}

class _DailyEodPanelState extends ConsumerState<DailyEodPanel> {
  static final _fmt = DateFormat('yyyy-MM-dd');
  late String _date = _validDay(widget.initialDate) ?? _fmt.format(DateTime.now());
  late String? _memberId = widget.initialMemberId;
  bool? _team; // null = decide from access (a viewer without a report of their own starts on the team)
  bool _editing = false;

  static String? _validDay(String? s) => s != null && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s) && DateTime.tryParse(s) != null ? s : null;

  void _shift(int days) {
    final d = DateTime.parse(_date).add(Duration(days: days));
    if (d.isAfter(DateTime.now())) return;
    setState(() {
      _date = _fmt.format(d);
      _editing = false;
    });
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: DateTime.parse(_date), firstDate: DateTime(now.year - 2), lastDate: now);
    if (d != null) {
      setState(() {
        _date = _fmt.format(d);
        _editing = false;
      });
    }
  }

  void _openMember(String? id) => setState(() {
    _memberId = id;
    _team = false;
    _editing = false;
  });

  @override
  Widget build(BuildContext context) {
    final access = ref.watch(marketingEodAccessProvider).value ?? const MarketingEodAccess();
    final viewer = access.canViewTeam;
    // a viewer whose own role files no daily EOD (the manager, usually) starts on the team too
    final own = viewer && _team == null && _memberId == null && access.memberId != null
        ? ref.watch(dailyReportProvider((date: _date, memberId: null))).value
        : null;
    final nothingToFile = own != null && own.pages.isEmpty && own.report == null;
    final team = viewer && (_team ?? ((access.memberId == null && _memberId == null) || nothingToFile));
    final isToday = _date == _fmt.format(DateTime.now());
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _dayPicker(isToday),
            if (!isToday)
              MktPill(label: 'Today', icon: Icons.today, trailing: false, onTap: () => setState(() => _date = _fmt.format(DateTime.now()))),
            if (viewer) ...[
              if (access.memberId != null)
                MktFilterChip(
                  key: const ValueKey('daily-mine'),
                  label: 'My report',
                  selected: !team && _memberId == null,
                  onTap: () => _openMember(null),
                ),
              MktFilterChip(key: const ValueKey('daily-team'), label: 'Team', selected: team, onTap: () => setState(() => _team = true)),
              if (!team && _memberId != null && _memberId != access.memberId) _viewingChip(),
            ],
          ],
        ),
        const SizedBox(height: 12),
        if (team) _TeamDay(date: _date, onOpen: _openMember) else _memberDay(access),
      ],
    );
  }

  Widget _dayPicker(bool isToday) => Container(
    height: 36,
    decoration: BoxDecoration(
      color: Mkt.card,
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: Mkt.border),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Previous day',
          icon: const Icon(Icons.chevron_left, size: 18, color: Mkt.inkSoft),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 36),
          onPressed: () => _shift(-1),
        ),
        Flexible(
          child: InkWell(
            onTap: _pickDay,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                '${isToday ? 'Today · ' : ''}${DateFormat('EEE, d MMM yyyy').format(DateTime.parse(_date))}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: mktText(12.5, weight: FontWeight.w700),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Next day',
          icon: Icon(Icons.chevron_right, size: 18, color: isToday ? Mkt.border : Mkt.inkSoft),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 36),
          onPressed: isToday ? null : () => _shift(1),
        ),
      ],
    ),
  );

  Widget _viewingChip() {
    final q = (date: _date, memberId: _memberId);
    final name = ref.watch(dailyReportProvider(q)).value?.member.shortName ?? '…';
    return InputChip(
      label: Text(
        'Viewing $name',
        style: mktText(12, weight: FontWeight.w700, color: Mkt.blue),
      ),
      visualDensity: VisualDensity.compact,
      backgroundColor: const Color(0xFFE8F0FE),
      side: BorderSide.none,
      onDeleted: () => setState(() {
        _memberId = null;
        _team = true;
      }),
      deleteButtonTooltipMessage: 'Back to the team',
    );
  }

  Widget _memberDay(MarketingEodAccess access) {
    final q = (date: _date, memberId: _memberId);
    final async = ref.watch(dailyReportProvider(q));
    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(40),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => AppErrorView(error: e, title: "Couldn't load the daily EOD", onRetry: () => ref.invalidate(dailyReportProvider(q))),
      data: (payload) {
        if (payload.pages.isEmpty && payload.report == null) {
          return MktCard(
            title: 'No daily EOD',
            icon: Icons.assignment_outlined,
            child: MktEmpty(
              payload.notice.isEmpty ? 'No EOD pages are set for this role.' : payload.notice,
              icon: Icons.assignment_outlined,
              height: 120,
            ),
          );
        }
        final saved = payload.report;
        final submitted = saved?['status'] == 'submitted';
        final showForm = payload.canEdit && (!submitted || _editing);
        if (showForm) {
          return DailyEodForm(
            key: ValueKey('form-${payload.member.id}-${payload.date}-${saved?['updatedAt'] ?? 'new'}'),
            payload: payload,
            query: q,
            onCancel: submitted ? () => setState(() => _editing = false) : null,
          );
        }
        if (saved == null) {
          return MktCard(
            title: 'Not filed',
            icon: Icons.assignment_late_outlined,
            child: MktEmpty(
              payload.notice.isEmpty ? 'No report for this day.' : payload.notice,
              icon: Icons.assignment_late_outlined,
              height: 120,
            ),
          );
        }
        final report = payload.draft();
        final name = payload.member.name;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (payload.notice.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    const Icon(Icons.lock_outline, size: 15, color: Mkt.inkSoft),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(payload.notice, style: mktText(12.5, color: Mkt.inkSoft)),
                    ),
                  ],
                ),
              ),
            DailyEodView(
              report: report,
              memberName: name,
              roleName: payload.roleName,
              actions: [
                if (payload.canEdit)
                  MktPrimaryButton(
                    key: const ValueKey('daily-edit'),
                    label: 'Edit',
                    icon: Icons.edit_outlined,
                    onPressed: () => setState(() => _editing = true),
                  ),
                MktPill(
                  label: 'PDF',
                  icon: Icons.download,
                  trailing: false,
                  onTap: () => _run(() => downloadDailyReportPdf(report, memberName: name, roleName: payload.roleName)),
                ),
                MktPill(
                  label: 'Print',
                  icon: Icons.print_outlined,
                  trailing: false,
                  onTap: () => _run(() => printDailyReportPdf(report, memberName: name, roleName: payload.roleName)),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Future<void> _run(Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    }
  }
}

/// The team's reports for one day: who submitted, who has only a draft, who has not filed, and their blockers.
class _TeamDay extends ConsumerWidget {
  const _TeamDay({required this.date, required this.onOpen});
  final String date;
  final ValueChanged<String> onOpen;

  static const _status = {
    'submitted': ('Submitted', Mkt.good, Icons.check_circle_outline),
    'draft': ('Draft only', Mkt.warn, Icons.save_outlined),
    'not_filed': ('Not filed', Mkt.bad, Icons.cancel_outlined),
    'not_required': ('No report needed', Mkt.grey, Icons.remove_circle_outline),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(dailyReportsTeamProvider(date));
    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(40),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) =>
          AppErrorView(error: e, title: "Couldn't load the team's reports", onRetry: () => ref.invalidate(dailyReportsTeamProvider(date))),
      data: (t) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              MktChip('${t.submitted} submitted', color: Mkt.good, icon: Icons.check_circle_outline),
              MktChip('${t.draft} draft', color: Mkt.warn, icon: Icons.save_outlined),
              MktChip('${t.notFiled} not filed', color: Mkt.bad, icon: Icons.cancel_outlined),
              if (t.blockers > 0)
                MktChip('${t.blockers} blocker${t.blockers == 1 ? '' : 's'}', color: Mkt.bad, icon: Icons.report_gmailerrorred),
            ],
          ),
          const SizedBox(height: 12),
          MktCard(
            title: 'Team daily EODs',
            subtitle: 'Tap a person to open their report',
            icon: Icons.people_outline,
            padding: const EdgeInsets.fromLTRB(6, 12, 6, 6),
            child: t.rows.isEmpty
                ? const MktEmpty('No active team members.', icon: Icons.people_outline)
                : Column(
                    children: [
                      for (final r in t.rows)
                        InkWell(
                          key: ValueKey('daily-row-${r.memberId}'),
                          borderRadius: BorderRadius.circular(10),
                          onTap: r.status == 'not_required' ? null : () => onOpen(r.memberId),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                MktAvatar(r.name, size: 34),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 4,
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        children: [
                                          Text(r.name, style: mktText(13.5, weight: FontWeight.w700)),
                                          MktChip(
                                            _status[r.status]?.$1 ?? r.status,
                                            color: _status[r.status]?.$2 ?? Mkt.grey,
                                            icon: _status[r.status]?.$3,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        [
                                          if (r.roleName.isNotEmpty) r.roleName,
                                          if (r.pages.isNotEmpty) r.pages.map((x) => kReportPageLabel[x] ?? x).join(' + '),
                                          if (r.inTime.isNotEmpty || r.outTime.isNotEmpty)
                                            '${r.inTime.ifBlank('?')}–${r.outTime.ifBlank('?')}',
                                          if (r.hours != null) '${dash(r.hours)} h',
                                          if (r.competitor.isNotEmpty) 'Watched ${r.competitor}',
                                        ].join(' · '),
                                        style: mktText(12, color: Mkt.inkSoft),
                                      ),
                                      if (r.blockers.isNotEmpty)
                                        Padding(
                                          padding: const EdgeInsets.only(top: 4),
                                          child: Text(
                                            'Blocker: ${r.blockers}',
                                            style: mktText(12.5, weight: FontWeight.w600, color: Mkt.bad),
                                          ),
                                        ),
                                      for (final w in r.warnings)
                                        Padding(
                                          padding: const EdgeInsets.only(top: 3),
                                          child: Text(w, style: mktText(11.5, color: Mkt.warn)),
                                        ),
                                    ],
                                  ),
                                ),
                                if (r.status != 'not_required') const Icon(Icons.chevron_right, size: 18, color: Mkt.inkSoft),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

extension on String {
  String ifBlank(String other) => trim().isEmpty ? other : this;
}
