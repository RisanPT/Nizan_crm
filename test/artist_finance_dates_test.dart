import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/accounts/data/artist_collection.dart';
import 'package:nizan_crm/features/accounts/data/artist_expense.dart';
import 'package:nizan_crm/features/accounts/data/finance_list.dart';
import 'package:nizan_crm/features/accounts/presentation/widgets/artist_finance_collections_view.dart';
import 'package:nizan_crm/features/accounts/presentation/widgets/artist_finance_dates.dart';
import 'package:nizan_crm/features/accounts/presentation/widgets/artist_finance_expenses_view.dart';
import 'package:nizan_crm/features/accounts/presentation/widgets/list_common.dart'
    show NameOption;

// Artist Finance → Collections and Expenses: the first column is the WORK date (the day of the work the money is for), the second
// the ENTRY date (when the artist entered it). The user (2026-12-21): "first show the work date and need second date column was entry
// date in both expense and collections". Times are mid-day UTC so the days hold in any time zone.

const _entered = '2026-12-21T06:42:00.000Z';
String _time(String iso) =>
    DateFormat('h:mm a').format(DateTime.parse(iso).toLocal());

Map<String, dynamic> _booking({
  String start = '2026-12-18T06:30:00.000Z',
  String? end,
}) => {
  '_id': 'b1',
  'bookingNumber': 'BK-1',
  'customerName': 'Ganga',
  'service': 'Platinum',
  'serviceStart': start,
  'serviceEnd': ?end,
};

Map<String, dynamic> _coll(
  String id, {
  Map<String, dynamic>? booking,
  Map<String, dynamic>? trial,
  String date = '2026-12-21T06:30:00.000Z',
}) => {
  '_id': id,
  'amount': 14000,
  'status': 'pending',
  'paymentMode': 'upi',
  'date': date,
  'createdAt': _entered,
  'employeeId': {'_id': 'e1', 'name': 'Malu PS'},
  'notes': '',
  'bookingId': ?booking,
  'trialId': ?trial,
};

Map<String, dynamic> _exp(
  String id, {
  Map<String, dynamic>? booking,
  String workType = 'bridal',
  String? eventDate,
  List<Map<String, dynamic>>? shares,
  String date = '2026-12-19T06:30:00.000Z',
}) => {
  '_id': id,
  'amount': 300,
  'status': 'pending',
  'category': 'food',
  'workType': workType,
  'date': date,
  'createdAt': _entered,
  'employeeId': {'_id': 'e1', 'name': 'Anaswara'},
  'notes': '',
  'bookingId': ?booking,
  'eventDate': ?eventDate,
  if (shares != null)
    'allocation': {
      'mode': 'time',
      'counted': true,
      'reason': '',
      'flag': '',
      'meal': 'lunch',
      'shares': shares,
    },
};

FinanceSummary get _summary => FinanceSummary.fromJson({
  'byStatus': {
    for (final k in ['pending', 'verified', 'rejected'])
      k: {'count': 0, 'amount': 0},
  },
  'shown': {'count': 0, 'amount': 0},
  'byCategory': const [],
  'byMode': const [],
  'byWorkType': const [],
  'byArtist': const [],
});

FinancePage<T> _page<T>(List<T> items) => FinancePage(
  items: items,
  page: 1,
  limit: 20,
  totalItems: items.length,
  totalPages: 1,
  summary: _summary,
);

const _artists = <NameOption>[(id: 'e1', name: 'Malu PS')];

Widget _collections(List<Map<String, dynamic>> rows) =>
    ArtistFinanceCollectionsView(
      data: _page([for (final r in rows) ArtistCollection.fromJson(r)]),
      query: const FinanceQuery(),
      onQueryChanged: (_) {},
      artists: _artists,
      onExport: () {},
      onVerify: (_) {},
      onReject: (_) {},
      onEdit: (_) {},
      onDelete: (_) {},
      onViewReceipt: (_) {},
    );

Widget _expenses(List<Map<String, dynamic>> rows) => ArtistFinanceExpensesView(
  data: _page([for (final r in rows) ArtistExpense.fromJson(r)]),
  query: const FinanceQuery(),
  onQueryChanged: (_) {},
  artists: _artists,
  onExport: () {},
  onApprove: (_) {},
  onReject: (_) {},
  onEdit: (_) {},
  onDelete: (_) {},
  onViewReceipt: (_) {},
);

Future<void> _show(WidgetTester t, Widget child, {double width = 1440}) async {
  t.view.physicalSize = Size(width, 1600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(body: child),
      ),
    ),
  );
  await t.pumpAndSettle();
}

/// The table's header labels, left to right.
List<String> _headers(WidgetTester t, List<String> labels) {
  final xs = {for (final l in labels) l: t.getTopLeft(find.text(l).first).dx};
  return [...labels]..sort((a, b) => xs[a]!.compareTo(xs[b]!));
}

void main() {
  group('the work an entry is for', () {
    test(
      'a collection: its booking\'s days, else its trial\'s day, else none',
      () {
        final one = collectionWorkDays(
          ArtistCollection.fromJson(_coll('c1', booking: _booking())),
        )!;
        expect([one.start, one.end], [DateTime(2026, 12, 18), null]);
        final three = collectionWorkDays(
          ArtistCollection.fromJson(
            _coll('c2', booking: _booking(end: '2026-12-20T06:30:00.000Z')),
          ),
        )!;
        expect(
          [three.start, three.end],
          [DateTime(2026, 12, 18), DateTime(2026, 12, 20)],
        );
        final trial = collectionWorkDays(
          ArtistCollection.fromJson(
            _coll(
              'c3',
              trial: {
                '_id': 't1',
                'trialNumber': 'TR-1',
                'clientName': 'Diya',
                'trialDate': '2026-12-15',
              },
            ),
          ),
        )!;
        expect([trial.start, trial.end], [DateTime(2026, 12, 15), null]);
        expect(
          collectionWorkDays(ArtistCollection.fromJson(_coll('c4'))),
          isNull,
          reason: 'a direct client: no work',
        );
      },
    );

    test(
      'a bill: its booking\'s days, a model shoot\'s day, or the work its meal was placed under',
      () {
        expect(
          expenseWorkDays(
            ArtistExpense.fromJson(_exp('x1', booking: _booking())),
          )!.start,
          DateTime(2026, 12, 18),
        );
        expect(
          expenseWorkDays(
            ArtistExpense.fromJson(
              _exp(
                'x2',
                workType: 'model_shoot',
                eventDate: '2026-12-10T06:30:00.000Z',
              ),
            ),
          )!.start,
          DateTime(2026, 12, 10),
        );
        final placed = expenseWorkDays(
          ArtistExpense.fromJson(
            _exp(
              'x3',
              shares: [
                {
                  'bookingId': 'b9',
                  'bookingNumber': 'BK-9',
                  'customerName': 'Sali',
                  'service': 'Airbrush',
                  'serviceStart': '2026-12-17T06:30:00.000Z',
                  'period': 'morning',
                  'amount': 300,
                },
              ],
            ),
          ),
        )!;
        expect(placed.start, DateTime(2026, 12, 17));
        expect(expenseWorkDays(ArtistExpense.fromJson(_exp('x4'))), isNull);
      },
    );

    test('one day, or the days of a longer work', () {
      expect(
        afWorkDaysText((start: DateTime(2026, 12, 18), end: null)),
        '18 Dec 2026',
      );
      expect(
        afWorkDaysText((
          start: DateTime(2026, 12, 18),
          end: DateTime(2026, 12, 20),
        )),
        '18–20 Dec 2026',
      );
      expect(
        afWorkDaysText((
          start: DateTime(2026, 11, 30),
          end: DateTime(2026, 12, 2),
        )),
        '30 Nov – 2 Dec 2026',
      );
      expect(
        afWorkDaysText((
          start: DateTime(2026, 12, 30),
          end: DateTime(2027, 1, 2),
        )),
        '30 Dec 26 – 2 Jan 27',
      );
    });
  });

  group('Collections table', () {
    testWidgets(
      'Work date first, Entry date second; the day she was paid shows when it is not the work\'s day',
      (t) async {
        await _show(t, _collections([_coll('c1', booking: _booking())]));
        expect(
          _headers(t, [
            'Work date',
            'Entry date',
            'Artist',
            'Client / Booking',
          ]),
          ['Work date', 'Entry date', 'Artist', 'Client / Booking'],
        );
        expect(
          find.text('Date'),
          findsNothing,
          reason: 'the single Date column is gone',
        );
        final row = find.byKey(const Key('afCollectionRow_c1'));
        Finder inRow(String s) =>
            find.descendant(of: row, matching: find.text(s));
        expect(inRow('18 Dec 2026'), findsOneWidget, reason: 'the work date');
        expect(
          inRow('Paid 21 Dec 2026'),
          findsOneWidget,
          reason: 'paid on another day than the work',
        );
        expect(inRow('21 Dec 2026'), findsOneWidget, reason: 'the entry date');
        expect(inRow(_time(_entered)), findsOneWidget, reason: 'and its time');
        expect(
          t.getTopLeft(inRow('18 Dec 2026')).dx,
          lessThan(t.getTopLeft(inRow('21 Dec 2026')).dx),
        );
        expect(t.takeException(), isNull);
      },
    );

    testWidgets(
      'paid on the work\'s day: no extra line; a direct client has no work date',
      (t) async {
        await _show(
          t,
          _collections([
            _coll('c1', booking: _booking(), date: '2026-12-18T09:00:00.000Z'),
            _coll('c2'),
          ]),
        );
        final one = find.byKey(const Key('afCollectionRow_c1'));
        expect(
          find.descendant(of: one, matching: find.textContaining('Paid')),
          findsNothing,
        );
        final direct = find.byKey(const Key('afCollectionRow_c2'));
        expect(
          find.descendant(of: direct, matching: find.text('—')),
          findsWidgets,
        );
        expect(
          find.descendant(of: direct, matching: find.text('Paid 21 Dec 2026')),
          findsOneWidget,
        );
      },
    );

    testWidgets('a narrow window lists cards with both dates', (t) async {
      await _show(
        t,
        _collections([_coll('c1', booking: _booking())]),
        width: 640,
      );
      expect(
        find.text('Work 18 Dec 2026 · Entered 21 Dec 2026, ${_time(_entered)}'),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    });
  });

  group('Expenses table', () {
    testWidgets(
      'Work date first, Entry date second; a bill on one of the work\'s days adds nothing',
      (t) async {
        await _show(
          t,
          _expenses([
            _exp('x1', booking: _booking(end: '2026-12-20T06:30:00.000Z')),
          ]),
        );
        expect(_headers(t, ['Work date', 'Entry date', 'Artist', 'Work']), [
          'Work date',
          'Entry date',
          'Artist',
          'Work',
        ]);
        final row = find.byKey(const Key('afExpenseRow_x1'));
        Finder inRow(String s) =>
            find.descendant(of: row, matching: find.text(s));
        expect(inRow('18–20 Dec 2026'), findsOneWidget);
        expect(
          find.descendant(of: row, matching: find.textContaining('Spent')),
          findsNothing,
          reason: 'spent on the 19th, a day of the work',
        );
        expect(inRow('21 Dec 2026'), findsOneWidget);
        expect(inRow(_time(_entered)), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );

    testWidgets('a bill under no work says the day it was spent', (t) async {
      await _show(t, _expenses([_exp('x4')]));
      final row = find.byKey(const Key('afExpenseRow_x4'));
      expect(
        find.descendant(of: row, matching: find.text('Spent 19 Dec 2026')),
        findsOneWidget,
      );
    });

    for (final width in [1100.0, 900.0]) {
      testWidgets('no overflow at $width px with the two date columns', (
        t,
      ) async {
        await _show(
          t,
          _expenses([
            _exp(
              'x1',
              booking: _booking(
                start: '2026-11-30T06:30:00.000Z',
                end: '2026-12-02T06:30:00.000Z',
              ),
              date: '2026-12-05T06:30:00.000Z',
            ),
          ]),
          width: width,
        );
        expect(t.takeException(), isNull);
        expect(find.text('30 Nov – 2 Dec 2026'), findsOneWidget);
      });
    }
  });
}
