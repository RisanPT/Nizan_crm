import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/core/utils/report_range.dart' show ReportRange, financialYearStart;
import 'package:nizan_crm/core/widgets/date_pickers.dart' show showMonthPicker;

// THE APP'S DATE-RANGE CALENDAR — a centred dialog instead of Flutter's stock range picker, which fills the whole
// window on a desktop and opens on the current month with every past month above it.
//
// Wide window: quick ranges on the left (This month … Last financial year) and two months side by side.
// Phone: the quick ranges as chips and one month. Tap the first day, then the last day (a single day is fine);
// a month's name jumps to any month. Returns whole days, both ends included, or null when closed.

/// A ready-made range offered beside the calendar.
enum RangeShortcut {
  thisMonth('This month'),
  lastMonth('Last month'),
  last7('Last 7 days'),
  last30('Last 30 days'),
  thisQuarter('This quarter'),
  lastQuarter('Last quarter'),
  thisFy('This financial year'),
  lastFy('Last financial year');

  const RangeShortcut(this.label);
  final String label;
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
int _monthIndex(DateTime d) => d.year * 12 + d.month - 1;
DateTime _monthAt(int index) => DateTime(index ~/ 12, index % 12 + 1);

/// The days [s] stands for as of [now] (quarters are Jan–Mar, Apr–Jun, Jul–Sep, Oct–Dec — the financial
/// year's quarters too; the financial year runs 1 April – 31 March).
DateTimeRange rangeForShortcut(RangeShortcut s, DateTime now) {
  final t = _day(now);
  final q = ((t.month - 1) ~/ 3) * 3 + 1; // first month of this quarter
  switch (s) {
    case RangeShortcut.thisMonth:
      return DateTimeRange(start: DateTime(t.year, t.month, 1), end: DateTime(t.year, t.month + 1, 0));
    case RangeShortcut.lastMonth:
      return DateTimeRange(start: DateTime(t.year, t.month - 1, 1), end: DateTime(t.year, t.month, 0));
    case RangeShortcut.last7:
      return DateTimeRange(start: DateTime(t.year, t.month, t.day - 6), end: t);
    case RangeShortcut.last30:
      return DateTimeRange(start: DateTime(t.year, t.month, t.day - 29), end: t);
    case RangeShortcut.thisQuarter:
      return DateTimeRange(start: DateTime(t.year, q, 1), end: DateTime(t.year, q + 3, 0));
    case RangeShortcut.lastQuarter:
      return DateTimeRange(start: DateTime(t.year, q - 3, 1), end: DateTime(t.year, q, 0));
    case RangeShortcut.thisFy:
      final f = financialYearStart(t);
      return DateTimeRange(start: f, end: DateTime(f.year + 1, 3, 31));
    case RangeShortcut.lastFy:
      final f = financialYearStart(t);
      return DateTimeRange(start: DateTime(f.year - 1, 4, 1), end: DateTime(f.year, 3, 31));
  }
}

/// Opens the range calendar. [initial] is shown chosen; days outside [firstDate]–[lastDate] cannot be picked
/// (a quick range is cut to them). [now] is "today" (for tests).
Future<DateTimeRange?> showRangeCalendar(
  BuildContext context, {
  DateTimeRange? initial,
  DateTime? firstDate,
  DateTime? lastDate,
  String? title,
  DateTime? now,
  List<RangeShortcut> shortcuts = RangeShortcut.values,
}) {
  return showDialog<DateTimeRange>(
    context: context,
    builder: (_) => RangeCalendarDialog(
      initial: initial,
      firstDate: firstDate ?? DateTime(2020),
      lastDate: lastDate ?? DateTime(2035, 12, 31),
      title: title,
      now: now,
      shortcuts: shortcuts,
    ),
  );
}

/// The colours the calendar uses — the app's own, or the Material scheme when a screen has no app theme (tests).
class _Palette {
  _Palette(BuildContext context) {
    final crm = Theme.of(context).extension<CrmTheme>();
    final cs = Theme.of(context).colorScheme;
    primary = crm?.primary ?? cs.primary;
    surface = crm?.surface ?? cs.surface;
    background = crm?.background ?? cs.surfaceContainerLowest;
    text = crm?.textPrimary ?? cs.onSurface;
    muted = crm?.textSecondary ?? cs.onSurfaceVariant;
    border = crm?.border ?? cs.outlineVariant;
  }
  late final Color primary, surface, background, text, muted, border;
}

class RangeCalendarDialog extends StatefulWidget {
  const RangeCalendarDialog({
    super.key,
    this.initial,
    required this.firstDate,
    required this.lastDate,
    this.title,
    this.now,
    this.shortcuts = RangeShortcut.values,
  });

  final DateTimeRange? initial;
  final DateTime firstDate;
  final DateTime lastDate;
  final String? title;
  final DateTime? now;
  final List<RangeShortcut> shortcuts;

  /// Windows at least this wide show two months side by side …
  static const double twoMonthsFrom = 720;

  /// … and from this wide the quick ranges stand in a list beside them (narrower: a row of chips above).
  static const double sideListFrom = 900;

  @override
  State<RangeCalendarDialog> createState() => _RangeCalendarDialogState();
}

class _RangeCalendarDialogState extends State<RangeCalendarDialog> {
  late final DateTime _today = _day(widget.now ?? DateTime.now());
  late final DateTime _first = _day(widget.firstDate);
  late final DateTime _last = _day(widget.lastDate);

  DateTime? _start;
  DateTime? _end;
  DateTime? _hover;

  /// The first month on screen (two are shown on a wide window).
  int? _view;

  @override
  void initState() {
    super.initState();
    final i = widget.initial;
    if (i != null) {
      final a = _clamp(_day(i.start)), b = _clamp(_day(i.end));
      _start = a.isAfter(b) ? b : a;
      _end = a.isAfter(b) ? a : b;
    }
  }

  DateTime _clamp(DateTime d) => d.isBefore(_first) ? _first : (d.isAfter(_last) ? _last : d);

  double _width(BuildContext context) => MediaQuery.sizeOf(context).width;

  int _months(BuildContext context) => _width(context) >= RangeCalendarDialog.twoMonthsFrom ? 2 : 1;

  /// Keeps every month on screen inside firstDate–lastDate.
  int _fit(int view, int count) {
    final lo = _monthIndex(_first), hi = _monthIndex(_last) - (count - 1);
    if (hi < lo) return lo;
    return view < lo ? lo : (view > hi ? hi : view);
  }

  /// Shows [d]'s month as the last month on screen.
  int _viewEndingAt(DateTime d, int count) => _fit(_monthIndex(d) - (count - 1), count);

  DateTimeRange? _clip(DateTimeRange r) {
    final a = r.start.isBefore(_first) ? _first : r.start;
    final b = r.end.isAfter(_last) ? _last : r.end;
    return a.isAfter(b) ? null : DateTimeRange(start: a, end: b);
  }

  void _tapDay(DateTime d, int count) {
    setState(() {
      final s = _start;
      if (s == null || _end != null) {
        _start = d;
        _end = null;
      } else if (d.isBefore(s)) {
        _start = d;
        _end = s;
      } else {
        _end = d;
      }
      _hover = null;
    });
  }

  void _useShortcut(DateTimeRange r, int count) {
    setState(() {
      _start = r.start;
      _end = r.end;
      _hover = null;
      _view = _viewEndingAt(r.end, count);
    });
  }

  Future<void> _jump(int panel, DateTime shown, int count) async {
    final picked = await showMonthPicker(context, initial: shown, minYear: _first.year, maxYear: _last.year);
    if (picked == null || !mounted) return;
    setState(() => _view = _fit(_monthIndex(picked) - panel, count));
  }

  void _apply() {
    final s = _start;
    if (s == null) return;
    Navigator.pop(context, DateTimeRange(start: s, end: _end ?? s));
  }

  String _summary() {
    final s = _start, e = _end;
    if (s == null) return 'Tap the first day';
    if (e == null) return '${DateFormat('d MMM yyyy').format(s)} — now tap the last day';
    final r = ReportRange(from: s, to: e);
    final n = r.days ?? 1;
    return '${r.label} · $n ${n == 1 ? 'day' : 'days'}';
  }

  @override
  Widget build(BuildContext context) {
    final p = _Palette(context);
    final count = _months(context);
    final wide = count == 2; // a desktop-sized window
    final sideList = _width(context) >= RangeCalendarDialog.sideListFrom;
    final view = _fit(_view ?? (_end != null ? _viewEndingAt(_end!, count) : _viewEndingAt(_clamp(_today), count)), count);
    _view = view;
    final canPrev = view > _monthIndex(_first);
    final canNext = view + count - 1 < _monthIndex(_last);

    final shortcuts = <(RangeShortcut, DateTimeRange)>[
      for (final s in widget.shortcuts)
        if (_clip(rangeForShortcut(s, _today)) case final r?) (s, r),
    ];
    bool isOn(DateTimeRange r) => _start == r.start && (_end ?? _start) == r.end && _end != null;

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 8, 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.title ?? 'Choose the dates',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.text)),
            const SizedBox(height: 3),
            Text(_summary(),
                key: const Key('rangeCalSummary'),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _end != null ? p.primary : p.muted)),
          ]),
        ),
        IconButton(
          key: const Key('rangeCalClose'),
          tooltip: 'Close',
          onPressed: () => Navigator.pop(context),
          icon: Icon(Icons.close_rounded, color: p.muted),
        ),
      ]),
    );

    Widget months(double cell) => Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(width: 20),
            _MonthView(
              key: Key('rangeCalMonth_$i'),
              month: _monthAt(view + i),
              cell: cell,
              palette: p,
              today: _today,
              first: _first,
              last: _last,
              start: _start,
              end: _end,
              hover: _hover,
              showPrev: i == 0,
              showNext: i == count - 1,
              canPrev: canPrev,
              canNext: canNext,
              onPrev: () => setState(() => _view = _fit(view - 1, count)),
              onNext: () => setState(() => _view = _fit(view + 1, count)),
              onTitle: () => _jump(i, _monthAt(view + i), count),
              onDay: (d) => _tapDay(d, count),
              onHover: (d) {
                if (_start != null && _end == null && d != _hover) setState(() => _hover = d);
              },
            ),
          ],
        ]);

    final footer = Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 16, 14),
      child: Row(children: [
        if (wide)
          Expanded(
            child: Text('Tap a month’s name to jump to any month.',
                style: TextStyle(fontSize: 12, color: p.muted)),
          )
        else
          const Spacer(),
        TextButton(key: const Key('rangeCalCancel'), onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        const SizedBox(width: 8),
        FilledButton(
          key: const Key('rangeCalApply'),
          style: FilledButton.styleFrom(backgroundColor: p.primary, foregroundColor: Colors.white),
          onPressed: _start == null ? null : _apply,
          child: const Text('Apply'),
        ),
      ]),
    );

    final Widget body;
    if (sideList) {
      body = Row(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        if (shortcuts.isNotEmpty)
          Container(
            width: 176,
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            decoration: BoxDecoration(border: Border(right: BorderSide(color: p.border))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (s, r) in shortcuts) _ShortcutTile(key: Key('rangeCalShortcut_${s.name}'), label: s.label, on: isOn(r), palette: p, onTap: () => _useShortcut(r, count)),
            ]),
          ),
        Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 4), child: months(40)),
      ]);
    } else {
      body = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (shortcuts.isNotEmpty)
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final (s, r) in shortcuts)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      key: Key('rangeCalShortcut_${s.name}'),
                      label: Text(s.label),
                      selected: isOn(r),
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      selectedColor: p.primary,
                      labelStyle: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: isOn(r) ? Colors.white : p.text),
                      onSelected: (_) => _useShortcut(r, count),
                    ),
                  ),
              ],
            ),
          ),
        LayoutBuilder(builder: (context, c) {
          final cell = ((c.maxWidth - 24 - 20 * (count - 1)) / (7 * count)).clamp(30.0, count == 2 ? 40.0 : 46.0);
          return Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 0), child: Center(child: months(cell)));
        }),
      ]);
    }

    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.enter): _apply},
      child: Focus(
        autofocus: true,
        child: Dialog(
          key: const Key('rangeCal'),
          backgroundColor: p.surface,
          surfaceTintColor: Colors.transparent,
          insetPadding: EdgeInsets.symmetric(horizontal: wide ? 40 : 12, vertical: 24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: sideList ? 820 : (wide ? 660 : 420)),
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                header,
                const SizedBox(height: 6),
                body,
                footer,
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  const _ShortcutTile({super.key, required this.label, required this.on, required this.palette, required this.onTap});
  final String label;
  final bool on;
  final _Palette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: on ? palette.primary.withValues(alpha: 0.10) : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Text(label,
                style: TextStyle(fontSize: 13, fontWeight: on ? FontWeight.w800 : FontWeight.w600, color: on ? palette.primary : palette.text)),
          ),
        ),
      ),
    );
  }
}

/// One month: ‹ December 2026 ▾ › · weekday letters · the days.
class _MonthView extends StatelessWidget {
  const _MonthView({
    super.key,
    required this.month,
    required this.cell,
    required this.palette,
    required this.today,
    required this.first,
    required this.last,
    required this.start,
    required this.end,
    required this.hover,
    required this.showPrev,
    required this.showNext,
    required this.canPrev,
    required this.canNext,
    required this.onPrev,
    required this.onNext,
    required this.onTitle,
    required this.onDay,
    required this.onHover,
  });

  final DateTime month;
  final double cell;
  final _Palette palette;
  final DateTime today, first, last;
  final DateTime? start, end, hover;
  final bool showPrev, showNext, canPrev, canNext;
  final VoidCallback onPrev, onNext, onTitle;
  final ValueChanged<DateTime> onDay;
  final ValueChanged<DateTime> onHover;

  static const _weekdays = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final width = cell * 7;
    final lead = DateTime(month.year, month.month, 1).weekday % 7; // Sunday first
    final days = DateTime(month.year, month.month + 1, 0).day;
    final rows = ((lead + days) / 7).ceil();

    // the range drawn: the one chosen, or (while picking the last day) the one the pointer would make
    DateTime? a = start, b = end;
    var preview = false;
    if (a != null && b == null && hover != null) {
      preview = true;
      b = hover!.isBefore(a) ? a : hover;
      a = hover!.isBefore(a) ? hover : a;
    }

    Widget arrow(IconData icon, String tip, String key, bool enabled, VoidCallback onTap) => SizedBox(
          width: 36,
          height: 36,
          child: IconButton(
            key: Key(key),
            tooltip: tip,
            padding: EdgeInsets.zero,
            iconSize: 20,
            onPressed: enabled ? onTap : null,
            icon: Icon(icon, color: enabled ? p.text : p.border),
          ),
        );

    return SizedBox(
      width: width,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          height: 40,
          child: Row(children: [
            showPrev ? arrow(Icons.chevron_left_rounded, 'Previous month', 'rangeCalPrev', canPrev, onPrev) : const SizedBox(width: 36),
            Expanded(
              child: Center(
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: onTitle,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Flexible(
                        child: Text(DateFormat('MMMM yyyy').format(month),
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.text)),
                      ),
                      Icon(Icons.arrow_drop_down_rounded, size: 20, color: p.muted),
                    ]),
                  ),
                ),
              ),
            ),
            showNext ? arrow(Icons.chevron_right_rounded, 'Next month', 'rangeCalNext', canNext, onNext) : const SizedBox(width: 36),
          ]),
        ),
        const SizedBox(height: 4),
        Row(children: [
          for (final w in _weekdays)
            SizedBox(
              width: cell,
              height: 24,
              child: Center(child: Text(w, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: p.muted))),
            ),
        ]),
        for (var r = 0; r < rows; r++)
          Row(children: [
            for (var c = 0; c < 7; c++)
              () {
                final n = r * 7 + c - lead + 1;
                if (n < 1 || n > days) return SizedBox(width: cell, height: cell);
                final d = DateTime(month.year, month.month, n);
                return _DayCell(
                  day: d,
                  size: cell,
                  palette: p,
                  enabled: !d.isBefore(first) && !d.isAfter(last),
                  isToday: d == today,
                  isStart: a != null && d == a,
                  isEnd: b != null && d == b,
                  inside: a != null && b != null && d.isAfter(a) && d.isBefore(b),
                  hasRange: a != null && b != null && a != b,
                  preview: preview,
                  onTap: onDay,
                  onHover: onHover,
                );
              }(),
          ]),
        // keep both months the same height
        for (var r = rows; r < 6; r++) SizedBox(height: cell),
      ]),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.size,
    required this.palette,
    required this.enabled,
    required this.isToday,
    required this.isStart,
    required this.isEnd,
    required this.inside,
    required this.hasRange,
    required this.preview,
    required this.onTap,
    required this.onHover,
  });

  final DateTime day;
  final double size;
  final _Palette palette;
  final bool enabled, isToday, isStart, isEnd, inside, hasRange, preview;
  final ValueChanged<DateTime> onTap;
  final ValueChanged<DateTime> onHover;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final end = isStart || isEnd;
    final band = p.primary.withValues(alpha: preview ? 0.07 : 0.12);
    final dot = size - 6;
    final iso = DateFormat('yyyy-MM-dd').format(day);

    Widget? bandPiece;
    if (inside) {
      bandPiece = Positioned.fill(top: 3, bottom: 3, child: ColoredBox(color: band));
    } else if (hasRange && isStart && !isEnd) {
      bandPiece = Positioned(left: size / 2, right: 0, top: 3, bottom: 3, child: ColoredBox(color: band));
    } else if (hasRange && isEnd && !isStart) {
      bandPiece = Positioned(left: 0, right: size / 2, top: 3, bottom: 3, child: ColoredBox(color: band));
    }

    final fill = end ? (preview && isEnd && !isStart ? p.primary.withValues(alpha: 0.55) : p.primary) : null;
    final label = Text(
      '${day.day}',
      style: TextStyle(
        fontSize: 13,
        fontWeight: end || isToday ? FontWeight.w800 : FontWeight.w500,
        color: !enabled ? p.muted.withValues(alpha: 0.4) : (end ? Colors.white : p.text),
      ),
    );

    return MouseRegion(
      onEnter: enabled ? (_) => onHover(day) : null,
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        key: Key('rangeCalDay_$iso'),
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? () => onTap(day) : null,
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(alignment: Alignment.center, children: [
            ?bandPiece,
            Container(
              width: dot,
              height: dot,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: fill,
                shape: BoxShape.circle,
                border: isToday && !end ? Border.all(color: p.primary, width: 1.4) : null,
              ),
              child: label,
            ),
          ]),
        ),
      ),
    );
  }
}
