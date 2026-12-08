import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/providers/dio_provider.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/hr/onboarding/data/onboarding_models.dart';

class OnboardingService {
  final Dio _dio;
  OnboardingService(this._dio);

  Future<List<Onboarding>> getAll({String? status}) async {
    try {
      final res = await _dio.get('/onboarding', queryParameters: {'status': ?status});
      final raw = res.data is List ? res.data as List : const [];
      return raw.map((e) => Onboarding.fromJson(e as Map<String, dynamic>)).toList();
    } catch (e) {
      throw AppException(e, action: 'load onboarding');
    }
  }

  Future<void> create({
    required String employeeId,
    String? role,
    String? department,
    DateTime? joiningDate,
    List<OnboardingTask>? tasks,
    List<OnboardingDocument>? documents,
  }) async {
    try {
      final data = <String, dynamic>{'employeeId': employeeId};
      if (role != null) data['role'] = role;
      if (department != null) data['department'] = department;
      if (joiningDate != null) data['joiningDate'] = joiningDate.toIso8601String();
      if (tasks != null) data['tasks'] = tasks.map((t) => t.toJson()).toList();
      if (documents != null) data['documents'] = documents.map((d) => d.toJson()).toList();
      await _dio.post('/onboarding', data: data);
    } catch (e) {
      throw AppException(e, action: 'start onboarding');
    }
  }

  /// → the server's note when ticking the orientation step assigned (or could
  /// not assign) the department's orientation plan (2026-12-02), else null.
  Future<String?> update(
    String id, {
    List<OnboardingTask>? tasks,
    List<OnboardingDocument>? documents,
    String? status,
    String? role,
    String? department,
    DateTime? joiningDate,
  }) async {
    try {
      final data = <String, dynamic>{};
      if (tasks != null) data['tasks'] = tasks.map((t) => t.toJson()).toList();
      if (documents != null) data['documents'] = documents.map((d) => d.toJson()).toList();
      if (status != null) data['status'] = status;
      if (role != null) data['role'] = role;
      if (department != null) data['department'] = department;
      if (joiningDate != null) data['joiningDate'] = joiningDate.toIso8601String();
      final res = await _dio.put('/onboarding/$id', data: data);
      final body = res.data;
      return body is Map ? body['orientationNote'] as String? : null;
    } catch (e) {
      throw AppException(e, action: 'update onboarding');
    }
  }

  // ── Templates (2026-12-02) ──
  Future<OnboardingTemplates> getTemplates() async {
    try {
      final res = await _dio.get('/onboarding/templates');
      return OnboardingTemplates.fromJson(Map<String, dynamic>.from(res.data as Map));
    } catch (e) {
      throw AppException(e, action: 'load onboarding templates');
    }
  }

  Future<void> saveTemplate({
    required String department,
    required List<OnboardingTemplateStep> tasks,
    required List<OnboardingTemplateDoc> documents,
  }) async {
    try {
      await _dio.put('/onboarding/templates', data: {
        'department': department,
        'tasks': tasks.map((t) => t.toJson()).toList(),
        'documents': documents.map((d) => d.toJson()).toList(),
      });
    } catch (e) {
      throw AppException(e, action: 'save the onboarding template');
    }
  }

  Future<void> deleteTemplate(String id) async {
    try {
      await _dio.delete('/onboarding/templates/$id');
    } catch (e) {
      throw AppException(e, action: 'delete the onboarding template');
    }
  }

  Future<void> remove(String id) async {
    try {
      await _dio.delete('/onboarding/$id');
    } catch (e) {
      throw AppException(e, action: 'delete onboarding');
    }
  }
}

final onboardingServiceProvider =
    Provider<OnboardingService>((ref) => OnboardingService(ref.watch(dioProvider)));

final onboardingTemplatesProvider =
    FutureProvider<OnboardingTemplates>((ref) => ref.watch(onboardingServiceProvider).getTemplates());

final onboardingsProvider =
    FutureProvider<List<Onboarding>>((ref) => ref.watch(onboardingServiceProvider).getAll());
