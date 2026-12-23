import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

/// What the bride filled in on her booking page (server: /api/client-journey/booking/:id/details and /work-details). The CRM approves
/// it and records voice notes; the booking's artists see only what was approved.
String _s(Object? v) => v?.toString() ?? '';
int _i(Object? v) => (v as num?)?.toInt() ?? 0;
DateTime? _d(Object? v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
List<T> _list<T>(Object? v, T Function(Map<String, dynamic>) f) =>
    [for (final x in (v as List? ?? const [])) if (x is Map) f(Map<String, dynamic>.from(x))];

class BridalRow {
  BridalRow.fromJson(Map<String, dynamic> j) : label = _s(j['label']), value = _s(j['value']), link = _s(j['link']);
  final String label, value, link;
}

class BridalGroup {
  BridalGroup.fromJson(Map<String, dynamic> j) : title = _s(j['title']), rows = _list(j['rows'], BridalRow.fromJson);
  final String title;
  final List<BridalRow> rows;
}

class BridalPhoto {
  BridalPhoto.fromJson(Map<String, dynamic> j)
      : id = _s(j['id']), label = _s(j['label']), url = _s(j['url']), status = _s(j['status']), reason = _s(j['reason']);
  final String id, label, url, status, reason;
}

class BridalVoice {
  BridalVoice.fromJson(Map<String, dynamic> j)
      : id = _s(j['id']), url = _s(j['url']), durationMs = _i(j['durationMs']), dayLabel = _s(j['dayLabel']), byName = _s(j['byName']), at = _d(j['at']);
  final String id, url, dayLabel, byName;
  final int durationMs;
  final DateTime? at;
}

class BridalCheck {
  BridalCheck.fromJson(Map<String, dynamic> j) : name = _s(j['name']), current = j['current'] == true;
  final String name;
  final bool current;
}

class BridalRequest {
  BridalRequest.fromJson(Map<String, dynamic> j) : kind = _s(j['kind']), note = _s(j['note']), caseId = _s(j['caseId']), at = _d(j['at']);
  final String kind, note, caseId;
  final DateTime? at;
}

/// The CRM's view.
class BridalDetails {
  BridalDetails.fromJson(Map<String, dynamic> j)
      : submittedAt = _d(j['submittedAt']),
        confirmedAt = _d(j['confirmedAt']),
        approvedAt = _d(j['approvedAt']),
        approvedByName = _s(j['approvedByName']),
        rev = _i(j['rev']),
        waiting = j['waiting'] == true,
        answersWaiting = j['answersWaiting'] == true,
        canWrite = j['canWrite'] == true,
        extraPhone = _s(j['extraPhone']),
        missing = [for (final x in (j['missing'] as List? ?? const [])) _s(x)],
        answers = _list(j['answers'], BridalGroup.fromJson),
        photos = _list(j['photos'], BridalPhoto.fromJson),
        voices = _list(j['voices'], BridalVoice.fromJson),
        checks = _list(j['checks'], BridalCheck.fromJson),
        requests = _list(j['requests'], BridalRequest.fromJson),
        days = _list(j['days'], (d) => (day: _s(d['day']), label: _s(d['label'])));
  final DateTime? submittedAt, confirmedAt, approvedAt;
  final String approvedByName, extraPhone;
  final int rev;
  final bool waiting, answersWaiting, canWrite;
  final List<String> missing;
  final List<BridalGroup> answers;
  final List<BridalPhoto> photos;
  final List<BridalVoice> voices;
  final List<BridalCheck> checks;
  final List<BridalRequest> requests;
  final List<({String day, String label})> days;
}

/// The artist's view: approved only.
class BridalWorkDetails {
  BridalWorkDetails.fromJson(Map<String, dynamic> j)
      : version = _i(j['version']),
        checkedAt = _d(j['checkedAt']),
        canCheck = j['canCheck'] == true,
        answers = _list(j['answers'], BridalGroup.fromJson),
        photos = _list(j['photos'], BridalPhoto.fromJson),
        voices = _list(j['voices'], BridalVoice.fromJson);
  final int version;
  final DateTime? checkedAt;
  final bool canCheck;
  final List<BridalGroup> answers;
  final List<BridalPhoto> photos;
  final List<BridalVoice> voices;
  bool get isEmpty => answers.isEmpty && photos.isEmpty && voices.isEmpty;
}

final bridalDetailsServiceProvider = Provider<BridalDetailsService>((ref) => BridalDetailsService(ref.watch(dioProvider)));
final bridalDetailsProvider =
    FutureProvider.autoDispose.family<BridalDetails, String>((ref, id) => ref.watch(bridalDetailsServiceProvider).details(id));
final bridalWorkDetailsProvider =
    FutureProvider.autoDispose.family<BridalWorkDetails, String>((ref, id) => ref.watch(bridalDetailsServiceProvider).workDetails(id));

class BridalDetailsService {
  BridalDetailsService(this._dio);
  final Dio _dio;

  Future<Map<String, dynamic>> _call(String action, Future<Response<dynamic>> Function() f) async {
    try {
      return Map<String, dynamic>.from((await f()).data as Map);
    } catch (e) {
      throw AppException(e, action: action);
    }
  }

  static String _base(String id) => '/client-journey/booking/$id';

  Future<BridalDetails> details(String id) async => BridalDetails.fromJson(await _call("load the bride's details", () => _dio.get('${_base(id)}/details')));

  Future<BridalDetails> approve(String id, {required int rev, required List<String> photoIds}) async => BridalDetails.fromJson(
      await _call('approve the details', () => _dio.post('${_base(id)}/details/approve', data: {'rev': rev, 'photoIds': photoIds})));

  Future<void> photo(String id, String photoId, {required bool approve, String reason = ''}) => _call(
      'save this photo', () => _dio.post('${_base(id)}/details/photos/$photoId', data: {'status': approve ? 'approved' : 'rejected', 'reason': reason}));

  Future<void> addVoice(String id, Uint8List bytes, {required String fileName, required String mime, required int durationMs, String day = ''}) =>
      _call('save the voice note', () => _dio.post('${_base(id)}/voices',
          data: FormData.fromMap({
            'durationMs': '$durationMs',
            'day': day,
            'files': MultipartFile.fromBytes(bytes, filename: fileName, contentType: DioMediaType.parse(mime)),
          })));

  Future<void> deleteVoice(String id, String voiceId) => _call('delete the voice note', () => _dio.delete('${_base(id)}/voices/$voiceId'));

  Future<BridalWorkDetails> workDetails(String id) async =>
      BridalWorkDetails.fromJson(await _call("load the bride's details", () => _dio.get('${_base(id)}/work-details')));

  Future<void> check(String id, int version) => _call('save your check', () => _dio.post('${_base(id)}/work-details/check', data: {'version': version}));
}
