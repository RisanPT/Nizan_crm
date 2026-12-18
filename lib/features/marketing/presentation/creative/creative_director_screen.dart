import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/routing/app_router.dart' show isRouteAllowed;
import 'package:nizan_crm/features/marketing/data/creative_models.dart';
import 'package:nizan_crm/features/marketing/data/team_models.dart' show TeamBrand;
import 'package:nizan_crm/features/marketing/presentation/kit/mkt_kit.dart';
import 'package:nizan_crm/features/marketing/presentation/portfolio/shoot_editor.dart';
import 'package:nizan_crm/features/marketing/presentation/socials/post_editor.dart';
import 'package:nizan_crm/features/marketing/presentation/socials/socials_widgets.dart';
import 'package:nizan_crm/features/marketing/presentation/team/team_filter_bar.dart';
import 'package:nizan_crm/features/marketing/services/creative_service.dart';
import 'package:nizan_crm/features/marketing/services/team_service.dart' show teamFilterProvider;

/// The Creative Director dashboard (/marketing/creative): the creative vision at a glance — the work's KPIs, where every piece stands in
/// the creative workflow, the open projects, this week's content, how the posts performed, the team's tasks and what waits for a
/// decision. Built from the records Marketing already keeps (backend utils/creativeDashboard.js); the actions open the screen that
/// owns the work, except approving / sending back and giving a task, which happen here.
class CreativeDirectorScreen extends ConsumerWidget {
  const CreativeDirectorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(creativeOverviewProvider);
    return MktPage(
      child: RefreshIndicator(
        onRefresh: () async => ref.invalidate(creativeOverviewProvider),
        child: ListView(
          key: const Key('cd_list'),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            MktHeader(
              icon: Icons.palette_outlined,
              breadcrumb: 'Creative',
              title: 'Creative Director Dashboard',
              subtitle: 'Oversee creative vision, content quality & brand storytelling',
              actions: teamFilterActions(context, ref, showMember: false),
            ),
            const SizedBox(height: 14),
            ...async.when(
              loading: () => const [SizedBox(height: 200), Center(child: CircularProgressIndicator())],
              error: (e, _) => [AppErrorView(error: e, onRetry: () => ref.invalidate(creativeOverviewProvider))],
              data: (d) => _body(context, ref, d),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context, WidgetRef ref, CreativeOverview d) {
    final tail = _vsTail(d.from, d.to);
    // the quick actions open the creative screens: shown only to those who may open them (not leadership)
    final quick = isRouteAllowed('/marketing/portfolio', ref.watch(effectiveAccessProvider));
    return [
      _KpiStrip(d: d, tail: tail),
      const SizedBox(height: 12),
      _WorkflowCard(stages: d.workflow),
      const SizedBox(height: 12),
      MktGrid(
        breakpoint: 1100,
        rows: [
          [(5, _ProjectsCard(projects: d.projects)), (6, _CalendarCard(d: d)), (5, _PerformanceCard(p: d.performance, tail: tail))],
          [(5, _TopContentCard(top: d.top)), (5, _TasksCard(d: d)), (5, _ApprovalsCard(d: d)), if (quick) (4, _QuickActions(canManage: d.canManage))],
        ],
      ),
      const SizedBox(height: 12),
      _MonthCard(m: d.month),
      const SizedBox(height: 16),
      Center(
        child: Text(
          'Creative Vision  •  Strong Storytelling  •  Consistent Quality  •  Impactful Results',
          textAlign: TextAlign.center,
          style: mktText(12, weight: FontWeight.w600, color: Mkt.primaryLight),
        ),
      ),
    ];
  }
}

// ── formatting ─────────────────────────────────────────────────────────────

/// 1.28M · 86.4K · 940
String compactNum(num v) {
  final n = v.abs();
  String trim(double x) => x.toStringAsFixed(x >= 100 ? 0 : (x >= 10 ? 1 : 2)).replaceFirst(RegExp(r'\.?0+$'), '');
  if (n >= 1e6) return '${v < 0 ? '-' : ''}${trim(n / 1e6)}M';
  if (n >= 1e4) return '${v < 0 ? '-' : ''}${trim(n / 1e3)}K';
  return NumberFormat.decimalPattern('en_IN').format(v.round());
}

/// "vs last week" for a week, "vs last month" for a calendar month, else "vs the period before".
String _vsTail(String from, String to) {
  final f = DateTime.tryParse(from), t = DateTime.tryParse(to);
  if (f == null || t == null) return 'vs the period before';
  final days = t.difference(f).inDays + 1;
  if (days == 7) return 'vs last week';
  if (f.day == 1 && t.add(const Duration(days: 1)).day == 1 && f.month == t.month) return 'vs last month';
  if (days == 1) return 'vs the day before';
  return 'vs the period before';
}

String _dueLabel(String day) {
  final d = DateTime.tryParse(day);
  return d == null ? '' : DateFormat('d MMM').format(d);
}

/// Open a screen from the dashboard — only one the viewer may open (leadership reads this dashboard, not the screens behind it).
void _go(BuildContext context, String route) {
  final access = ProviderScope.containerOf(context, listen: false).read(effectiveAccessProvider);
  if (!isRouteAllowed(Uri.parse(route).path, access)) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('That screen is the Marketing team\'s — this dashboard shows its summary.')));
    return;
  }
  context.go(route);
}

// ── KPI strip ──────────────────────────────────────────────────────────────

class _KpiStrip extends StatelessWidget {
  const _KpiStrip({required this.d, required this.tail});
  final CreativeOverview d;
  final String tail;

  @override
  Widget build(BuildContext context) {
    final k = d.kpis;
    MktKpiCard card(String key, IconData icon, Color tint, String label, String value, CreativeKpi kpi, {String? route}) {
      final delta = deltaOf(kpi.change, tail: tail);
      return MktKpiCard(
        key: Key('cd_kpi_$key'),
        icon: icon,
        tint: tint,
        label: label,
        value: value,
        note: delta?.text,
        good: delta?.good,
        spark: kpi.spark,
        onTap: route == null ? null : () => _go(context, route),
      );
    }

    final er = k.engagementRate.value;
    return MktKpiRow(
      children: [
        card(
          'projects',
          Icons.folder_copy_outlined,
          Mkt.primaryLight,
          'Active Projects',
          compactNum(k.activeProjects.value ?? 0),
          k.activeProjects,
          route: '/marketing/portfolio?tab=planner',
        ),
        card(
          'concepts',
          Icons.lightbulb_outline_rounded,
          Mkt.pink,
          'Concepts in Progress',
          compactNum(k.concepts.value ?? 0),
          k.concepts,
          route: '/marketing/socials?tab=calendar',
        ),
        card(
          'approved',
          Icons.verified_outlined,
          Mkt.warn,
          'Content Approved',
          compactNum(k.approved.value ?? 0),
          k.approved,
          route: '/marketing/portfolio?tab=gallery',
        ),
        card(
          'published',
          Icons.rocket_launch_outlined,
          Mkt.blue,
          'Content Published',
          compactNum(k.published.value ?? 0),
          k.published,
          route: '/marketing/socials?tab=calendar',
        ),
        card('reach', Icons.visibility_outlined, Mkt.good, 'Total Reach', compactNum(k.reach.value ?? 0), k.reach, route: '/marketing/socials?tab=performance'),
        card(
          'er',
          Icons.bar_chart_rounded,
          Mkt.primary,
          'Engagement Rate',
          er == null ? '—' : '${er.toStringAsFixed(er >= 10 ? 1 : 2).replaceFirst(RegExp(r'0$'), '')}%',
          k.engagementRate,
          route: '/marketing/socials?tab=performance',
        ),
      ],
    );
  }
}

// ── the creative workflow ──────────────────────────────────────────────────

const _stageIcons = <String, IconData>{
  'brief': Icons.assignment_outlined,
  'research': Icons.search_rounded,
  'concept': Icons.lightbulb_outline_rounded,
  'planning': Icons.description_outlined,
  'pre_production': Icons.event_note_outlined,
  'production': Icons.photo_camera_outlined,
  'post_production': Icons.movie_creation_outlined,
  'review': Icons.task_alt_rounded,
  'publish': Icons.cloud_upload_outlined,
  'performance': Icons.insights_rounded,
  'strategy': Icons.track_changes_rounded,
};
const _stageRoutes = <String, String>{
  'brief': '/marketing/portfolio?tab=planner',
  'research': '/marketing/strategies?tab=research',
  'concept': '/marketing/socials?tab=calendar',
  'planning': '/marketing/socials?tab=calendar',
  'pre_production': '/marketing/portfolio?tab=planner',
  'production': '/marketing/portfolio?tab=calendar',
  'post_production': '/marketing/portfolio?tab=gallery',
  'review': '/marketing/portfolio?tab=gallery',
  'publish': '/marketing/socials?tab=calendar',
  'performance': '/marketing/socials?tab=performance',
  'strategy': '/marketing/strategies?tab=reviews',
};

class _WorkflowCard extends ConsumerWidget {
  const _WorkflowCard({required this.stages});
  final List<WorkflowStage> stages;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(effectiveAccessProvider);
    return MktCard(
      key: const Key('cd_workflow'),
      title: 'Creative Workflow',
      subtitle: 'Where the work stands, stage by stage — tap a stage to open it',
      icon: Icons.account_tree_outlined,
      child: SizedBox(
        height: 236,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: stages.length,
          separatorBuilder: (_, _) => const SizedBox(
            width: 18,
            child: Center(child: Icon(Icons.arrow_forward_rounded, size: 14, color: Mkt.border)),
          ),
          itemBuilder: (context, i) {
            final s = stages[i];
            final route = _stageRoutes[s.key];
            final open = route != null && isRouteAllowed(Uri.parse(route).path, access);
            return _StageTile(index: i + 1, stage: s, onTap: open ? () => _go(context, route) : null);
          },
        ),
      ),
    );
  }
}

class _StageTile extends StatelessWidget {
  const _StageTile({required this.index, required this.stage, this.onTap});
  final int index;
  final WorkflowStage stage;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = Mkt.series(index - 1);
    final busy = stage.count > 0;
    final chipColor = !busy ? Mkt.grey : (stage.period ? Mkt.good : (stage.key == 'review' ? Mkt.warn : Mkt.blue));
    final chip = !busy
        ? (stage.period ? 'None yet' : 'Clear')
        : (stage.period ? '${stage.count} this period' : '${stage.count} ${stage.key == 'review' ? 'waiting' : 'in progress'}');
    return InkWell(
      key: Key('cd_stage_${stage.key}'),
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: SizedBox(
        width: 138,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Mkt.tint(c, 0.5)),
              ),
              child: Text(
                index.toString().padLeft(2, '0'),
                style: mktText(11.5, weight: FontWeight.w800, color: c),
              ),
            ),
            const SizedBox(height: 6),
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: Mkt.tint(c, 0.12), shape: BoxShape.circle),
              child: Icon(_stageIcons[stage.key] ?? Icons.circle_outlined, size: 20, color: c),
            ),
            const SizedBox(height: 6),
            Text(
              stage.label.toUpperCase(),
              textAlign: TextAlign.center,
              maxLines: 2,
              style: mktText(10.5, weight: FontWeight.w800, height: 1.15),
            ),
            const SizedBox(height: 6),
            for (final p in stage.points.take(4))
              Padding(
                padding: const EdgeInsets.only(bottom: 1),
                child: Text(
                  '•  $p',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: mktText(10, color: Mkt.inkSoft),
                ),
              ),
            const Spacer(),
            Tooltip(
              message: stage.detail,
              child: MktChip(chip, color: chipColor),
            ),
          ],
        ),
      ),
    );
  }
}

// ── active projects ────────────────────────────────────────────────────────

class _ProjectsCard extends StatelessWidget {
  const _ProjectsCard({required this.projects});
  final List<CreativeProject> projects;

  @override
  Widget build(BuildContext context) => MktCard(
    key: const Key('cd_projects'),
    title: 'Active Projects',
    icon: Icons.folder_copy_outlined,
    link: 'View All',
    onLink: () => _go(context, '/marketing/portfolio?tab=planner'),
    child: projects.isEmpty
        ? const MktEmpty('No open shoots. Plan one from Quick Actions.', icon: Icons.videocam_off_outlined)
        : Column(
            children: [
              for (final p in projects)
                InkWell(
                  key: Key('cd_project_${p.id}'),
                  onTap: () => _go(context, '/marketing/portfolio?tab=planner'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      children: [
                        _Cover(url: p.coverUrl),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      p.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: mktText(12.5, weight: FontWeight.w700),
                                    ),
                                  ),
                                  if (p.category.isNotEmpty) ...[const SizedBox(width: 6), Flexible(child: MktChip(p.category, color: Mkt.primaryLight))],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                p.delayed ? '${p.stage} · running late' : p.stage,
                                style: mktText(10.5, color: p.delayed ? Mkt.bad : Mkt.inkSoft, weight: p.delayed ? FontWeight.w700 : FontWeight.w500),
                              ),
                              const SizedBox(height: 4),
                              MktProgress(pct: p.progress, color: p.delayed ? Mkt.bad : Mkt.primaryLight, height: 5),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _dueLabel(p.dueDate),
                          style: mktText(10.5, color: Mkt.inkSoft, weight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
  );
}

class _Cover extends StatelessWidget {
  const _Cover({required this.url});
  final String url;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: 46,
      height: 46,
      color: Mkt.primarySoft,
      child: const Icon(Icons.videocam_outlined, size: 20, color: Mkt.primary),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(9),
      child: url.isEmpty
          ? fallback
          : Image.network(
              url,
              width: 46,
              height: 46,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback,
              loadingBuilder: (_, child, p) => p == null ? child : fallback,
            ),
    );
  }
}

// ── this week's content calendar ───────────────────────────────────────────

class _CalendarCard extends StatelessWidget {
  const _CalendarCard({required this.d});
  final CreativeOverview d;

  @override
  Widget build(BuildContext context) {
    final empty = d.calendar.every((x) => x.items.isEmpty);
    return MktCard(
      key: const Key('cd_calendar'),
      title: 'Content Calendar',
      subtitle: 'This week',
      icon: Icons.calendar_month_outlined,
      link: 'View Calendar',
      onLink: () => _go(context, '/marketing/socials?tab=calendar'),
      child: empty
          ? const MktEmpty('Nothing planned this week yet.', icon: Icons.event_busy_outlined)
          : LayoutBuilder(
              builder: (context, box) {
                const minCol = 92.0;
                final colW = (box.maxWidth / 7).clamp(minCol, 400.0);
                final row = Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final day in d.calendar)
                      SizedBox(
                        width: colW,
                        child: _DayColumn(day: day, today: day.day == d.today),
                      ),
                  ],
                );
                return colW * 7 > box.maxWidth + 0.5 ? SingleChildScrollView(scrollDirection: Axis.horizontal, child: row) : row;
              },
            ),
    );
  }
}

class _DayColumn extends StatelessWidget {
  const _DayColumn({required this.day, required this.today});
  final CalendarDay day;
  final bool today;

  @override
  Widget build(BuildContext context) {
    final date = DateTime.tryParse(day.day);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 5),
            decoration: BoxDecoration(color: today ? Mkt.primarySoft : Colors.transparent, borderRadius: BorderRadius.circular(8)),
            child: Column(
              children: [
                Text(
                  date == null ? '' : DateFormat('EEE').format(date),
                  style: mktText(10.5, weight: FontWeight.w700, color: today ? Mkt.primary : Mkt.inkSoft),
                ),
                Text(
                  date == null ? day.day : DateFormat('d MMM').format(date),
                  style: mktText(11, weight: FontWeight.w800, color: today ? Mkt.primary : Mkt.ink),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          if (day.items.isEmpty) Text('—', style: mktText(11, color: Mkt.border)),
          for (final it in day.items.take(4))
            Container(
              key: Key('cd_cal_${it.id}'),
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 5),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
              decoration: BoxDecoration(
                border: Border.all(color: Mkt.border),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  if (it.time.isNotEmpty) Text(_hm(it.time), style: mktText(9.5, weight: FontWeight.w700)),
                  Text(
                    postFormatLabel(it.contentType),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: mktText(10, color: Mkt.inkSoft),
                  ),
                  const SizedBox(height: 2),
                  Icon(platformIcon(it.platform), size: 14, color: formatColor(it.contentType)),
                ],
              ),
            ),
          if (day.items.length > 4)
            Text(
              '+${day.items.length - 4} more',
              style: mktText(9.5, color: Mkt.inkSoft, weight: FontWeight.w700),
            ),
        ],
      ),
    );
  }

  static String _hm(String hhmm) {
    final p = hhmm.split(':');
    final t = DateTime(2000, 1, 1, int.tryParse(p.first) ?? 0, int.tryParse(p.length > 1 ? p[1] : '0') ?? 0);
    return DateFormat('h:mm a').format(t);
  }
}

// ── content performance ────────────────────────────────────────────────────

class _PerformanceCard extends StatelessWidget {
  const _PerformanceCard({required this.p, required this.tail});
  final CreativePerformance p;
  final String tail;

  @override
  Widget build(BuildContext context) {
    Widget tile(String key, String label, IconData icon, Color c) {
      final delta = deltaOf(p.change[key], tail: '');
      return Expanded(
        child: Container(
          key: Key('cd_perf_$key'),
          padding: const EdgeInsets.all(8),
          margin: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(color: Mkt.tint(c, 0.07), borderRadius: BorderRadius.circular(10)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 13, color: c),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: mktText(10, color: Mkt.inkSoft, weight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(compactNum(p.totals[key] ?? 0), style: mktText(16, weight: FontWeight.w800)),
              ),
              if (delta != null)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    delta.text.trim(),
                    style: mktText(9.5, weight: FontWeight.w700, color: delta.good == null ? Mkt.inkSoft : (delta.good! ? Mkt.good : Mkt.bad)),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return MktCard(
      key: const Key('cd_performance'),
      title: 'Content Performance Overview',
      subtitle: 'Posts that went out in the range ($tail on each figure)',
      icon: Icons.show_chart_rounded,
      link: 'View Performance',
      onLink: () => _go(context, '/marketing/socials?tab=performance'),
      child: Column(
        children: [
          Row(
            children: [
              tile('reach', 'Reach', Icons.groups_outlined, Mkt.primaryLight),
              tile('engagements', 'Engagement', Icons.favorite_border_rounded, Mkt.pink),
              tile('views', 'Views', Icons.visibility_outlined, Mkt.blue),
              tile('saves', 'Saves', Icons.bookmark_border_rounded, Mkt.good),
            ],
          ),
          const SizedBox(height: 12),
          _ReachChart(days: p.trend),
        ],
      ),
    );
  }
}

class _ReachChart extends StatelessWidget {
  const _ReachChart({required this.days});
  final List<PerformanceDay> days;

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty || !days.any((d) => d.reach > 0 || d.engagements > 0)) {
      return const MktEmpty('No post figures in this range yet.', icon: Icons.show_chart_rounded, height: 150);
    }
    final maxY = days.fold<int>(0, (m, d) => [m, d.reach, d.engagements].reduce((a, b) => a > b ? a : b)).toDouble();
    LineChartBarData line(int Function(PerformanceDay) f, Color c) => LineChartBarData(
      spots: [for (var i = 0; i < days.length; i++) FlSpot(i.toDouble(), f(days[i]).toDouble())],
      isCurved: true,
      preventCurveOverShooting: true,
      color: c,
      barWidth: 2.4,
      dotData: FlDotData(show: days.length <= 14),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(spacing: 12, children: [_legend(Mkt.primaryLight, 'Reach'), _legend(Mkt.pink, 'Engagement')]),
        const SizedBox(height: 6),
        SizedBox(
          height: 150,
          child: LineChart(
            LineChartData(
              minY: 0,
              maxY: maxY <= 0 ? 1 : maxY * 1.15,
              gridData: FlGridData(drawVerticalLine: false, getDrawingHorizontalLine: (_) => const FlLine(color: Mkt.border, strokeWidth: 1)),
              borderData: FlBorderData(show: false),
              lineTouchData: const LineTouchData(enabled: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 36,
                    getTitlesWidget: (v, m) => v == m.max ? const SizedBox.shrink() : Text(compactNum(v), style: mktText(9, color: Mkt.inkSoft)),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 20,
                    interval: days.length > 8 ? (days.length / 6).ceilToDouble() : 1,
                    getTitlesWidget: (v, _) {
                      final i = v.toInt();
                      if (i < 0 || i >= days.length || v != v.roundToDouble()) return const SizedBox.shrink();
                      final d = DateTime.tryParse(days[i].day);
                      return Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(d == null ? '' : DateFormat('d MMM').format(d), style: mktText(9, color: Mkt.inkSoft)),
                      );
                    },
                  ),
                ),
              ),
              lineBarsData: [line((d) => d.reach, Mkt.primaryLight), line((d) => d.engagements, Mkt.pink)],
            ),
          ),
        ),
      ],
    );
  }

  static Widget _legend(Color c, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(width: 10, height: 3, color: c),
      const SizedBox(width: 5),
      Text(
        label,
        style: mktText(10.5, color: Mkt.inkSoft, weight: FontWeight.w600),
      ),
    ],
  );
}

// ── top performing content ─────────────────────────────────────────────────

class _TopContentCard extends StatelessWidget {
  const _TopContentCard({required this.top});
  final List<TopPost> top;

  @override
  Widget build(BuildContext context) {
    final head = mktText(10, weight: FontWeight.w700, color: Mkt.inkSoft);
    return MktCard(
      key: const Key('cd_top'),
      title: 'Top Performing Content',
      icon: Icons.emoji_events_outlined,
      link: 'View All',
      onLink: () => _go(context, '/marketing/socials?tab=performance'),
      child: top.isEmpty
          ? const MktEmpty('No post has figures in this range yet.', icon: Icons.emoji_events_outlined)
          : Column(
              children: [
                Row(
                  children: [
                    Expanded(flex: 5, child: Text('Content', style: head)),
                    Expanded(
                      flex: 2,
                      child: Text('Reach', textAlign: TextAlign.right, style: head),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text('Eng.', textAlign: TextAlign.right, style: head),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text('ER', textAlign: TextAlign.right, style: head),
                    ),
                  ],
                ),
                const Divider(height: 12, color: Mkt.border),
                for (final t in top)
                  Padding(
                    key: Key('cd_top_${t.id}'),
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 5,
                          child: Row(
                            children: [
                              PostThumb(url: t.thumbUrl, contentType: t.contentType, width: 34, height: 34, radius: 7),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      t.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: mktText(11.5, weight: FontWeight.w700),
                                    ),
                                    Text(postFormatLabel(t.contentType), style: mktText(10, color: Mkt.inkSoft)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            compactNum(t.reach),
                            textAlign: TextAlign.right,
                            style: mktText(11.5, weight: FontWeight.w600),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            compactNum(t.engagements),
                            textAlign: TextAlign.right,
                            style: mktText(11.5, weight: FontWeight.w600),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            t.er == null ? '—' : '${t.er}%',
                            textAlign: TextAlign.right,
                            style: mktText(11.5, weight: FontWeight.w700, color: Mkt.good),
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

// ── team & tasks ───────────────────────────────────────────────────────────

const _taskStatus = <String, (String, Color)>{
  'not_started': ('Not started', Mkt.grey),
  'in_progress': ('In progress', Mkt.blue),
  'pending': ('Pending', Mkt.warn),
  'blocked': ('Blocked', Mkt.bad),
  'completed': ('Done', Mkt.good),
};

class _TasksCard extends ConsumerWidget {
  const _TasksCard({required this.d});
  final CreativeOverview d;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(effectiveAccessProvider);
    final canOpenTeam = isRouteAllowed('/marketing/team', access);
    return MktCard(
      key: const Key('cd_tasks'),
      title: 'Team & Tasks',
      subtitle: d.tasksTotal == 0 ? null : '${d.tasksTotal} open${d.tasksOverdue > 0 ? ' · ${d.tasksOverdue} overdue' : ''}',
      icon: Icons.checklist_rtl_rounded,
      link: canOpenTeam ? 'View All' : null,
      onLink: canOpenTeam ? () => _go(context, '/marketing/team?tab=tasks') : null,
      trailing: d.canManage
          ? TextButton.icon(
              key: const Key('cd_new_task'),
              onPressed: () => showCreativeTaskDialog(context, ref),
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const Text('Task'),
              style: TextButton.styleFrom(foregroundColor: Mkt.primary, visualDensity: VisualDensity.compact),
            )
          : null,
      child: d.tasks.isEmpty
          ? const MktEmpty('No open tasks.', icon: Icons.task_alt_rounded)
          : Column(
              children: [
                for (final t in d.tasks)
                  Padding(
                    key: Key('cd_task_${t.id}'),
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        MktAvatar(t.assignee.isEmpty ? '?' : t.assignee, size: 28),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: mktText(11.5, weight: FontWeight.w700),
                              ),
                              Text(
                                [
                                  if (t.assignee.isNotEmpty) t.assignee,
                                  if (t.dueDate.isNotEmpty) (t.overdue ? 'was due ${_dueLabel(t.dueDate)}' : 'due ${_dueLabel(t.dueDate)}'),
                                ].join(' · '),
                                style: mktText(10, color: t.overdue ? Mkt.bad : Mkt.inkSoft, weight: t.overdue ? FontWeight.w700 : FontWeight.w500),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (d.canManage && !t.isJob)
                          PopupMenuButton<String>(
                            key: Key('cd_task_menu_${t.id}'),
                            tooltip: 'Change the task',
                            position: PopupMenuPosition.under,
                            onSelected: (s) => _setStatus(context, ref, t, s),
                            itemBuilder: (_) => [
                              for (final e in _taskStatus.entries)
                                if (e.key != t.status) PopupMenuItem(value: e.key, child: Text('Mark ${e.value.$1.toLowerCase()}')),
                            ],
                            child: MktChip(
                              _taskStatus[t.status]?.$1 ?? t.status,
                              color: _taskStatus[t.status]?.$2 ?? Mkt.grey,
                              icon: Icons.expand_more_rounded,
                            ),
                          )
                        else
                          MktChip(_taskStatus[t.status]?.$1 ?? t.status, color: _taskStatus[t.status]?.$2 ?? Mkt.grey),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  Future<void> _setStatus(BuildContext context, WidgetRef ref, CreativeTask t, String status) async {
    try {
      await ref.read(creativeServiceProvider).updateTask(t.id, {'status': status});
      ref.invalidate(creativeOverviewProvider);
    } catch (e) {
      if (context.mounted) showErrorSnackBar(context, e);
    }
  }
}

/// A new marketing task, given to someone on the team (the Creative Director and Marketing managers).
Future<void> showCreativeTaskDialog(BuildContext context, WidgetRef ref) async {
  final ok = await showDialog<bool>(context: context, builder: (_) => const _TaskDialog());
  if (ok == true) {
    ref.invalidate(creativeOverviewProvider);
    if (context.mounted) showSuccessSnackBar(context, 'Task added.');
  }
}

/// The dialog owns its text field, so the field is let go only once the dialog has fully closed (never while it animates out).
class _TaskDialog extends ConsumerStatefulWidget {
  const _TaskDialog();

  @override
  ConsumerState<_TaskDialog> createState() => _TaskDialogState();
}

class _TaskDialogState extends ConsumerState<_TaskDialog> {
  final _title = TextEditingController();
  String? _assigneeId;
  String? _groupId;
  String _priority = 'medium';
  DateTime? _due;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  bool get _ready => !_saving && _title.text.trim().length >= 2 && _assigneeId != null;

  Future<void> _save() async {
    if (!_ready) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(creativeServiceProvider)
          .createTask(
            title: _title.text.trim(),
            assigneeId: _assigneeId!,
            priority: _priority,
            groupId: _groupId,
            dueDate: _due == null ? null : DateFormat('yyyy-MM-dd').format(_due!),
            // the brand the dashboard is showing (all brands: the main one), so the new task shows where it was added
            brand: switch (ref.read(teamFilterProvider).brand) {
              TeamBrand.all => TeamBrand.main.wire,
              final b => b.wire,
            },
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showErrorSnackBar(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final setup = ref.watch(taskAssignSetupProvider);
    return AlertDialog(
      key: const Key('cd_task_dialog'),
      title: const Text('New task'),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: setup.when(
            loading: () => const SizedBox(height: 120, child: Center(child: CircularProgressIndicator())),
            error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(taskAssignSetupProvider)),
            data: (s) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  key: const Key('cd_task_title'),
                  controller: _title,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'What needs doing'),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  key: const Key('cd_task_assignee'),
                  initialValue: _assigneeId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Give it to'),
                  items: [for (final a in s.assignees) DropdownMenuItem(value: a.id, child: Text(a.name))],
                  onChanged: (v) => setState(() => _assigneeId = v),
                ),
                if (s.categories.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    key: const Key('cd_task_category'),
                    initialValue: _groupId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Category (optional)'),
                    items: [for (final c in s.categories) DropdownMenuItem(value: c.id, child: Text(c.name))],
                    onChanged: (v) => setState(() => _groupId = v),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: const Key('cd_task_priority'),
                        initialValue: _priority,
                        decoration: const InputDecoration(labelText: 'Priority'),
                        items: const [
                          DropdownMenuItem(value: 'high', child: Text('High')),
                          DropdownMenuItem(value: 'medium', child: Text('Medium')),
                          DropdownMenuItem(value: 'low', child: Text('Low')),
                        ],
                        onChanged: (v) => setState(() => _priority = v ?? 'medium'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('cd_task_due'),
                        onPressed: () async {
                          final now = DateTime.now();
                          final picked = await showDatePicker(
                            context: context,
                            firstDate: DateTime(now.year - 1),
                            lastDate: DateTime(now.year + 2),
                            initialDate: _due ?? now,
                          );
                          if (picked != null && mounted) setState(() => _due = picked);
                        },
                        icon: const Icon(Icons.event_outlined, size: 16),
                        label: Text(_due == null ? 'Due date' : DateFormat('d MMM').format(_due!)),
                      ),
                    ),
                  ],
                ),
                if (s.assignees.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text('There is no one on the Marketing team to give a task to yet.', style: mktText(11.5, color: Mkt.bad)),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(false), child: const Text('Cancel')),
        FilledButton(key: const Key('cd_task_save'), onPressed: _ready ? _save : null, child: Text(_saving ? 'Saving…' : 'Add task')),
      ],
    );
  }
}

// ── approvals pending ──────────────────────────────────────────────────────

class _ApprovalsCard extends ConsumerWidget {
  const _ApprovalsCard({required this.d});
  final CreativeOverview d;

  @override
  Widget build(BuildContext context, WidgetRef ref) => MktCard(
    key: const Key('cd_approvals'),
    title: 'Approvals Pending',
    subtitle: d.approvalsTotal == 0 ? null : '${d.approvalsTotal} waiting for a decision',
    icon: Icons.fact_check_outlined,
    link: 'View All',
    onLink: () => _go(context, '/marketing/portfolio?tab=gallery'),
    child: d.approvals.isEmpty
        ? const MktEmpty('Nothing is waiting for approval.', icon: Icons.verified_outlined)
        : Column(
            children: [
              for (final a in d.approvals)
                Padding(
                  key: Key('cd_approval_${a.type}_${a.id}'),
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      PostThumb(url: a.thumbUrl, contentType: a.type == 'post' ? 'reel' : 'image', width: 38, height: 38, radius: 8),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              a.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: mktText(11.5, weight: FontWeight.w700),
                            ),
                            Text(
                              '${a.type == 'post' ? 'Post' : 'Asset'}${a.sub.isNotEmpty ? ' · ${a.sub}' : ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: mktText(10, color: Mkt.inkSoft),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      MktChip(_waiting(a.waitingDays), color: a.waitingDays >= 3 ? Mkt.bad : (a.waitingDays >= 1 ? Mkt.warn : Mkt.good)),
                      if (d.canManage) ...[
                        IconButton(
                          key: Key('cd_approve_${a.id}'),
                          tooltip: 'Approve',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.check_circle_outline_rounded, color: Mkt.good, size: 20),
                          onPressed: () => _decide(context, ref, a, approve: true),
                        ),
                        IconButton(
                          key: Key('cd_send_back_${a.id}'),
                          tooltip: 'Send back',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.undo_rounded, color: Mkt.bad, size: 20),
                          onPressed: () => _decide(context, ref, a, approve: false),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
  );

  static String _waiting(int days) => days <= 0 ? 'Today' : (days == 1 ? '1 day' : '$days days');

  Future<void> _decide(BuildContext context, WidgetRef ref, PendingApproval a, {required bool approve}) async {
    final svc = ref.read(creativeServiceProvider);
    try {
      if (a.type == 'post') {
        await svc.decidePost(a.id, approve: approve);
      } else {
        await svc.decideAsset(a.id, approve: approve);
      }
      ref.invalidate(creativeOverviewProvider);
      if (context.mounted) showSuccessSnackBar(context, approve ? '“${a.title}” approved.' : '“${a.title}” sent back.');
    } catch (e) {
      if (context.mounted) showErrorSnackBar(context, e);
    }
  }
}

// ── quick actions ──────────────────────────────────────────────────────────

class _QuickActions extends ConsumerWidget {
  const _QuickActions({required this.canManage});
  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = <(String, String, IconData, Color, VoidCallback)>[
      if (canManage)
        (
          'shoot',
          'New Shoot',
          Icons.add_a_photo_outlined,
          Mkt.primaryLight,
          () async {
            await showShootEditor(context, ref);
            ref.invalidate(creativeOverviewProvider);
          },
        ),
      if (canManage)
        (
          'post',
          'New Post',
          Icons.post_add_rounded,
          Mkt.pink,
          () async {
            await showPostEditor(context, ref, status: 'idea');
            ref.invalidate(creativeOverviewProvider);
          },
        ),
      ('gallery', 'Gallery', Icons.photo_library_outlined, Mkt.blue, () => _go(context, '/marketing/portfolio?tab=gallery')),
      ('moodboard', 'Moodboards', Icons.dashboard_customize_outlined, Mkt.warn, () => _go(context, '/marketing/portfolio?tab=planner')),
      ('calendar', 'Calendar', Icons.calendar_month_outlined, Mkt.teal, () => _go(context, '/marketing/socials?tab=calendar')),
      ('footage', 'Footage', Icons.video_library_outlined, Mkt.primary, () => _go(context, '/marketing/portfolio?tab=footage')),
      ('reports', 'Reports', Icons.bar_chart_rounded, Mkt.good, () => _go(context, '/marketing/portfolio?tab=reports')),
      ('quality', 'Artist Quality', Icons.star_half_rounded, Mkt.grey, () => _go(context, '/marketing/portfolio?tab=quality')),
    ];
    return MktCard(
      key: const Key('cd_quick'),
      title: 'Quick Actions',
      icon: Icons.bolt_outlined,
      child: LayoutBuilder(
        builder: (context, box) {
          final cols = (box.maxWidth / 88).floor().clamp(2, 4);
          final w = (box.maxWidth - 8 * (cols - 1)) / cols;
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final it in items)
                SizedBox(
                  width: w,
                  child: InkWell(
                    key: Key('cd_quick_${it.$1}'),
                    borderRadius: BorderRadius.circular(10),
                    onTap: it.$5,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                      decoration: BoxDecoration(
                        border: Border.all(color: Mkt.border),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        children: [
                          Icon(it.$3, color: it.$4, size: 22),
                          const SizedBox(height: 4),
                          Text(
                            it.$2,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            style: mktText(10.5, weight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

// ── this month ─────────────────────────────────────────────────────────────

class _MonthCard extends StatelessWidget {
  const _MonthCard({required this.m});
  final CreativeMonth m;

  @override
  Widget build(BuildContext context) {
    final month = DateTime.tryParse('${m.month}-01');
    Widget stat(String key, IconData icon, Color c, String label, String value, int? change, {bool lowerIsBetter = false}) {
      final delta = deltaOf(change, tail: 'vs last month');
      final good = delta?.good == null ? null : (lowerIsBetter ? !delta!.good! : delta!.good);
      return Container(
        key: Key('cd_month_$key'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: Mkt.tint(c, 0.12), borderRadius: BorderRadius.circular(9)),
              child: Icon(icon, size: 18, color: c),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: mktText(10.5, color: Mkt.inkSoft, weight: FontWeight.w600),
                  ),
                  Text(value, style: mktText(17, weight: FontWeight.w800)),
                  if (delta != null)
                    Text(
                      delta.text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: mktText(10, weight: FontWeight.w700, color: good == null ? Mkt.inkSoft : (good ? Mkt.good : Mkt.bad)),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final hours = m.avgApprovalHours.value;
    return MktCard(
      key: const Key('cd_month'),
      title: month == null ? 'This Month' : '${DateFormat('MMMM y').format(month)} Overview',
      icon: Icons.calendar_view_month_outlined,
      // three across on a wide screen, one under another on a phone
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth >= 660 ? (box.maxWidth - 16) / 3 : box.maxWidth;
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in <Widget>[
                stat(
                  'projects',
                  Icons.flag_outlined,
                  Mkt.primaryLight,
                  'Projects completed',
                  compactNum(m.projectsCompleted.value ?? 0),
                  m.projectsCompleted.change,
                ),
                stat('published', Icons.public_rounded, Mkt.good, 'Content published', compactNum(m.contentPublished.value ?? 0), m.contentPublished.change),
                stat(
                  'approval',
                  Icons.timer_outlined,
                  Mkt.warn,
                  'Avg. time to approve an asset',
                  hours == null ? '—' : (hours >= 48 ? '${(hours / 24).toStringAsFixed(1)} days' : '${hours.toStringAsFixed(hours >= 10 ? 0 : 1)} h'),
                  m.avgApprovalHours.change,
                  lowerIsBetter: true,
                ),
              ])
                SizedBox(width: w, child: s),
            ],
          );
        },
      ),
    );
  }
}
