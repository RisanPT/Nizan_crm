import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/core/widgets/date_pickers.dart';
import 'package:nizan_crm/core/widgets/range_calendar.dart';

// The app's date-range calendar: a centred dialog (not the stock full-window picker), quick ranges, two months on a
// wide window and one on a phone; first tap = first day, second tap = last day; whole days, both ends included.

final _now = DateTime(2026, 11, 17);

Finder _k(String key) => find.byKey(Key(key));
Finder _day(String iso) => _k('rangeCalDay_$iso');

String _summary(WidgetTester t) => t.widget<Text>(_k('rangeCalSummary')).data!;

/// Opens the calendar on a window of [size]; the answer lands in the returned list (null = closed).
Future<List<DateTimeRange?>> _open(
  WidgetTester t, {
  Size size = const Size(1280, 900),
  DateTimeRange? initial,
  DateTime? first,
  DateTime? last,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final answers = <DateTimeRange?>[];
  await t.pumpWidget(MaterialApp(
    theme: ThemeData(extensions: [AppTheme.crmThemeExtension]),
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: FilledButton(
            key: const Key('open'),
            onPressed: () async => answers.add(await showBrandedDateRangePicker(
              context,
              initialDateRange: initial,
              firstDate: first,
              lastDate: last,
              helpText: 'Show entries between',
              now: _now,
            )),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  ));
  await t.tap(_k('open'));
  await t.pumpAndSettle();
  return answers;
}

String _title(WidgetTester t, int i) => t
    .widgetList<Text>(find.descendant(of: _k('rangeCalMonth_$i'), matching: find.byType(Text)))
    .first
    .data!;

void main() {
  group('wide window', () {
    testWidgets('a centred dialog — not the full-window picker — with the quick ranges and two months ending this month', (t) async {
      await _open(t);
      expect(find.byType(DateRangePickerDialog), findsNothing);
      expect(_k('rangeCal'), findsOneWidget);
      final box = t.getRect(find.descendant(of: _k('rangeCal'), matching: find.byType(Material)).first);
      expect(box.width, lessThan(1280 - 60), reason: 'leaves the page around it');
      expect(box.height, lessThan(900 - 40));
      expect(find.text('Show entries between'), findsOneWidget);
      expect(_title(t, 0), 'October 2026');
      expect(_title(t, 1), 'November 2026');
      for (final s in RangeShortcut.values) {
        expect(_k('rangeCalShortcut_${s.name}'), findsOneWidget, reason: s.label);
      }
      expect(_summary(t), 'Tap the first day');
      expect(t.widget<FilledButton>(_k('rangeCalApply')).onPressed, isNull, reason: 'nothing picked yet');
      expect(t.takeException(), isNull);
    });

    testWidgets('first tap is the first day, second tap the last; Apply gives exactly those days', (t) async {
      final answers = await _open(t);
      await t.tap(_day('2026-11-05'));
      await t.pump();
      expect(_summary(t), '5 Nov 2026 — now tap the last day');
      await t.tap(_day('2026-11-12'));
      await t.pump();
      expect(_summary(t), '5 Nov – 12 Nov 2026 · 8 days');
      await t.tap(_k('rangeCalApply'));
      await t.pumpAndSettle();
      expect(answers.single, DateTimeRange(start: DateTime(2026, 11, 5), end: DateTime(2026, 11, 12)));
      expect(_k('rangeCal'), findsNothing);
    });

    testWidgets('a range can run across the two months; a last day before the first turns it round', (t) async {
      final answers = await _open(t);
      await t.tap(_day('2026-11-03'));
      await t.pump();
      await t.tap(_day('2026-10-20'));
      await t.pump();
      expect(_summary(t), '20 Oct – 3 Nov 2026 · 15 days');
      await t.tap(_k('rangeCalApply'));
      await t.pumpAndSettle();
      expect(answers.single, DateTimeRange(start: DateTime(2026, 10, 20), end: DateTime(2026, 11, 3)));
    });

    testWidgets('one tap and Apply is that one day; a third tap starts again', (t) async {
      final answers = await _open(t);
      await t.tap(_day('2026-11-05'));
      await t.tap(_day('2026-11-09'));
      await t.tap(_day('2026-11-14'));
      await t.pump();
      expect(_summary(t), '14 Nov 2026 — now tap the last day');
      await t.tap(_k('rangeCalApply'));
      await t.pumpAndSettle();
      expect(answers.single, DateTimeRange(start: DateTime(2026, 11, 14), end: DateTime(2026, 11, 14)));
    });

    testWidgets('quick ranges: the financial year runs April–March and the view moves to it', (t) async {
      final answers = await _open(t);
      await t.tap(_k('rangeCalShortcut_lastFy'));
      await t.pump();
      expect(_summary(t), '1 Apr 2025 – 31 Mar 2026 · 365 days');
      expect(_title(t, 1), 'March 2026', reason: 'the last month of the range is on screen');
      await t.tap(_k('rangeCalShortcut_thisQuarter'));
      await t.pump();
      expect(_summary(t), '1 Oct – 31 Dec 2026 · 92 days');
      await t.tap(_k('rangeCalShortcut_last7'));
      await t.pump();
      expect(_summary(t), '11 Nov – 17 Nov 2026 · 7 days');
      await t.tap(_k('rangeCalApply'));
      await t.pumpAndSettle();
      expect(answers.single, DateTimeRange(start: DateTime(2026, 11, 11), end: DateTime(2026, 11, 17)));
    });

    testWidgets('opens on the range it is given, which shows chosen', (t) async {
      final answers = await _open(t, initial: DateTimeRange(start: DateTime(2026, 6, 1), end: DateTime(2026, 6, 30)));
      expect(_title(t, 0), 'May 2026');
      expect(_title(t, 1), 'June 2026');
      expect(_summary(t), '1 Jun – 30 Jun 2026 · 30 days');
      await t.tap(_k('rangeCalApply'));
      await t.pumpAndSettle();
      expect(answers.single, DateTimeRange(start: DateTime(2026, 6, 1), end: DateTime(2026, 6, 30)));
    });

    testWidgets('Cancel, the close button and Escape change nothing', (t) async {
      final answers = await _open(t);
      await t.tap(_day('2026-11-05'));
      await t.tap(_k('rangeCalCancel'));
      await t.pumpAndSettle();
      await t.tap(_k('open'));
      await t.pumpAndSettle();
      await t.tap(_k('rangeCalClose'));
      await t.pumpAndSettle();
      expect(answers, [null, null]);
      expect(_k('rangeCal'), findsNothing);
    });

    testWidgets('days past the last allowed day cannot be picked; quick ranges stop at it; no next month past it', (t) async {
      final answers = await _open(t, last: DateTime(2026, 11, 18));
      expect(_title(t, 1), 'November 2026');
      expect(t.widget<IconButton>(_k('rangeCalNext')).onPressed, isNull);
      await t.tap(_day('2026-11-25'));
      await t.pump();
      expect(_summary(t), 'Tap the first day', reason: 'the 25th is after the last allowed day');
      await t.tap(_k('rangeCalShortcut_thisMonth'));
      await t.pump();
      expect(_summary(t), '1 Nov – 18 Nov 2026 · 18 days');
      expect(_k('rangeCalShortcut_thisQuarter'), findsOneWidget, reason: 'cut to the 18th too');
      await t.tap(_k('rangeCalApply'));
      await t.pumpAndSettle();
      expect(answers.single, DateTimeRange(start: DateTime(2026, 11, 1), end: DateTime(2026, 11, 18)));
    });

    testWidgets('the arrows step a month; a month\'s name jumps to any month', (t) async {
      await _open(t);
      await t.tap(_k('rangeCalPrev'));
      await t.pump();
      expect(_title(t, 0), 'September 2026');
      expect(_title(t, 1), 'October 2026');
      await t.tap(_k('rangeCalNext'));
      await t.pump();
      expect(_title(t, 1), 'November 2026');
      await t.tap(find.text('October 2026'));
      await t.pumpAndSettle();
      expect(find.text('Jump to month'), findsOneWidget);
      await t.tap(find.byIcon(Icons.chevron_left)); // 2025
      await t.pump();
      await t.tap(_k('monthPick_4'));
      await t.pumpAndSettle();
      expect(_title(t, 0), 'April 2025', reason: 'the left month became the one picked');
      expect(_title(t, 1), 'May 2025');
      expect(_day('2025-04-01'), findsOneWidget);
    });

    testWidgets('no month before the first allowed one', (t) async {
      await _open(t, first: DateTime(2026, 10, 1));
      expect(_title(t, 0), 'October 2026');
      expect(t.widget<IconButton>(_k('rangeCalPrev')).onPressed, isNull);
    });
  });

  group('mid-size window (800 × 600, a small laptop or tablet)', () {
    testWidgets('two months with the quick ranges as chips above; fits, no overflow', (t) async {
      final answers = await _open(t, size: const Size(800, 600));
      expect(t.takeException(), isNull);
      expect(_title(t, 0), 'October 2026');
      expect(_title(t, 1), 'November 2026');
      expect(find.byType(ChoiceChip), findsWidgets);
      final dialog = t.getRect(find.descendant(of: _k('rangeCal'), matching: find.byType(Material)).first);
      expect(dialog.bottom, lessThanOrEqualTo(600));
      expect(t.getRect(_k('rangeCalApply')).bottom, lessThanOrEqualTo(600), reason: 'Apply is on screen without scrolling');
      await t.tap(_day('2026-10-30'));
      await t.tap(_day('2026-11-02'));
      await t.pump();
      await t.tap(_k('rangeCalApply'));
      await t.pumpAndSettle();
      expect(answers.single, DateTimeRange(start: DateTime(2026, 10, 30), end: DateTime(2026, 11, 2)));
    });
  });

  group('phone', () {
    testWidgets('one month and the quick ranges as chips, inside the screen, no overflow', (t) async {
      final answers = await _open(t, size: const Size(390, 800));
      expect(t.takeException(), isNull);
      expect(_k('rangeCalMonth_0'), findsOneWidget);
      expect(_k('rangeCalMonth_1'), findsNothing);
      expect(_title(t, 0), 'November 2026');
      expect(find.byType(ChoiceChip), findsWidgets);
      final dialog = t.getRect(find.descendant(of: _k('rangeCal'), matching: find.byType(Material)).first);
      expect(dialog.left, greaterThanOrEqualTo(0));
      expect(dialog.right, lessThanOrEqualTo(390));
      expect(dialog.bottom, lessThanOrEqualTo(800));
      final cell = t.getSize(_day('2026-11-05'));
      expect(cell.width, greaterThanOrEqualTo(40), reason: 'big enough for a finger');
      await t.tap(_day('2026-11-02'));
      await t.tap(_day('2026-11-04'));
      await t.pump();
      await t.tap(_k('rangeCalApply'));
      await t.pumpAndSettle();
      expect(answers.single, DateTimeRange(start: DateTime(2026, 11, 2), end: DateTime(2026, 11, 4)));
    });

    testWidgets('a quick-range chip moves the month to the range\'s last month', (t) async {
      await _open(t, size: const Size(390, 800));
      await t.ensureVisible(_k('rangeCalShortcut_lastMonth'));
      await t.tap(_k('rangeCalShortcut_lastMonth'));
      await t.pump();
      expect(_title(t, 0), 'October 2026');
      expect(_summary(t), '1 Oct – 31 Oct 2026 · 31 days');
    });
  });

  group('quick ranges', () {
    test('quarters and financial years from any day', () {
      DateTimeRange r(RangeShortcut s, DateTime now) => rangeForShortcut(s, now);
      expect(r(RangeShortcut.thisQuarter, DateTime(2027, 2, 10)), DateTimeRange(start: DateTime(2027, 1, 1), end: DateTime(2027, 3, 31)));
      expect(r(RangeShortcut.lastQuarter, DateTime(2027, 2, 10)), DateTimeRange(start: DateTime(2026, 10, 1), end: DateTime(2026, 12, 31)));
      expect(r(RangeShortcut.thisFy, DateTime(2027, 2, 10)), DateTimeRange(start: DateTime(2026, 4, 1), end: DateTime(2027, 3, 31)));
      expect(r(RangeShortcut.thisFy, DateTime(2027, 4, 1)), DateTimeRange(start: DateTime(2027, 4, 1), end: DateTime(2028, 3, 31)));
      expect(r(RangeShortcut.lastFy, DateTime(2027, 3, 31)), DateTimeRange(start: DateTime(2025, 4, 1), end: DateTime(2026, 3, 31)));
      expect(r(RangeShortcut.lastMonth, DateTime(2027, 1, 15)), DateTimeRange(start: DateTime(2026, 12, 1), end: DateTime(2026, 12, 31)));
      expect(r(RangeShortcut.last30, DateTime(2026, 3, 1)), DateTimeRange(start: DateTime(2026, 1, 31), end: DateTime(2026, 3, 1)));
    });
  });
}
