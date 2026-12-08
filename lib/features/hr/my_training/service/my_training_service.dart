import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/hr/my_training/data/my_training_models.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

/// My Training — GET /api/lms/training/mine (only ever the signed-in employee's own).
class MyTrainingService {
  MyTrainingService(this._dio);
  final Dio _dio;

  Future<MyTrainingReport> mine() async {
    try {
      final res = await _dio.get('/lms/training/mine');
      return MyTrainingReport.fromJson(
        Map<String, dynamic>.from(res.data as Map),
      );
    } catch (e) {
      throw AppException(e, action: 'load your trainings');
    }
  }
}

final myTrainingServiceProvider = Provider<MyTrainingService>(
  (ref) => MyTrainingService(ref.watch(dioProvider)),
);

final myTrainingProvider = FutureProvider.autoDispose<MyTrainingReport>(
  (ref) => ref.watch(myTrainingServiceProvider).mine(),
);
