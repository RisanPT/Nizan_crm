// The artist's My Works as a day-by-day AGENDA (2026-12-07): the figures on top, then a heading per day ("TODAY · MON 7 DEC",
// "TOMORROW · TUE 8 DEC", "SUN 20 DEC · in 13 days") with that day's works under it in time order, and "Show more" at the end.
// The work rows themselves come from the screen ([MyWorksAgenda.rowBuilder]) so they keep its call / WhatsApp / map buttons and the
// details that open on a tap (timer, team, payment…).
import 'package:flutter/material.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/accounts/presentation/widgets/list_common.dart' show rupeesWhole;
import 'package:nizan_crm/features/bookings/data/my_works.dart';

const _weekdays = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
const _months = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];

/// The widest the list gets on a big screen (centred).
const kMyWorksMaxWidth = 1000.0;

/// Days from [today] to [day] (both 'YYYY-MM-DD'); null when either is unreadable.
int? daysBetween(String today, String day) {
  final t = workDayOf(today);
  final d = workDayOf(day);
  if (t == null || d == null) return null;
  // UTC dates so a daylight-saving change on the device never makes a day 23 hours
  return DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(t.year, t.month, t.day)).inDays;
}

/// 'MON 7 DEC' (with the year when it is not [today]'s year).
String dayLabel(String day, {String today = ''}) {
  final d = workDayOf(day);
  if (d == null) return day;
  final sameYear = workDayOf(today)?.year == d.year || today.isEmpty;
  return '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}${sameYear ? '' : ' ${d.year}'}';
}

/// The heading of [day]: ('TODAY · MON 7 DEC', '') / ('SUN 20 DEC', 'in 13 days') / ('FRI 4 DEC', '3 days ago').
(String, String) dayHeading(String day, String today) {
  final label = dayLabel(day, today: today);
  final n = daysBetween(today, day);
  if (n == null) return (label, '');
  if (n == 0) return ('TODAY · $label', '');
  if (n == 1) return ('TOMORROW · $label', '');
  if (n == -1) return ('YESTERDAY · $label', '');
  return (label, n > 0 ? 'in $n days' : '${-n} days ago');
}

/// "Tomorrow · 6:00 AM", "Fri 11 Dec · 5:30 AM", "28 Dec" for the next work ('' when there is none).
String nextWorkText(MyWorksSummary s, String today) {
  final d = workDayOf(s.nextDay);
  if (d == null) return '';
  final n = daysBetween(today, s.nextDay);
  final dm = '${d.day} ${_cap(_months[d.month - 1])}';
  final when = n == 0
      ? 'Today'
      : n == 1
          ? 'Tomorrow'
          : (n != null && n > 1 && n < 7)
              ? '${_cap(_weekdays[d.weekday - 1])} $dm'
              : dm;
  final t = hhmmLabel(s.nextStart);
  return t.isEmpty ? when : '$when · $t';
}

String _cap(String s) => s.isEmpty ? s : '${s[0]}${s.substring(1).toLowerCase()}';

// ── the figures ───────────────────────────────────────────────────────────────

/// Upcoming: Next work · Today · This week · This month · Booking value. Completed: Days done · Timer not finished · Booking value.
/// No client names here (the list below names them).
class MyWorksSummaryStrip extends StatelessWidget {
  final MyWorksSummary summary;
  final String today;
  final bool completed;

  /// The next work not yet started (Upcoming); null = nothing else coming up.
  final MyWorkRow? next;

  /// Some of the list is today and already begun — "Nothing else today" reads better than "Nothing coming up" then.
  final bool anyToday;

  const MyWorksSummaryStrip({super.key, required this.summary, required this.today, this.completed = false, this.next, this.anyToday = false});

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    const green = Color(0xFF16A34A);
    const violet = Color(0xFF7C3AED);
    const orange = Color(0xFFEA580C);
    final value = _Stat(key: const Key('myWorksStat_value'), label: 'Booking value', value: rupeesWhole(summary.bookingValue), color: violet, tooltip: 'What the clients pay for these works — not your pay');
    final stats = completed
        ? <Widget>[
            _Stat(key: const Key('myWorksStat_done'), label: 'Days done', value: '${summary.done}', color: green),
            if (summary.autoDone > 0) _Stat(key: const Key('myWorksStat_autoDone'), label: 'Timer not finished', value: '${summary.autoDone}', color: orange),
            value,
          ]
        : <Widget>[
            _Stat(key: const Key('myWorksStat_today'), label: 'Today', value: '${summary.today}', color: crm.primary),
            _Stat(key: const Key('myWorksStat_week'), label: 'Next 7 days', value: '${summary.thisWeek}', color: const Color(0xFF2563EB)),
            _Stat(key: const Key('myWorksStat_month'), label: 'This month', value: '${summary.thisMonth}', color: const Color(0xFF0891B2)),
            value,
          ];
    final row = Row(children: [
      for (var i = 0; i < stats.length; i++) ...[
        if (i > 0) const MyWorksStripDivider(),
        Expanded(child: stats[i]),
      ],
    ]);
    final nextText = next == null ? '' : nextWorkText(MyWorksSummary(nextDay: next!.day, nextStart: next!.start), today);
    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 720;
      final nextBox = completed
          ? null
          : _NextWork(text: nextText.isEmpty ? (anyToday ? 'Nothing else coming up' : 'Nothing coming up') : nextText, empty: nextText.isEmpty);
      return Container(
        key: const Key('myWorksStrip'),
        width: double.infinity,
        decoration: BoxDecoration(color: crm.surface, border: Border(bottom: BorderSide(color: crm.border))),
        padding: EdgeInsets.symmetric(horizontal: wide ? 20 : 12, vertical: 12),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: kMyWorksMaxWidth),
            child: nextBox == null
                ? row
                : wide
                    ? Row(children: [SizedBox(width: 280, child: nextBox), const MyWorksStripDivider(), Expanded(child: row)])
                    : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [nextBox, const SizedBox(height: 10), row]),
          ),
        ),
      );
    });
  }
}

/// The thin line between two figures (a real 1-px line — not a box).
class MyWorksStripDivider extends StatelessWidget {
  const MyWorksStripDivider({super.key});

  @override
  Widget build(BuildContext context) => Container(
        key: const Key('myWorksStripDivider'),
        width: 1,
        height: 30,
        margin: const EdgeInsets.symmetric(horizontal: 8),
        color: context.crmColors.border,
      );
}

class _NextWork extends StatelessWidget {
  final String text;
  final bool empty;
  const _NextWork({required this.text, required this.empty});

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Row(children: [
      Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: crm.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
        child: Icon(Icons.event_available_rounded, size: 18, color: crm.primary),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('NEXT WORK',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.4, color: crm.textSecondary)),
          const SizedBox(height: 2),
          Text(text,
              key: const Key('myWorksNext'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: empty ? crm.textSecondary : crm.textPrimary)),
        ]),
      ),
    ]);
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final String? tooltip;
  const _Stat({super.key, required this.label, required this.value, required this.color, this.tooltip});

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final body = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: crm.textSecondary)),
      const SizedBox(height: 2),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(value, maxLines: 1, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: color)),
      ),
    ]);
    return tooltip == null ? body : Tooltip(message: tooltip!, child: body);
  }
}

// ── the day headings ──────────────────────────────────────────────────────────

class MyWorksDayHeader extends StatelessWidget {
  final String day;
  final String today;
  final int count;

  const MyWorksDayHeader({super.key, required this.day, required this.today, required this.count});

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final (title, sub) = dayHeading(day, today);
    final n = daysBetween(today, day);
    final accent = n == 0 ? const Color(0xFFEA580C) : n == 1 ? const Color(0xFF2563EB) : crm.textSecondary;
    final label = Row(mainAxisSize: MainAxisSize.min, children: [
      Flexible(
        child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, letterSpacing: 0.5, color: n == 0 || n == 1 ? accent : crm.textPrimary)),
      ),
      if (sub.isNotEmpty) ...[
        const SizedBox(width: 8),
        Text(sub, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: crm.textSecondary)),
      ],
    ]);
    return Padding(
      key: Key('myWorksDay_$day'),
      padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
      child: LayoutBuilder(builder: (context, c) {
        // a phone gives the whole row to the day's name; a wide screen draws a rule between it and the count
        final roomy = c.maxWidth >= 520;
        return Row(children: [
          Container(width: 4, height: 16, decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 8),
          if (roomy) ...[label, const SizedBox(width: 8), Expanded(child: Container(height: 1, color: crm.border))] else Expanded(child: label),
          const SizedBox(width: 8),
          Text('$count ${count == 1 ? 'work' : 'works'}', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: crm.textSecondary)),
        ]);
      }),
    );
  }
}

// ── the list ─────────────────────────────────────────────────────────────────

/// Builds one work row. [isNext]: the first work of the Upcoming list not yet started.
typedef MyWorkRowBuilder = Widget Function(BuildContext context, MyWorkRow row, {required bool isNext});

/// The figures, then the works grouped under their day in the order the server gave, then "Show more".
class MyWorksAgenda extends StatelessWidget {
  final MyWorksPage page;
  final bool completed;
  final MyWorkRowBuilder rowBuilder;
  final VoidCallback? onShowMore;
  final bool loadingMore;
  final String emptyTitle;
  final String emptyMessage;

  /// Above the figures (the month chip on a phone's Completed tab, …).
  final Widget? header;

  /// Pull down to reload.
  final Future<void> Function()? onRefresh;

  const MyWorksAgenda({
    super.key,
    required this.page,
    required this.rowBuilder,
    this.completed = false,
    this.onShowMore,
    this.loadingMore = false,
    this.emptyTitle = 'No works coming up',
    this.emptyMessage = 'Works assigned to you will show here, soonest first.',
    this.header,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final today = page.today.isNotEmpty ? page.today : dayKeyOf(DateTime.now());
    final groups = <String, List<MyWorkRow>>{};
    for (final r in page.items) {
      groups.putIfAbsent(r.day, () => []).add(r);
    }
    final next = completed ? null : nextNotStarted(page.items, today, myWorksClock());
    final firstKey = next?.key ?? '';
    final left = page.totalItems - page.items.length;

    final children = <Widget>[
      if (page.items.isEmpty)
        Padding(
          key: const Key('myWorksEmpty'),
          padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 24),
          child: Column(children: [
            Icon(completed ? Icons.task_alt_rounded : Icons.event_available_rounded, size: 44, color: crm.textSecondary.withValues(alpha: 0.5)),
            const SizedBox(height: 12),
            Text(emptyTitle, textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: crm.textPrimary)),
            const SizedBox(height: 6),
            Text(emptyMessage, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: crm.textSecondary)),
          ]),
        ),
      for (final e in groups.entries) ...[
        MyWorksDayHeader(day: e.key, today: today, count: e.value.length),
        for (final r in e.value) KeyedSubtree(key: ValueKey('myWork_${r.key}'), child: rowBuilder(context, r, isNext: !completed && r.key == firstKey)),
      ],
      if (left > 0)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Center(
            child: OutlinedButton.icon(
              key: const Key('myWorksShowMore'),
              onPressed: loadingMore ? null : onShowMore,
              icon: loadingMore
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.expand_more_rounded),
              label: Text(loadingMore ? 'Loading…' : 'Show more ($left more)'),
            ),
          ),
        ),
    ];

    final list = ListView(
      key: const Key('myWorksList'),
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 28),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: kMyWorksMaxWidth),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
        ),
      ],
    );
    return Column(children: [
      ?header,
      MyWorksSummaryStrip(summary: page.summary, today: today, completed: completed, next: next, anyToday: page.items.any((r) => r.day == today)),
      Expanded(
        child: onRefresh == null ? list : RefreshIndicator(onRefresh: onRefresh!, child: list),
      ),
    ]);
  }
}
