// The "Which work is the video of?" picker behind "Add raw + edited" on the artist's portfolio: search and dates (the user,
// 2026-12-16: "in this popup needed filter with custom range and search option").
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/submit_work_sheet.dart';

final _today = DateTime(2026, 12, 16);

PortfolioWork _w(String id, String client, String look, String place, List<String> days, {List<String> team = const []}) =>
    PortfolioWork.fromJson({
      'bookingId': id,
      'client': client,
      'services': [look],
      'place': place,
      'days': [
        for (final d in days) {'day': d},
      ],
      'team': [
        for (final (i, n) in team.indexed) {'id': 't$i', 'name': n, 'role': 'artist'},
      ],
    });

final _works = [
  _w('future', 'Fathima', 'Airbrush', 'Kochi', ['2026-12-20']), // her day has not come
  _w('gay', 'gayathri', 'Platinum', 'Kozhikode', ['2026-12-14']),
  _w('dhi', 'Dhishna R', 'Airbrush', 'Kozhikode', ['2026-12-02', '2026-12-01'], team: ['Sana K']),
  _w('kee', 'Keerthi', 'AB', 'kannur', ['2026-11-20']),
  _w('old', 'Anaswara G S', 'Airbrush', 'Thrissur', ['2026-09-01']),
];

List<String> _ids(List<PortfolioWork> ws) => [for (final w in ws) w.bookingId];

/// Opens the picker in a sheet the way the portfolio does; [got] gets what it closed with.
Future<void> _open(WidgetTester t, Size size, List<PortfolioWork?> got) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: Builder(
          builder: (c) => Center(
            child: ElevatedButton(
              key: const Key('open'),
              onPressed: () async => got.add(
                await showModalBottomSheet<PortfolioWork>(
                  context: c,
                  isScrollControlled: true,
                  showDragHandle: true,
                  builder: (s) => SizedBox(
                    height: MediaQuery.sizeOf(s).height * 0.85,
                    child: WorkPicker(works: _works, today: _today),
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.byKey(const Key('open')));
  await t.pumpAndSettle();
}

String _count(WidgetTester t) => t.widget<Text>(find.byKey(const Key('submit_pick_count'))).data!;

void main() {
  group('the rules', () {
    test('the dates: last 60 days, this month, last month, all, her own', () {
      expect(workPickBounds(WorkPickSpan.recent, _today), (from: '2026-10-17', to: '2026-12-16'));
      expect(workPickBounds(WorkPickSpan.thisMonth, _today), (from: '2026-12-01', to: '2026-12-16'));
      expect(workPickBounds(WorkPickSpan.lastMonth, _today), (from: '2026-11-01', to: '2026-11-30'));
      expect(workPickBounds(WorkPickSpan.lastMonth, DateTime(2027, 1, 5)), (
        from: '2026-12-01',
        to: '2026-12-31',
      ), reason: 'across the year');
      expect(workPickBounds(WorkPickSpan.all, _today), (from: '', to: '2026-12-16'));
      expect(
        workPickBounds(
          WorkPickSpan.custom,
          _today,
          custom: DateTimeRange(start: DateTime(2026, 8, 1), end: DateTime(2026, 9, 30)),
        ),
        (from: '2026-08-01', to: '2026-09-30'),
      );
    });

    test('a work is in the dates when a day of hers that has come is; the search needs every word', () {
      const today = '2026-12-16';
      expect(_ids(pickableWorks(_works, today: today)), ['gay', 'dhi', 'kee', 'old'], reason: 'never a day still to come');
      expect(_ids(pickableWorks(_works, today: today, from: '2026-12-01', to: '2026-12-01')), ['dhi'], reason: 'one of its days is enough');
      expect(_ids(pickableWorks(_works, today: today, query: 'kozhikode')), ['gay', 'dhi']);
      expect(_ids(pickableWorks(_works, today: today, query: 'airbrush kozhikode')), ['dhi'], reason: 'every word');
      expect(_ids(pickableWorks(_works, today: today, query: 'GAYATHRI')), ['gay'], reason: 'any case');
      expect(_ids(pickableWorks(_works, today: today, query: 'sana')), ['dhi'], reason: 'a team-mate');
      expect(_ids(pickableWorks(_works, today: today, query: '20 nov')), ['kee'], reason: 'the day as it is shown');
      expect(_ids(pickableWorks(_works, today: today, query: 'fathima')), isEmpty);
    });
  });

  for (final size in const [Size(390, 844), Size(1440, 900)]) {
    final w = size.width.toInt();
    testWidgets('$w wide: the last 60 days first; search; All dates; nothing found offers all dates; a tap picks the work', (t) async {
      final got = <PortfolioWork?>[];
      await _open(t, size, got);
      expect(find.text('Which work is the video of?'), findsOneWidget);
      expect(_count(t), '3 works · last 60 days');
      expect(find.byKey(const Key('submit_work_old')), findsNothing);
      expect(find.byKey(const Key('submit_work_future')), findsNothing);

      await t.enterText(find.byKey(const Key('submit_pick_search')), 'kozhikode');
      await t.pumpAndSettle();
      expect(_count(t), '2 works · last 60 days · “kozhikode”');
      expect(find.byKey(const Key('submit_work_kee')), findsNothing);

      await t.enterText(find.byKey(const Key('submit_pick_search')), 'anaswara');
      await t.pumpAndSettle();
      expect(find.text('No work matches “anaswara” in these dates.'), findsOneWidget);
      await t.tap(find.byKey(const Key('submit_pick_all_dates')));
      await t.pumpAndSettle();
      expect(_count(t), '1 work · all dates · “anaswara”');

      await t.tap(find.byKey(const Key('submit_pick_search_clear')));
      await t.pumpAndSettle();
      expect(_count(t), '4 works · all dates');
      await t.tap(find.byKey(const Key('submit_pick_span_lastMonth')));
      await t.pumpAndSettle();
      expect(_count(t), '1 work · last month');
      await t.tap(find.byKey(const Key('submit_pick_span_thisMonth')));
      await t.pumpAndSettle();
      expect(_count(t), '2 works · this month');

      await t.tap(find.byKey(const Key('submit_work_dhi')));
      await t.pumpAndSettle();
      expect(got.single?.bookingId, 'dhi');
      expect(t.takeException(), isNull);
    });

    testWidgets('$w wide: Custom dates opens the calendar; the chip then says the dates', (t) async {
      await _open(t, size, []);
      await t.tap(find.byKey(const Key('submit_pick_span_custom')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('rangeCalApply')), findsOneWidget);
      if (size.width < 720) {
        await t.tap(find.byKey(const Key('rangeCalPrev')));
        await t.pumpAndSettle();
      }
      await t.tap(find.byKey(const Key('rangeCalDay_2026-11-01')));
      await t.tap(find.byKey(const Key('rangeCalDay_2026-11-30')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('rangeCalApply')));
      await t.pumpAndSettle();
      expect(_count(t), '1 work · 1 Nov – 30 Nov 2026');
      expect(find.text('1 Nov – 30 Nov 2026'), findsOneWidget, reason: 'the chip');
      expect(find.byKey(const Key('submit_work_kee')), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('390 wide with the keyboard up: the search stays in sight and nothing overflows', (t) async {
    await _open(t, const Size(390, 844), []);
    t.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(t.view.resetViewInsets);
    await t.pumpAndSettle();
    final search = t.getRect(find.byKey(const Key('submit_pick_search')));
    expect(search.bottom, lessThan(844 - 300));
    expect(t.takeException(), isNull);
  });
}
