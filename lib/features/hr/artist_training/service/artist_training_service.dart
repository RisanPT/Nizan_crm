import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/hr/artist_training/data/artist_training_models.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

// HRMS → Artist Training (backend /api/lms/artist-training; a training is assigned with the LMS's own POST /api/lms/training —
// controllers/trainingController.js).
class ArtistTrainingService {
  ArtistTrainingService(this._dio);
  final Dio _dio;

  Future<ArtistTrainingReport> report(AtPeriod p, AtFilter f) async {
    try {
      final res = await _dio.get(
        '/lms/artist-training',
        queryParameters: {
          'from': p.from,
          'to': p.to,
          if (f.type.isNotEmpty) 'type': f.type,
          if (f.reason.isNotEmpty) 'reason': f.reason,
          if (f.person.isNotEmpty) 'person': f.person,
          if (f.untrained) 'untrained': '1',
        },
      );
      return ArtistTrainingReport.fromJson(
        Map<String, dynamic>.from(res.data as Map),
      );
    } catch (e) {
      throw AppException(e, action: 'load the rejected photos & videos');
    }
  }

  Future<ArtistTrainingPerson> person(String employeeId, AtPeriod p) async {
    try {
      final res = await _dio.get(
        '/lms/artist-training/person/$employeeId',
        queryParameters: {'from': p.from, 'to': p.to},
      );
      return ArtistTrainingPerson.fromJson(
        Map<String, dynamic>.from(res.data as Map),
      );
    } catch (e) {
      throw AppException(e, action: "load this person's training");
    }
  }

  /// One training for one person: the course, who trains her, the day (and time), a note of what for.
  Future<void> assignTraining({
    required String courseId,
    required String trainerId,
    required String traineeId,
    required DateTime date,
    String time = '',
    String notes = '',
    String portfolioItemId = '',
  }) async {
    String two(int n) => n.toString().padLeft(2, '0');
    try {
      await _dio.post(
        '/lms/training',
        data: {
          'courseId': courseId,
          'trainerId': trainerId,
          'traineeIds': [traineeId],
          'date': '${date.year}-${two(date.month)}-${two(date.day)}',
          if (time.isNotEmpty) 'time': time,
          if (notes.trim().isNotEmpty) 'notes': notes.trim(),
          // the rejected photo / video it answers: the artist sees it on My Training
          if (portfolioItemId.isNotEmpty) 'portfolioItemId': portfolioItemId,
        },
      );
    } catch (e) {
      throw AppException(e, action: 'assign the training');
    }
  }
}

final artistTrainingServiceProvider = Provider<ArtistTrainingService>(
  (ref) => ArtistTrainingService(ref.watch(dioProvider)),
);

final artistTrainingProvider = FutureProvider.autoDispose
    .family<ArtistTrainingReport, ({AtPeriod period, AtFilter filter})>(
      (ref, q) =>
          ref.watch(artistTrainingServiceProvider).report(q.period, q.filter),
    );

final artistTrainingPersonProvider = FutureProvider.autoDispose
    .family<ArtistTrainingPerson, ({String id, AtPeriod period})>(
      (ref, q) =>
          ref.watch(artistTrainingServiceProvider).person(q.id, q.period),
    );
