import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/marketing/data/creative_models.dart';
import 'package:nizan_crm/features/marketing/data/team_models.dart';
import 'package:nizan_crm/features/marketing/services/team_service.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

/// The Creative Director dashboard (backend GET /api/creative/overview) and the few actions it takes in place: approve or send back a
/// gallery asset or a post, and give a marketing task to someone. Everything else opens the Marketing screen that owns it.
class CreativeService {
  CreativeService(this._dio);
  final Dio _dio;

  Future<T> _run<T>(String action, Future<T> Function() call) async {
    try {
      return await call();
    } catch (e) {
      throw AppException(e, action: action);
    }
  }

  Future<CreativeOverview> overview(TeamFilter f) => _run('load the Creative Director dashboard', () async {
    final res = await _dio.get('/creative/overview', queryParameters: {'from': f.fromDay, 'to': f.toDay, 'brand': f.brand.wire});
    return CreativeOverview.fromJson(Map<String, dynamic>.from(res.data as Map));
  });

  /// A gallery asset: approved, or back to editing.
  Future<void> decideAsset(String id, {required bool approve}) => _run(
    approve ? 'approve the asset' : 'send the asset back',
    () => _dio.put('/marketing/socials/assets/$id', data: {'stage': approve ? 'approved' : 'in_edit'}),
  );

  /// A post: In review → Scheduled (approved), or back to In production.
  Future<void> decidePost(String id, {required bool approve}) =>
      _run(approve ? 'approve the post' : 'send the post back', () => _dio.put('/content/$id', data: {'status': approve ? 'scheduled' : 'in-progress'}));

  Future<TaskAssignSetup> assignSetup() => _run('load the team', () async {
    final res = await _dio.get('/marketing/team/tasks', queryParameters: {'status': 'completed', 'scope': 'all'});
    return TaskAssignSetup.fromJson(Map<String, dynamic>.from(res.data as Map));
  });

  Future<void> createTask({
    required String title,
    required String assigneeId,
    String? dueDate,
    String priority = 'medium',
    String? groupId,
    String brand = 'main',
  }) => _run(
    'add the task',
    () => _dio.post(
      '/marketing/team/tasks',
      data: {'title': title, 'assigneeId': assigneeId, 'priority': priority, 'brand': brand, 'dueDate': ?dueDate, 'groupId': ?groupId},
    ),
  );

  Future<void> updateTask(String id, Map<String, dynamic> body) => _run('update the task', () => _dio.put('/marketing/team/tasks/$id', data: body));
}

final creativeServiceProvider = Provider<CreativeService>((ref) => CreativeService(ref.watch(dioProvider)));

/// The dashboard for the shared Marketing date range and brand ([teamFilterProvider]).
final creativeOverviewProvider = FutureProvider.autoDispose<CreativeOverview>(
  (ref) => ref.watch(creativeServiceProvider).overview(ref.watch(teamFilterProvider)),
  retry: (_, _) => null,
);

final taskAssignSetupProvider = FutureProvider.autoDispose<TaskAssignSetup>((ref) => ref.watch(creativeServiceProvider).assignSetup(), retry: (_, _) => null);

/// [TeamBrand] for the wire value, for a form that defaults to the dashboard's brand.
TeamBrand teamBrandOf(String wire) => TeamBrand.values.firstWhere((b) => b.wire == wire, orElse: () => TeamBrand.main);
