import 'package:flutter/material.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/bookings/data/assignment_rules.dart';
import 'package:nizan_crm/features/bookings/data/bride_calendar.dart';
import 'package:nizan_crm/features/bookings/data/shoot_link.dart';

// ── Shoots, approved leave and each work's team on the Calendar Scheduler (the CRM report's "Other points" 2 and 5) ──────────────
// Works and trials keep their own colours; a marketing shoot is amber (a camera), approved leave is slate (a crossed-out day). Each can
// be switched off from the colour key. The screen loads them for the dates on show ([calendarMarksProvider]) and hands them to each
// view, which asks for its day's ([CalendarMarksOnDay]).
// A Marketing shoot is on the calendar once, as its SHOOT (user 2026-12-18): its makeup booking is not a work of its own here — the
// shoot carries its makeup time, packages and artists, says when it still needs artists (the "Not assigned" filter finds it) and opens
// the booking for the Artist Head / CRM team (and the shoot for Marketing).

/// Marketing shoots.
const kShootColor = Color(0xFFB0741C);

/// Approved leave.
const kLeaveColor = Color(0xFF5E6A7D);

const kShootIcon = Icons.videocam_outlined;
const kLeaveIcon = Icons.event_busy_outlined;

/// The calendar's extra types, each switched on or off from the colour key.
enum CalendarLayer { shoots, leave }

/// Shoots and leave are on until switched off — kept while the app is open.
final calendarLayersProvider = StateProvider<Set<CalendarLayer>>((ref) => {CalendarLayer.shoots, CalendarLayer.leave});

/// Does [ids] pass the calendar's staff filter (all · unassigned · associates · one person)?
bool _passes(Iterable<String> ids, String filter, Set<String> associateIds) {
  final list = ids.where((i) => i.isNotEmpty).toList();
  if (filter == 'all') return true;
  if (filter == 'unassigned') return false; // a shoot or a leave is always someone's
  if (filter == kAssociatesFilter) return list.any(associateIds.contains);
  return list.contains(filter);
}

/// [marks] as the calendar shows them: the layers switched on, through the staff filter.
CalendarMarks filterCalendarMarks(
  CalendarMarks marks, {
  required Set<CalendarLayer> layers,
  required String staffFilter,
  required Set<String> associateIds,
}) => CalendarMarks(
  shoots: layers.contains(CalendarLayer.shoots)
      ? marks.shoots
            .where(
              (s) =>
                  // a Marketing shoot whose makeup still needs artists is "not assigned"
                  (staffFilter == 'unassigned' && (s.makeup?.needsArtists ?? false)) ||
                  _passes(s.crew.map((c) => c.employeeId), staffFilter, associateIds),
            )
            .toList()
      : const [],
  leave: layers.contains(CalendarLayer.leave)
      ? marks.leave.where((l) => _passes([l.employeeId], staffFilter, associateIds)).toList()
      : const [],
  teams: marks.teams,
  seesWhy: marks.seesWhy,
);

// ── one day's marks ──────────────────────────────────────────────────────────────────────────────────────────────────────────────

extension CalendarMarksOnDay on CalendarMarks {
  List<CalendarShoot> shootsOn(DateTime day) =>
      shoots.where((s) => sameDay(s.date, day)).toList()..sort((a, b) => a.time.compareTo(b.time));

  List<CalendarLeave> leaveOn(DateTime day) => leave.where((l) => l.covers(day)).toList()..sort((a, b) => a.name.compareTo(b.name));

  /// The day has a shoot or someone on leave (so the day opens even with no works).
  bool hasOn(DateTime day) => shootsOn(day).isNotEmpty || leaveOn(day).isNotEmpty;

  /// The work's team (trial artist, makeup, hair, draping), when known.
  BrideTeam? teamOf(String bookingId) {
    final t = teams[bookingId];
    return t == null || t.isEmpty ? null : t;
  }
}

/// Month / Week cell pills: leave first (who is away that day), then shoots.
List<Widget> calendarMarkPills(CalendarMarks marks, DateTime day) => [
  for (final l in marks.leaveOn(day)) LeaveCalendarPill(leave: l, day: day),
  for (final s in marks.shootsOn(day)) ShootCalendarPill(shoot: s),
];

/// The phone month view's dots for the day.
List<Color> calendarMarkDots(CalendarMarks marks, DateTime day) => [
  if (marks.shootsOn(day).isNotEmpty) kShootColor,
  if (marks.leaveOn(day).isNotEmpty) kLeaveColor,
];

// ── pills (Month and Week views) ─────────────────────────────────────────────────────────────────────────────────────────────────────

class _Pill extends StatelessWidget {
  const _Pill({super.key, required this.color, required this.icon, required this.label, required this.tooltip, required this.onTap});

  final Color color;
  final IconData icon;
  final String label;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
        child: Row(
          children: [
            Icon(icon, size: 12, color: Colors.white),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class ShootCalendarPill extends StatelessWidget {
  const ShootCalendarPill({super.key, required this.shoot});

  final CalendarShoot shoot;

  @override
  Widget build(BuildContext context) => _Pill(
    key: ValueKey('cal_shoot_${shoot.id}'),
    color: kShootColor,
    icon: kShootIcon,
    label: 'SHOOT • ${shoot.title.toUpperCase()}',
    tooltip: _shootLines(shoot).join('\n'),
    onTap: () => showShootDetails(context, shoot),
  );
}

class LeaveCalendarPill extends StatelessWidget {
  const LeaveCalendarPill({super.key, required this.leave, required this.day});

  final CalendarLeave leave;
  final DateTime day;

  @override
  Widget build(BuildContext context) => _Pill(
    key: ValueKey('cal_leave_${leave.id}_${dayKey(day)}'),
    color: kLeaveColor,
    icon: kLeaveIcon,
    label: 'LEAVE • ${leave.name.toUpperCase()}${leave.halfDay.isEmpty ? '' : ' • ½'}',
    tooltip: _leaveLines(leave).join('\n'),
    onTap: () => showLeaveDetails(context, leave),
  );
}

// ── cards (Day views and the phone list) ─────────────────────────────────────────────────────────────────────────────────────────────

/// A day's leave and shoots as cards, above its works; nothing when the day has none.
class CalendarDayMarks extends StatelessWidget {
  const CalendarDayMarks({super.key, required this.marks, required this.day, this.padding = EdgeInsets.zero, this.dense = false});

  final CalendarMarks marks;
  final DateTime day;
  final EdgeInsets padding;

  /// The narrow Day-view columns: smaller cards.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final leave = marks.leaveOn(day);
    final shoots = marks.shootsOn(day);
    if (leave.isEmpty && shoots.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final l in leave)
            _MarkCard(
              key: ValueKey('cal_leave_card_${l.id}'),
              color: kLeaveColor,
              icon: kLeaveIcon,
              tag: 'LEAVE',
              title: l.name,
              lines: [l.dayPart, if (l.leaveType.isNotEmpty) l.leaveType],
              dense: dense,
              onTap: () => showLeaveDetails(context, l),
            ),
          for (final s in shoots)
            _MarkCard(
              key: ValueKey('cal_shoot_card_${s.id}'),
              color: kShootColor,
              icon: kShootIcon,
              tag: 'SHOOT',
              title: s.title,
              lines: [
                [s.time, s.shootType].where((x) => x.isNotEmpty).join(' · '),
                if (s.makeup != null) s.makeup!.needsArtists ? '${s.makeup!.line} · needs artists' : s.makeup!.line,
                if (s.crewNames.isNotEmpty) s.crewNames,
              ],
              dense: dense,
              onTap: () => showShootDetails(context, s),
            ),
        ],
      ),
    );
  }
}

class _MarkCard extends StatelessWidget {
  const _MarkCard({
    super.key,
    required this.color,
    required this.icon,
    required this.tag,
    required this.title,
    required this.lines,
    required this.dense,
    required this.onTap,
  });

  final Color color;
  final IconData icon;
  final String tag;
  final String title;
  final List<String> lines;
  final bool dense;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final sub = lines.where((l) => l.trim().isNotEmpty).toList();
    return Padding(
      padding: EdgeInsets.only(bottom: dense ? 6 : 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(dense ? 8 : 16),
          child: Container(
            padding: EdgeInsets.all(dense ? 8 : 14),
            decoration: BoxDecoration(
              color: dense ? color.withValues(alpha: 0.1) : crm.surface,
              borderRadius: BorderRadius.circular(dense ? 8 : 16),
              border: Border.all(color: color.withValues(alpha: 0.4)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: dense ? 14 : 18, color: color),
                SizedBox(width: dense ? 6 : 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: dense ? 12.5 : 15, color: crm.textPrimary),
                      ),
                      for (final l in sub)
                        Text(
                          l,
                          maxLines: dense ? 1 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: crm.textSecondary, fontSize: dense ? 10.5 : 12),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(6)),
                  child: Text(
                    tag,
                    style: TextStyle(color: color, fontSize: 9.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── the work's team ─────────────────────────────────────────────────────────────────────────────────────────────────────────────────

/// "Trial Asha · Makeup Riya · Hair Sana (outsource)" under a work, when the calendar knows its team.
class BrideTeamLine extends StatelessWidget {
  const BrideTeamLine({
    super.key,
    required this.team,
    required this.bookingId,
    this.color,
    this.fontSize = 11.5,
    this.maxLines = 2,
    this.top = 4,
  });

  /// null: the calendar does not know it yet — nothing is shown.
  final BrideTeam? team;
  final String bookingId;
  final Color? color;
  final double fontSize;
  final int maxLines;
  final double top;

  @override
  Widget build(BuildContext context) {
    final team = this.team;
    if (team == null || team.isEmpty) return const SizedBox.shrink();
    final c = color ?? context.crmColors.textSecondary;
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(Icons.groups_2_outlined, size: fontSize + 2, color: c),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              team.line,
              key: ValueKey('cal_team_$bookingId'),
              maxLines: maxLines,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c, fontSize: fontSize, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

// ── details ─────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String shortDay(DateTime d) => '${d.day} ${_months[d.month - 1]}';
String longDay(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

String _statusWord(String s) => s.isEmpty ? '' : (s[0].toUpperCase() + s.substring(1)).replaceAll('_', ' ');

List<String> _shootLines(CalendarShoot s) => [
  'Shoot · ${s.title}',
  [shortDay(s.date), if (s.time.isNotEmpty) s.time].join(' · '),
  if (s.shootType.isNotEmpty || s.place.isNotEmpty) [s.shootType, s.place].where((x) => x.isNotEmpty).join(' · '),
  if (s.makeup != null) s.makeup!.needsArtists ? '${s.makeup!.line} — needs artists' : s.makeup!.line,
  if (s.crewNames.isNotEmpty) 'Crew: ${s.crewNames}',
];

List<String> _leaveLines(CalendarLeave l) => [
  'On leave · ${l.name}',
  sameDay(l.from, l.to) ? '${shortDay(l.from)} · ${l.dayPart}' : '${shortDay(l.from)} – ${shortDay(l.to)}',
  if (l.leaveType.isNotEmpty) l.leaveType,
];

Future<void> _details(
  BuildContext context, {
  required Color color,
  required IconData icon,
  required String title,
  required List<(String, String)> rows,
  List<({String key, String label, String route})> links = const [],
}) => showDialog<void>(
  context: context,
  builder: (ctx) {
    final crm = ctx.crmColors;
    return AlertDialog(
      titlePadding: EdgeInsets.zero,
      title: Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 17),
              ),
            ),
          ],
        ),
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (k, v) in rows.where((r) => r.$2.trim().isNotEmpty))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 90,
                      child: Text(k, style: TextStyle(color: crm.textSecondary, fontSize: 12.5)),
                    ),
                    Expanded(
                      child: Text(
                        v,
                        style: TextStyle(color: crm.textPrimary, fontSize: 13.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [
        for (final l in links)
          TextButton(
            key: Key(l.key),
            onPressed: () {
              Navigator.of(ctx).pop();
              context.push(l.route);
            },
            child: Text(l.label),
          ),
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Close')),
      ],
    );
  },
);

Future<void> showShootDetails(BuildContext context, CalendarShoot s) {
  final access = ProviderScope.containerOf(context, listen: false).read(effectiveAccessProvider);
  final m = s.makeup;
  return _details(
    context,
    color: kShootColor,
    icon: kShootIcon,
    title: s.title.isEmpty ? 'Shoot' : s.title,
    rows: [
      ('Day', longDay(s.date)),
      ('Time', s.time),
      ('Type', s.shootType),
      ('Place', s.place),
      ('Status', _statusWord(s.status)),
      if (m != null) ('Makeup', [m.line.replaceFirst('Makeup', '').trim(), if (m.needsArtists) 'needs artists'].where((x) => x.isNotEmpty).join(' — ')),
      if (m != null && m.bookingNumber.isNotEmpty) ('Booking', m.bookingNumber),
      ('Crew', s.crew.map((c) => c.role.isEmpty ? c.name : '${c.name} (${c.role})').join(', ')),
    ],
    links: [
      // the Artist Head / CRM team give its makeup artists on the booking; Marketing runs the shoot
      if (m != null && (access.canAllocateArtists || access.canSeeBookings))
        (key: 'cal_shoot_open_makeup', label: m.needsArtists ? 'Assign artists' : 'Open makeup booking', route: '/booking/manage/${m.bookingId}'),
      if (access.canSeeCreativeWork) (key: 'cal_shoot_open_plan', label: 'Open shoot', route: shootPlanLink(s.id)),
    ],
  );
}

Future<void> showLeaveDetails(BuildContext context, CalendarLeave l) => _details(
  context,
  color: kLeaveColor,
  icon: kLeaveIcon,
  title: '${l.name} — on leave',
  rows: [
    ('Days', sameDay(l.from, l.to) ? longDay(l.from) : '${longDay(l.from)} – ${longDay(l.to)}'),
    ('Part', l.dayPart),
    ('Role', _statusWord(l.role)),
    ('Type', l.leaveType),
    ('Reason', l.reason),
  ],
);

// ── the colour key's toggles ─────────────────────────────────────────────────────────────────────────────────────────────────────────

/// "Shoot" and "Leave" in the colour key: tap to show or hide them. [hidden]: a place filter hides them (they have no place).
class CalendarLayerToggles extends ConsumerWidget {
  const CalendarLayerToggles({super.key, this.hidden = false});

  final bool hidden;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final layers = ref.watch(calendarLayersProvider);
    Widget toggle(CalendarLayer layer, IconData icon, Color color, String text) {
      final on = layers.contains(layer);
      return Tooltip(
        message: hidden
            ? '$text has no place, so a place filter hides it'
            : (on ? 'Hide $text on the calendar' : 'Show $text on the calendar'),
        child: InkWell(
          key: Key('cal_layer_${layer.name}'),
          borderRadius: BorderRadius.circular(6),
          onTap: () {
            final next = {...layers};
            on ? next.remove(layer) : next.add(layer);
            ref.read(calendarLayersProvider.notifier).state = next;
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 18,
                  height: 18,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: on ? color : Colors.transparent,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: color, width: 1.4),
                  ),
                  child: Icon(on ? icon : Icons.close, size: 12, color: on ? Colors.white : color),
                ),
                const SizedBox(width: 6),
                Text(
                  hidden && on ? '$text (hidden by the place filter)' : text,
                  style: TextStyle(
                    fontSize: 12,
                    color: on ? crm.textSecondary : crm.textSecondary.withValues(alpha: 0.6),
                    fontWeight: FontWeight.w600,
                    decoration: on ? null : TextDecoration.lineThrough,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Wrap(
      spacing: 16,
      runSpacing: 6,
      children: [
        toggle(CalendarLayer.shoots, kShootIcon, kShootColor, 'Shoot'),
        toggle(CalendarLayer.leave, kLeaveIcon, kLeaveColor, 'Leave'),
      ],
    );
  }
}

// ── export ──────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────

typedef CalendarExportChoice = ({List<String> types, DateTime from, DateTime to, String format});

/// "Export the calendar": which types (or all), which dates (at most two months), PDF or Excel. [who] = the staff filter in words.
Future<CalendarExportChoice?> showCalendarExportDialog(
  BuildContext context, {
  required DateTime from,
  required DateTime to,
  required String who,
  List<String> types = kCalendarTypes,
}) => showDialog<CalendarExportChoice>(
  context: context,
  builder: (_) => _ExportDialog(from: from, to: to, who: who, types: types),
);

class _ExportDialog extends StatefulWidget {
  const _ExportDialog({required this.from, required this.to, required this.who, required this.types});

  final DateTime from;
  final DateTime to;
  final String who;
  final List<String> types;

  @override
  State<_ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends State<_ExportDialog> {
  late DateTime _from = widget.from;
  late DateTime _to = widget.to;
  late final Set<String> _types = {...widget.types};
  String _format = 'pdf';

  static const _colors = {'works': Color(0xFF601A29), 'trials': Color(0xFF13878F), 'shoots': kShootColor, 'leave': kLeaveColor};

  bool get _tooLong => _to.difference(_from).inDays > 62;

  Future<void> _pickDates() async {
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(DateTime.now().year + 2, 12, 31),
      initialDateRange: DateTimeRange(start: _from, end: _to),
      helpText: 'Dates to export (up to two months)',
    );
    if (r == null) return;
    setState(() {
      _from = r.start;
      _to = r.end;
    });
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final all = _types.length == kCalendarTypes.length;
    return AlertDialog(
      key: const Key('cal_export_dialog'),
      title: const Text('Export the calendar'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'What',
                style: TextStyle(color: crm.textSecondary, fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilterChip(
                    key: const Key('cal_export_all'),
                    label: const Text('All'),
                    selected: all,
                    onSelected: (_) => setState(() => all ? _types.clear() : _types.addAll(kCalendarTypes)),
                  ),
                  for (final t in kCalendarTypes)
                    FilterChip(
                      key: Key('cal_export_$t'),
                      avatar: CircleAvatar(backgroundColor: _colors[t], radius: 6),
                      label: Text(kCalendarTypeLabels[t]!),
                      selected: _types.contains(t),
                      onSelected: (v) => setState(() => v ? _types.add(t) : _types.remove(t)),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Dates',
                style: TextStyle(color: crm.textSecondary, fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                key: const Key('cal_export_dates'),
                onPressed: _pickDates,
                icon: const Icon(Icons.date_range_outlined, size: 18),
                label: Text('${longDay(_from)} – ${longDay(_to)}'),
              ),
              if (_tooLong)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('Pick at most two months at a time.', style: TextStyle(color: crm.destructive, fontSize: 12)),
                ),
              const SizedBox(height: 16),
              Text(
                'For',
                style: TextStyle(color: crm.textSecondary, fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text('${widget.who} (the calendar\'s staff filter)', style: TextStyle(color: crm.textPrimary, fontSize: 13)),
              const SizedBox(height: 16),
              SegmentedButton<String>(
                key: const Key('cal_export_format'),
                segments: const [
                  ButtonSegment(value: 'pdf', label: Text('PDF'), icon: Icon(Icons.picture_as_pdf_outlined, size: 18)),
                  ButtonSegment(value: 'xlsx', label: Text('Excel'), icon: Icon(Icons.grid_on_outlined, size: 18)),
                ],
                selected: {_format},
                onSelectionChanged: (s) => setState(() => _format = s.first),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton.icon(
          key: const Key('cal_export_go'),
          onPressed: _types.isEmpty || _tooLong
              ? null
              : () => Navigator.of(
                  context,
                ).pop((types: kCalendarTypes.where(_types.contains).toList(), from: _from, to: _to, format: _format)),
          icon: const Icon(Icons.download_outlined, size: 18),
          label: const Text('Export'),
        ),
      ],
    );
  }
}
