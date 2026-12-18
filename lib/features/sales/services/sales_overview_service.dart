import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/sales/data/sales_overview.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

/// Inclusive IST day window ('YYYY-MM-DD') + optional salesperson filter.
typedef SalesOverviewQuery = ({String from, String to, String? salesPersonId});

String _day(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// What the "vs …" figures compare a window with, so they can be checked against Monthly Bookings:
///  • a month so far (1–17 Dec) → the same days of the month before (1–17 Nov), clamped to its length;
///  • a whole month → the whole month before;
///  • a week so far (from a Monday) → the same days of the week before.
/// Anything else (one day, a custom range) → null: the server compares with the equal-length window right before.
({String from, String to})? comparisonWindow(String from, String to) {
  final a = DateTime.tryParse(from);
  final b = DateTime.tryParse(to);
  if (a == null || b == null || from == to || b.isBefore(a)) return null;
  if (a.day == 1 && a.year == b.year && a.month == b.month) {
    final prevFirst = DateTime(a.year, a.month - 1, 1);
    final prevLast = DateTime(a.year, a.month, 0).day;
    final wholeMonth = b.day == DateTime(b.year, b.month + 1, 0).day;
    return (from: _day(prevFirst), to: _day(DateTime(prevFirst.year, prevFirst.month, wholeMonth ? prevLast : (b.day < prevLast ? b.day : prevLast))));
  }
  if (a.weekday == DateTime.monday && b.difference(a).inDays < 7) {
    return (from: _day(a.subtract(const Duration(days: 7))), to: _day(b.subtract(const Duration(days: 7))));
  }
  return null;
}

class SalesOverviewService {
  final Dio _dio;
  SalesOverviewService(this._dio);

  Future<SalesOverview> load(SalesOverviewQuery q) async {
    final prev = comparisonWindow(q.from, q.to);
    try {
      final res = await _dio.get('/dashboard/sales-overview', queryParameters: {
        'from': q.from,
        'to': q.to,
        if (prev != null) 'prevFrom': prev.from,
        if (prev != null) 'prevTo': prev.to,
        if (q.salesPersonId != null && q.salesPersonId!.isNotEmpty) 'salesPersonId': q.salesPersonId,
      });
      return SalesOverview.fromJson((res.data as Map).cast<String, dynamic>());
    } catch (e) {
      throw AppException(e, action: 'load the sales dashboard');
    }
  }

  /// The bookings behind the Bookings figure: every booking made in the window, each with why it is or isn't counted.
  Future<BookingCheckList> bookings(SalesOverviewQuery q) async {
    try {
      final res = await _dio.get('/dashboard/sales-overview/bookings', queryParameters: {
        'from': q.from,
        'to': q.to,
        if (q.salesPersonId != null && q.salesPersonId!.isNotEmpty) 'salesPersonId': q.salesPersonId,
      });
      return BookingCheckList.fromJson((res.data as Map).cast<String, dynamic>());
    } catch (e) {
      throw AppException(e, action: 'load the bookings');
    }
  }
}

final salesOverviewServiceProvider = Provider<SalesOverviewService>(
  (ref) => SalesOverviewService(ref.watch(dioProvider)),
);

/// Sales Dashboard data. autoDispose: leaving the screen drops it, so coming
/// back always shows the latest numbers.
final salesOverviewProvider =
    FutureProvider.autoDispose.family<SalesOverview, SalesOverviewQuery>(
  (ref, q) => ref.watch(salesOverviewServiceProvider).load(q),
);

/// The bookings behind the dashboard's Bookings figure, for one window.
final salesBookingCheckProvider =
    FutureProvider.autoDispose.family<BookingCheckList, SalesOverviewQuery>(
  (ref, q) => ref.watch(salesOverviewServiceProvider).bookings(q),
);
