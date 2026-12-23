// Phase 2, audit rows 9 and 10 — the calendar on a phone:
//  #9  the toolbar title ("September 28 – October 4, 2026", "December 2026") ran 60 px into the buttons: it is now short
//      ("Sep 28 – Oct 4", "Dec 2026") and shrinks to fit;
//  #10 the toolbar, KPIs and colour key were fixed and left the grid ~30% of the screen (scrolling the page did nothing): they
//      now scroll with the grid, which ends with room for the ＋ button.
//  S7  pull-to-refresh did nothing (the grid's scroll was a "small inner list", under 40% of the page): it now works.
// (Desktop: test/goldens "calendar" unchanged.)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/features/bookings/presentation/screens/calendar_screen.dart';

import '../layout_overflow/fixtures.dart';
import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

PhoneScreen _screen() => PhoneScreen(
  name: 'calendar',
  file: 'lib/features/bookings/presentation/screens/calendar_screen.dart',
  route: '/calendar',
  session: session('admin'),
  api: fakeApi,
  build: (_) => const CalendarScreen(),
);

Future<void> _steps(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large]) {
    testWidgets(
      '${config.label}: short title; the whole card scrolls; the grid ends clear of ＋',
      (t) async {
        late String title;
        late double todayTopBefore, todayTopAfter;
        late Rect fab, lastDay;
        final run = await pumpPhoneScreen(
          t,
          _screen(),
          config,
          inspect: (t) async {
            final month = RegExp(r'^[A-Z][a-z]{2} \d{4}$');
            title = t
                .widgetList<Text>(find.byType(Text))
                .map((w) => w.data ?? '')
                .firstWhere(month.hasMatch, orElse: () => '');
            final today = find.widgetWithText(OutlinedButton, 'Today');
            todayTopBefore = t.getRect(today).top;
            // the card scrolls as one: the toolbar goes up with the grid
            await t.drag(find.byType(Scrollable).first, const Offset(0, -2000));
            await _steps(t);
            todayTopAfter = t.getRect(today).top;
            fab = t.getRect(find.byType(FloatingActionButton));
            // the month grid's last row: the highest-numbered day on screen
            final days = find.byWidgetPredicate(
              (w) =>
                  w is Text &&
                  RegExp(r'^(2[89]|3[01])$').hasMatch(w.data ?? ''),
            );
            lastDay = days
                .evaluate()
                .map((e) => t.getRect(find.byWidget(e.widget)))
                .reduce((a, b) => a.bottom > b.bottom ? a : b);
          },
        );
        expect(run.summaries, isEmpty);
        expect(
          title,
          isNotEmpty,
          reason: 'a short month title like "Dec 2026"',
        );
        expect(
          todayTopAfter,
          lessThan(todayTopBefore - 50),
          reason: 'the toolbar scrolls away with the grid',
        );
        expect(
          lastDay.overlaps(fab),
          isFalse,
          reason: 'the last row is clear of ＋ at the end',
        );
      },
    );
  }

  testWidgets(
    'pulling the calendar down at the top shows the refresh spinner',
    (t) async {
      var spinner = false;
      final run = await pumpPhoneScreen(
        t,
        _screen(),
        phone360,
        inspect: (t) async {
          await t.fling(
            find.widgetWithText(OutlinedButton, 'Today'),
            const Offset(0, 300),
            1000,
          );
          await t.pump();
          for (var i = 0; i < 4 && !spinner; i++) {
            await t.pump(const Duration(milliseconds: 150));
            spinner = find
                .byType(RefreshProgressIndicator)
                .evaluate()
                .isNotEmpty;
          }
          await _steps(t, 30);
        },
      );
      expect(run.summaries, isEmpty);
      expect(spinner, isTrue);
    },
  );
}
