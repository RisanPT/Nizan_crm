import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/services/story_service.dart' show refreshStories;
import 'package:nizan_crm/providers/dio_provider.dart';

/// The artists' portfolio API (backend routes/artistPortfolioRoutes.js, /api/artist-portfolio).
class PortfolioService {
  PortfolioService(this._dio);
  final Dio _dio;

  Future<T> _call<T>(String action, Future<Response<dynamic>> Function() run, T Function(Map<String, dynamic>) parse) async {
    try {
      final res = await run();
      return parse(Map<String, dynamic>.from(res.data as Map));
    } catch (e) {
      throw AppException(e, action: action);
    }
  }

  /// [month] 'YYYY-MM', or 'all' (every work she has done).
  Future<PortfolioMe> me(String month) => _call('load your portfolio', () => _dio.get('/artist-portfolio/me', queryParameters: {'month': month}), PortfolioMe.fromJson);
  Future<PortfolioWork> work(String bookingId) => _call('load the work', () => _dio.get('/artist-portfolio/works/$bookingId'), PortfolioWork.fromJson);
  Future<List<MyPost>> myPosts() => _call('load your posts', () => _dio.get('/artist-portfolio/posts'), (j) => [for (final p in (j['posts'] as List? ?? const [])) MyPost.fromJson(Map<String, dynamic>.from(p as Map))]);
  Future<String> setInstagram(String handle) => _call('save your Instagram handle', () => _dio.put('/artist-portfolio/me/instagram', data: {'instagram': handle}), (j) => j['instagram']?.toString() ?? '');
  Future<RawFiles> raw(String bookingId, String day) => _call('load the raw files', () => _dio.get('/artist-portfolio/works/$bookingId/raw', queryParameters: {'day': day}), RawFiles.fromJson);

  /// Photos (name + bytes) from her phone into the work's Dropbox folder → how many were added.
  Future<int> uploadPhotos(String bookingId, String day, List<({String name, Uint8List bytes})> photos) => _call('add the photos', () {
        final form = FormData();
        form.fields.add(MapEntry('day', day));
        for (final p in photos) {
          form.files.add(MapEntry('photos', MultipartFile.fromBytes(p.bytes, filename: p.name, contentType: DioMediaType.parse(_mimeOf(p.name)))));
        }
        return _dio.post('/artist-portfolio/works/$bookingId/photos', data: form);
      }, (j) => (j['added'] as num?)?.toInt() ?? 0);

  Future<OthersPage> others(OthersQuery q) => _call('load the other artists\' work', () => _dio.get('/artist-portfolio/others', queryParameters: q.query), OthersPage.fromJson);

  /// Reels — the artist login's first screen: every artist's videos, the last uploaded first, [page] by page (12 a page).
  Future<ReelsPage> reels({int page = 1}) => _call('load the videos', () => _dio.get('/artist-portfolio/reels', queryParameters: {'page': page}), ReelsPage.fromJson);
  Future<PortfolioFilters> filters() => _call('load the filters', () => _dio.get('/artist-portfolio/filters'), PortfolioFilters.fromJson);
  Future<List<PortfolioArtist>> artists() => _call('load the artists', () => _dio.get('/artist-portfolio/artists'), (j) => [for (final a in (j['artists'] as List? ?? const [])) PortfolioArtist.fromJson(Map<String, dynamic>.from(a as Map))]);
  Future<ArtistReviews> myReviews() => _call('load your reviews', () => _dio.get('/artist-portfolio/reviews'), ArtistReviews.fromJson);

  /// A review (peer / head): { ratings: {overall: 4, …}, wentWell, improve }.
  Future<void> savePeerReview(String postId, String artistId, Map<String, dynamic> body) => _call('save your review', () => _dio.put('/artist-portfolio/others/$postId/reviews/$artistId', data: body), (_) {});
  Future<void> saveHeadReview(String bookingId, String artistId, Map<String, dynamic> body) => _call('save the review', () => _dio.put('/artist-portfolio/head/works/$bookingId/reviews/$artistId', data: body), (_) {});

  /// The Artist Head rejects one artist's work for the portfolio ([reasons] = keys of [kRejectionReasons]) — she is told why.
  Future<WorkRejection?> rejectWork(String bookingId, String artistId, {required List<String> reasons, String note = ''}) => _call(
        'reject the work',
        () => _dio.put('/artist-portfolio/head/works/$bookingId/rejection/$artistId', data: {'decision': 'reject', 'reasons': reasons, if (note.trim().isNotEmpty) 'note': note.trim()}),
        (j) => WorkRejection.maybe(j['rejection']),
      );

  /// …or accepts it again: back in the portfolio.
  Future<WorkRejection?> acceptWork(String bookingId, String artistId, {String note = ''}) => _call(
        'accept the work',
        () => _dio.put('/artist-portfolio/head/works/$bookingId/rejection/$artistId', data: {'decision': 'accept', if (note.trim().isNotEmpty) 'note': note.trim()}),
        (j) => WorkRejection.maybe(j['rejection']),
      );

  /// She sends her rejected work again — after adding better photos, or saying what she changed ([note]).
  Future<WorkRejection?> resubmitWork(String bookingId, {String note = ''}) => _call(
        'send the work again',
        () => _dio.post('/artist-portfolio/works/$bookingId/resubmit', data: {if (note.trim().isNotEmpty) 'note': note.trim()}),
        (j) => WorkRejection.maybe(j['rejection']),
      );

  // the Artist Gallery's two ways in (the Creative Director, admin / management)
  Future<IgPickPage> instagramPosts({String q = '', bool uncredited = false, int page = 1}) => _call(
        'load the Instagram posts',
        () => _dio.get('/artist-portfolio/manage/instagram', queryParameters: {if (q.trim().isNotEmpty) 'q': q.trim(), if (uncredited) 'uncredited': '1', 'page': page}),
        IgPickPage.fromJson,
      );
  /// The work finder: one row per event day of a booking (a bride with two events has two), with what the gallery holds already.
  Future<GalleryWorkPage> galleryWorks(GalleryWorkQuery q) => _call('find the works', () => _dio.get('/artist-portfolio/manage/works', queryParameters: q.query), GalleryWorkPage.fromJson);

  /// [day] = the event day the post shows ('' = the whole booking): that day's artists are credited — each with the part she did
  /// ([credits]; null = each one's likely part).
  Future<void> creditInstagram(String postId, String bookingId, {String day = '', List<Credit>? credits}) => _call(
        'credit the post',
        () => _dio.post('/artist-portfolio/manage/instagram/$postId/credit', data: {'bookingId': bookingId, if (day.isNotEmpty) 'day': day, ...creditsBody(credits)}),
        (_) {},
      );

  /// Who did which part of a gallery photo / video (or a post credited to a work) — the Creative Director / admin.
  Future<List<Credit>> setItemCredits(String id, List<Credit> credits) => _call(
        'save the credits',
        () => _dio.put('/artist-portfolio/manage/items/$id/credits', data: creditsBody(credits)),
        (j) => [for (final c in (j['credits'] as List? ?? const []).whereType<Map>()) (id: '${c['id'] ?? ''}', name: '${c['name'] ?? ''}', part: '${c['part'] ?? ''}')],
      );

  /// What an artist / assistant does on a work (makeup / hair / draping) — HR, the Artist Head, the Creative Director.
  Future<List<String>> setSkills(String employeeId, List<String> skills) => _call(
        'save the skills',
        () => _dio.put('/artist-portfolio/manage/people/$employeeId/skills', data: {'skills': skills}),
        (j) => [for (final s in (j['skills'] as List? ?? const [])) '$s'],
      );

  /// [links] = each link with its own name ("Full film", "Reel"); [day] = the event day they show ('' = the whole booking); [outcome]
  /// Rejected = kept out of the gallery, for training; [credits] = who did which part (null = each one's likely part).
  Future<DropboxAddResult> addDropbox(String bookingId, List<({String link, String title})> links, {String day = '', String title = '', ItemOutcome outcome = ItemOutcome.approved, List<Credit>? credits}) => _call(
        'add the Dropbox works',
        () => _dio.post('/artist-portfolio/manage/dropbox', data: {
          'bookingId': bookingId,
          if (day.isNotEmpty) 'day': day,
          'links': [for (final l in links) {'link': l.link, if (l.title.trim().isNotEmpty) 'title': l.title.trim()}],
          if (title.trim().isNotEmpty) 'title': title.trim(),
          ...outcome.body,
          ...creditsBody(credits),
        }),
        DropboxAddResult.fromJson,
      );

  /// Keep a gallery photo / video out of the gallery as Rejected (for training), change why — or put it back ([outcome] approved).
  Future<OthersPost> setItemOutcome(String id, ItemOutcome outcome) => _call(
        outcome.rejected ? 'reject it' : 'put it back',
        () => _dio.put('/artist-portfolio/manage/items/$id/outcome', data: outcome.body),
        (j) => OthersPost.fromJson({...j, 'source': 'dropbox', 'permalink': j['link']}),
      );

  /// The heads' Training list: every photo / video kept out of the gallery as Rejected.
  Future<TrainingPage> training(TrainingQuery q) => _call('load the training list', () => _dio.get('/artist-portfolio/training', queryParameters: q.query), TrainingPage.fromJson);

  // ── files into Dropbox, in pieces (backend controllers/portfolioUploadController.js) ──

  /// She starts sending a raw video of her work day [day] — [itemId]: with a new version of that video (her credit on it decides).
  Future<UploadTicket> startRawVideo(String bookingId, String day, {required String name, required int size, String itemId = ''}) => _call(
        'start the video',
        () => _dio.post('/artist-portfolio/works/$bookingId/videos', data: {if (day.isNotEmpty) 'day': day, 'fileName': name, 'size': size, if (itemId.isNotEmpty) 'itemId': itemId}),
        UploadTicket.fromJson,
      );

  /// The Creative Director starts sending an edited photo / film of a work ([outcome] Rejected = kept out, for training).
  Future<UploadTicket> startEditedUpload(String bookingId, {String day = '', required String name, required int size, String title = '', ItemOutcome outcome = ItemOutcome.approved, List<Credit>? credits}) => _call(
        'start the upload',
        () => _dio.post('/artist-portfolio/manage/uploads', data: {
          'bookingId': bookingId,
          if (day.isNotEmpty) 'day': day,
          'fileName': name,
          'size': size,
          if (title.trim().isNotEmpty) 'title': title.trim(),
          ...outcome.body,
          ...creditsBody(credits),
        }),
        UploadTicket.fromJson,
      );

  /// One piece at [offset] → where the next one starts. The server elsewhere (a lost answer, a retry) → [UploadOutOfStep] says where.
  Future<int> putUploadPiece(String id, int offset, Uint8List bytes) async {
    try {
      final res = await _dio.put(
        '/artist-portfolio/uploads/$id',
        queryParameters: {'offset': offset},
        data: Stream<List<int>>.value(bytes),
        options: Options(
          contentType: 'application/octet-stream',
          headers: {Headers.contentLengthHeader: bytes.length},
          sendTimeout: kIsWeb ? null : const Duration(minutes: 3),
          receiveTimeout: const Duration(minutes: 2),
        ),
      );
      return ((res.data as Map)['offset'] as num).toInt();
    } on DioException catch (e) {
      final d = e.response?.data;
      if (e.response?.statusCode == 409 && d is Map && d['offset'] is num) throw UploadOutOfStep((d['offset'] as num).toInt());
      throw AppException(e, action: 'send the file');
    }
  }

  /// Every byte is in: saved in Dropbox (an edited file → into the gallery, or kept out as Rejected) → the server's answer.
  Future<Map<String, dynamic>> finishUpload(String id) => _call('save the file', () => _dio.post('/artist-portfolio/uploads/$id/finish', options: Options(receiveTimeout: const Duration(minutes: 3))), (j) => j);
  Future<void> cancelUpload(String id) => _call('stop the upload', () => _dio.delete('/artist-portfolio/uploads/$id'), (_) {});
  Future<void> removeDropboxWork(String id) => _call('take the work out', () => _dio.delete('/artist-portfolio/manage/items/$id'), (_) {});
  /// On the phone (player=app) the server also gives a .mov straight from Dropbox: the phone's player plays it, a browser's may not.
  Future<GalleryMedia> itemMedia(String id) =>
      _call('open the work', () => _dio.get('/artist-portfolio/items/$id/media', queryParameters: kIsWeb ? null : const {'player': 'app'}), GalleryMedia.fromJson);

  /// The API's base (for a stream path the server gives).
  String get apiBase => _dio.options.baseUrl;

  // ── an artist's video for the Creative Director; approved, or sent back (backend controllers/portfolioSubmissionController.js) ──

  /// She starts sending her EDITED video of her work day [day] (into the day's Edited folder — out of the gallery till approved);
  /// [itemId]: a new version of that video.
  Future<UploadTicket> startSubmissionVideo(String bookingId, String day, {required String name, required int size, String itemId = ''}) => _call(
        'start the video',
        () => _dio.post('/artist-portfolio/works/$bookingId/submission-video', data: {if (day.isNotEmpty) 'day': day, 'fileName': name, 'size': size, if (itemId.isNotEmpty) 'itemId': itemId}),
        UploadTicket.fromJson,
      );

  /// Sends her edited video ([editedUploadId]) and its raw clips to the Creative Director → the video, waiting.
  /// [look] 'full' (the whole look — the day's team is credited) or 'part' (one [part]: 'makeup' / 'hair' / 'draping' — only she is).
  Future<OthersPost> submitWork(String bookingId, {required String day, required String editedUploadId, required List<String> rawUploadIds, String title = '', String note = '', String look = 'full', String part = ''}) => _call(
        'send it to the Creative Director',
        () => _dio.post('/artist-portfolio/works/$bookingId/submit', data: {
          'day': day,
          'editedUploadId': editedUploadId,
          'rawUploadIds': rawUploadIds,
          if (title.trim().isNotEmpty) 'title': title.trim(),
          if (note.trim().isNotEmpty) 'note': note.trim(),
          'look': look,
          if (look == 'part') 'part': part,
        }),
        (j) => OthersPost.fromJson(j),
      );

  /// A new version of a video sent back to her (or still waiting): the new edited file, and any more raw clips.
  Future<OthersPost> uploadVersion(String itemId, {required String editedUploadId, List<String> rawUploadIds = const [], String title = '', String note = ''}) => _call(
        'send the new version',
        () => _dio.put('/artist-portfolio/items/$itemId/version', data: {
          'editedUploadId': editedUploadId,
          'rawUploadIds': rawUploadIds,
          if (title.trim().isNotEmpty) 'title': title.trim(),
          if (note.trim().isNotEmpty) 'note': note.trim(),
        }),
        (j) => OthersPost.fromJson(j),
      );

  /// Takes back a video she sent (only while it waits, and only the first version).
  Future<void> withdrawSubmission(String itemId) => _call('take it back', () => _dio.delete('/artist-portfolio/items/$itemId/submission'), (_) {});

  /// "Client OK to post" on a booking (backend /api/bookings/:id/post-consent): where it stands, with every answer.
  Future<PostConsent> postConsent(String bookingId) => _call('load whether the client is OK with posting', () => _dio.get('/bookings/$bookingId/post-consent'), PostConsent.fromJson);

  /// What she said: [yes] or no, how ([note]) → where it stands now.
  Future<PostConsent> setPostConsent(String bookingId, {required bool yes, String note = ''}) =>
      _call('save the client\'s answer', () => _dio.put('/bookings/$bookingId/post-consent', data: {'answer': yes ? 'yes' : 'no', 'note': note.trim()}), PostConsent.fromJson);

  /// The Creative Director's list: [state] 'submitted' (waiting) or 'returned' (sent back, with the artist).
  Future<SubmissionsPage> submissions({String state = 'submitted', int page = 1}) =>
      _call('load the videos sent in', () => _dio.get('/artist-portfolio/manage/submissions', queryParameters: {'state': state, 'page': page}), SubmissionsPage.fromJson);

  /// Approve it (into Reels, at the top) or send it back to its artists.
  Future<OthersPost> reviewItem(String itemId, ReviewDecision d) => _call(
        d.approve ? 'approve it' : (d.putBack ? 'put it back' : 'send it back'),
        () => _dio.put('/artist-portfolio/manage/items/$itemId/review', data: d.body),
        (j) => OthersPost.fromJson({...j, 'source': 'dropbox', 'permalink': j['link']}),
      );

  /// READY TO POST (Marketing): [state] 'ready' (the bride said yes) | 'waiting' (she has not) | 'posted' | 'skipped'.
  Future<ReadyPage> readyToPost({String state = 'ready', int page = 1}) =>
      _call('load the videos to post', () => _dio.get('/artist-portfolio/manage/ready', queryParameters: {'state': state, 'page': page}), ReadyPage.fromJson);

  /// Posted on Instagram: its [link], and the [day] it went up (YYYY-MM-DD; today when not given) → the video as it is now.
  Future<ReadyVideo> markPosted(String itemId, {required String link, String? day}) => _call(
        'save it as posted',
        () => _dio.put('/artist-portfolio/manage/items/$itemId/post', data: {'action': 'posted', 'link': link.trim(), 'day': ?day}),
        ReadyVideo.fromJson,
      );

  /// Not posting it (why, optional).
  Future<ReadyVideo> skipPosting(String itemId, {String note = ''}) =>
      _call('save it as not posting', () => _dio.put('/artist-portfolio/manage/items/$itemId/post', data: {'action': 'skip', 'note': note.trim()}), ReadyVideo.fromJson);

  /// Back to "to post" (a wrong link, a change of mind).
  Future<ReadyVideo> undoPosting(String itemId) => _call('put it back on the list', () => _dio.put('/artist-portfolio/manage/items/$itemId/post', data: {'action': 'undo'}), ReadyVideo.fromJson);

  /// One raw clip sent with a video → a short-lived address to play it.
  Future<({String name, int size, String url})> rawClip(String itemId, int n) => _call(
        'open the raw clip',
        () => _dio.get('/artist-portfolio/items/$itemId/raw/$n'),
        (j) => (name: j['name']?.toString() ?? '', size: (j['size'] as num?)?.toInt() ?? 0, url: j['url']?.toString() ?? ''),
      );

  /// An earlier file of a video ([n] = its place in the history) → where it plays from.
  Future<GalleryMedia> versionMedia(String itemId, int n) => _call(
        'open the earlier version',
        () => _dio.get('/artist-portfolio/items/$itemId/versions/$n/media', queryParameters: kIsWeb ? null : const {'player': 'app'}),
        (j) => GalleryMedia.fromJson({...j, 'id': itemId, 'mediaType': 'video'}),
      );

  Future<List<HeadQueueItem>> headQueue() => _call('load the works to review', () => _dio.get('/artist-portfolio/head/queue'), (j) => [for (final i in (j['items'] as List? ?? const [])) HeadQueueItem.fromJson(Map<String, dynamic>.from(i as Map))]);
  Future<ArtistReviews> headArtist(String employeeId) => _call('load the artist\'s reviews', () => _dio.get('/artist-portfolio/head/artist/$employeeId'), ArtistReviews.fromJson);
}

/// The server has the file up to [offset], not where this piece starts.
class UploadOutOfStep implements Exception {
  const UploadOutOfStep(this.offset);
  final int offset;
}

String _mimeOf(String name) => switch (name.split('.').last.toLowerCase()) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'heic' || 'heif' => 'image/heic',
      _ => 'image/jpeg',
    };

/// The Other Artists filters.
class OthersQuery {
  const OthersQuery({this.artist = '', this.look = '', this.district = '', this.month = '', this.source = '', this.page = 1, this.gallery = false, this.work = '', this.part = ''});
  final String artist, look, district, month;

  /// 'makeup' / 'hair' / 'draping': the works someone did that part of — with [artist], the ones SHE did (her hair portfolio).
  final String part;

  /// The Artist Gallery's own view (scope=gallery): everyone's work, each with the work it shows. [work] = one booking's works only
  /// ("More from this work"). Both are ignored for a plain artist (her Other Artists).
  final bool gallery;
  final String work;

  /// '' = both, 'instagram' or 'dropbox' (the Artist Gallery's source filter).
  final String source;
  final int page;
  bool get filtered => artist.isNotEmpty || look.isNotEmpty || district.isNotEmpty || month.isNotEmpty || part.isNotEmpty;
  Map<String, dynamic> get query => {
        if (artist.isNotEmpty) 'artist': artist,
        if (part.isNotEmpty) 'part': part,
        if (look.isNotEmpty) 'look': look,
        if (district.isNotEmpty) 'district': district,
        if (month.isNotEmpty) 'month': month,
        if (source.isNotEmpty) 'source': source,
        if (gallery) 'scope': 'gallery',
        if (work.isNotEmpty) 'work': work,
        'page': page,
      };

  /// [page] goes back to 1 whenever a filter changes (unless it is given).
  OthersQuery copyWith({String? artist, String? look, String? district, String? month, String? source, int? page, String? part}) => OthersQuery(
        artist: artist ?? this.artist,
        look: look ?? this.look,
        district: district ?? this.district,
        month: month ?? this.month,
        source: source ?? this.source,
        part: part ?? this.part,
        page: page ?? (artist == null && look == null && district == null && month == null && source == null && part == null ? this.page : 1),
        gallery: gallery,
        work: work,
      );
  @override
  bool operator ==(Object other) =>
      other is OthersQuery &&
      other.artist == artist &&
      other.look == look &&
      other.district == district &&
      other.month == month &&
      other.source == source &&
      other.page == page &&
      other.gallery == gallery &&
      other.work == work &&
      other.part == part;
  @override
  int get hashCode => Object.hash(artist, look, district, month, source, page, gallery, work, part);
}

/// What the Other Artists filters can offer (backend GET /artist-portfolio/filters): the looks, districts, months and skills (parts)
/// that have posts.
class PortfolioFilters {
  const PortfolioFilters({this.looks = const [], this.districts = const [], this.months = const [], this.skills = const []});
  final List<({String value, int posts})> looks, districts, months, skills;
  static List<({String value, int posts})> _l(dynamic v) => [
        for (final e in ((v as List?) ?? const []).whereType<Map>()) (value: (e['value'] ?? '').toString(), posts: (e['posts'] as num?)?.toInt() ?? 0),
      ];
  factory PortfolioFilters.fromJson(Map<String, dynamic> j) => PortfolioFilters(looks: _l(j['looks']), districts: _l(j['districts']), months: _l(j['months']), skills: _l(j['skills']));
}

/// The body for who did which part ({} when null — the server then guesses each one's part).
Map<String, dynamic> creditsBody(List<Credit>? credits) => credits == null ? const {} : {'credits': [for (final c in credits) {'employeeId': c.id, 'part': c.part}]};

/// The looks the Other Artists filter offers (the tags the server gives a work — backend utils/workTags.js).
const kLooks = ['bridal', 'reception', 'engagement', 'haldi', 'mehendi', 'party', 'saree draping', 'hairstyle', 'groom', 'baby shower', 'photoshoot'];

final portfolioServiceProvider = Provider<PortfolioService>((ref) => PortfolioService(ref.watch(dioProvider)));

/// Her portfolio: who she is, her figures, and every work she has done (newest first) — no month to pick (2026-12-03).
final portfolioMeProvider = FutureProvider.autoDispose<PortfolioMe>((ref) => ref.watch(portfolioServiceProvider).me('all'), retry: (_, _) => null);
final myPostsProvider = FutureProvider.autoDispose<List<MyPost>>((ref) => ref.watch(portfolioServiceProvider).myPosts(), retry: (_, _) => null);
final othersQueryProvider = StateProvider<OthersQuery>((ref) => const OthersQuery());
final othersProvider = FutureProvider.autoDispose.family<OthersPage, OthersQuery>((ref, q) => ref.watch(portfolioServiceProvider).others(q), retry: (_, _) => null);
final portfolioFiltersProvider = FutureProvider.autoDispose<PortfolioFilters>((ref) => ref.watch(portfolioServiceProvider).filters(), retry: (_, _) => null);
final portfolioArtistsProvider = FutureProvider.autoDispose<List<PortfolioArtist>>((ref) => ref.watch(portfolioServiceProvider).artists(), retry: (_, _) => null);
/// The Artist Gallery's own filters (kept apart from an artist's Other Artists tab).
final galleryQueryProvider = StateProvider<OthersQuery>((ref) => const OthersQuery(gallery: true));

final rawFilesProvider = FutureProvider.autoDispose.family<RawFiles, ({String bookingId, String day})>((ref, k) => ref.watch(portfolioServiceProvider).raw(k.bookingId, k.day), retry: (_, _) => null);
final myReviewsProvider = FutureProvider.autoDispose<ArtistReviews>((ref) => ref.watch(portfolioServiceProvider).myReviews(), retry: (_, _) => null);
final headQueueProvider = FutureProvider.autoDispose<List<HeadQueueItem>>((ref) => ref.watch(portfolioServiceProvider).headQueue(), retry: (_, _) => null);
final headArtistReviewsProvider = FutureProvider.autoDispose.family<ArtistReviews, String>((ref, id) => ref.watch(portfolioServiceProvider).headArtist(id), retry: (_, _) => null);
/// The Creative Director's list of videos the artists sent — waiting ('submitted') or sent back ('returned').
/// "Client OK to post" on one booking (the Manage Booking button).
final postConsentProvider = FutureProvider.autoDispose.family<PostConsent, String>((ref, bookingId) => ref.watch(portfolioServiceProvider).postConsent(bookingId), retry: (_, _) => null);

final submissionsProvider = FutureProvider.autoDispose.family<SubmissionsPage, ({String state, int page})>((ref, k) => ref.watch(portfolioServiceProvider).submissions(state: k.state, page: k.page), retry: (_, _) => null);

/// How many videos wait for the Creative Director (the Artist Gallery's "Submissions (n)").
final submissionsWaitingProvider = FutureProvider.autoDispose<int>((ref) async => (await ref.watch(portfolioServiceProvider).submissions()).waiting, retry: (_, _) => null);

/// Ready to post — one list, one page.
final readyToPostProvider = FutureProvider.autoDispose.family<ReadyPage, ({String state, int page})>((ref, k) => ref.watch(portfolioServiceProvider).readyToPost(state: k.state, page: k.page), retry: (_, _) => null);

/// How many approved videos the bride said yes to are still to post (the Artist Gallery's "Ready to post (n)").
final readyToPostCountProvider = FutureProvider.autoDispose<int>((ref) async => (await ref.watch(portfolioServiceProvider).readyToPost()).countOf('ready'), retry: (_, _) => null);

/// The heads' Training list — a page of the photos / videos kept out as Rejected.
final trainingProvider = FutureProvider.autoDispose.family<TrainingPage, TrainingQuery>((ref, q) => ref.watch(portfolioServiceProvider).training(q), retry: (_, _) => null);

/// After a change: everything the portfolio shows is read again.
void refreshPortfolioScreens(WidgetRef ref) {
  ref.invalidate(portfolioMeProvider);
  refreshStories(ref);
  ref.invalidate(myPostsProvider);
  ref.invalidate(othersProvider);
  ref.invalidate(rawFilesProvider);
  ref.invalidate(myReviewsProvider);
  ref.invalidate(headQueueProvider);
  ref.invalidate(headArtistReviewsProvider);
  ref.invalidate(trainingProvider);
  ref.invalidate(submissionsProvider);
  ref.invalidate(submissionsWaitingProvider);
  ref.invalidate(readyToPostProvider);
  ref.invalidate(readyToPostCountProvider);
}
