// Audit row 49: on phones the calendar card scrolls as one (#10), and the Week view's day list was a shrink-wrapped
// ListView inside it — every work of the day built at once, a full card each (a busy wedding day for the admin: dozens).
// It is now a sliver of the card's CustomScrollView: cards are built as they scroll in. The month grid (≤ 42 cells) and
// the Day view (one small chip per artist) stay as they were. Desktop: the "calendar" golden is unchanged.
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/features/bookings/presentation/screens/calendar_screen.dart';

import '../layout_overflow/fixtures.dart' show booking, fakeApi;
import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart' show session;

const _works = 30;

// Slim works: dio decodes a response over ~50 KB on a background isolate, which a widget test's clock never finishes, so
// the long texts the day card doesn't show are left out and each has one artist (a full fixture work is ~2.6 KB).
Map<String, dynamic> _work(int i) {
  final w = booking(i);
  w['assignedStaff'] = (w['assignedStaff'] as List).take(1).toList();
  for (final k in const ['addons', 'culture', 'createdByName', 'mapUrl', 'secondaryContact', 'email', 'region']) {
    w.remove(k);
  }
  for (final item in (w['bookingItems'] as List).cast<Map<String, dynamic>>()) {
    for (final k in const ['outfitDetails', 'staffInstructions', 'addons', 'mapUrl']) {
      item.remove(k);
    }
    item['assignedStaff'] = (item['assignedStaff'] as List).take(1).toList();
  }
  return w;
}

final _day = [for (var i = 0; i < _works; i++) _work(i)];

Object? _api(RequestOptions r) => r.path == '/bookings' ? _day : fakeApi(r);

Future<void> _steps(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

// a day card's time line: "10:00 AM – 12:00 PM"
final _timeLine = find.byWidgetPredicate(
  (w) => w is Text && RegExp(r'\d:\d\d\s?[AP]M – \d').hasMatch(w.data ?? ''),
);

void main() {
  setUpAll(loadRealFonts);

  test('the day fits one test response (under 50 KB)', () => expect(jsonEncode(_day).length, lessThan(50000)));

  for (final config in const [phone360, phone360Large]) {
    testWidgets('${config.label}: Week view — a day of $_works works is built as it scrolls in, all reachable', (t) async {
      late int builtAtTop, builtAtEnd;
      late bool lazy;
      final run = await pumpPhoneScreen(
        t,
        PhoneScreen(
          name: 'calendar',
          file: 'lib/features/bookings/presentation/screens/calendar_screen.dart',
          route: '/calendar',
          session: session('admin'),
          api: _api,
          build: (_) => const CalendarScreen(),
        ),
        config,
        inspect: (t) async {
          await t.tap(find.text('Week').first);
          await _steps(t);
          lazy = find
              .descendant(of: find.byType(CalendarScreen), matching: find.byType(CustomScrollView))
              .evaluate()
              .isNotEmpty;
          builtAtTop = _timeLine.evaluate().length;
          final card = t.state<ScrollableState>(
            find.descendant(of: find.byType(CalendarScreen), matching: find.byType(Scrollable)).first,
          );
          for (var i = 0; i < 80 && card.position.pixels < card.position.maxScrollExtent; i++) {
            card.position.jumpTo((card.position.pixels + 400).clamp(0, card.position.maxScrollExtent));
            await t.pump(const Duration(milliseconds: 50));
          }
          await _steps(t, 3);
          builtAtEnd = _timeLine.evaluate().length;
        },
      );
      expect(run.summaries, isEmpty);
      expect(lazy, isTrue, reason: 'the card is a CustomScrollView on phones');
      expect(builtAtTop, inInclusiveRange(1, _works ~/ 2), reason: 'only the works on screen (and a little more) are built');
      expect(builtAtEnd, greaterThan(0), reason: 'the last works are reached');
    });
  }
}
