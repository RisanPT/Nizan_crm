import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/bookings/services/work_visit_service.dart';

/// The artist work-time report (Phase 2 of the day-of flow): how long each work took, from the client's arrival code to Complete,
/// against the team's average for the same package; travel and closing times; bypasses; the clients' instant stars.
/// An artist sees her own ("My Time" tab); admin / manager / Artist Head see everyone and can open one artist (Work Time screen).
class WorkTimeReportScreen extends StatelessWidget {
  const WorkTimeReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Scaffold(
      backgroundColor: crm.background,
      appBar: AppBar(
        title: const Text('Work Time', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: crm.surface,
        elevation: 0,
      ),
      body: const WorkTimeReportView(),
    );
  }
}

enum _Period { thisMonth, lastMonth, last3 }

class WorkTimeReportView extends ConsumerStatefulWidget {
  const WorkTimeReportView({super.key});

  @override
  ConsumerState<WorkTimeReportView> createState() => _WorkTimeReportViewState();
}

class _WorkTimeReportViewState extends ConsumerState<WorkTimeReportView> {
  _Period _period = _Period.thisMonth;
  String _artistId = '';
  String _artistName = '';
  WorkTimeReport? _report;
  String _error = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  static String _key(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  (String, String) _range() {
    final now = DateTime.now();
    return switch (_period) {
      _Period.thisMonth => (_key(DateTime(now.year, now.month, 1)), _key(now)),
      _Period.lastMonth => (_key(DateTime(now.year, now.month - 1, 1)), _key(DateTime(now.year, now.month, 0))),
      _Period.last3 => (_key(DateTime(now.year, now.month - 2, 1)), _key(now)),
    };
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    final (from, to) = _range();
    try {
      final r = await ref.read(workVisitServiceProvider).getReport(from: from, to: to, employeeId: _artistId);
      if (mounted) setState(() => _report = r);
    } catch (e) {
      if (mounted) setState(() => _error = e is AppException ? e.message : '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _pickArtist(String id, String name) {
    setState(() {
      _artistId = id;
      _artistName = name;
    });
    _load();
  }

  static String dur(int? ms) {
    if (ms == null) return '—';
    final m = (ms / 60000).round();
    return m >= 60 ? '${m ~/ 60}h ${(m % 60).toString().padLeft(2, '0')}m' : '${m}m';
  }

  static String vs(int? pct) => pct == null ? '' : pct == 0 ? 'same as team' : '${pct > 0 ? '+' : '−'}${pct.abs()}% vs team';

  static Color vsColor(int? pct) => pct == null || pct.abs() < 5
      ? Colors.blueGrey
      : pct < 0
          ? Colors.green.shade700
          : Colors.orange.shade800;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final r = _report;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Wrap(spacing: 8, runSpacing: 6, children: [
            for (final p in _Period.values)
              ChoiceChip(
                label: Text(switch (p) { _Period.thisMonth => 'This month', _Period.lastMonth => 'Last month', _Period.last3 => 'Last 3 months' }),
                selected: _period == p,
                onSelected: (_) {
                  setState(() => _period = p);
                  _load();
                },
              ),
            if (_artistId.isNotEmpty)
              InputChip(
                avatar: const Icon(Icons.person_outline, size: 16),
                label: Text(_artistName),
                onDeleted: () => _pickArtist('', ''),
                deleteButtonTooltipMessage: 'All artists',
              ),
          ]),
          const SizedBox(height: 12),
          if (_loading && r == null)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
          else if (_error.isNotEmpty && r == null)
            Center(child: Column(children: [Text(_error), TextButton(onPressed: _load, child: const Text('Retry'))]))
          else if (r != null) ...[
            if (_loading) const LinearProgressIndicator(minHeight: 2),
            _summary(crm, r.summary),
            const SizedBox(height: 4),
            Text('Work time = from the client\'s arrival code to Complete. "vs team" compares each work with the team\'s average for the same package (− = quicker).',
                style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
            if (r.capped) Text('Only the latest 5000 works are counted — pick a shorter period.', style: TextStyle(fontSize: 11.5, color: Colors.orange.shade800)),
            if (r.everyone && _artistId.isEmpty && r.artists.isNotEmpty) ...[
              _heading(crm, 'Artists'),
              for (final a in r.artists) _artistTile(crm, a),
            ],
            if (r.packages.isNotEmpty) ...[
              _heading(crm, 'Team average by package'),
              for (final p in r.packages)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    Expanded(child: Text(p.label, style: TextStyle(fontSize: 13, color: crm.textPrimary))),
                    Text('${p.works} work${p.works == 1 ? '' : 's'} · ${dur(p.avgWorkMs)}${p.counted ? '' : ' (too few to compare)'}',
                        style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
                  ]),
                ),
            ],
            _heading(crm, 'Works'),
            if (r.rows.isEmpty)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text('No works with Start Trip in this period yet.', textAlign: TextAlign.center, style: TextStyle(color: crm.textSecondary)),
              )
            else
              for (final row in r.rows) _rowTile(crm, row, showLead: r.everyone && _artistId.isEmpty),
          ],
        ],
      ),
    );
  }

  Widget _heading(CrmTheme crm, String t) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 6),
        child: Text(t.toUpperCase(), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: crm.textSecondary, letterSpacing: 0.6)),
      );

  Widget _tile(CrmTheme crm, String label, String value, {Color? color, String sub = ''}) => Container(
        width: 150,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: crm.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color ?? crm.textPrimary)),
          if (sub.isNotEmpty) Text(sub, style: TextStyle(fontSize: 11, color: crm.textSecondary)),
        ]),
      );

  Widget _summary(CrmTheme crm, WorkTimeTotals s) => Wrap(spacing: 10, runSpacing: 10, children: [
        _tile(crm, 'Works', '${s.closed}/${s.works}', sub: 'closed / started'),
        _tile(crm, 'Avg work time', dur(s.avgWorkMs), sub: vs(s.vsTeamPct), color: s.vsTeamPct == null ? null : vsColor(s.vsTeamPct)),
        _tile(crm, 'Avg travel', dur(s.avgTravelMs)),
        _tile(crm, 'Avg closing', dur(s.avgClosingMs), sub: 'Complete → code'),
        _tile(crm, 'Client stars',
            s.reviews == 0 ? '—' : '★ ${s.avgArtistRating?.toStringAsFixed(1)} / ${s.avgMakeupRating?.toStringAsFixed(1)}',
            sub: s.reviews == 0 ? 'no reviews' : 'artist / makeup · ${s.reviews}${s.lowRatings > 0 ? ' · ${s.lowRatings} low' : ''}',
            color: s.lowRatings > 0 ? Colors.orange.shade800 : null),
        _tile(crm, 'Code bypassed', '${s.arrivalBypasses + s.completionBypasses}',
            sub: 'arrival ${s.arrivalBypasses} · close ${s.completionBypasses}',
            color: s.arrivalBypasses + s.completionBypasses > 0 ? Colors.orange.shade800 : null),
        if (s.notClosed > 0 || s.longWorks > 0)
          _tile(crm, 'Not closed', '${s.notClosed}', sub: s.longWorks > 0 ? '${s.longWorks} over 16 h (not counted)' : 'past days', color: Colors.red.shade700),
      ]);

  Widget _artistTile(CrmTheme crm, WorkTimeTotals a) => Card(
        margin: const EdgeInsets.only(bottom: 6),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: crm.border)),
        child: ListTile(
          dense: true,
          title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text([
            '${a.works} work${a.works == 1 ? '' : 's'}',
            'avg ${dur(a.avgWorkMs)}',
            if (a.reviews > 0) '★${a.avgArtistRating?.toStringAsFixed(1)}',
            if (a.arrivalBypasses + a.completionBypasses > 0) '${a.arrivalBypasses + a.completionBypasses} bypass',
            if (a.notClosed > 0) '${a.notClosed} not closed',
          ].join(' · ')),
          trailing: a.vsTeamPct == null
              ? const Icon(Icons.chevron_right)
              : Text(vs(a.vsTeamPct).replaceAll(' vs team', ''), style: TextStyle(fontWeight: FontWeight.w700, color: vsColor(a.vsTeamPct))),
          onTap: () => _pickArtist(a.employeeId, a.name),
        ),
      );

  Widget _rowTile(CrmTheme crm, WorkTimeRow w, {required bool showLead}) {
    final flags = <(String, Color)>[
      if (w.notClosed) ('not closed', Colors.red.shade700),
      if (w.long) ('over 16 h — not counted', Colors.red.shade700),
      if (w.arrivalBypass.isNotEmpty) ('arrival bypass: ${w.arrivalBypass}', Colors.orange.shade800),
      if (w.completionBypass.isNotEmpty) ('close bypass: ${w.completionBypass}', Colors.orange.shade800),
      if (w.artistRating != null && (w.artistRating! <= 3 || (w.makeupRating ?? 5) <= 3)) ('low stars', Colors.orange.shade800),
    ];
    final parts = [
      if (w.travelMs != null) 'travel ${dur(w.travelMs)}',
      if (w.closingMs != null) 'closing ${dur(w.closingMs)}',
      if (w.artistRating != null) 'artist ★${w.artistRating} · makeup ★${w.makeupRating}',
      if (w.payment.isNotEmpty) w.payment,
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: crm.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text('${w.day} · ${w.customerName}${w.bookingNumber.isNotEmpty ? ' (#${w.bookingNumber})' : ''}',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: crm.textPrimary)),
          ),
          Text(w.workMs == null ? (w.stage == 'done' ? '—' : 'in progress') : dur(w.workMs),
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: w.long ? Colors.red.shade700 : crm.textPrimary)),
        ]),
        Text('${showLead ? '${w.leadName} · ' : ''}${w.packages}', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
        if (parts.isNotEmpty) Text(parts.join(' · '), style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
        if (w.reviewNote.isNotEmpty) Text('"${w.reviewNote}"', style: TextStyle(fontSize: 11.5, fontStyle: FontStyle.italic, color: crm.textSecondary)),
        if (flags.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Wrap(spacing: 6, runSpacing: 4, children: [
              for (final f in flags)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: f.$2.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(99)),
                  child: Text(f.$1, style: TextStyle(fontSize: 11, color: f.$2, fontWeight: FontWeight.w600)),
                ),
            ]),
          ),
      ]),
    );
  }
}
