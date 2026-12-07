import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/providers/dio_provider.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/hr/offboarding/data/offboarding_models.dart';

class OffboardingService {
  final Dio _dio;
  OffboardingService(this._dio);

  Future<List<Offboarding>> getAll({String? status}) async {
    try {
      final res = await _dio.get('/offboarding', queryParameters: {'status': ?status});
      final raw = res.data is List ? res.data as List : const [];
      return raw.map((e) => Offboarding.fromJson(e as Map<String, dynamic>)).toList();
    } catch (e) {
      throw AppException(e, action: 'load offboarding');
    }
  }

  Future<void> create({
    required String employeeId,
    required String reason,
    DateTime? lastWorkingDay,
    String notes = '',
  }) async {
    try {
      await _dio.post('/offboarding', data: {
        'employeeId': employeeId,
        'reason': reason,
        if (lastWorkingDay != null) 'lastWorkingDay': lastWorkingDay.toIso8601String(),
        if (notes.trim().isNotEmpty) 'notes': notes.trim(),
      });
    } catch (e) {
      throw AppException(e, action: 'start offboarding');
    }
  }

  Future<void> update(
    String id, {
    List<ClearanceItem>? clearanceItems,
    double? finalSettlementAmount,
    bool? settlementPaid,
    bool? experienceLetterIssued,
    String? status,
    String? notes,
    bool forceComplete = false,
  }) async {
    try {
      final data = <String, dynamic>{};
      if (clearanceItems != null) data['clearanceItems'] = clearanceItems.map((c) => c.toJson()).toList();
      if (finalSettlementAmount != null) data['finalSettlementAmount'] = finalSettlementAmount;
      if (settlementPaid != null) data['settlementPaid'] = settlementPaid;
      if (experienceLetterIssued != null) data['experienceLetterIssued'] = experienceLetterIssued;
      if (status != null) data['status'] = status;
      if (notes != null) data['notes'] = notes;
      if (forceComplete) data['forceComplete'] = true;
      await _dio.put('/offboarding/$id', data: data);
    } catch (e) {
      throw AppException(e, action: 'update offboarding');
    }
  }

  /// Prorated final settlement for the exit month (no DB writes).
  Future<OffboardingSettlement> getSettlement(String id) async {
    try {
      final res = await _dio.get('/offboarding/$id/settlement');
      return OffboardingSettlement.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw AppException(e, action: 'load final settlement');
    }
  }

  /// Creates (or refreshes the draft) final salary slip for the exit month.
  Future<void> createSettlementSlip(String id) async {
    try {
      await _dio.post('/offboarding/$id/settlement/slip');
    } catch (e) {
      throw AppException(e, action: 'create final salary slip');
    }
  }

  /// Records an exit document as issued and ticks its checklist item (2026-12-03).
  Future<void> markDocumentIssued(String id, String key) async {
    try {
      await _dio.post('/offboarding/$id/documents/$key');
    } catch (e) {
      throw AppException(e, action: 'record the exit document');
    }
  }

  // ── Exit checklist templates (2026-12-03) ──
  Future<ClearanceTemplates> getTemplates() async {
    try {
      final res = await _dio.get('/offboarding/templates');
      return ClearanceTemplates.fromJson(Map<String, dynamic>.from(res.data as Map));
    } catch (e) {
      throw AppException(e, action: 'load the exit checklist templates');
    }
  }

  Future<void> saveTemplate({required String department, required List<ClearanceTemplateItem> items}) async {
    try {
      await _dio.put('/offboarding/templates', data: {
        'department': department,
        'items': items.map((i) => i.toJson()).toList(),
      });
    } catch (e) {
      throw AppException(e, action: 'save the exit checklist template');
    }
  }

  Future<void> deleteTemplate(String id) async {
    try {
      await _dio.delete('/offboarding/templates/$id');
    } catch (e) {
      throw AppException(e, action: 'delete the exit checklist template');
    }
  }

  Future<void> remove(String id) async {
    try {
      await _dio.delete('/offboarding/$id');
    } catch (e) {
      throw AppException(e, action: 'delete offboarding');
    }
  }
}

final offboardingServiceProvider =
    Provider<OffboardingService>((ref) => OffboardingService(ref.watch(dioProvider)));

final offboardingsProvider =
    FutureProvider<List<Offboarding>>((ref) => ref.watch(offboardingServiceProvider).getAll());

final clearanceTemplatesProvider =
    FutureProvider<ClearanceTemplates>((ref) => ref.watch(offboardingServiceProvider).getTemplates());

final offboardingSettlementProvider = FutureProvider.autoDispose.family<OffboardingSettlement, String>(
    (ref, id) => ref.watch(offboardingServiceProvider).getSettlement(id));
