import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/marketing/presentation/media/media_stream.dart' show mediaStreamAddress;
import 'package:nizan_crm/features/portfolio/data/reel_review_models.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

/// The reel review panel's API (backend routes/reelReviewRoutes.js, /api/reel-reviews).
class ReelReviewService {
  ReelReviewService(this._dio);
  final Dio _dio;

  Future<T> _call<T>(String action, Future<Response<dynamic>> Function() run, T Function(Map<String, dynamic>) parse) async {
    try {
      final res = await run();
      return parse(res.data is Map ? Map<String, dynamic>.from(res.data as Map) : <String, dynamic>{});
    } catch (e) {
      throw AppException(e, action: action);
    }
  }

  // the reviewer
  Future<ReelTasks> mine(String status) =>
      _call('load your reels to review', () => _dio.get('/reel-reviews/mine', queryParameters: {'status': status}), ReelTasks.fromJson);
  Future<int> openCount() =>
      _call('count your reels to review', () => _dio.get('/reel-reviews/mine/count'), (j) => (j['open'] as num?)?.toInt() ?? 0);
  Future<ReelTask> rate(String taskId, PanelRating r) =>
      _call('save your review', () => _dio.put('/reel-reviews/tasks/$taskId', data: r.toJson()), ReelTask.fromJson);

  /// The reel of one of her tasks, to play — blind (2026-12-17: never the gallery's own player, which knows the reel).
  Future<ReelTaskMedia> taskMedia(String taskId) =>
      _call('play the reel', () => _dio.get('/reel-reviews/tasks/$taskId/media'), ReelTaskMedia.fromJson);

  /// Where the reel of [taskId] plays from: its stream through our server ([] when it has none).
  Future<List<String>> taskSources(String taskId) async {
    final m = await taskMedia(taskId);
    return [if (m.stream.isNotEmpty) mediaStreamAddress(_dio.options.baseUrl, m.stream)];
  }

  // who reviews — the Creative Director
  Future<ReviewPanel> panel() => _call('load the review panel', () => _dio.get('/reel-reviews/panel'), ReviewPanel.fromJson);
  Future<List<PanelPerson>> people({String q = '', String dept = ''}) => _call(
    'load the people',
    () => _dio.get(
      '/reel-reviews/panel/people',
      queryParameters: {if (q.trim().isNotEmpty) 'q': q.trim(), if (dept.isNotEmpty) 'dept': dept},
    ),
    (j) => [for (final p in (j['people'] as List? ?? const [])) PanelPerson.fromJson(Map<String, dynamic>.from(p as Map))],
  );
  Future<void> saveSettings(Map<String, dynamic> body) =>
      _call('save who reviews', () => _dio.put('/reel-reviews/panel/settings', data: body), (_) {});
  Future<void> addPeople(List<String> userIds) =>
      _call('add them', () => _dio.post('/reel-reviews/panel/people', data: {'userIds': userIds}), (_) {});
  Future<void> removePerson(String userId) => _call('take them off', () => _dio.delete('/reel-reviews/panel/people/$userId'), (_) {});
  Future<void> exclude(String userId) =>
      _call('leave them out', () => _dio.post('/reel-reviews/panel/exclude', data: {'userId': userId}), (_) {});
  Future<void> include(String userId) => _call('let them review again', () => _dio.delete('/reel-reviews/panel/exclude/$userId'), (_) {});

  /// [until] 'YYYY-MM-DD'.
  Future<void> pause(String userId, String until) =>
      _call('pause them', () => _dio.post('/reel-reviews/panel/pause', data: {'userId': userId, 'until': until}), (_) {});
  Future<void> unpause(String userId) => _call('end the pause', () => _dio.delete('/reel-reviews/panel/pause/$userId'), (_) {});

  // sending and the results
  /// [itemIds], or the [next] N old videos never sent; [reviewers] = hand-picked user ids (else random); [departments] limits the random.
  Future<SendResult> send({
    List<String> itemIds = const [],
    int? next,
    bool again = false,
    List<String> reviewers = const [],
    List<String> departments = const [],
  }) => _call(
    'send the reels',
    () => _dio.post(
      '/reel-reviews/send',
      data: {
        if (itemIds.isNotEmpty) 'itemIds': itemIds,
        if (itemIds.isEmpty && next != null) 'next': next,
        if (again) 'again': true,
        if (reviewers.isNotEmpty) 'reviewers': reviewers,
        if (departments.isNotEmpty) 'departments': departments,
      },
    ),
    SendResult.fromJson,
  );
  Future<PanelResults> results({String artist = '', String part = '', int page = 1}) => _call(
    'load the results',
    () => _dio.get(
      '/reel-reviews/results',
      queryParameters: {if (artist.isNotEmpty) 'artist': artist, if (part.isNotEmpty) 'part': part, if (page > 1) 'page': page},
    ),
    PanelResults.fromJson,
  );
}

final reelReviewServiceProvider = Provider<ReelReviewService>((ref) => ReelReviewService(ref.watch(dioProvider)));

/// The sidebar's "Reels to review" count — 0, and NO request, unless the login is on the panel.
final reelReviewCountProvider = FutureProvider.autoDispose<int>((ref) async {
  if (!ref.watch(effectiveAccessProvider).reelReviewer) return 0;
  return ref.watch(reelReviewServiceProvider).openCount();
}, retry: (_, _) => null);

/// The signed-in reviewer's reels: 'open' or 'done'.
final myReelTasksProvider = FutureProvider.autoDispose.family<ReelTasks, String>(
  (ref, status) => ref.watch(reelReviewServiceProvider).mine(status),
  retry: (_, _) => null,
);

final reviewPanelProvider = FutureProvider.autoDispose<ReviewPanel>(
  (ref) => ref.watch(reelReviewServiceProvider).panel(),
  retry: (_, _) => null,
);

/// Every active staff login, by a search and a department.
final panelPeopleProvider = FutureProvider.autoDispose.family<List<PanelPerson>, ({String q, String dept})>(
  (ref, f) => ref.watch(reelReviewServiceProvider).people(q: f.q, dept: f.dept),
  retry: (_, _) => null,
);

final panelResultsProvider = FutureProvider.autoDispose.family<PanelResults, PanelResultsQuery>(
  (ref, f) => ref.watch(reelReviewServiceProvider).results(artist: f.artist, part: f.part, page: f.page),
  retry: (_, _) => null,
);

/// After a rating: the lists and the badge again.
void refreshReelTasks(WidgetRef ref) {
  ref.invalidate(myReelTasksProvider);
  ref.invalidate(reelReviewCountProvider);
}

/// After a change of who reviews.
void refreshPanel(WidgetRef ref) {
  ref.invalidate(reviewPanelProvider);
  ref.invalidate(panelPeopleProvider);
}
