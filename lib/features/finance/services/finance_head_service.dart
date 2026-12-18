import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/finance/data/finance_head.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

/// GET /api/finance-head/* — the Finance Head dashboard (finance team only).
class FinanceHeadService {
  final Dio _dio;
  FinanceHeadService(this._dio);

  Future<Map<String, dynamic>> _get(String path, Map<String, dynamic> query, String action) async {
    try {
      final res = await _dio.get(path, queryParameters: query);
      return (res.data as Map).cast<String, dynamic>();
    } catch (e) {
      throw AppException(e, action: action);
    }
  }

  /// The 4 cards and Revenue vs Expenses for [month] ('YYYY-MM').
  Future<FhSummary> summary(String month) async =>
      FhSummary.fromJson(await _get('/finance-head/summary', {'month': month}, 'load the finance summary'));

  /// Sales Overview and Receivables for [month] by [view] ('daily' | 'weekly' | 'monthly').
  Future<FhActivity> activity(String month, String view) async =>
      FhActivity.fromJson(await _get('/finance-head/activity', {'month': month, 'view': view}, 'load sales and receivables'));

  /// The 4 cards and Revenue vs Expenses over the days [from]–[to] ('YYYY-MM-DD'), against their previous period.
  Future<FhSummary> summaryRange(String from, String to) async =>
      FhSummary.fromJson(await _get('/finance-head/summary', {'from': from, 'to': to}, 'load the finance summary'));

  /// Sales Overview and Receivables over the days [from]–[to], against their previous period.
  Future<FhActivity> activityRange(String from, String to) async =>
      FhActivity.fromJson(await _get('/finance-head/activity', {'from': from, 'to': to}, 'load sales and receivables'));

  /// Expenses by department between two days ('YYYY-MM-DD').
  Future<FhDepartments> departments(String from, String to) async =>
      FhDepartments.fromJson(await _get('/finance-head/departments', {'from': from, 'to': to}, 'load the department expenses'));
}

final financeHeadServiceProvider = Provider<FinanceHeadService>((ref) => FinanceHeadService(ref.watch(dioProvider)));

final fhSummaryProvider = FutureProvider.autoDispose.family<FhSummary, String>((ref, month) {
  return ref.watch(financeHeadServiceProvider).summary(month);
});

final fhActivityProvider = FutureProvider.autoDispose.family<FhActivity, ({String month, String view})>((ref, q) {
  return ref.watch(financeHeadServiceProvider).activity(q.month, q.view);
});

final fhDepartmentsProvider = FutureProvider.autoDispose.family<FhDepartments, ({String from, String to})>((ref, q) {
  return ref.watch(financeHeadServiceProvider).departments(q.from, q.to);
});

/// The dashboard over days of the user's own (the header's "Custom range").
final fhSummaryRangeProvider = FutureProvider.autoDispose.family<FhSummary, ({String from, String to})>((ref, q) {
  return ref.watch(financeHeadServiceProvider).summaryRange(q.from, q.to);
});

final fhActivityRangeProvider = FutureProvider.autoDispose.family<FhActivity, ({String from, String to})>((ref, q) {
  return ref.watch(financeHeadServiceProvider).activityRange(q.from, q.to);
});
