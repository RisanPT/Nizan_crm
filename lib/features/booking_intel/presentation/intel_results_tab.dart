import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/booking_intel/data/booking_intel_models.dart';
import 'package:nizan_crm/features/booking_intel/presentation/widgets/intel_ui.dart';
import 'package:nizan_crm/features/booking_intel/services/booking_intel_service.dart';

/// RESULTS — is the team filling the dead slots? Week by week: slots found, booked, filler work, lost (the day passed unsold), still
/// open, and the fill rate; the money still at risk ahead; who made the most offers.
class IntelResultsTab extends ConsumerStatefulWidget {
  const IntelResultsTab({super.key});

  @override
  ConsumerState<IntelResultsTab> createState() => _IntelResultsTabState();
}

class _IntelResultsTabState extends ConsumerState<IntelResultsTab> {
  int _weeks = 8;

  String _pct(double? r) => r == null ? '—' : '${(r * 100).round()}%';

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final async = ref.watch(intelResultsProvider(_weeks));
    final compact = MediaQuery.sizeOf(context).width < 700;
    return ListView(key: const Key('intel_results'), padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), children: [
      Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text('Dead slots, week by week', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: crm.textPrimary)),
        SegmentedButton<int>(
          key: const Key('results_weeks'),
          showSelectedIcon: false,
          style: const ButtonStyle(visualDensity: VisualDensity.compact),
          segments: const [ButtonSegment(value: 4, label: Text('4 weeks')), ButtonSegment(value: 8, label: Text('8 weeks')), ButtonSegment(value: 12, label: Text('12 weeks')), ButtonSegment(value: 26, label: Text('6 months'))],
          selected: {_weeks},
          onSelectionChanged: (s) => setState(() => _weeks = s.first),
        ),
      ]),
      const SizedBox(height: 12),
      async.when(
        loading: () => const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
        error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(intelResultsProvider)),
        data: (r) {
          final t = r.totals;
          final w = compact ? 168.0 : 196.0;
          final kpis = [
            IntelKpi(key: const Key('results_fill'), label: 'Fill rate', value: _pct(t.fillRate), color: crm.success, icon: Icons.task_alt_rounded, width: w),
            IntelKpi(key: const Key('results_booked'), label: 'Booked', value: '${t.filled}', color: crm.success, icon: Icons.event_available_outlined, width: w),
            IntelKpi(key: const Key('results_filler'), label: 'Filler work', value: '${t.filler}', color: crm.accent, icon: Icons.brush_outlined, width: w),
            IntelKpi(key: const Key('results_lost'), label: 'Lost (day passed)', value: '${t.expired}', color: crm.destructive, icon: Icons.event_busy_outlined, width: w),
            IntelKpi(key: const Key('results_risk'), label: 'Still at risk ahead', value: fmtInr(r.atRiskAhead, compact: true), color: crm.warning, icon: Icons.warning_amber_rounded, width: w),
          ];
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            compact
                ? SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [for (final k in kpis) Padding(padding: const EdgeInsets.only(right: 8), child: k)]))
                : Wrap(spacing: 12, runSpacing: 12, children: kpis),
            const SizedBox(height: 14),
            Container(
              decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: crm.border)),
              child: Column(children: [
                _head(crm, compact),
                for (final row in r.weeks.reversed) ...[Divider(height: 1, color: crm.border), _week(crm, row, compact)],
              ]),
            ),
            const SizedBox(height: 8),
            Text(
              'Fill rate = booked or filler work ÷ the slots settled. Booked = a booking came for the day after it was listed. Filler work = a trial, shoot or training put in it. Lost = the day passed unsold. ${slotValueNote(r.slotValue)}',
              style: TextStyle(fontSize: 11.5, color: crm.textSecondary),
            ),
            if (r.topOfferers.isNotEmpty) ...[
              const SizedBox(height: 16),
              IntelPanel(
                key: const Key('results_offerers'),
                title: 'Most offers made',
                hint: 'Slots marked offered, by person, in these weeks.',
                color: crm.primary,
                children: [
                  for (final (i, o) in r.topOfferers.indexed)
                    ListTile(
                      dense: true,
                      leading: CircleAvatar(radius: 13, backgroundColor: crm.primary.withValues(alpha: 0.12), child: Text('${i + 1}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: crm.textPrimary))),
                      title: Text(o.$1, style: TextStyle(fontWeight: FontWeight.w700, color: crm.textPrimary)),
                      trailing: Text('${o.$2} offer${o.$2 == 1 ? '' : 's'}', style: TextStyle(color: crm.textSecondary)),
                    ),
                ],
              ),
            ],
          ]);
        },
      ),
    ]);
  }

  static const _cols = ['Found', 'Booked', 'Filler', 'Lost', 'Open'];

  Widget _head(CrmTheme crm, bool compact) {
    final s = TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: crm.textSecondary);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Row(children: [
        Expanded(flex: 3, child: Text('Week of', style: s)),
        if (!compact) for (final c in _cols) Expanded(flex: 2, child: Text(c, textAlign: TextAlign.right, style: s)),
        Expanded(flex: compact ? 4 : 5, child: Padding(padding: const EdgeInsets.only(left: 16), child: Text('Fill rate', style: s))),
      ]),
    );
  }

  Widget _week(CrmTheme crm, WeekResult w, bool compact) {
    final n = TextStyle(fontSize: 13, color: crm.textPrimary, fontFeatures: const [FontFeature.tabularFigures()]);
    final rate = w.fillRate;
    final barColor = rate == null ? crm.border : (rate >= 0.6 ? crm.success : rate >= 0.3 ? crm.warning : crm.destructive);
    return Padding(
      key: Key('results_week_${w.week}'),
      padding: const EdgeInsets.fromLTRB(14, 9, 14, 9),
      child: Row(children: [
        Expanded(
          flex: 3,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(DateFormat('d MMM').format(DateTime.parse(w.week)), style: TextStyle(fontWeight: FontWeight.w700, color: crm.textPrimary)),
            if (compact) Text('${w.found} found · ${w.filled} booked · ${w.filler} filler · ${w.expired} lost', style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
          ]),
        ),
        if (!compact) for (final v in [w.found, w.filled, w.filler, w.expired, w.open]) Expanded(flex: 2, child: Text('$v', textAlign: TextAlign.right, style: n)),
        Expanded(
          flex: compact ? 4 : 5,
          child: Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Row(children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(value: rate ?? 0, minHeight: 8, backgroundColor: crm.border.withValues(alpha: 0.5), color: barColor),
                ),
              ),
              SizedBox(width: 44, child: Text(_pct(rate), textAlign: TextAlign.right, style: n.copyWith(fontWeight: FontWeight.w800))),
            ]),
          ),
        ),
      ]),
    );
  }
}
