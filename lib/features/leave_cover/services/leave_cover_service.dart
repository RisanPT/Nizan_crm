import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/allocation/data/allocation_models.dart' show AllocationRefusal;
import 'package:nizan_crm/features/leave_cover/data/leave_cover.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

/// Emergency leave and leave cover — backend /api/leave/emergency and /api/leave-cover. Refusals in the server's words (a clash: code
/// ARTIST_CONFLICT with its problems) come back as [AllocationRefusal]; anything else as [AppException].
class LeaveCoverService {
  LeaveCoverService(this._dio);
  final Dio _dio;

  Future<T> _call<T>(String action, Future<Response<dynamic>> Function() call, T Function(Map<String, dynamic>) parse) async {
    try {
      final res = await call();
      return parse((res.data as Map).cast<String, dynamic>());
    } catch (e) {
      final refusal = AllocationRefusal.of(e);
      if (refusal != null) throw refusal;
      throw AppException(e, action: action);
    }
  }

  /// The body of an emergency leave: [employeeId] null = the signed-in artist herself.
  static Map<String, dynamic> emergencyBody({String? employeeId, required String fromDay, required String toDay, String halfDay = 'none', String reason = ''}) =>
      {'employeeId': ?employeeId, 'fromDate': fromDay, 'toDate': toDay, 'halfDay': halfDay, if (reason.isNotEmpty) 'reason': reason};

  /// What the leave would take her off (nothing is saved).
  Future<EmergencyPreview> previewEmergency(Map<String, dynamic> body) => _call('check the works', () => _dio.post('/leave/emergency/preview', data: body), EmergencyPreview.fromJson);

  /// Records the emergency leave (approved at once; her works go to the Artist Head). → the server's message.
  Future<String> raiseEmergency(Map<String, dynamic> body) => _call('report the emergency leave', () => _dio.post('/leave/emergency', data: body), (j) => '${j['message'] ?? 'Emergency leave recorded.'}');

  Future<CoverList> list({String status = 'open'}) => _call('load the works that need cover', () => _dio.get('/leave-cover', queryParameters: {'status': status}), CoverList.fromJson);
  Future<CoverSummary> summary() => _call('load the cover count', () => _dio.get('/leave-cover/summary'), CoverSummary.fromJson);
  Future<List<MyCoverLeave>> mine() => _call('load your leave', () => _dio.get('/leave-cover/mine'), (j) => [for (final l in (j['leaves'] as List? ?? const [])) if (l is Map) MyCoverLeave.fromJson(l.cast<String, dynamic>())]);
  Future<CoverCandidates> candidates(String caseId) => _call('load who can cover', () => _dio.get('/leave-cover/$caseId/candidates'), CoverCandidates.fromJson);

  /// Puts [employeeId] on the work in her place; [confirmConflicts] answers "assign anyway" to a clash the server reported.
  Future<CoverCase> assign(String caseId, String employeeId, {bool confirmConflicts = false}) => _call(
        'put the artist on the work',
        () => _dio.post('/leave-cover/$caseId/assign', data: {'employeeId': employeeId}, options: confirmConflicts ? Options(headers: {'X-Confirm-Artist-Conflict': '1'}) : null),
        (j) => CoverCase.fromJson((j['case'] as Map).cast<String, dynamic>()),
      );

  /// Marks it handled without a swap here; [note] says how.
  Future<void> close(String caseId, String note) => _call('mark it handled', () => _dio.post('/leave-cover/$caseId/close', data: {'note': note}), (_) {});

  /// Records that the client was told of the new artist (the message goes from the person's own WhatsApp).
  Future<CoverCase> clientTold(String caseId) => _call('mark the client told', () => _dio.post('/leave-cover/$caseId/client-told'), (j) => CoverCase.fromJson((j['case'] as Map).cast<String, dynamic>()));

  /// Fleet: works with a driver / vehicle whose artist is on leave or changed.
  Future<CoverFleetList> fleet() => _call('load the trips to re-check', () => _dio.get('/leave-cover/fleet'), CoverFleetList.fromJson);

  /// Fleet re-checked the trip.
  Future<void> fleetChecked(String caseId) => _call('mark the trip checked', () => _dio.post('/leave-cover/$caseId/fleet-checked'), (_) {});

  /// Emergency leaves that start in [from]..[to] ('YYYY-MM-DD') per artist.
  Future<CoverReport> report(String from, String to) => _call('load the emergency leave report', () => _dio.get('/leave-cover/report', queryParameters: {'from': from, 'to': to}), CoverReport.fromJson);
}

final leaveCoverServiceProvider = Provider<LeaveCoverService>((ref) => LeaveCoverService(ref.watch(dioProvider)));

/// The cover list: 'open' or 'done'.
final coverListProvider = FutureProvider.autoDispose.family<CoverList, String>((ref, status) => ref.watch(leaveCoverServiceProvider).list(status: status), retry: (_, _) => null);

/// The banner's numbers (a login that may not see the list gets an error — the banner then stays away).
final coverSummaryProvider = FutureProvider.autoDispose<CoverSummary>((ref) => ref.watch(leaveCoverServiceProvider).summary(), retry: (_, _) => null);

final coverCandidatesProvider = FutureProvider.autoDispose.family<CoverCandidates, String>((ref, id) => ref.watch(leaveCoverServiceProvider).candidates(id), retry: (_, _) => null);

/// The signed-in artist's emergency leave still running (My Works).
final myCoverProvider = FutureProvider.autoDispose<List<MyCoverLeave>>((ref) => ref.watch(leaveCoverServiceProvider).mine(), retry: (_, _) => null);

/// Fleet's re-check list (a login that may not see it gets an error — the banner then stays away).
final coverFleetProvider = FutureProvider.autoDispose<CoverFleetList>((ref) => ref.watch(leaveCoverServiceProvider).fleet(), retry: (_, _) => null);

/// The emergency leave report for a range: (from, to).
final coverReportProvider = FutureProvider.autoDispose.family<CoverReport, (String, String)>((ref, r) => ref.watch(leaveCoverServiceProvider).report(r.$1, r.$2), retry: (_, _) => null);

/// After a change: the list, the banner and the artist's own strip read again. Not the stand-ins: each "Find cover" sheet reads its
/// own afresh (auto-dispose) — re-reading here would ask again for a case just covered while its sheet is still closing (a 409).
void refreshCover(WidgetRef ref) {
  ref.invalidate(coverListProvider);
  ref.invalidate(coverSummaryProvider);
  ref.invalidate(myCoverProvider);
  ref.invalidate(coverFleetProvider);
  ref.invalidate(coverReportProvider);
}
