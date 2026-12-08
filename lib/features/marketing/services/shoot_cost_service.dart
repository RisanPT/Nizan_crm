import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/marketing/data/shoot_cost_models.dart';
import 'package:nizan_crm/features/marketing/data/team_models.dart';
import 'package:nizan_crm/features/marketing/services/portfolio_service.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

/// A shoot's Cost & Approval. The team changes the cost lines and sends the cost (/api/marketing/portfolio/shoots/:id/cost); Finance
/// reads what waits and the Finance Head decides (/api/shoot-costs). A refusal the server explains (400/403/404/409) comes back as a
/// [TeamRefusal] with its message.
class ShootCostService {
  ShootCostService(this._dio);
  final Dio _dio;

  Future<T> _call<T>(String action, Future<Response<dynamic>> Function() call, T Function(Map<String, dynamic>) parse) async {
    try {
      final res = await call();
      return parse(res.data is Map ? Map<String, dynamic>.from(res.data as Map) : <String, dynamic>{});
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final data = e.response?.data;
      if (status != null && [400, 403, 404, 409].contains(status) && data is Map && data['message'] != null) throw TeamRefusal(data['message'].toString(), field: data['field']?.toString(), status: status);
      throw AppException(e, action: action);
    } catch (e) {
      throw AppException(e, action: action);
    }
  }

  static ShootCost _cost(Map<String, dynamic> j) => ShootCost.fromJson(Map<String, dynamic>.from((j['cost'] as Map?) ?? const {}));

  /// The shoot's other cost lines as typed ({category, label, amount} — the server reads '25,000' and says what is wrong). The vendors'
  /// amounts are set in the plan. While the cost waits, what is asked follows them.
  Future<ShootCost> saveLines(String shootId, List<Map<String, dynamic>> lines) =>
      _call('save the costs', () => _dio.put('/marketing/portfolio/shoots/$shootId/cost', data: {'costLines': lines}), _cost);

  /// Send the cost to the Finance Head ([reason]: why an approved cost went up).
  Future<ShootCost> send(String shootId, {String reason = ''}) =>
      _call('send the cost', () => _dio.post('/marketing/portfolio/shoots/$shootId/cost/request', data: {if (reason.trim().isNotEmpty) 'reason': reason.trim()}), _cost);

  /// The shoot costs waiting for the Finance Head.
  Future<List<PendingShootCost>> pending() =>
      _call('load the shoot costs', () => _dio.get('/shoot-costs/pending'), (j) => ((j['items'] as List?) ?? const []).map((e) => PendingShootCost.fromJson(Map<String, dynamic>.from(e as Map))).toList());

  /// Approve ([amount]: lower than asked, or null for what was asked) or send back with what to change. [seen] = the amount on screen —
  /// the server refuses when the team changed it meanwhile.
  Future<ShootCost> decide(String shootId, {required bool approve, int? amount, String note = '', required int seen}) => _call(
        'decide the shoot cost',
        () => _dio.post('/shoot-costs/$shootId/decision', data: {'decision': approve ? 'approve' : 'return', 'amount': ?amount, if (note.trim().isNotEmpty) 'note': note.trim(), 'seen': seen}),
        _cost,
      );
}

final shootCostServiceProvider = Provider<ShootCostService>((ref) => ShootCostService(ref.watch(dioProvider)));

/// Finance → Project budgets → Marketing shoots.
final pendingShootCostsProvider = FutureProvider.autoDispose<List<PendingShootCost>>((ref) => ref.watch(shootCostServiceProvider).pending(), retry: (_, _) => null);

/// After a cost change or a decision: the shoot, its planner rows and the Finance queue read again.
void refreshShootCosts(WidgetRef ref) {
  ref.invalidate(pendingShootCostsProvider);
  refreshPortfolio(ref);
}
