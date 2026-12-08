import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

// HR'S PAY REVIEW OF AN EMERGENCY LEAVE — backend /api/leave/pay-reviews, /api/leave/:id/pay-options, /api/leave/:id/pay-review
// (controllers/leavePayReviewController.js). An emergency leave is approved at once; HR then settles each one: from her balance of a
// paid leave type (the first days, as many as it covers — the rest loss of pay, split off as a second leave), or all loss of pay.

String _s(Object? v) => v == null ? '' : '$v';
int _i(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
double _d(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
Map<String, dynamic> _m(Object? v) => v is Map ? v.cast<String, dynamic>() : const <String, dynamic>{};
List<Map<String, dynamic>> _l(Object? v) => [for (final x in (v as List? ?? const [])) if (x is Map) x.cast<String, dynamic>()];

/// 2.0 → '2', 1.5 → '1.5'.
String payNum(num v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);
String payDays(num v) => '${payNum(v)} ${v == 1 ? 'day' : 'days'}';

class PayReviewLeave {
  const PayReviewLeave({
    required this.id,
    this.employeeId = '',
    this.employeeName = '',
    this.department = '',
    this.fromDay = '',
    this.toDay = '',
    this.days = 0,
    this.halfDay = 'none',
    this.reason = '',
    this.leaveTypeName = '',
    this.reportedByName = '',
    this.status = 'pending',
    this.mode = '',
    this.paidDays = 0,
    this.lopDays = 0,
    this.paidTypeName = '',
    this.note = '',
    this.reviewedByName = '',
    this.reviewedAt,
    this.works = 0,
    this.covered = 0,
  });
  final String id, employeeId, employeeName, department, fromDay, toDay, halfDay, reason, leaveTypeName, reportedByName, status, mode, paidTypeName, note, reviewedByName;
  final double days, paidDays, lopDays;
  final DateTime? reviewedAt;
  final int works, covered;
  bool get done => status == 'done';

  /// "2 days Casual Leave, 1 day loss of pay".
  String get outcomeText => [if (paidDays > 0) '${payDays(paidDays)} $paidTypeName'.trim(), if (lopDays > 0) '${payDays(lopDays)} loss of pay'].join(', ');

  factory PayReviewLeave.fromJson(Map<String, dynamic> j) {
    final p = _m(j['payReview']);
    return PayReviewLeave(
      id: _s(j['id']),
      employeeId: _s(j['employeeId']),
      employeeName: _s(j['employeeName']),
      department: _s(j['department']),
      fromDay: _s(j['fromDay']),
      toDay: _s(j['toDay']),
      days: _d(j['days']),
      halfDay: _s(j['halfDay']).isEmpty ? 'none' : _s(j['halfDay']),
      reason: _s(j['reason']),
      leaveTypeName: _s(j['leaveTypeName']),
      reportedByName: _s(j['reportedByName']),
      status: _s(p['status']).isEmpty ? 'pending' : _s(p['status']),
      mode: _s(p['mode']),
      paidDays: _d(p['paidDays']),
      lopDays: _d(p['lopDays']),
      paidTypeName: _s(p['paidTypeName']),
      note: _s(p['note']),
      reviewedByName: _s(p['reviewedByName']),
      reviewedAt: DateTime.tryParse(_s(p['reviewedAt']))?.toLocal(),
      works: _i(j['works']),
      covered: _i(j['covered']),
    );
  }
}

class PayReviewList {
  const PayReviewList({this.leaves = const [], this.pending = 0});
  final List<PayReviewLeave> leaves;
  final int pending;
  factory PayReviewList.fromJson(Map<String, dynamic> j) =>
      PayReviewList(leaves: [for (final l in _l(j['leaves'])) PayReviewLeave.fromJson(l)], pending: _i(_m(j['counts'])['pending']));
}

/// What one paid leave type's balance pays of the leave.
class PayTypeOption {
  const PayTypeOption({required this.leaveTypeId, required this.name, this.code = '', this.unlimited = false, this.available, this.paidDays = 0, this.lopDays = 0});
  final String leaveTypeId, name, code;
  final bool unlimited;
  final double? available;
  final double paidDays, lopDays;
  factory PayTypeOption.fromJson(Map<String, dynamic> j) => PayTypeOption(
        leaveTypeId: _s(j['leaveTypeId']),
        name: _s(j['name']),
        code: _s(j['code']),
        unlimited: j['unlimited'] == true,
        available: j['available'] is num ? (j['available'] as num).toDouble() : null,
        paidDays: _d(j['paidDays']),
        lopDays: _d(j['lopDays']),
      );
}

class PayOptions {
  const PayOptions({required this.leave, this.workingDays = const [], this.unpaidTypeName, this.types = const []});
  final PayReviewLeave leave;
  final List<String> workingDays;

  /// The unpaid (LWP) type's name — null when there is none (loss of pay can't be recorded until one is added).
  final String? unpaidTypeName;
  final List<PayTypeOption> types;
  factory PayOptions.fromJson(Map<String, dynamic> j) {
    final u = j['unpaidType'];
    return PayOptions(
      leave: PayReviewLeave.fromJson(_m(j['leave'])),
      workingDays: [for (final d in (j['workingDays'] as List? ?? const [])) _s(d)],
      unpaidTypeName: u is Map ? _s(u['name']) : null,
      types: [for (final t in _l(j['types'])) PayTypeOption.fromJson(t)],
    );
  }
}

class PayReviewService {
  PayReviewService(this._dio);
  final Dio _dio;

  Future<PayReviewList> list({String status = 'pending'}) async {
    try {
      final res = await _dio.get('/leave/pay-reviews', queryParameters: {'status': status});
      return PayReviewList.fromJson(_m(res.data));
    } catch (e) {
      throw AppException(e, action: 'load the emergency leaves to review');
    }
  }

  Future<PayOptions> options(String id) async {
    try {
      final res = await _dio.get('/leave/$id/pay-options');
      return PayOptions.fromJson(_m(res.data));
    } catch (e) {
      throw AppException(e, action: 'load the pay options');
    }
  }

  /// [mode] 'balance' (from [leaveTypeId]'s balance, the rest loss of pay) or 'lop'. → the server's message.
  Future<String> review(String id, {required String mode, String? leaveTypeId, String note = ''}) async {
    try {
      final res = await _dio.post('/leave/$id/pay-review', data: {'mode': mode, 'leaveTypeId': ?leaveTypeId, if (note.trim().isNotEmpty) 'note': note.trim()});
      return _s(_m(res.data)['message']);
    } catch (e) {
      throw AppException(e, action: 'save the pay review');
    }
  }
}

final payReviewServiceProvider = Provider<PayReviewService>((ref) => PayReviewService(ref.watch(dioProvider)));

/// Emergency leaves for HR's pay review: 'pending' or 'done'. A login off the leave desk gets an error (the strip then stays away).
final payReviewsProvider = FutureProvider.autoDispose.family<PayReviewList, String>((ref, status) {
  ref.watch(authSessionProvider.select((s) => s?.userId));
  return ref.watch(payReviewServiceProvider).list(status: status);
}, retry: (_, _) => null);

final payOptionsProvider = FutureProvider.autoDispose.family<PayOptions, String>((ref, id) => ref.watch(payReviewServiceProvider).options(id), retry: (_, _) => null);
