import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart' show UploadTicket;
import 'package:nizan_crm/features/portfolio/data/story_models.dart';
import 'package:nizan_crm/features/portfolio/services/media_upload.dart';
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

// The artists' STORIES API (backend controllers/artistStoryController.js, /api/artist-portfolio/stories…, /highlights…, /me/photo…).
// A story's file and a profile photo go to the company Dropbox, sent IN PIECES through our server as the raw videos are
// (services/media_upload.dart sendInPieces) — never held whole, and nothing is kept on Cloudinary.

/// The largest story photo / video and profile photo the server takes (backend utils/storyRules.js).
const kStoryPhotoMaxBytes = 15 * 1024 * 1024;
const kStoryVideoMaxBytes = 100 * 1024 * 1024;
const kProfilePhotoMaxBytes = 10 * 1024 * 1024;

/// What she picked for her story / her photo: its name, size, kind ('photo' | 'video'), its bytes (a photo's preview) and its bytes as a
/// stream (what is sent, piece by piece — a video is never held whole).
typedef StoryPick = ({String name, int size, String mediaType, Future<Uint8List> Function() bytes, Stream<List<int>> Function() read});

/// Where she picks from.
enum StorySource { cameraPhoto, cameraVideo, galleryPhoto, galleryVideo }

/// Picks one photo / video (a test puts its own here) → null when she backs out.
final storyPickerProvider = Provider<Future<StoryPick?> Function(StorySource source)>((ref) {
  final picker = ImagePicker();
  return (source) async {
    final camera = source == StorySource.cameraPhoto || source == StorySource.cameraVideo;
    final video = source == StorySource.cameraVideo || source == StorySource.galleryVideo;
    // a photo is sent as a JPEG every phone and browser shows (an iPhone's HEIC is turned into one), at most 2160 px wide
    final x = video
        ? await picker.pickVideo(source: camera ? ImageSource.camera : ImageSource.gallery, maxDuration: const Duration(seconds: 60))
        : await picker.pickImage(source: camera ? ImageSource.camera : ImageSource.gallery, maxWidth: 2160, imageQuality: 88);
    return x == null ? null : _pickOf(x, video ? 'video' : 'photo');
  };
});

/// Picks her profile photo (a test puts its own here): small (800 px) — it shows as a circle.
final profilePhotoPickerProvider = Provider<Future<StoryPick?> Function(StorySource source)>((ref) {
  final picker = ImagePicker();
  return (source) async {
    final x = await picker.pickImage(
      source: source == StorySource.cameraPhoto ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
      preferredCameraDevice: CameraDevice.front,
    );
    return x == null ? null : _pickOf(x, 'photo');
  };
});

Future<StoryPick> _pickOf(XFile x, String mediaType) async =>
    (name: x.name, size: await x.length(), mediaType: mediaType, bytes: x.readAsBytes, read: () => x.openRead());

class StoryService {
  StoryService(this._dio, this._pieces);
  final Dio _dio;

  /// Sends the files in pieces (the portfolio's uploads: PUT /uploads/:id, then /finish).
  final PortfolioService _pieces;

  Future<T> _call<T>(String action, Future<Response<dynamic>> Function() run, T Function(Map<String, dynamic>) parse) async {
    try {
      final res = await run();
      return parse(res.data is Map ? Map<String, dynamic>.from(res.data as Map) : const {});
    } catch (e) {
      throw AppException(e, action: action);
    }
  }

  Future<StoriesFeed> feed() => _call('load the stories', () => _dio.get('/artist-portfolio/stories'), StoriesFeed.fromJson);
  Future<ArtistStories> ofArtist(String employeeId) =>
      _call('load the stories', () => _dio.get('/artist-portfolio/people/$employeeId/stories'), ArtistStories.fromJson);
  Future<HighlightDetail> highlight(String id) =>
      _call('open the Highlight', () => _dio.get('/artist-portfolio/highlights/$id'), HighlightDetail.fromJson);
  Future<List<StoryItem>> archive() => _call(
    'load your stories',
    () => _dio.get('/artist-portfolio/stories/archive'),
    (j) => [for (final s in (j['stories'] as List? ?? const [])) StoryItem.fromJson(Map<String, dynamic>.from(s as Map))],
  );

  /// She saw it — best effort (a refusal never stops the story).
  Future<void> seen(String id) async {
    try {
      await _dio.post('/artist-portfolio/stories/$id/seen');
    } catch (_) {}
  }

  Future<({int count, List<StorySeenBy> viewers})> viewers(String id) => _call(
    'load who saw it',
    () => _dio.get('/artist-portfolio/stories/$id/viewers'),
    (j) => (
      count: (j['count'] as num?)?.toInt() ?? 0,
      viewers: [for (final v in (j['viewers'] as List? ?? const [])) storyViewerFromJson(Map<String, dynamic>.from(v as Map))],
    ),
  );
  Future<void> remove(String id, {required String reason, String note = ''}) => _call(
    'take the story down',
    () => _dio.put('/artist-portfolio/stories/$id/remove', data: {'reason': reason, if (note.trim().isNotEmpty) 'note': note.trim()}),
    (_) {},
  );
  Future<void> delete(String id) => _call('delete the story', () => _dio.delete('/artist-portfolio/stories/$id'), (_) {});

  /// The Creative Director's Stories tab: every story the artists posted, kept for good.
  Future<StoryLibrary> library(StoryLibraryQuery q) =>
      _call('load the stories', () => _dio.get('/artist-portfolio/manage/stories', queryParameters: q.params), StoryLibrary.fromJson);

  /// The Creative Director deletes one past its 24 hours from the Stories tab (its Dropbox file too).
  Future<void> deleteFromLibrary(String id) => _call('delete the story', () => _dio.delete('/artist-portfolio/manage/stories/$id'), (_) {});

  Future<HighlightCard> createHighlight(String title, List<String> storyIds) => _call(
    'make the Highlight',
    () => _dio.post('/artist-portfolio/highlights', data: {'title': title.trim(), 'storyIds': storyIds}),
    HighlightCard.fromJson,
  );
  Future<HighlightCard> updateHighlight(
    String id, {
    String? title,
    List<String> add = const [],
    List<String> remove = const [],
    String? cover,
  }) => _call(
    'save the Highlight',
    () => _dio.put(
      '/artist-portfolio/highlights/$id',
      data: {
        if (title != null) 'title': title.trim(),
        if (add.isNotEmpty) 'add': add,
        if (remove.isNotEmpty) 'remove': remove,
        'cover': ?cover,
      },
    ),
    HighlightCard.fromJson,
  );
  Future<void> deleteHighlight(String id) => _call('remove the Highlight', () => _dio.delete('/artist-portfolio/highlights/$id'), (_) {});

  PickedMedia _file(StoryPick pick) => (name: pick.name, size: pick.size, read: pick.read);

  /// Her story: the file to Dropbox in pieces ([onProgress] 0..1; [cancelled] stops it), then it is up for 24 hours → the story.
  Future<StoryItem> post(StoryPick pick, {String caption = '', void Function(double)? onProgress, bool Function()? cancelled}) async {
    var storyId = '';
    try {
      final done = await sendInPieces(
        _pieces,
        file: _file(pick),
        start: () => _call(
          'send your story',
          () => _dio.post('/artist-portfolio/stories/upload', data: {'fileName': pick.name, 'size': pick.size, 'caption': caption.trim()}),
          (j) {
            storyId = j['storyId']?.toString() ?? '';
            return UploadTicket.fromJson(j);
          },
        ),
        onProgress: onProgress,
        cancelled: cancelled,
      );
      return StoryItem.fromJson(Map<String, dynamic>.from(done['story'] as Map? ?? const {}));
    } catch (_) {
      // the half-sent one goes now (the server also clears it after a day)
      if (storyId.isNotEmpty) await delete(storyId).catchError((_) {});
      rethrow;
    }
  }

  /// Her profile photo: one small file (picked at most 800 px) sent in a form; the server keeps it in Cloudinary and it is her photo
  /// everywhere → its address.
  Future<String> setProfilePhoto(StoryPick pick, {void Function(double)? onProgress}) async {
    final bytes = await pick.bytes();
    return _call(
      'send your photo',
      () => _dio.post(
        '/artist-portfolio/me/photo',
        data: FormData.fromMap({
          'photo': MultipartFile.fromBytes(bytes, filename: pick.name, contentType: DioMediaType.parse(_photoMime(pick.name))),
        }),
        onSendProgress: onProgress == null ? null : (sent, total) => total > 0 ? onProgress(sent / total) : null,
      ),
      (j) => j['photo']?.toString() ?? '',
    );
  }

  Future<void> removeProfilePhoto() => _call('take off your photo', () => _dio.delete('/artist-portfolio/me/photo'), (_) {});
}

final storyServiceProvider = Provider<StoryService>((ref) => StoryService(ref.watch(dioProvider), ref.watch(portfolioServiceProvider)));

/// The rings (null-safe: a viewer who may not see them gets an error the bar hides).
final storiesProvider = FutureProvider.autoDispose<StoriesFeed>((ref) => ref.watch(storyServiceProvider).feed(), retry: (_, _) => null);
final artistStoriesProvider = FutureProvider.autoDispose.family<ArtistStories, String>(
  (ref, id) => ref.watch(storyServiceProvider).ofArtist(id),
  retry: (_, _) => null,
);
final highlightProvider = FutureProvider.autoDispose.family<HighlightDetail, String>(
  (ref, id) => ref.watch(storyServiceProvider).highlight(id),
  retry: (_, _) => null,
);
final storyArchiveProvider = FutureProvider.autoDispose<List<StoryItem>>(
  (ref) => ref.watch(storyServiceProvider).archive(),
  retry: (_, _) => null,
);

/// The Stories tab's filters (the Creative Director's Artist Gallery).
final storyLibraryQueryProvider = NotifierProvider<StoryLibraryQueryNotifier, StoryLibraryQuery>(StoryLibraryQueryNotifier.new);

class StoryLibraryQueryNotifier extends Notifier<StoryLibraryQuery> {
  @override
  StoryLibraryQuery build() => const StoryLibraryQuery();
  void set(StoryLibraryQuery q) => state = q;
}

final storyLibraryProvider = FutureProvider.autoDispose<StoryLibrary>(
  (ref) => ref.watch(storyServiceProvider).library(ref.watch(storyLibraryQueryProvider)),
  retry: (_, _) => null,
);

/// After a story / Highlight / photo changed: the rings, her page, the Highlights and the Stories tab read again.
void refreshStories(WidgetRef ref) {
  ref.invalidate(storiesProvider);
  ref.invalidate(storyLibraryProvider);
  ref.invalidate(artistStoriesProvider);
  ref.invalidate(highlightProvider);
  ref.invalidate(storyArchiveProvider);
}

/// A photo's type by its name (the server checks its bytes; a name without a known ending is sent as a JPEG — what the picker makes).
String _photoMime(String name) => switch (name.split('.').last.toLowerCase()) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
