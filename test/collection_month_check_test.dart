import 'package:dio/dio.dart';
import 'package:excel/excel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/accounts/controllers/collection_controller.dart';
import 'package:nizan_crm/features/accounts/data/collection_check.dart';
import 'package:nizan_crm/features/accounts/presentation/widgets/collection_month_check_tab.dart';
import 'package:nizan_crm/features/accounts/services/collection_service.dart';
import 'package:nizan_crm/features/finance/data/bank_account.dart';
import 'package:nizan_crm/features/finance/services/bank_account_service.dart';
import 'package:nizan_crm/features/sales/utils/lead_excel_export.dart'
    show leadXlsxSaverProvider;

// Artist Finance → Month check: every work whose balance falls due in the month, logged or not; the totals and the forecast; the
// state chips, the artist and the search; "Verify all" with an account per payment mode; reminding the artists; the details; Excel.

Map<String, dynamic> _person(String id, String name, [String role = 'lead']) =>
    {'employeeId': id, 'name': name, 'roleType': role};

Map<String, dynamic> _col(
  String id,
  double amount, {
  String status = 'pending',
  String mode = 'cash',
  String by = 'Asha',
  String byId = 'a1',
}) => {
  'id': id,
  'amount': amount,
  'date': '2026-12-03T06:30:00.000Z',
  'mode': mode,
  'status': status,
  'employeeId': byId,
  'by': by,
  'verifiedByName': status == 'verified' ? 'Acc' : '',
  'receipt': false,
};

Map<String, dynamic> _row(
  String id,
  String state, {
  String name = '',
  String due = '2026-12-03',
  double expected = 30000,
  double pending = 0,
  double verified = 0,
  double remaining = 0,
  int daysLate = 0,
  List<Map<String, dynamic>> responsible = const [],
  List<Map<String, dynamic>> collections = const [],
  String? remindedAt,
}) => {
  'bookingId': id,
  'bookingNumber': 'BK-$id',
  'customerName': name.isEmpty ? 'Bride $id' : name,
  'phone': '90000$id',
  'service': 'Bridal',
  'days': [due],
  'dueDay': due,
  'price': expected + 10000,
  'discount': 0,
  'advance': 10000,
  'expected': expected,
  'pending': pending,
  'verified': verified,
  'rejected': 0,
  'logged': pending + verified,
  'remaining': remaining,
  'overBy': 0,
  'state': state,
  'daysLate': daysLate,
  'team': responsible,
  'responsible': responsible,
  'collections': collections,
  'remindedAt': remindedAt,
};

final _asha = _person('a1', 'Asha');
final _bina = _person('a2', 'Bina');

Map<String, dynamic> _check() => {
  'from': '2026-12-01',
  'to': '2026-12-31',
  'today': '2026-12-04',
  'totals': {
    'works': 6,
    'expected': 150000,
    'verified': 30000,
    'pending': 30000,
    'logged': 60000,
    'notLogged': 30000,
    'short': 8000,
    'upcoming': 30000,
    'over': 0,
    'counts': {
      'waiting': 1,
      'not_logged': 1,
      'short': 1,
      'upcoming': 1,
      'settled': 1,
      'nothing_due': 1,
    },
    'pendingCollections': 2,
    'verifiedPct': 20,
  },
  'byArtist': [
    {
      'employeeId': 'a2',
      'name': 'Bina',
      'works': 2,
      'expected': 60000,
      'verified': 0,
      'pending': 30000,
      'notLoggedCount': 1,
      'notLogged': 30000,
      'shortCount': 0,
      'waitingCount': 1,
    },
    {
      'employeeId': 'a1',
      'name': 'Asha',
      'works': 4,
      'expected': 90000,
      'verified': 30000,
      'pending': 0,
      'notLoggedCount': 0,
      'notLogged': 0,
      'shortCount': 1,
      'waitingCount': 0,
    },
  ],
  'rows': [
    _row(
      '1',
      'waiting',
      name: 'Diya',
      pending: 30000,
      responsible: [_bina],
      collections: [
        _col('c1', 20000, by: 'Bina', byId: 'a2'),
        _col('c2', 10000, mode: 'upi', by: 'Cia', byId: 'a3'),
      ],
    ),
    _row(
      '2',
      'not_logged',
      name: 'Esha',
      remaining: 30000,
      daysLate: 1,
      responsible: [_bina],
    ),
    _row(
      '3',
      'short',
      name: 'Fathima',
      expected: 28000,
      verified: 20000,
      remaining: 8000,
      daysLate: 1,
      responsible: [_asha],
      collections: [_col('c3', 20000, status: 'verified')],
    ),
    _row(
      '4',
      'settled',
      name: 'Gita',
      verified: 30000,
      responsible: [_asha],
      collections: [_col('c4', 30000, status: 'verified')],
    ),
    _row('5', 'nothing_due', name: 'Hana', expected: 0, responsible: [_asha]),
    _row(
      '6',
      'upcoming',
      name: 'Indu',
      due: '2026-12-20',
      remaining: 30000,
      responsible: [_asha],
    ),
  ],
  'truncated': false,
};

class _Fake extends CollectionService {
  _Fake() : super(Dio());
  final queries = <CheckQuery>[];
  final verifyCalls =
      <({List<String> ids, Map<String, String> accounts, DateTime? at})>[];
  final remindCalls = <List<String>>[];
  Map<String, dynamic> Function() data = _check;

  @override
  Future<CollectionCheck> getMonthCheck(CheckQuery q) async {
    queries.add(q);
    return CollectionCheck.fromJson(data());
  }

  @override
  Future<BulkVerifyResult> verifyBulk({
    required List<String> ids,
    required Map<String, String> accounts,
    DateTime? verifiedAt,
  }) async {
    verifyCalls.add((ids: ids, accounts: accounts, at: verifiedAt));
    return BulkVerifyResult(verified: ids, amount: 30000);
  }

  @override
  Future<RemindResult> remindArtists(List<String> bookingIds) async {
    remindCalls.add(bookingIds);
    return RemindResult(reminded: bookingIds.length, people: bookingIds.length);
  }
}

final _accounts = BankAccountsResult(
  accounts: [
    BankAccount.fromJson({
      '_id': 'cash1',
      'name': 'Cash box',
      'kind': 'cash',
      'ledger': {'_id': 'l1', 'code': '1000', 'name': 'Cash'},
    }),
    BankAccount.fromJson({
      '_id': 'bank1',
      'name': 'HDFC',
      'kind': 'bank',
      'ledger': {'_id': 'l2', 'code': '1010', 'name': 'HDFC'},
    }),
  ],
  totalBalance: 0,
);

Future<_Fake> _open(
  WidgetTester t, {
  double w = 1440,
  double h = 2400,
  String? from = '2026-12-01',
  List<(String, List<int>)>? saved,
}) async {
  t.view.physicalSize = Size(w, h);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final fake = _Fake();
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        collectionServiceProvider.overrideWithValue(fake),
        bankAccountsProvider.overrideWith((ref) async => _accounts),
        leadXlsxSaverProvider.overrideWithValue(
          (name, bytes) async => saved?.add((name, bytes)),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: CollectionMonthCheckTab(
            from: from,
            to: from == null ? null : '2026-12-31',
            periodText: 'December 2026',
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
  return fake;
}

Finder _row$(String id) => find.byKey(Key('mcRow_$id'));

void main() {
  group('the data', () {
    test('parses the server\'s answer; a narrowed list adds up on its own', () {
      final c = CollectionCheck.fromJson(_check());
      expect(c.rows, hasLength(6));
      expect(c.rows.first.state, CheckState.waiting);
      expect(c.rows.first.pendingCollections.map((x) => x.id), ['c1', 'c2']);
      expect(c.rows[1].canRemind, isTrue);
      expect(c.rows[3].canRemind, isFalse, reason: 'settled');
      expect(c.totals.count(CheckState.notLogged), 1);
      expect(c.byArtist.first.name, 'Bina');
      final bina = CheckTotals.of(
        c.rows.where((r) => r.hasArtist('a2')).toList(),
      );
      expect(bina.works, 2);
      expect(bina.pending, 30000);
      expect(bina.notLogged, 30000);
      expect(bina.pendingCollections, 2);
      expect(CheckState.from('nope'), CheckState.upcoming);
    });
  });

  group('the screen', () {
    testWidgets(
      'asks the month it was given; the figures, the bar, every work and the chips with counts',
      (t) async {
        final fake = await _open(t);
        expect(fake.queries.single, (from: '2026-12-01', to: '2026-12-31'));
        expect(find.text('Month check · December 2026'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('mcKpiExpected')),
            matching: find.text('₹1,50,000'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('mcKpiNotLogged')),
            matching: find.text('₹30,000'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('mcKpiUpcoming')),
            matching: find.text('1 work ahead'),
          ),
          findsOneWidget,
        );
        expect(find.byKey(const Key('mcProgress')), findsOneWidget);
        // the bar's coloured parts really have height (a ColoredBox with no child collapses otherwise)
        final parts = find.descendant(
          of: find.byKey(const Key('mcBar')),
          matching: find.byType(ColoredBox),
        );
        expect(parts, findsNWidgets(4));
        for (final e in parts.evaluate()) {
          expect(t.getSize(find.byWidget(e.widget)).height, 12);
        }
        for (final id in ['1', '2', '3', '4', '5', '6']) {
          expect(_row$(id), findsOneWidget, reason: 'row $id');
        }
        expect(find.text('Not logged 1'), findsOneWidget);
        expect(find.text('All 6'), findsOneWidget);
        expect(find.text('Verify all pending (2 · ₹30,000)'), findsOneWidget);
        expect(
          find.text('Remind not logged (2)'),
          findsOneWidget,
          reason: 'not logged + short',
        );
        // who has not logged: only those to chase at first
        expect(find.byKey(const Key('mcArtist_a2')), findsOneWidget);
        expect(
          find.byKey(const Key('mcArtist_a1')),
          findsOneWidget,
          reason: 'Asha has a short work',
        );
        expect(t.takeException(), isNull);
      },
    );

    testWidgets('a chip shows only its works', (t) async {
      await _open(t);
      await t.tap(find.byKey(const Key('mcChip_not_logged')));
      await t.pumpAndSettle();
      expect(_row$('2'), findsOneWidget);
      expect(_row$('1'), findsNothing);
      expect(find.text('Remind not logged (1)'), findsOneWidget);
      expect(find.text('Nothing to verify'), findsOneWidget);
      await t.tap(find.byKey(const Key('mcChipAll')));
      await t.pumpAndSettle();
      expect(_row$('1'), findsOneWidget);
    });

    testWidgets('an artist narrows the works and the figures; the search too', (
      t,
    ) async {
      await _open(t);
      await t.tap(find.byKey(const Key('mcArtist_a2')));
      await t.pumpAndSettle();
      expect(find.text('Artist: Bina'), findsOneWidget);
      expect(_row$('1'), findsOneWidget);
      expect(_row$('2'), findsOneWidget);
      expect(_row$('4'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const Key('mcKpiExpected')),
          matching: find.text('₹60,000'),
        ),
        findsOneWidget,
      );
      await t.tap(find.byKey(const Key('mcArtist_a2')));
      await t.pumpAndSettle();
      expect(_row$('4'), findsOneWidget);

      await t.enterText(find.byKey(const Key('mcSearch')), 'gita');
      await t.pumpAndSettle();
      expect(_row$('4'), findsOneWidget);
      expect(_row$('1'), findsNothing);
      await t.enterText(find.byKey(const Key('mcSearch')), 'BK-6');
      await t.pumpAndSettle();
      expect(_row$('6'), findsOneWidget);
      expect(_row$('4'), findsNothing);
    });

    testWidgets(
      'Verify all: an account per payment mode (cash → cash, UPI → bank), each on its own date',
      (t) async {
        final fake = await _open(t);
        await t.tap(find.byKey(const Key('mcVerifyAll')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('mcBulkDialog')), findsOneWidget);
        expect(find.text('Cash · 1 · ₹20,000'), findsOneWidget);
        expect(find.text('UPI · 1 · ₹10,000'), findsOneWidget);
        await t.tap(find.byKey(const Key('mcBulkConfirm')));
        await t.pumpAndSettle();
        final call = fake.verifyCalls.single;
        expect(call.ids, ['c1', 'c2']);
        expect(call.accounts, {'cash': 'cash1', 'upi': 'bank1'});
        expect(call.at, isNull);
        expect(find.text('Verified 2 collections · ₹30,000'), findsOneWidget);
        expect(
          fake.queries.length,
          greaterThan(1),
          reason: 'the month check is asked again',
        );
      },
    );

    testWidgets('Verify all on one date, and a different account for a mode', (
      t,
    ) async {
      final fake = await _open(t);
      await t.tap(find.byKey(const Key('mcVerifyAll')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('mcAccount_cash')));
      await t.pumpAndSettle();
      await t.tap(find.text('HDFC').last);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('mcOneDate')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('mcBulkConfirm')));
      await t.pumpAndSettle();
      final call = fake.verifyCalls.single;
      expect(call.accounts['cash'], 'bank1');
      expect(call.at, isNotNull);
    });

    testWidgets(
      'a row\'s Verify takes only its own pending collections; cancelling sends nothing',
      (t) async {
        final fake = await _open(t);
        await t.tap(find.byKey(const Key('mcVerify_1')));
        await t.pumpAndSettle();
        await t.tap(find.text('Cancel'));
        await t.pumpAndSettle();
        expect(fake.verifyCalls, isEmpty);
        await t.tap(find.byKey(const Key('mcVerify_1')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('mcBulkConfirm')));
        await t.pumpAndSettle();
        expect(fake.verifyCalls.single.ids, ['c1', 'c2']);
      },
    );

    testWidgets('Remind: a row, and all not logged — after a yes', (t) async {
      final fake = await _open(t);
      await t.tap(find.byKey(const Key('mcRemind_2')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('mcRemindConfirm')));
      await t.pumpAndSettle();
      expect(fake.remindCalls.single, ['2']);
      expect(find.text('Reminded 1 work (1 person)'), findsOneWidget);

      await t.tap(find.byKey(const Key('mcRemindAll')));
      await t.pumpAndSettle();
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(fake.remindCalls, hasLength(1));
      await t.tap(find.byKey(const Key('mcRemindAll')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('mcRemindConfirm')));
      await t.pumpAndSettle();
      expect(fake.remindCalls.last, ['2', '3']);
    });

    testWidgets(
      'a work reminded today says so and cannot be reminded again from its row',
      (t) async {
        final now = DateTime.now().toUtc().toIso8601String();
        final fake = _Fake();
        fake.data = () {
          final d = _check();
          (d['rows'] as List)[1] = _row(
            '2',
            'not_logged',
            name: 'Esha',
            remaining: 30000,
            responsible: [_bina],
            remindedAt: now,
          );
          return d;
        };
        t.view.physicalSize = const Size(1440, 2400);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          ProviderScope(
            overrides: [collectionServiceProvider.overrideWithValue(fake)],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const Scaffold(
                body: CollectionMonthCheckTab(
                  from: '2026-12-01',
                  to: '2026-12-31',
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        final btn = t.widget<TextButton>(find.byKey(const Key('mcRemind_2')));
        expect(btn.onPressed, isNull);
        expect(
          find.descendant(
            of: find.byKey(const Key('mcRemind_2')),
            matching: find.text('Reminded'),
          ),
          findsOneWidget,
        );
        expect(
          find.text('Month check · 01 Dec – 31 Dec'),
          findsOneWidget,
          reason: 'no month name → the dates',
        );
      },
    );

    testWidgets('selecting works: verify their pending, remind theirs', (
      t,
    ) async {
      final fake = await _open(t);
      await t.tap(find.byKey(const Key('mcSelect_1')));
      await t.tap(find.byKey(const Key('mcSelect_3')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('mcSelectionBar')), findsOneWidget);
      expect(find.text('2 selected'), findsOneWidget);
      expect(find.text('Verify 2 pending'), findsOneWidget);
      expect(find.text('Remind 1'), findsOneWidget);
      await t.tap(find.byKey(const Key('mcRemindSelected')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('mcRemindConfirm')));
      await t.pumpAndSettle();
      expect(fake.remindCalls.single, ['3']);
      expect(
        find.byKey(const Key('mcSelectionBar')),
        findsNothing,
        reason: 'cleared after',
      );
    });

    testWidgets('a work logged over its balance says so', (t) async {
      final fake = _Fake();
      fake.data = () {
        final d = _check();
        (d['rows'] as List)[4] = {
          ..._row(
            '5',
            'nothing_due',
            name: 'Hana',
            expected: 0,
            responsible: [_asha],
          ),
          'pending': 0,
          'verified': 12500,
          'logged': 12500,
          'overBy': 12500,
        };
        return d;
      };
      t.view.physicalSize = const Size(1440, 2400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        ProviderScope(
          overrides: [collectionServiceProvider.overrideWithValue(fake)],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(
              body: CollectionMonthCheckTab(
                from: '2026-12-01',
                to: '2026-12-31',
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const Key('mcOver_5')), findsOneWidget);
      expect(find.text('₹12,500 over the balance'), findsOneWidget);
      expect(find.byKey(const Key('mcOver_4')), findsNothing);
    });

    testWidgets('tapping a client opens the work in full', (t) async {
      await _open(t);
      await t.tap(find.text('Fathima'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('mcDetails')), findsOneWidget);
      expect(find.text('Expected from the artists'), findsOneWidget);
      expect(find.text('Still to collect'), findsOneWidget);
      expect(find.text('₹8,000'), findsWidgets);
      expect(find.byKey(const Key('mcDetailsRemind')), findsOneWidget);
      expect(find.byKey(const Key('mcDetailsVerify')), findsNothing);
    });

    testWidgets('Excel: the works on screen, the totals and the artists', (
      t,
    ) async {
      final saved = <(String, List<int>)>[];
      await _open(t, saved: saved);
      await t.tap(find.byKey(const Key('mcChip_not_logged')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('mcExcel')));
      await t.pumpAndSettle();
      expect(saved.single.$1, 'month-check-2026-12-01-to-2026-12-31.xlsx');
      final book = Excel.decodeBytes(saved.single.$2);
      expect(book.tables.keys, containsAll(['Works', 'Totals', 'By artist']));
      final works = book.tables['Works']!;
      expect(works.maxRows, 2, reason: 'the header + the one not-logged work');
      expect(works.row(1)[3]?.value.toString(), 'Esha');
      expect(works.row(1)[13]?.value.toString(), 'Not logged');
      expect(book.tables['Totals']!.row(1)[1]?.value.toString(), 'Not logged');
    });

    testWidgets('no period ("All time") asks for a month', (t) async {
      final fake = await _open(t, from: null);
      expect(find.text('Pick a month'), findsOneWidget);
      expect(fake.queries, isEmpty);
    });

    for (final w in [360.0, 390.0, 800.0]) {
      testWidgets(
        'fits a ${w.toInt()}px window: cards instead of the table, nothing overflows',
        (t) async {
          await _open(t, w: w, h: 3200);
          expect(t.takeException(), isNull);
          expect(find.text('Esha'), findsOneWidget);
          if (w < 820) expect(find.text('Should log: Bina'), findsWidgets);
        },
      );
    }
  });
}
