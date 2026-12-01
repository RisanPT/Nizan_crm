import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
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
  Future<PortfolioFilters> filters() => _call('load the filters', () => _dio.get('/artist-portfolio/filters'), PortfolioFilters.fromJson);
  Future<List<PortfolioArtist>> artists() => _call('load the artists', () => _dio.get('/artist-portfolio/artists'), (j) => [for (final a in (j['artists'] as List? ?? const [])) PortfolioArtist.fromJson(Map<String, dynamic>.from(a as Map))]);
  Future<ArtistReviews> myReviews() => _call('load your reviews', () => _dio.get('/artist-portfolio/reviews'), ArtistReviews.fromJson);

  /// A review (peer / head): { ratings: {overall: 4, …}, wentWell, improve }.
  Future<void> savePeerReview(String postId, String artistId, Map<String, dynamic> body) => _call('save your review', () => _dio.put('/artist-portfolio/others/$postId/reviews/$artistId', data: body), (_) {});
  Future<void> saveHeadReview(String bookingId, String artistId, Map<String, dynamic> body) => _call('save the review', () => _dio.put('/artist-portfolio/head/works/$bookingId/reviews/$artistId', data: body), (_) {});

  Future<List<HeadQueueItem>> headQueue() => _call('load the works to review', () => _dio.get('/artist-portfolio/head/queue'), (j) => [for (final i in (j['items'] as List? ?? const [])) HeadQueueItem.fromJson(Map<String, dynamic>.from(i as Map))]);
  Future<ArtistReviews> headArtist(String employeeId) => _call('load the artist\'s reviews', () => _dio.get('/artist-portfolio/head/artist/$employeeId'), ArtistReviews.fromJson);
}

String _mimeOf(String name) => switch (name.split('.').last.toLowerCase()) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'heic' || 'heif' => 'image/heic',
      _ => 'image/jpeg',
    };

/// The Other Artists filters.
class OthersQuery {
  const OthersQuery({this.artist = '', this.look = '', this.district = '', this.month = '', this.page = 1});
  final String artist, look, district, month;
  final int page;
  bool get filtered => artist.isNotEmpty || look.isNotEmpty || district.isNotEmpty || month.isNotEmpty;
  Map<String, dynamic> get query => {
        if (artist.isNotEmpty) 'artist': artist,
        if (look.isNotEmpty) 'look': look,
        if (district.isNotEmpty) 'district': district,
        if (month.isNotEmpty) 'month': month,
        'page': page,
      };

  /// [page] goes back to 1 whenever a filter changes (unless it is given).
  OthersQuery copyWith({String? artist, String? look, String? district, String? month, int? page}) => OthersQuery(
        artist: artist ?? this.artist,
        look: look ?? this.look,
        district: district ?? this.district,
        month: month ?? this.month,
        page: page ?? (artist == null && look == null && district == null && month == null ? this.page : 1),
      );
  @override
  bool operator ==(Object other) => other is OthersQuery && other.artist == artist && other.look == look && other.district == district && other.month == month && other.page == page;
  @override
  int get hashCode => Object.hash(artist, look, district, month, page);
}

/// What the Other Artists filters can offer (backend GET /artist-portfolio/filters): the looks, districts and months that have posts.
class PortfolioFilters {
  const PortfolioFilters({this.looks = const [], this.districts = const [], this.months = const []});
  final List<({String value, int posts})> looks, districts, months;
  static List<({String value, int posts})> _l(dynamic v) => [
        for (final e in ((v as List?) ?? const []).whereType<Map>()) (value: (e['value'] ?? '').toString(), posts: (e['posts'] as num?)?.toInt() ?? 0),
      ];
  factory PortfolioFilters.fromJson(Map<String, dynamic> j) => PortfolioFilters(looks: _l(j['looks']), districts: _l(j['districts']), months: _l(j['months']));
}

/// The looks the Other Artists filter offers (the tags the server gives a work — backend utils/workTags.js).
const kLooks = ['bridal', 'reception', 'engagement', 'haldi', 'mehendi', 'party', 'saree draping', 'hairstyle', 'groom', 'baby shower', 'photoshoot'];

final portfolioServiceProvider = Provider<PortfolioService>((ref) => PortfolioService(ref.watch(dioProvider)));

/// The month My Works shows ('YYYY-MM', IST).
final portfolioMonthProvider = StateProvider<String>((ref) {
  final now = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
  return '${now.year}-${now.month.toString().padLeft(2, '0')}';
});

final portfolioMeProvider = FutureProvider.autoDispose<PortfolioMe>((ref) => ref.watch(portfolioServiceProvider).me(ref.watch(portfolioMonthProvider)), retry: (_, _) => null);
final myPostsProvider = FutureProvider.autoDispose<List<MyPost>>((ref) => ref.watch(portfolioServiceProvider).myPosts(), retry: (_, _) => null);
final othersQueryProvider = StateProvider<OthersQuery>((ref) => const OthersQuery());
final othersProvider = FutureProvider.autoDispose.family<OthersPage, OthersQuery>((ref, q) => ref.watch(portfolioServiceProvider).others(q), retry: (_, _) => null);
final portfolioFiltersProvider = FutureProvider.autoDispose<PortfolioFilters>((ref) => ref.watch(portfolioServiceProvider).filters(), retry: (_, _) => null);
final portfolioArtistsProvider = FutureProvider.autoDispose<List<PortfolioArtist>>((ref) => ref.watch(portfolioServiceProvider).artists(), retry: (_, _) => null);
final rawFilesProvider = FutureProvider.autoDispose.family<RawFiles, ({String bookingId, String day})>((ref, k) => ref.watch(portfolioServiceProvider).raw(k.bookingId, k.day), retry: (_, _) => null);
final myReviewsProvider = FutureProvider.autoDispose<ArtistReviews>((ref) => ref.watch(portfolioServiceProvider).myReviews(), retry: (_, _) => null);
final headQueueProvider = FutureProvider.autoDispose<List<HeadQueueItem>>((ref) => ref.watch(portfolioServiceProvider).headQueue(), retry: (_, _) => null);
final headArtistReviewsProvider = FutureProvider.autoDispose.family<ArtistReviews, String>((ref, id) => ref.watch(portfolioServiceProvider).headArtist(id), retry: (_, _) => null);

/// After a change: everything the portfolio shows is read again.
void refreshPortfolioScreens(WidgetRef ref) {
  ref.invalidate(portfolioMeProvider);
  ref.invalidate(myPostsProvider);
  ref.invalidate(othersProvider);
  ref.invalidate(rawFilesProvider);
  ref.invalidate(myReviewsProvider);
  ref.invalidate(headQueueProvider);
  ref.invalidate(headArtistReviewsProvider);
}
