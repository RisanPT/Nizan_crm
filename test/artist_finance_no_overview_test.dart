import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/models/employee.dart';
import 'package:nizan_crm/core/models/trial.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/providers/trial_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/accounts/controllers/collection_controller.dart';
import 'package:nizan_crm/features/accounts/controllers/expense_controller.dart';
import 'package:nizan_crm/features/accounts/data/artist_collection.dart';
import 'package:nizan_crm/features/accounts/data/artist_expense.dart';
import 'package:nizan_crm/features/accounts/data/collection_check.dart';
import 'package:nizan_crm/features/accounts/data/finance_list.dart';
import 'package:nizan_crm/features/accounts/presentation/widgets/artist_finance_collections_view.dart';
import 'package:nizan_crm/features/accounts/presentation/widgets/artist_finance_expenses_view.dart';
import 'package:nizan_crm/features/bookings/controllers/booking_provider.dart';
import 'package:nizan_crm/features/bookings/data/booking.dart';
import 'package:nizan_crm/presentation/screens/artist_finance_screen.dart';
import 'package:nizan_crm/services/employee_service.dart';

// An artist's login shows no money overview (the user, 2026-12-14): no totals card on a phone, no Overview tab and no total cards on a
// desktop (the screen itself always gets the phone layout in tests, so the desktop list views are tested on their own). The artist
// still has Collections and Expenses to add claims; Accounts keeps everything.

class _FakeBookingNotifier extends BookingNotifier {
  @override
  FutureOr<List<Booking>> build() => <Booking>[];
}

Future<FinancePage<ArtistCollection>> _collections(FinanceQuery q) async => FinancePage(
  items: [
    ArtistCollection.fromJson({
      '_id': 'c1',
      'amount': 4500.0,
      'status': 'verified',
      'paymentMode': 'upi',
      'date': '2026-12-10T04:30:00.000Z',
      'bookingId': {'_id': 'b1', 'bookingNumber': 'BK-1', 'customerName': 'Client 1', 'service': 'Bridal'},
      'employeeId': {'_id': 'e1', 'name': 'Anu'},
    }),
  ],
  page: 1,
  limit: 20,
  totalItems: 1,
  totalPages: 1,
  summary: FinanceSummary.fromJson({
    'byStatus': {
      'verified': {'count': 1, 'amount': 4500},
    },
    'shown': {'count': 1, 'amount': 4500},
  }),
);

Future<FinancePage<ArtistExpense>> _expenses(FinanceQuery q) async => FinancePage(
  items: const [],
  page: 1,
  limit: 20,
  totalItems: 0,
  totalPages: 1,
  summary: FinanceSummary.fromJson({
    'byStatus': {},
    'shown': {'count': 0, 'amount': 0},
  }),
);

Widget _app(String role) => ProviderScope(
  overrides: [
    collectionMonthCheckProvider.overrideWith(
      (ref, q) async => CollectionCheck(from: q.from, to: q.to, today: q.to, totals: const CheckTotals()),
    ),
    financeCollectionsPageProvider.overrideWith((ref, q) => _collections(q)),
    financeExpensesPageProvider.overrideWith((ref, q) => _expenses(q)),
    employeesProvider.overrideWith(
      (ref) async => [
        Employee.fromJson({'_id': 'e1', 'name': 'Anu', 'artistRole': 'artist', 'status': 'active'}),
      ],
    ),
    bookingProvider.overrideWith(() => _FakeBookingNotifier()),
    allTrialsProvider.overrideWith((ref) async => <Trial>[]),
    authSessionProvider.overrideWithValue(
      AuthSession(token: 't', userId: 'u', name: 'Anu', email: 'u@x', role: role, employeeId: role == 'artist' ? 'e1' : ''),
    ),
  ],
  child: MaterialApp(
    theme: AppTheme.lightTheme,
    home: const Scaffold(body: ArtistFinanceScreen()),
  ),
);

Future<void> _pump(WidgetTester t, String role) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(_app(role));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('an artist sees no totals card, but still has Collections, Expenses and the add buttons', (t) async {
    await _pump(t, 'artist');

    expect(find.byKey(const Key('financeSummaryCard')), findsNothing);
    expect(find.text('Total collected'), findsNothing);
    expect(find.text('Collections'), findsWidgets);
    expect(find.text('Expenses'), findsWidgets);
    expect(find.text('Client 1'), findsWidgets, reason: 'her own collection is still listed');
    expect(t.takeException(), isNull);
  });

  testWidgets('Accounts still sees the totals card', (t) async {
    await _pump(t, 'accounts');

    expect(find.byKey(const Key('financeSummaryCard')), findsOneWidget);
    expect(find.text('Total collected'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  // The desktop list views: an artist's Collections / Expenses have no total cards and no breakdown, just the list.
  Future<void> show(WidgetTester t, Widget view) async {
    t.view.physicalSize = const Size(1500, 1000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(body: view),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  for (final summary in [false, true]) {
    testWidgets('desktop Collections and Expenses ${summary ? 'keep' : 'drop'} the total cards (showSummary: $summary)', (t) async {
      final coll = await _collections(const FinanceQuery());
      await show(
        t,
        ArtistFinanceCollectionsView(
          data: coll,
          query: const FinanceQuery(),
          onQueryChanged: (_) {},
          artists: const [],
          onExport: () {},
          onVerify: (_) {},
          onReject: (_) {},
          onEdit: (_) {},
          onDelete: (_) {},
          onViewReceipt: (_) {},
          canVerify: false,
          showSummary: summary,
        ),
      );
      expect(find.text('Total Collections'), summary ? findsOneWidget : findsNothing);
      expect(find.text('Verified'), summary ? findsWidgets : findsNothing);
      expect(find.byKey(const Key('afCollectionRow_c1')), findsOneWidget, reason: 'her collection is still listed');
      expect(t.takeException(), isNull);

      final exp = await _expenses(const FinanceQuery());
      await show(
        t,
        ArtistFinanceExpensesView(
          data: exp,
          query: const FinanceQuery(),
          onQueryChanged: (_) {},
          artists: const [],
          onExport: () {},
          onApprove: (_) {},
          onReject: (_) {},
          onEdit: (_) {},
          onDelete: (_) {},
          onViewReceipt: (_) {},
          canVerify: false,
          showSummary: summary,
        ),
      );
      expect(find.text('Total Expenses'), summary ? findsOneWidget : findsNothing);
      expect(find.text('Approved'), summary ? findsWidgets : findsNothing);
      expect(t.takeException(), isNull);
    });
  }
}
