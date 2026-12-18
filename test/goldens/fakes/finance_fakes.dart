// Fixed stand-ins for Artist Finance (Accounts' view), Accounts → Collections and the artist's My Works. Shapes follow
// test/artist_finance_list_test.dart, test/finance_invoices_list_test.dart and test/my_works_agenda_test.dart, with fixed dates
// (October – November 2025).
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'package:nizan_crm/core/models/trial.dart';
import 'package:nizan_crm/core/providers/trial_provider.dart';
import 'package:nizan_crm/features/accounts/controllers/collection_controller.dart';
import 'package:nizan_crm/features/accounts/controllers/expense_controller.dart';
import 'package:nizan_crm/features/accounts/data/artist_collection.dart';
import 'package:nizan_crm/features/accounts/data/artist_expense.dart';
import 'package:nizan_crm/features/accounts/data/collection_check.dart';
import 'package:nizan_crm/features/accounts/data/finance_list.dart';
import 'package:nizan_crm/features/accounts/services/collection_service.dart';
import 'package:nizan_crm/features/bookings/controllers/booking_provider.dart';
import 'package:nizan_crm/features/bookings/controllers/my_works_provider.dart';
import 'package:nizan_crm/features/bookings/controllers/next_work_provider.dart';
import 'package:nizan_crm/features/bookings/data/booking.dart';
import 'package:nizan_crm/features/bookings/data/my_works.dart';
import 'package:nizan_crm/features/bookings/data/next_work_hint.dart';
import 'package:nizan_crm/features/bookings/services/booking_service.dart';
import 'package:nizan_crm/services/employee_service.dart';

import 'common_fakes.dart';

const _clients = [
  'Amina Kareem',
  'Fathima Rinsha',
  'Sneha Joseph',
  'Devika Nair',
  'Ashna Basheer',
  'Riya Thomas',
  'Meera Menon',
  'Lakshmi Das',
];
const _artists = [('a1', 'Nihala P T'), ('a2', 'Anu Krishna'), ('a3', 'Fida Fathima')];

Map<String, dynamic> _collection(int i) => {
  '_id': 'c$i',
  'amount': 4500.0 + 750 * (i % 7),
  'status': i < 3 ? 'pending' : (i == 7 ? 'rejected' : 'verified'),
  'paymentMode': i.isEven ? 'upi' : 'cash',
  'date': '2025-11-${(2 + i).toString().padLeft(2, '0')}T11:30:00',
  'bookingId': {'_id': 'b$i', 'bookingNumber': 'BK-${1001 + i}', 'customerName': _clients[i % _clients.length], 'service': 'Bridal Makeup'},
  'employeeId': {'_id': _artists[i % 3].$1, 'name': _artists[i % 3].$2},
};

Map<String, dynamic> _expense(int i) => {
  '_id': 'x$i',
  'amount': 220.0 + 85 * (i % 5),
  'status': i < 2 ? 'pending' : 'verified',
  'category': ['food', 'travel', 'fuel', 'material'][i % 4],
  'workType': i.isEven ? 'bridal' : 'model_shoot',
  'date': '2025-11-${(3 + i).toString().padLeft(2, '0')}T13:00:00',
  'employeeId': {'_id': _artists[i % 3].$1, 'name': _artists[i % 3].$2},
  'notes': 'Lunch near venue',
};

final _collectionSummary = FinanceSummary.fromJson({
  'byStatus': {
    'pending': {'count': 3, 'amount': 15000},
    'verified': {'count': 20, 'amount': 118500},
    'rejected': {'count': 1, 'amount': 4500},
  },
  'shown': {'count': 24, 'amount': 138000},
  'byMode': [
    {'mode': 'upi', 'count': 14, 'amount': 86000},
    {'mode': 'cash', 'count': 10, 'amount': 52000},
  ],
  'byArtist': [
    for (final (id, name) in _artists) {'employeeId': id, 'name': name, 'count': 8, 'amount': 46000},
  ],
});

final _expenseSummary = FinanceSummary.fromJson({
  'byStatus': {
    'pending': {'count': 2, 'amount': 610},
    'verified': {'count': 16, 'amount': 5120},
  },
  'shown': {'count': 18, 'amount': 5730},
  'byCategory': [
    {'category': 'food', 'count': 6, 'amount': 1800},
    {'category': 'travel', 'count': 5, 'amount': 1500},
    {'category': 'fuel', 'count': 4, 'amount': 1730},
    {'category': 'material', 'count': 3, 'amount': 700},
  ],
  'byWorkType': [
    {'workType': 'bridal', 'count': 10, 'amount': 3400},
    {'workType': 'model_shoot', 'count': 8, 'amount': 2330},
  ],
  'byArtist': [
    for (final (id, name) in _artists) {'employeeId': id, 'name': name, 'count': 6, 'amount': 1910},
  ],
});

FinancePage<ArtistCollection> _collectionsPage(FinanceQuery q) {
  const total = 24;
  final start = (q.page - 1) * q.limit;
  final n = math.max(0, math.min(q.limit, total - start));
  return FinancePage(
    items: [for (var i = start; i < start + n; i++) ArtistCollection.fromJson(_collection(i % 12))],
    page: q.page,
    limit: q.limit,
    totalItems: total,
    totalPages: math.max(1, (total / q.limit).ceil()),
    summary: _collectionSummary,
  );
}

FinancePage<ArtistExpense> _expensesPage(FinanceQuery q) {
  const total = 18;
  final start = (q.page - 1) * q.limit;
  final n = math.max(0, math.min(q.limit, total - start));
  return FinancePage(
    items: [for (var i = start; i < start + n; i++) ArtistExpense.fromJson(_expense(i % 12))],
    page: q.page,
    limit: q.limit,
    totalItems: total,
    totalPages: math.max(1, (total / q.limit).ceil()),
    summary: _expenseSummary,
  );
}

/// Artist Finance as Accounts sees it (the month is stepped to November 2025 by the test).
List<Override> artistFinanceOverrides() => [
  collectionMonthCheckProvider.overrideWith(
    (ref, q) async => CollectionCheck(from: q.from, to: q.to, today: q.to, totals: const CheckTotals()),
  ),
  financeCollectionsPageProvider.overrideWith((ref, q) async => _collectionsPage(q)),
  financeExpensesPageProvider.overrideWith((ref, q) async => _expensesPage(q)),
  employeesProvider.overrideWith((ref) async => goldenArtists),
  bookingProvider.overrideWith(() => GoldenBookings()),
  allTrialsProvider.overrideWith((ref) async => <Trial>[]),
];

class _NoCollections extends CollectionService {
  _NoCollections() : super(Dio());
  @override
  Future<List<ArtistCollection>> getCollections({
    String? status,
    String? bookingId,
    String? employeeId,
    String? paymentMode,
    DateTime? startDate,
    DateTime? endDate,
  }) async => [for (var i = 0; i < 6; i++) ArtistCollection.fromJson(_collection(i))];
}

class _Bookings extends BookingService {
  _Bookings() : super(Dio());
  @override
  Future<Booking> getBookingById(String id) async => goldenBookings.firstWhere((b) => b.id == id, orElse: () => goldenBookings.first);
}

/// Accounts → Collections (the month is stepped to November 2025 by the test).
List<Override> accountsCollectionsOverrides() => [
  financeCollectionsPageProvider.overrideWith((ref, q) async => _collectionsPage(q)),
  collectionServiceProvider.overrideWithValue(_NoCollections()),
  bookingServiceProvider.overrideWithValue(_Bookings()),
  employeesProvider.overrideWith((ref) async => goldenArtists),
];

// ── the artist's My Works (the server's today is Monday 17 November 2025) ───────────────────────────────────

MyWorkRow _row(Booking b, String day, String start, {String end = '', int i = 1, int n = 1}) =>
    MyWorkRow(booking: b, day: day, start: start, end: end, dayIndex: i, dayCount: n);

final _wedding = goldenBooking(
  'w1',
  'BK-1010',
  'Nashwa Shirin',
  '2025-11-17',
  total: 185000,
  advance: 27750,
  service: 'Muslim Bridal (3 days)',
);

final _upcoming = <MyWorkRow>[
  _row(_wedding, '2025-11-17', '06:00', end: '10:00', i: 1, n: 3),
  _row(goldenBookings[0], '2025-11-17', '09:00', end: '12:00'),
  _row(_wedding, '2025-11-18', '06:00', end: '10:00', i: 2, n: 3),
  _row(goldenBookings[4], '2025-11-20', '09:00', end: '12:00'),
  _row(_wedding, '2025-11-19', '16:00', end: '20:00', i: 3, n: 3),
];

List<Override> artistWorksOverrides() => [
  artistTrialsProvider.overrideWith((ref) async => <Trial>[]),
  nextWorkHintsProvider.overrideWith((ref, key) async => NextWorkHints.empty),
  myWorksProvider.overrideWith((ref, q) async {
    if (q.isCompleted) {
      return MyWorksPage(
        items: [_row(goldenBookings[5], '2025-11-12', '15:00')],
        totalItems: 1,
        today: '2025-11-17',
        summary: const MyWorksSummary(done: 1, bookingValue: 9500),
      );
    }
    return MyWorksPage(
      items: _upcoming.take(q.limit).toList(),
      totalItems: _upcoming.length,
      limit: q.limit,
      today: '2025-11-17',
      summary: const MyWorksSummary(
        nextDay: '2025-11-17',
        nextStart: '06:00',
        today: 2,
        tomorrow: 1,
        thisWeek: 5,
        thisMonth: 5,
        total: 5,
        bookingValue: 248000,
      ),
    );
  }),
];
