import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/crm_report/data/crm_report_models.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

/// The CRM Weekly & Monthly Report — backend /api/crm-report (routes/crmReportRoutes.js).
class CrmReportService {
  final Dio _dio;
  CrmReportService(this._dio);

  Map<String, dynamic> _body(Response res) => (res.data as Map).cast<String, dynamic>();

  Future<CrmReportDashboard> dashboard(CrmPeriod p) async {
    try {
      return CrmReportDashboard.fromJson(_body(await _dio.get('/crm-report/dashboard', queryParameters: p.toQuery())));
    } catch (e) {
      throw AppException(e, action: 'load the CRM report');
    }
  }

  Future<RegisterPage> register(RegisterQuery q) async {
    try {
      return RegisterPage.fromJson(
        _body(
          await _dio.get(
            '/crm-report/registers/${q.key}',
            queryParameters: {
              ...q.period.toQuery(),
              'page': q.page,
              if (q.q.isNotEmpty) 'q': q.q,
              if (q.source.isNotEmpty) 'source': q.source,
            },
          ),
        ),
      );
    } catch (e) {
      throw AppException(e, action: 'load the register');
    }
  }

  /// A row added by hand (what the ERP missed), and why. The server refuses a row the ERP already has (409).
  Future<void> addRow(String key, Map<String, dynamic> cells, {String reason = ''}) async {
    try {
      await _dio.post('/crm-report/registers/$key', data: {'cells': cells, if (reason.isNotEmpty) 'reason': reason});
    } catch (e) {
      throw AppException(e, action: 'add the row');
    }
  }

  Future<void> updateRow(String key, String id, Map<String, dynamic> cells, {String? reason}) async {
    try {
      await _dio.put('/crm-report/registers/$key/rows/$id', data: {'cells': cells, 'reason': ?reason});
    } catch (e) {
      throw AppException(e, action: 'save the row');
    }
  }

  Future<void> deleteRow(String key, String id) async {
    try {
      await _dio.delete('/crm-report/registers/$key/rows/$id');
    } catch (e) {
      throw AppException(e, action: 'remove the row');
    }
  }

  /// The CRM's own columns on a row that comes from the records.
  Future<void> saveNote(String key, String refId, Map<String, dynamic> cells) async {
    try {
      await _dio.put('/crm-report/registers/$key/notes', data: {'refId': refId, 'cells': cells});
    } catch (e) {
      throw AppException(e, action: 'save the row');
    }
  }

  Future<CrmWeekView> week(String day) async {
    try {
      return CrmWeekView(_body(await _dio.get('/crm-report/week', queryParameters: {'week': day})));
    } catch (e) {
      throw AppException(e, action: 'load the weekly form');
    }
  }

  Future<CrmWeekView> saveWeek(String day, Map<String, dynamic> typed) async {
    try {
      return CrmWeekView(_body(await _dio.put('/crm-report/week', data: {...typed, 'week': day})));
    } catch (e) {
      throw AppException(e, action: 'save the weekly form');
    }
  }

  Future<CrmWeekView> weekAction(String day, String action, {String note = ''}) async {
    try {
      return CrmWeekView(_body(await _dio.post('/crm-report/week/$action', data: {'week': day, if (note.isNotEmpty) 'note': note})));
    } catch (e) {
      throw AppException(
        e,
        action: switch (action) {
          'submit' => 'submit the weekly report',
          'approve' => 'approve the week',
          _ => 'reopen the week',
        },
      );
    }
  }

  Future<void> saveMonthRemark(String month, String remark) async {
    try {
      await _dio.put('/crm-report/month-note', data: {'month': month, 'remark': remark});
    } catch (e) {
      throw AppException(e, action: 'save the month\'s remark');
    }
  }

  /// The report as a file (PDF or Excel), with the login header. → (file name, bytes)
  Future<(String, List<int>)> export(CrmPeriod p, String format) async {
    try {
      final res = await _dio.get<List<int>>(
        '/crm-report/export',
        queryParameters: {...p.toQuery(), 'format': format},
        options: Options(responseType: ResponseType.bytes, receiveTimeout: const Duration(minutes: 2)),
      );
      final m = RegExp(r'filename="?([^";]+)"?').firstMatch(res.headers.value('content-disposition') ?? '');
      return (m?.group(1) ?? 'CRM_Report.$format', res.data ?? const <int>[]);
    } catch (e) {
      throw AppException(e, action: 'download the report');
    }
  }

  /// One week's form as it was entered (any day of the week; format pdf | xlsx) → (file name, bytes).
  Future<(String, List<int>)> exportWeek(String day, String format) async {
    try {
      final res = await _dio.get<List<int>>(
        '/crm-report/week/export',
        queryParameters: {'week': day, 'format': format},
        options: Options(responseType: ResponseType.bytes, receiveTimeout: const Duration(minutes: 2)),
      );
      final m = RegExp(r'filename="?([^";]+)"?').firstMatch(res.headers.value('content-disposition') ?? '');
      return (m?.group(1) ?? 'CRM_Weekly_Report.$format', res.data ?? const <int>[]);
    } catch (e) {
      throw AppException(e, action: 'download the weekly report');
    }
  }
}

final crmReportServiceProvider = Provider<CrmReportService>((ref) => CrmReportService(ref.watch(dioProvider)));

final crmReportDashboardProvider = FutureProvider.autoDispose.family<CrmReportDashboard, CrmPeriod>(
  (ref, p) => ref.watch(crmReportServiceProvider).dashboard(p),
);

final crmRegisterProvider = FutureProvider.autoDispose.family<RegisterPage, RegisterQuery>(
  (ref, q) => ref.watch(crmReportServiceProvider).register(q),
);

/// The weekly form of the week holding [day].
final crmWeekProvider = FutureProvider.autoDispose.family<CrmWeekView, String>((ref, day) => ref.watch(crmReportServiceProvider).week(day));

/// Every register's key, in the report's order.
const kCrmRegisterKeys = [
  'support',
  'trials',
  'verification',
  'reviews',
  'bookings',
  'photos',
  'outsource',
  'shoots',
  'leave',
  'changes',
  'staff',
];

/// The registers that fill in from the ERP and also take rows added by hand: a row added there says why the ERP missed it, and the
/// server refuses one the ERP already has. (Verification forms and staff requests are only ever typed; trials, bookings and leave
/// only come from the ERP.)
const kCrmErpAndHandRegisters = {'support', 'reviews', 'photos', 'outsource', 'shoots', 'changes'};
