import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/providers/dio_provider.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/hr/lms/data/lms_models.dart';
import 'package:nizan_crm/features/marketing/presentation/media/media_stream.dart';

class LmsService {
  final Dio _dio;
  LmsService(this._dio);

  Future<List<Course>> getCourses() async {
    try {
      final res = await _dio.get('/lms/courses');
      final raw = res.data is List ? res.data as List : const [];
      return raw.map((e) => Course.fromJson(e as Map<String, dynamic>)).toList();
    } catch (e) {
      throw AppException(e, action: 'load courses');
    }
  }

  Future<void> saveCourse(Map<String, dynamic> body, {String? id}) async {
    try {
      if (id == null) {
        await _dio.post('/lms/courses', data: body);
      } else {
        await _dio.put('/lms/courses/$id', data: body);
      }
    } catch (e) {
      throw AppException(e, action: 'save course');
    }
  }

  Future<void> deleteCourse(String id) async {
    try {
      await _dio.delete('/lms/courses/$id');
    } catch (e) {
      throw AppException(e, action: 'delete course');
    }
  }

  Future<List<Enrollment>> getMyEnrollments() async {
    try {
      final res = await _dio.get('/lms/enrollments/mine');
      final raw = res.data is List ? res.data as List : const [];
      return raw.map((e) => Enrollment.fromJson(e as Map<String, dynamic>)).toList();
    } catch (e) {
      throw AppException(e, action: 'load my learning');
    }
  }

  Future<void> enroll(String courseId) async {
    try {
      await _dio.post('/lms/enroll', data: {'courseId': courseId});
    } catch (e) {
      throw AppException(e, action: 'enrol in course');
    }
  }

  Future<void> updateProgress(String enrollmentId, {int? progress, String? status}) async {
    try {
      final data = <String, dynamic>{};
      if (progress != null) data['progress'] = progress;
      if (status != null) data['status'] = status;
      await _dio.put('/lms/enrollments/$enrollmentId', data: data);
    } catch (e) {
      throw AppException(e, action: 'update progress');
    }
  }

  Future<void> unenroll(String enrollmentId) async {
    try {
      await _dio.delete('/lms/enrollments/$enrollmentId');
    } catch (e) {
      throw AppException(e, action: 'leave course');
    }
  }

  // ── Orientation Plans (1-Week Doc & Role Syllabus) ─────────────────────────
  Future<List<OrientationPlan>> getOrientationPlans() async {
    try {
      final res = await _dio.get('/lms/orientations/plans');
      final raw = res.data is List ? res.data as List : const [];
      return raw.map((e) => OrientationPlan.fromJson(e as Map<String, dynamic>)).toList();
    } catch (e) {
      throw AppException(e, action: 'load orientation plans');
    }
  }

  /// → the saved plan's id (a new plan's id is needed to upload its PDF).
  Future<String?> saveOrientationPlan(Map<String, dynamic> body, {String? id}) async {
    try {
      final res = id == null
          ? await _dio.post('/lms/orientations/plans', data: body)
          : await _dio.put('/lms/orientations/plans/$id', data: body);
      final data = res.data;
      return (data is Map ? data['_id'] as String? : null) ?? id;
    } catch (e) {
      throw AppException(e, action: 'save orientation plan');
    }
  }

  /// Uploads / replaces the plan's orientation PDF (HR only). → the updated plan.
  Future<OrientationPlan> uploadOrientationPdf(String planId, List<int> bytes, String filename) async {
    try {
      final form = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: filename, contentType: DioMediaType('application', 'pdf')),
      });
      final res = await _dio.post('/lms/orientations/plans/$planId/document', data: form);
      return OrientationPlan.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw AppException(e, action: 'upload the orientation PDF');
    }
  }

  // ── Training & LMS (2026-12-04) ──
  MultipartFile _file(List<int> bytes, String name, String type, String sub) =>
      MultipartFile.fromBytes(bytes, filename: name, contentType: DioMediaType(type, sub));

  Future<void> uploadCourseCover(String courseId, List<int> bytes, String filename) async {
    try {
      final ext = filename.toLowerCase().split('.').last;
      await _dio.post('/lms/courses/$courseId/cover',
          data: FormData.fromMap({'file': _file(bytes, filename, 'image', ext == 'jpg' ? 'jpeg' : ext)}));
    } catch (e) {
      throw AppException(e, action: 'upload the cover photo');
    }
  }

  Future<void> uploadCoursePresentation(String courseId, List<int> bytes, String filename) async {
    try {
      final pdf = filename.toLowerCase().endsWith('.pdf');
      await _dio.post('/lms/courses/$courseId/presentation',
          data: FormData.fromMap({'file': _file(bytes, filename, 'application', pdf ? 'pdf' : 'octet-stream')}));
    } catch (e) {
      throw AppException(e, action: 'upload the presentation');
    }
  }

  Future<void> removeCoursePresentation(String courseId) async {
    try {
      await _dio.delete('/lms/courses/$courseId/presentation');
    } catch (e) {
      throw AppException(e, action: 'remove the presentation');
    }
  }

  /// Where to play a module's Dropbox video (2026-12-04): straight from Dropbox when the file
  /// is in the connected Dropbox, else through our server; or why Dropbox refuses it.
  Future<MediaStreamLink> moduleVideo(String courseId, int index) async {
    try {
      final res = await _dio.get('/lms/courses/$courseId/modules/$index/video', queryParameters: {'probe': '1'});
      return MediaStreamLink.fromJson(Map<String, dynamic>.from(res.data as Map), _dio.options.baseUrl);
    } on DioException catch (e) {
      final data = e.response?.data;
      if (data is Map && '${data['message'] ?? ''}'.isNotEmpty) {
        return MediaStreamLink(ok: false, code: '${data['code'] ?? ''}', message: '${data['message']}');
      }
      throw AppException(e, action: 'open the video');
    }
  }

  static String coursePresentationUrl(String courseId, String token) =>
      '$apiBaseUrl/lms/courses/$courseId/presentation?token=${Uri.encodeQueryComponent(token)}';

  Future<List<TrainingRow>> getTrainings() async {
    try {
      final res = await _dio.get('/lms/training');
      final raw = res.data is List ? res.data as List : const [];
      return raw.map((e) => TrainingRow.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (e) {
      throw AppException(e, action: 'load trainings');
    }
  }

  /// → the server's message, e.g. "Training assigned to 3 trainees".
  Future<String> assignTraining({
    required String courseId,
    required String trainerId,
    required List<String> traineeIds,
    required DateTime date,
    required String time,
    String notes = '',
  }) async {
    try {
      final res = await _dio.post('/lms/training', data: {
        'courseId': courseId,
        'trainerId': trainerId,
        'traineeIds': traineeIds,
        'date': DateTime(date.year, date.month, date.day, 12).toIso8601String(),
        'time': time,
        if (notes.trim().isNotEmpty) 'notes': notes.trim(),
      });
      return '${(res.data as Map?)?['message'] ?? 'Training assigned'}';
    } catch (e) {
      throw AppException(e, action: 'assign training');
    }
  }

  /// Moves the training one step on. [from] is the step the screen showed (2026-12-17): when it has moved on since (a stale button, a
  /// double tap) the server answers 409 "This training changed — look again." and nothing moves.
  Future<void> advanceTraining(String id, {String from = ''}) async {
    try {
      await _dio.post('/lms/training/$id/advance', data: {if (from.isNotEmpty) 'from': from});
    } catch (e) {
      throw AppException(e, action: 'update the training');
    }
  }

  /// Sends the "training assigned" WhatsApp to the trainee again (e.g. after their number was fixed on the staff profile).
  Future<void> resendTrainingWhatsApp(String id) async {
    try {
      await _dio.post('/lms/training/$id/whatsapp');
    } catch (e) {
      throw AppException(e, action: 'send the WhatsApp');
    }
  }

  /// The trainer's "training assigned" WhatsApp again — one message naming every trainee of that course + slot.
  Future<void> resendTrainerWhatsApp(String id) async {
    try {
      await _dio.post('/lms/training/$id/whatsapp-trainer');
    } catch (e) {
      throw AppException(e, action: 'send the WhatsApp to the trainer');
    }
  }

  /// Sends it back to In training; [from] as for [advanceTraining].
  Future<void> reopenTraining(String id, {String from = ''}) async {
    try {
      await _dio.post('/lms/training/$id/reopen', data: {if (from.isNotEmpty) 'from': from});
    } catch (e) {
      throw AppException(e, action: 'reopen the training');
    }
  }

  Future<void> addTrainingPhoto(String id, List<int> bytes, String filename) async {
    try {
      final ext = filename.toLowerCase().split('.').last;
      await _dio.post('/lms/training/$id/photos',
          data: FormData.fromMap({'file': _file(bytes, filename, 'image', ext == 'jpg' ? 'jpeg' : ext)}));
    } catch (e) {
      throw AppException(e, action: 'upload the photo');
    }
  }

  Future<void> removeTrainingPhoto(String id, String url) async {
    try {
      await _dio.delete('/lms/training/$id/photos', data: {'url': url});
    } catch (e) {
      throw AppException(e, action: 'remove the photo');
    }
  }

  Future<void> deleteTraining(String id) async {
    try {
      await _dio.delete('/lms/training/$id');
    } catch (e) {
      throw AppException(e, action: 'delete the training');
    }
  }

  Future<List<LearningPath>> getPaths() async {
    try {
      final res = await _dio.get('/lms/paths');
      final raw = res.data is List ? res.data as List : const [];
      return raw.map((e) => LearningPath.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (e) {
      throw AppException(e, action: 'load learning paths');
    }
  }

  Future<void> savePath({String? id, required String title, String role = '', String description = '', required List<String> courseIds}) async {
    try {
      final body = {'title': title, 'role': role, 'description': description, 'courseIds': courseIds};
      if (id == null) {
        await _dio.post('/lms/paths', data: body);
      } else {
        await _dio.put('/lms/paths/$id', data: body);
      }
    } catch (e) {
      throw AppException(e, action: 'save the learning path');
    }
  }

  Future<void> deletePath(String id) async {
    try {
      await _dio.delete('/lms/paths/$id');
    } catch (e) {
      throw AppException(e, action: 'delete the learning path');
    }
  }

  Future<String> assignPath(String id, {required String trainerId, required List<String> traineeIds, required DateTime date, required String time}) async {
    try {
      final res = await _dio.post('/lms/paths/$id/assign', data: {
        'trainerId': trainerId,
        'traineeIds': traineeIds,
        'date': DateTime(date.year, date.month, date.day, 12).toIso8601String(),
        'time': time,
      });
      return '${(res.data as Map?)?['message'] ?? 'Path assigned'}';
    } catch (e) {
      throw AppException(e, action: 'assign the learning path');
    }
  }

  /// Auto-fill (2026-12-03): the server reads an orientation PDF into
  /// {roleTitle, overview, days, successChecklist, followUps, warnings}. Saves nothing.
  Future<Map<String, dynamic>> parseOrientationPdf(List<int> bytes, String filename) async {
    try {
      final form = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: filename, contentType: DioMediaType('application', 'pdf')),
      });
      final res = await _dio.post('/lms/orientations/parse-pdf', data: form);
      return Map<String, dynamic>.from(res.data as Map);
    } catch (e) {
      throw AppException(e, action: 'read the orientation PDF');
    }
  }

  /// Removes the plan's orientation PDF (HR only).
  Future<void> removeOrientationPdf(String planId) async {
    try {
      await _dio.delete('/lms/orientations/plans/$planId/document');
    } catch (e) {
      throw AppException(e, action: 'remove the orientation PDF');
    }
  }

  /// Browser link that opens the plan's PDF through the server (signed in via ?token=).
  static String orientationPdfUrl(String planId, String token, {bool download = false}) =>
      '$apiBaseUrl/lms/orientations/plans/$planId/document?token=${Uri.encodeQueryComponent(token)}${download ? '&download=1' : ''}';

  /// Deletes a plan (HR only). Orientations already running keep their days.
  Future<void> deleteOrientationPlan(String id) async {
    try {
      await _dio.delete('/lms/orientations/plans/$id');
    } catch (e) {
      throw AppException(e, action: 'delete the orientation plan');
    }
  }

  Future<List<OrientationAssignment>> getActiveOrientations() async {
    try {
      final res = await _dio.get('/lms/orientations/active');
      final raw = res.data is List ? res.data as List : const [];
      return raw.map((e) => OrientationAssignment.fromJson(e as Map<String, dynamic>)).toList();
    } catch (e) {
      throw AppException(e, action: 'load active orientations');
    }
  }

  Future<void> assignOrientation({
    required String employeeId,
    String? planId,
    String? trainerName,
  }) async {
    try {
      await _dio.post('/lms/orientations/assign', data: {
        'employeeId': employeeId,
        'planId': ?planId,
        'trainerName': ?trainerName,
      });
    } catch (e) {
      throw AppException(e, action: 'assign orientation');
    }
  }

  Future<void> updateOrientationProgress(
    String id, {
    int? currentDay,
    String? status,
    int? signOffDay,
    bool? signedOff,
    List<Map<String, dynamic>>? days,
  }) async {
    try {
      final data = <String, dynamic>{};
      if (currentDay != null) data['currentDay'] = currentDay;
      if (status != null) data['status'] = status;
      if (signOffDay != null) data['signOffDay'] = signOffDay;
      if (signedOff != null) data['signedOff'] = signedOff;
      if (days != null) data['days'] = days;
      await _dio.put('/lms/orientations/active/$id', data: data);
    } catch (e) {
      throw AppException(e, action: 'update orientation progress');
    }
  }
}

final lmsServiceProvider = Provider<LmsService>((ref) => LmsService(ref.watch(dioProvider)));

final trainingsProvider = FutureProvider<List<TrainingRow>>((ref) => ref.watch(lmsServiceProvider).getTrainings());
final learningPathsProvider = FutureProvider<List<LearningPath>>((ref) => ref.watch(lmsServiceProvider).getPaths());

final coursesProvider = FutureProvider<List<Course>>((ref) => ref.watch(lmsServiceProvider).getCourses());

final myEnrollmentsProvider =
    FutureProvider<List<Enrollment>>((ref) => ref.watch(lmsServiceProvider).getMyEnrollments());

final orientationPlansProvider =
    FutureProvider<List<OrientationPlan>>((ref) => ref.watch(lmsServiceProvider).getOrientationPlans());

final activeOrientationsProvider =
    FutureProvider<List<OrientationAssignment>>((ref) => ref.watch(lmsServiceProvider).getActiveOrientations());
