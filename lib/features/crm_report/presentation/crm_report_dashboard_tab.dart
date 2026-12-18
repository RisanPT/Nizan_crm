import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:nizan_crm/features/crm_report/data/crm_report_models.dart';
import 'package:nizan_crm/features/crm_report/presentation/crm_report_style.dart';

/// The report itself (the PDF's first three pages): six KPI cards, then the fourteen numbered sections. Everything is worked out by the
/// server from the registers (backend utils/crmReportFigures.js).
class CrmReportDashboardTab extends StatelessWidget {
  final CrmReportDashboard data;
  final VoidCallback? onEditMonthRemark;
  const CrmReportDashboardTab({super.key, required this.data, this.onEditMonthRemark});

  @override
  Widget build(BuildContext context) {
    final f = data.figures;
    final period = f.m('period');
    final monthWord = period.s('kind') == 'month' ? period.s('label').split(' ').first : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Kpis(f: f, monthWord: monthWord),
        const SizedBox(height: 16),
        RcGrid(
          children: [
            _Clients(f: f),
            _NizanVsTeam(f: f),
            _Trials(f: f, monthWord: monthWord),
            _Verification(f: f),
            _Reviews(f: f),
            _Photos(f: f),
            _Outsource(f: f),
            _Shoots(f: f),
            _Leave(f: f),
            _Changes(f: f),
            _Staff(f: f),
          ],
        ),
        const SizedBox(height: 16),
        _Remarks(f: f, onEdit: onEditMonthRemark),
      ],
    );
  }
}

class _Kpis extends StatelessWidget {
  final Map<String, dynamic> f;
  final String monthWord;
  const _Kpis({required this.f, required this.monthWord});

  @override
  Widget build(BuildContext context) {
    final w = f.m('works');
    String sub(Map<String, dynamic> s) => 'Nizan ${s.i('nizan')} · Team ${s.i('team')}';
    final r = f.m('reviews');
    final t = f.m('trials');
    final cards = [
      ('Clients handled', '${f.m('clients').i('total')}', monthWord.isEmpty ? 'in the period' : 'in $monthWord', 'kpi_clients'),
      ('Works completed', '${w.m('completed').i('total')}', sub(w.m('completed')), 'kpi_completed'),
      ('Works booked', '${w.m('booked').i('total')}', sub(w.m('booked')), 'kpi_booked'),
      ('Starting messages sent', '${w.m('startingMessages').i('total')}', sub(w.m('startingMessages')), 'kpi_messages'),
      ('Trials completed', '${t.i('completed')}/${t.i('booked')}', 'Complaints: ${t.i('complaints')}', 'kpi_trials'),
      ('Average star rating', r.d('average') == null ? '—' : r.d('average')!.toStringAsFixed(1), '${r.i('count')} reviews', 'kpi_rating'),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final perRow = c.maxWidth >= 1100 ? 6 : (c.maxWidth >= 640 ? 3 : 2);
        final width = (c.maxWidth - (perRow - 1) * 12) / perRow;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final (label, value, s, key) in cards)
              Container(
                key: Key(key),
                width: width,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: RC.card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: RC.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: rcText(12, color: RC.muted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(value, style: rcText(30, weight: FontWeight.w800)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s,
                      style: rcText(11, color: RC.muted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Clients extends StatelessWidget {
  final Map<String, dynamic> f;
  const _Clients({required this.f});

  @override
  Widget build(BuildContext context) {
    final c = f.m('clients');
    final weeks = c.l('weekly');
    final top = math.max(1, weeks.fold<int>(0, (m, w) => math.max(m, w.i('count'))));
    const maxH = 140.0;
    return RcCard(
      key: const Key('crm_report_clients'),
      title: '1. Clients handled',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${c.i('total')} clients, week by week · new ${c.i('new')} · follow-up ${c.i('followUp')} · support ${c.i('support')}',
            style: rcText(12, color: RC.muted),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: maxH + 44,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final w in weeks)
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text('${w.i('count')}', style: rcText(12, weight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Container(
                          width: 36,
                          height: math.max(2, maxH * w.i('count') / top),
                          decoration: BoxDecoration(
                            color: RC.primary,
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(w.s('label'), style: rcText(11, color: RC.muted)),
                      ],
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

class _NizanVsTeam extends StatelessWidget {
  final Map<String, dynamic> f;
  const _NizanVsTeam({required this.f});

  @override
  Widget build(BuildContext context) {
    final w = f.m('works');
    Widget block(String title, Map<String, dynamic> s) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title, style: rcText(13, weight: FontWeight.w700)),
              ),
              Text('Total ${s.i('total')}', style: rcText(13, weight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 6),
          RcSplitBar(nizan: s.i('nizan'), team: s.i('team')),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text('Nizan ${s.i('nizan')}', style: rcText(11, color: RC.muted)),
              ),
              Text('Team ${s.i('team')}', style: rcText(11, color: RC.muted)),
            ],
          ),
        ],
      ),
    );
    Widget legend(Color c, String t) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 6),
        Text(t, style: rcText(12)),
      ],
    );
    return RcCard(
      key: const Key('crm_report_nizan_team'),
      title: '2. Nizan vs Team',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [legend(RC.nizan, 'Nizan'), const SizedBox(width: 16), legend(RC.team, 'Team')]),
          const SizedBox(height: 14),
          block('Works completed', w.m('completed')),
          block('Works booked', w.m('booked')),
          block('Starting messages sent', w.m('startingMessages')),
        ],
      ),
    );
  }
}

class _Trials extends StatelessWidget {
  final Map<String, dynamic> f;
  final String monthWord;
  const _Trials({required this.f, required this.monthWord});

  @override
  Widget build(BuildContext context) {
    final t = f.m('trials');
    final rows = [
      ('Booked', t.i('booked'), RC.nizan),
      ('Completed', t.i('completed'), RC.primary),
      ('Upcoming', t.i('upcoming'), RC.upcoming),
      ('Postponed', t.i('postponed'), RC.team),
      ('Cancelled', t.i('cancelled'), RC.team),
    ];
    final top = math.max(1, rows.fold<int>(0, (m, r) => math.max(m, r.$2)));
    final complaints = t.l('complaintList');
    final resolved = t.i('complaintsResolved');
    final text = complaints.isEmpty
        ? 'No complaints.'
        : '${complaints.map((c) => c.s('complaint')).take(3).join(', ')}${complaints.length > 3 ? '…' : ''}. ${resolved == complaints.length ? (complaints.length > 1 ? 'All resolved.' : 'Resolved.') : '$resolved of ${complaints.length} resolved.'}';
    return RcCard(
      key: const Key('crm_report_trials'),
      title: monthWord.isEmpty ? '3. Trials' : '3. Trials ($monthWord)',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (label, n, color) in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  SizedBox(width: 84, child: Text(label, style: rcText(12))),
                  Expanded(
                    child: RcBar(fraction: n / top, color: color, height: 14),
                  ),
                  SizedBox(
                    width: 36,
                    child: Text(
                      '$n',
                      textAlign: TextAlign.right,
                      style: rcText(12, weight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: RC.dark, borderRadius: BorderRadius.circular(10)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Trial complaints: ${t.i('complaints')}',
                  style: rcText(12, weight: FontWeight.w700, color: Colors.white),
                ),
                const SizedBox(height: 4),
                Text(text, style: rcText(12, color: RC.panel)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Verification extends StatelessWidget {
  final Map<String, dynamic> f;
  const _Verification({required this.f});

  @override
  Widget build(BuildContext context) {
    final v = f.m('verification');
    final pct = v.iN('pct');
    Widget line(String t, int n) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text.rich(
        TextSpan(
          style: rcText(13),
          children: [
            TextSpan(text: '$t: '),
            TextSpan(
              text: '$n',
              style: rcText(13, weight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
    return RcCard(
      key: const Key('crm_report_verification'),
      title: '4. Verification forms',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 24,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              RcRing(fraction: (pct ?? 0) / 100, big: pct == null ? '—' : '$pct%', small: 'filled'),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [line('Forms sent', v.i('sent')), line('Filled by client', v.i('filled')), line('Pending', v.i('pending'))],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text('Each form carries a sent date, filled date and status in the register.', style: rcText(11, color: RC.muted)),
        ],
      ),
    );
  }
}

class _Reviews extends StatelessWidget {
  final Map<String, dynamic> f;
  const _Reviews({required this.f});

  @override
  Widget build(BuildContext context) {
    final r = f.m('reviews');
    final dist = r.l('distribution');
    final top = math.max(1, dist.fold<int>(0, (m, d) => math.max(m, d.i('count'))));
    final avg = r.d('average');
    return RcCard(
      key: const Key('crm_report_reviews'),
      title: '5. Reviews',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 20,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(avg == null ? '—' : avg.toStringAsFixed(1), style: rcText(36, weight: FontWeight.w800)),
                  RcStars(value: avg ?? 0),
                  Text('${r.i('count')} reviews', style: rcText(11, color: RC.muted)),
                ],
              ),
              SizedBox(
                width: 260,
                child: Column(
                  children: [
                    for (final d in dist)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            SizedBox(width: 44, child: Text('${d.i('stars')} star', style: rcText(11))),
                            Expanded(child: RcBar(fraction: d.i('count') / top, height: 9)),
                            SizedBox(
                              width: 30,
                              child: Text('${d.i('count')}', textAlign: TextAlign.right, style: rcText(11)),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text('Negative comments: ${r.i('negative')}, by team member', style: rcText(13, weight: FontWeight.w700)),
          const SizedBox(height: 4),
          if (r.l('byMember').isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('None.', style: rcText(12, color: RC.muted)),
            ),
          for (final m in r.l('byMember'))
            RcLine(lead: m.s('member'), middle: ((m['comments'] as List?) ?? const []).take(2).join(', '), trail: '${m.i('count')}'),
        ],
      ),
    );
  }
}

class _Photos extends StatelessWidget {
  final Map<String, dynamic> f;
  const _Photos({required this.f});

  @override
  Widget build(BuildContext context) {
    final p = f.m('photos');
    final due = p.i('due');
    return RcCard(
      key: const Key('crm_report_photos'),
      title: '6. Bride photo collection',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 24,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              RcRing(fraction: due == 0 ? 0 : p.i('received') / due, big: '${p.i('received')}', small: 'of $due brides'),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text.rich(
                    TextSpan(
                      style: rcText(13),
                      children: [
                        const TextSpan(text: 'Already sent photos: '),
                        TextSpan(
                          text: '${p.i('received')}',
                          style: rcText(13, weight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text.rich(
                    TextSpan(
                      style: rcText(13),
                      children: [
                        const TextSpan(text: 'Pending brides: '),
                        TextSpan(
                          text: '${p.i('pending')}',
                          style: rcText(13, weight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text('Reasons for pending', style: rcText(13, weight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (p.l('reasons').isEmpty) Text('Nothing pending.', style: rcText(12, color: RC.muted)),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in p.l('reasons'))
                Container(
                  width: 200,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  decoration: BoxDecoration(color: RC.soft, borderRadius: BorderRadius.circular(6)),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(r.s('label'), style: rcText(12), overflow: TextOverflow.ellipsis),
                      ),
                      Text('${r.i('count')}', style: rcText(12, weight: FontWeight.w800)),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Outsource extends StatelessWidget {
  final Map<String, dynamic> f;
  const _Outsource({required this.f});

  @override
  Widget build(BuildContext context) {
    final o = f.m('outsource');
    final whole = o.i('whole');
    final partial = o.i('partial');
    return RcCard(
      key: const Key('crm_report_outsource'),
      title: '7. Works given to outsource artists',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text('${o.i('total')}', style: rcText(32, weight: FontWeight.w800)),
              const SizedBox(width: 8),
              Text('works', style: rcText(13, color: RC.muted)),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 26,
              child: whole + partial == 0
                  ? Container(color: RC.panel)
                  : Row(
                      children: [
                        if (whole > 0)
                          Expanded(
                            flex: whole,
                            child: Container(color: RC.primary),
                          ),
                        if (partial > 0)
                          Expanded(
                            flex: partial,
                            child: Container(color: RC.team),
                          ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: rcText(12),
                    children: [
                      const TextSpan(text: 'Whole work: '),
                      TextSpan(
                        text: '$whole',
                        style: rcText(12, weight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              ),
              Text.rich(
                TextSpan(
                  style: rcText(12),
                  children: [
                    const TextSpan(text: 'Partial work: '),
                    TextSpan(
                      text: '$partial',
                      style: rcText(12, weight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (o.l('byArtist').isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(o.l('byArtist').take(6).map((a) => '${a.s('label')} ${a.i('count')}').join(' · '), style: rcText(11, color: RC.muted)),
          ],
        ],
      ),
    );
  }
}

class _Shoots extends StatelessWidget {
  final Map<String, dynamic> f;
  const _Shoots({required this.f});

  @override
  Widget build(BuildContext context) {
    final s = f.m('shoots');
    final list = s.l('list');
    final shown = list.take(4).toList();
    return RcCard(
      key: const Key('crm_report_shoots'),
      title: '8. Shoots conducted: ${s.i('count')}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (list.isEmpty) Text('No shoots in this period.', style: rcText(12, color: RC.muted)),
          for (final x in shown)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 7),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: RC.border)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 64,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(color: RC.panel, borderRadius: BorderRadius.circular(6)),
                    child: Text(
                      rcDay(x.s('date')),
                      textAlign: TextAlign.center,
                      style: rcText(11, weight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      [x.s('type'), x.s('client')].where((e) => e.isNotEmpty).join(' · '),
                      style: rcText(12),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          if (list.length > shown.length)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Showing ${shown.length} of ${list.length}. Full list in the shoot register.',
                style: rcText(11, color: RC.muted),
              ),
            ),
        ],
      ),
    );
  }
}

class _Leave extends StatelessWidget {
  final Map<String, dynamic> f;
  const _Leave({required this.f});

  @override
  Widget build(BuildContext context) {
    final l = f.m('leave');
    return RcCard(
      key: const Key('crm_report_leave'),
      title: '9. Leave applied & HR decision',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (final (i, (label, n)) in [
                ('Applied', l.i('applied')),
                ('Sanctioned', l.i('sanctioned')),
                ('Rejected', l.i('rejected')),
                ('Pending', l.i('pending')),
              ].indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: RcStatBox(value: '$n', label: label),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          for (final x in l.l('list').take(8))
            RcLine(
              lead: x.s('name'),
              middle: x.s('from') == x.s('to') ? rcDay(x.s('from')) : '${rcDay(x.s('from'))} – ${rcDay(x.s('to'))}',
              trail: x.s('decision'),
            ),
        ],
      ),
    );
  }
}

class _Changes extends StatelessWidget {
  final Map<String, dynamic> f;
  const _Changes({required this.f});

  @override
  Widget build(BuildContext context) {
    final c = f.m('changes');
    final reasons = c.l('reasons').take(4).map((r) => r.s('label').toLowerCase()).join(', ');
    return RcCard(
      key: const Key('crm_report_changes'),
      title: '10 & 11. Cancelled and postponed works',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: RcStatBox(value: '${c.i('cancelled')}', label: 'Cancelled', color: RC.dark, text: Colors.white, alignLeft: true),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: RcStatBox(value: '${c.i('postponed')}', label: 'Postponed', color: RC.panel, alignLeft: true),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text('Main reasons: ${reasons.isEmpty ? '—' : reasons}.', style: rcText(12)),
        ],
      ),
    );
  }
}

class _Staff extends StatelessWidget {
  final Map<String, dynamic> f;
  const _Staff({required this.f});

  @override
  Widget build(BuildContext context) {
    final s = f.m('staff');
    final upTo = s.s('allocatedUpTo');
    return RcCard(
      key: const Key('crm_report_staff'),
      title: '12 & 13. Staff allocation and requirement',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: RC.primary, width: 1.2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Staff allocated up to', style: rcText(11, color: RC.muted)),
                Text(upTo.isEmpty ? '—' : rcDay(upTo, year: true), style: rcText(24, weight: FontWeight.w800)),
                if (upTo.isNotEmpty)
                  Text('${s.i('daysAhead')} days ahead of report date (${rcDay(s.s('reportDate'))})', style: rcText(11, color: RC.muted)),
                if (s.s('gapDay').isNotEmpty)
                  Text(
                    s.i('gapWorks') == 1
                        ? '1 work on ${rcDay(s.s('gapDay'))} still needs staff.'
                        : '${s.i('gapWorks')} works on ${rcDay(s.s('gapDay'))} still need staff.',
                    style: rcText(11, color: RC.red),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text('More staff required: ${s.i('moreNeeded')}', style: rcText(13, weight: FontWeight.w700)),
          for (final r in s.l('requests'))
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: RC.border)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 30,
                    child: Text('${r.i('count')}', style: rcText(16, weight: FontWeight.w800)),
                  ),
                  SizedBox(
                    width: 110,
                    child: Text(r.s('role'), style: rcText(12, weight: FontWeight.w700)),
                  ),
                  Expanded(child: Text(r.s('reason'), style: rcText(12))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Remarks extends StatelessWidget {
  final Map<String, dynamic> f;
  final VoidCallback? onEdit;
  const _Remarks({required this.f, this.onEdit});

  @override
  Widget build(BuildContext context) {
    final remarks = f.l('remarks');
    return RcCard(
      key: const Key('crm_report_remarks'),
      title: '14. Remarks',
      trailing: onEdit == null
          ? null
          : TextButton.icon(
              key: const Key('crm_report_edit_month_remark'),
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 16, color: RC.primary),
              label: Text(
                'Month remark',
                style: rcText(12, weight: FontWeight.w700, color: RC.primary),
              ),
            ),
      child: remarks.isEmpty
          ? Text('No remarks yet. Each week\'s remarks come from its weekly form.', style: rcText(12, color: RC.muted))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final r in remarks)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text.rich(
                      TextSpan(
                        style: rcText(13),
                        children: [
                          if (remarks.length > 1)
                            TextSpan(
                              text: '${r.s('label')}: ',
                              style: rcText(13, weight: FontWeight.w700),
                            ),
                          TextSpan(text: r.s('text')),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
