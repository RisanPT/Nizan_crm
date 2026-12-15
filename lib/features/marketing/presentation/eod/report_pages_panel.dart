import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/marketing/presentation/kit/mkt_kit.dart';
import '../../data/daily_report_models.dart';
import '../../services/marketing_eod_service.dart';

/// Setup → Daily EOD: which template pages (Social Media / Production) each role and each person fills in, which Instagram
/// pages a person handles (only those count toward their posting numbers), and from which day only a submitted Daily EOD
/// counts as "filed" in Missed EODs and the reminders.
class EodReportPagesPanel extends ConsumerStatefulWidget {
  const EodReportPagesPanel({super.key});

  @override
  ConsumerState<EodReportPagesPanel> createState() => _EodReportPagesPanelState();
}

class _EodReportPagesPanelState extends ConsumerState<EodReportPagesPanel> {
  bool _busy = false;

  Future<void> _save(Map<String, dynamic> body, String done) async {
    setState(() => _busy = true);
    try {
      await ref.read(marketingEodServiceProvider).saveReportSetup(body);
      if (!mounted) return;
      showSuccessSnackBar(context, done);
      ref.invalidate(dailyReportSetupProvider);
      ref.invalidate(dailyReportProvider);
      ref.invalidate(dailyReportsTeamProvider);
      ref.invalidate(marketingMissedEodsProvider);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<String> _toggle(List<String> pages, String page) => [
    for (final p in kReportPages)
      if (p == page ? !pages.contains(p) : pages.contains(p)) p,
  ];

  Future<void> _pickFrom(String? current) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(current ?? '') ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 1),
      helpText: 'Daily EOD counts as filed from',
    );
    if (d == null) return;
    final day = DateFormat('yyyy-MM-dd').format(d);
    await _save({'dailyReportFrom': day}, 'From ${DateFormat('d MMM yyyy').format(d)}, only a submitted Daily EOD counts as filed');
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(dailyReportSetupProvider);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: MktCard(
        key: const ValueKey('eod-report-pages'),
        title: 'Daily EOD pages',
        subtitle: 'Which template page each role and person fills in',
        icon: Icons.assignment_outlined,
        child: async.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) =>
              AppErrorView(error: e, title: "Couldn't load the Daily EOD setup", onRetry: () => ref.invalidate(dailyReportSetupProvider)),
          data: (s) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _filedFrom(s),
              const Divider(height: 24),
              Text(
                'By role',
                style: mktText(13, weight: FontWeight.w800, color: Mkt.primary),
              ),
              const SizedBox(height: 2),
              Text(
                'Worked out from each role\'s activities (posting → Social Media, shooting / editing → Production) until you choose.',
                style: mktText(11.5, color: Mkt.inkSoft),
              ),
              const SizedBox(height: 8),
              for (final r in s.roles) _roleRow(r),
              const Divider(height: 24),
              Text(
                'By person',
                style: mktText(13, weight: FontWeight.w800, color: Mkt.primary),
              ),
              const SizedBox(height: 2),
              Text(
                'A person\'s own choice wins over their role. Pages handled: only those count toward their posting numbers.',
                style: mktText(11.5, color: Mkt.inkSoft),
              ),
              const SizedBox(height: 8),
              for (final m in s.members) _memberRow(m),
            ],
          ),
        ),
      ),
    );
  }

  Widget _filedFrom(ReportSetup s) {
    final from = s.dailyReportFrom;
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'Daily EOD counts as filed from: ',
                  style: mktText(13, weight: FontWeight.w700),
                ),
                TextSpan(
                  text: from == null ? 'off' : DateFormat('d MMM yyyy').format(DateTime.parse(from)),
                  style: mktText(13, weight: FontWeight.w800, color: from == null ? Mkt.inkSoft : Mkt.good),
                ),
                TextSpan(
                  text: from == null
                      ? '\nWhile off, a day with logged hours counts as filed (Missed EODs, reminders).'
                      : '\nFrom that day, a person with a Daily EOD page counts as filed only after submitting it.',
                  style: mktText(11.5, color: Mkt.inkSoft),
                ),
              ],
            ),
          ),
        ),
        MktPill(
          label: from == null ? 'Turn on' : 'Change date',
          icon: Icons.event,
          trailing: false,
          onTap: _busy ? null : () => _pickFrom(from),
        ),
        if (from != null)
          TextButton(
            onPressed: _busy ? null : () => _save({'dailyReportFrom': null}, 'Turned off — logged hours count as filed again'),
            child: const Text('Turn off'),
          ),
      ],
    );
  }

  Widget _pageChips(List<String> pages, ValueChanged<String> onToggle) => Wrap(
    spacing: 6,
    children: [
      for (final p in kReportPages)
        FilterChip(
          label: Text(kReportPageLabel[p]!),
          selected: pages.contains(p),
          visualDensity: VisualDensity.compact,
          selectedColor: Mkt.primarySoft,
          checkmarkColor: Mkt.primary,
          labelStyle: mktText(12, weight: FontWeight.w600, color: pages.contains(p) ? Mkt.primary : Mkt.ink),
          onSelected: _busy ? null : (_) => onToggle(p),
        ),
    ],
  );

  Widget _row({required String title, required String subtitle, required List<Widget> controls}) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Wrap(
      spacing: 12,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 210,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: mktText(13, weight: FontWeight.w700),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                subtitle,
                style: mktText(11, color: Mkt.inkSoft),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        ...controls,
      ],
    ),
  );

  Widget _roleRow(ReportSetupRole r) => _row(
    title: r.name,
    subtitle: r.isSet
        ? 'Chosen${r.pages.isEmpty ? ' — no report' : ''}'
        : 'Worked out: ${r.defaultPages.isEmpty ? 'no report' : r.defaultPages.map((p) => kReportPageLabel[p]).join(' + ')}',
    controls: [
      _pageChips(r.pages, (p) => _save({'roleId': r.id, 'pages': _toggle(r.pages, p)}, '${r.name}: pages saved')),
      if (r.isSet)
        TextButton(
          onPressed: _busy ? null : () => _save({'roleId': r.id, 'pages': null}, '${r.name}: back to the worked-out pages'),
          child: const Text('Reset'),
        ),
    ],
  );

  Widget _memberRow(ReportSetupMember m) {
    final brands = m.brands ?? kBrands;
    final src = switch (m.pagesSource) {
      'member' => 'own choice',
      'role' => 'from the role',
      _ => 'worked out',
    };
    return _row(
      title: m.name,
      subtitle: '${m.roleName.isEmpty ? 'No role' : m.roleName} · $src',
      controls: [
        _pageChips(m.pages, (p) => _save({'memberId': m.id, 'pages': _toggle(m.pages, p)}, '${m.name}: pages saved')),
        if (m.ownPages != null)
          TextButton(
            onPressed: _busy ? null : () => _save({'memberId': m.id, 'pages': null}, '${m.name}: pages follow the role again'),
            child: const Text('Use role'),
          ),
        if (m.pages.contains('social'))
          Wrap(
            spacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Handles:', style: mktText(11.5, color: Mkt.inkSoft)),
              for (final b in kBrands)
                FilterChip(
                  label: Text(b == 'main' ? 'Makeovers' : 'Kerala'),
                  tooltip: kBrandLabel[b],
                  selected: brands.contains(b),
                  visualDensity: VisualDensity.compact,
                  selectedColor: const Color(0xFFE8F0FE),
                  checkmarkColor: Mkt.blue,
                  labelStyle: mktText(12, weight: FontWeight.w600, color: brands.contains(b) ? Mkt.blue : Mkt.ink),
                  onSelected: _busy
                      ? null
                      : (_) {
                          final next = [
                            for (final x in kBrands)
                              if (x == b ? !brands.contains(x) : brands.contains(x)) x,
                          ];
                          if (next.isEmpty) return showErrorSnackBar(context, 'Keep at least one page.');
                          _save({
                            'memberId': m.id,
                            'brands': next.length == kBrands.length ? null : next,
                          }, '${m.name}: pages handled saved');
                        },
                ),
            ],
          ),
      ],
    );
  }
}
