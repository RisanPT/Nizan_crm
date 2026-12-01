// The artists' portfolio (backend /api/artist-portfolio — controllers/artistPortfolioController.js). Every rule is the server's; this
// file only reads what it sends.

int _i(dynamic v) => (v as num?)?.toInt() ?? 0;
double? _dN(dynamic v) => (v as num?)?.toDouble();
String _s(dynamic v) => v?.toString() ?? '';
String? _sN(dynamic v) => v == null || v.toString().isEmpty ? null : v.toString();
bool _b(dynamic v) => v == true;
Map<String, dynamic> _m(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> _l(dynamic v) => ((v as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
List<String> _ls(dynamic v) => ((v as List?) ?? const []).map(_s).toList();

/// The areas an artist's work is rated on (backend utils/workReviewRules.js RATING_AREAS).
const kRatingAreas = <(String, String)>[
  ('base', 'Base & skin'),
  ('eyes', 'Eyes'),
  ('lips', 'Lips'),
  ('hair', 'Hair'),
  ('draping', 'Draping'),
  ('overall', 'Overall'),
];

/// One peer / head review.
class WorkReviewEntry {
  const WorkReviewEntry({required this.id, required this.kind, this.byName = '', this.ratings = const {}, this.wentWell = '', this.improve = '', this.at, this.workClient = '', this.workDay = '', this.workServices = const []});
  final String id, kind, byName, wentWell, improve;
  final Map<String, int> ratings;
  final DateTime? at;
  final String workClient, workDay;
  final List<String> workServices;
  int get overall => ratings['overall'] ?? 0;
  factory WorkReviewEntry.fromJson(Map<String, dynamic> j) {
    final w = _m(j['work']);
    return WorkReviewEntry(
      id: _s(j['id']),
      kind: _s(j['kind']),
      byName: _s(j['byName']),
      ratings: _m(j['ratings']).map((k, v) => MapEntry(k, _i(v))),
      wentWell: _s(j['wentWell']),
      improve: _s(j['improve']),
      at: DateTime.tryParse(_s(j['at']))?.toLocal(),
      workClient: _s(w['client']),
      workDay: _s(w['day']),
      workServices: _ls(w['services']),
    );
  }
}

/// The client's review as an artist sees it (without the team's internal notes).
class ClientReviewView {
  const ClientReviewView({required this.status, this.score = 0, this.testimonial = '', this.likedMost = '', this.couldBeBetter = '', this.artistDidWell = '', this.artistImprove = '', this.areas = const []});
  final String status, testimonial, likedMost, couldBeBetter, artistDidWell, artistImprove;
  final double score;
  final List<({String label, double value})> areas;
  bool get submitted => status == 'submitted';
  factory ClientReviewView.fromJson(Map<String, dynamic> j) => ClientReviewView(
        status: _s(j['status']),
        score: _dN(j['score']) ?? 0,
        testimonial: _s(j['testimonial']),
        likedMost: _s(j['likedMost']),
        couldBeBetter: _s(j['couldBeBetter']),
        artistDidWell: _s(j['artistDidWell']),
        artistImprove: _s(j['artistImprove']),
        areas: [for (final a in _l(j['areas'])) (label: _s(a['label']), value: _dN(a['value']) ?? 0)],
      );
}

/// One of her posts (the finished work).
class MyPost {
  const MyPost({required this.id, this.title = '', this.contentType = '', this.mediaType = '', this.picture = '', this.permalink = '', this.publishedDay = '', this.likes = 0, this.views = 0, this.reach = 0, this.tags = const [], this.creditSource = ''});
  final String id, title, contentType, mediaType, picture, permalink, publishedDay, creditSource;
  final int likes, views, reach;
  final List<String> tags;
  bool get isVideo => mediaType == 'video' || contentType == 'reel' || contentType == 'video';
  factory MyPost.fromJson(Map<String, dynamic> j) => MyPost(
        id: _s(j['id']),
        title: _s(j['title']),
        contentType: _s(j['contentType']),
        mediaType: _s(j['mediaType']),
        picture: _s(j['picture']),
        permalink: _s(j['permalink']),
        publishedDay: _s(j['publishedDay']),
        likes: _i(j['likes']),
        views: _i(j['views']),
        reach: _i(j['reach']),
        tags: _ls(j['tags']),
        creditSource: _s(j['creditSource']),
      );
}

/// A work day's raw files, as they stand.
class WorkDayRaw {
  const WorkDayRaw({required this.day, this.folderName = '', this.state = 'waiting', this.photosDue = false, this.files = 0, this.size = '', this.links = 0, this.uploadPage = ''});
  final String day, folderName, state, size, uploadPage;
  final bool photosDue;
  final int files, links;
  bool get waiting => state == 'waiting';
  factory WorkDayRaw.fromJson(Map<String, dynamic> j) => WorkDayRaw(
        day: _s(j['day']),
        folderName: _s(j['folderName']),
        state: _s(j['state']).isEmpty ? 'waiting' : _s(j['state']),
        photosDue: _b(j['photosDue']),
        files: _i(j['files']),
        size: _s(j['size']),
        links: _i(j['links']),
        uploadPage: _s(j['uploadPage']),
      );
}

/// One of her works.
class PortfolioWork {
  const PortfolioWork({required this.bookingId, this.client = '', this.services = const [], this.place = '', this.status = '', this.days = const [], this.team = const [], this.posts = const [], this.clientReview, this.headReview});
  final String bookingId, client, place, status;
  final List<String> services;
  final List<WorkDayRaw> days;
  final List<({String id, String name, String role})> team;
  final List<MyPost> posts;
  final ClientReviewView? clientReview;
  final WorkReviewEntry? headReview;
  String get firstDay => days.isEmpty ? '' : days.last.day;
  String get lastDay => days.isEmpty ? '' : days.first.day;
  bool get photosDue => days.any((d) => d.photosDue);
  String get picture => posts.map((p) => p.picture).firstWhere((p) => p.isNotEmpty, orElse: () => '');
  factory PortfolioWork.fromJson(Map<String, dynamic> j) => PortfolioWork(
        bookingId: _s(j['bookingId']),
        client: _s(j['client']),
        services: _ls(j['services']),
        place: _s(j['place']),
        status: _s(j['status']),
        days: [for (final d in _l(j['days'])) WorkDayRaw.fromJson(d)],
        team: [for (final t in _l(j['team'])) (id: _s(t['id']), name: _s(t['name']), role: _s(t['role']))],
        posts: [for (final p in _l(j['posts'])) MyPost.fromJson(p)],
        clientReview: j['clientReview'] is Map ? ClientReviewView.fromJson(_m(j['clientReview'])) : null,
        headReview: j['headReview'] is Map ? WorkReviewEntry.fromJson(_m(j['headReview'])) : null,
      );
}

class PortfolioMe {
  const PortfolioMe({required this.employeeId, this.name = '', this.photo = '', this.instagram = '', this.artistRole = '', this.works = const [], this.month = '', this.today = '', this.dropbox = false, this.totalWorks = 0, this.totalPosts = 0, this.clientReviews = 0, this.avgClientScore});
  final String employeeId, name, photo, instagram, artistRole, month, today;
  final List<PortfolioWork> works;
  final bool dropbox;
  final int totalWorks, totalPosts, clientReviews;
  final double? avgClientScore;
  factory PortfolioMe.fromJson(Map<String, dynamic> j) {
    final t = _m(j['totals']);
    return PortfolioMe(
      employeeId: _s(j['employeeId']),
      name: _s(j['name']),
      photo: _s(j['photo']),
      instagram: _s(j['instagram']),
      artistRole: _s(j['artistRole']),
      month: _s(j['month']),
      today: _s(j['today']),
      dropbox: _b(j['dropbox']),
      works: [for (final w in _l(j['works'])) PortfolioWork.fromJson(w)],
      totalWorks: _i(t['works']),
      totalPosts: _i(t['posts']),
      clientReviews: _i(t['clientReviews']),
      avgClientScore: _dN(t['avgClientScore']),
    );
  }
}

/// A colleague's post (never the client).
class OthersPost {
  const OthersPost({required this.id, this.contentType = '', this.mediaType = '', this.picture = '', this.permalink = '', this.publishedDay = '', this.likes = 0, this.views = 0, this.tags = const [], this.artists = const [], this.myReviews = const {}});
  final String id, contentType, mediaType, picture, permalink, publishedDay;
  final int likes, views;
  final List<String> tags;
  final List<({String id, String name})> artists;

  /// artist id → the stars the viewer gave her on this post
  final Map<String, int> myReviews;
  bool get isVideo => mediaType == 'video' || contentType == 'reel' || contentType == 'video';
  factory OthersPost.fromJson(Map<String, dynamic> j) => OthersPost(
        id: _s(j['id']),
        contentType: _s(j['contentType']),
        mediaType: _s(j['mediaType']),
        picture: _s(j['picture']),
        permalink: _s(j['permalink']),
        publishedDay: _s(j['publishedDay']),
        likes: _i(j['likes']),
        views: _i(j['views']),
        tags: _ls(j['tags']),
        artists: [for (final a in _l(j['artists'])) (id: _s(a['id']), name: _s(a['name']))],
        myReviews: {for (final r in _l(j['myReviews'])) _s(r['artistId']): _i(r['overall'])},
      );
}

class OthersPage {
  const OthersPage({this.page = 1, this.pageSize = 24, this.total = 0, this.posts = const []});
  final int page, pageSize, total;
  final List<OthersPost> posts;
  bool get hasMore => page * pageSize < total;
  factory OthersPage.fromJson(Map<String, dynamic> j) => OthersPage(page: _i(j['page']), pageSize: _i(j['pageSize']), total: _i(j['total']), posts: [for (final p in _l(j['posts'])) OthersPost.fromJson(p)]);
}

class PortfolioArtist {
  const PortfolioArtist({required this.id, required this.name, this.photo = '', this.instagram = '', this.artistRole = '', this.posts = 0});
  final String id, name, photo, instagram, artistRole;
  final int posts;
  factory PortfolioArtist.fromJson(Map<String, dynamic> j) =>
      PortfolioArtist(id: _s(j['id']), name: _s(j['name']), photo: _s(j['photo']), instagram: _s(j['instagram']), artistRole: _s(j['artistRole']), posts: _i(j['posts']));
}

class RawFile {
  const RawFile({required this.name, this.size = 0, this.kind = 'other', this.url = ''});
  final String name, kind, url;
  final int size;
  factory RawFile.fromJson(Map<String, dynamic> j) => RawFile(name: _s(j['name']), size: _i(j['size']), kind: _s(j['kind']), url: _s(j['url']));
}

class RawFiles {
  const RawFiles({required this.day, this.folderName = '', this.dropbox = false, this.uploadPage = '', this.files = const [], this.more = 0, this.links = const []});
  final String day, folderName, uploadPage;
  final bool dropbox;
  final List<RawFile> files;
  final int more;
  final List<({String url, String label, String addedByName})> links;
  factory RawFiles.fromJson(Map<String, dynamic> j) => RawFiles(
        day: _s(j['day']),
        folderName: _s(j['folderName']),
        dropbox: _b(j['dropbox']),
        uploadPage: _s(j['uploadPage']),
        files: [for (final f in _l(j['files'])) RawFile.fromJson(f)],
        more: _i(j['more']),
        links: [for (final l in _l(j['links'])) (url: _s(l['url']), label: _s(l['label']), addedByName: _s(l['addedByName']))],
      );
}

class ClientReviewRow {
  const ClientReviewRow({this.bookingId, this.client = '', this.day = '', this.score = 0, this.review});
  final String? bookingId;
  final String client, day;
  final double score;
  final ClientReviewView? review;
  factory ClientReviewRow.fromJson(Map<String, dynamic> j) => ClientReviewRow(
        bookingId: _sN(j['bookingId']),
        client: _s(j['client']),
        day: _s(j['day']),
        score: _dN(j['score']) ?? 0,
        review: j['review'] is Map ? ClientReviewView.fromJson(_m(j['review'])) : null,
      );
}

/// Average stars per area ('overall', 'eyes'…; null = nobody rated it).
Map<String, double?> _avgs(dynamic v) => _m(v).map((k, val) => MapEntry(k, _dN(val)));

/// Her Reviews tab (or, for the Artist Head, one artist's reviews — with the peers' too).
class ArtistReviews {
  const ArtistReviews({this.client = const [], this.head = const [], this.peer = const [], this.clientAverage, this.headAverages = const {}, this.peerAverages = const {}, this.artistName = ''});
  final List<ClientReviewRow> client;
  final List<WorkReviewEntry> head, peer;
  final double? clientAverage;
  final Map<String, double?> headAverages, peerAverages;
  final String artistName;
  factory ArtistReviews.fromJson(Map<String, dynamic> j) {
    final a = _m(j['averages']);
    return ArtistReviews(
      client: [for (final c in _l(j['client'])) ClientReviewRow.fromJson(c)],
      head: [for (final r in _l(j['head'])) WorkReviewEntry.fromJson(r)],
      peer: [for (final r in _l(j['peer'])) WorkReviewEntry.fromJson(r)],
      clientAverage: _dN(a['client']),
      headAverages: _avgs(a['head']),
      peerAverages: _avgs(a['peer']),
      artistName: _s(_m(j['artist'])['name']),
    );
  }
}

/// One work waiting for the Artist Head's review.
class HeadQueueItem {
  const HeadQueueItem({required this.bookingId, this.client = '', this.services = const [], this.place = '', this.days = const [], this.artists = const [], this.rawOwed = const [], this.posts = 0});
  final String bookingId, client, place;
  final List<String> services, days, rawOwed;
  final List<({String id, String name, String role, WorkReviewEntry? head})> artists;
  final int posts;
  factory HeadQueueItem.fromJson(Map<String, dynamic> j) => HeadQueueItem(
        bookingId: _s(j['bookingId']),
        client: _s(j['client']),
        services: _ls(j['services']),
        place: _s(j['place']),
        days: _ls(j['days']),
        rawOwed: _ls(j['rawOwed']),
        posts: _i(j['posts']),
        artists: [
          for (final a in _l(j['artists']))
            (
              id: _s(a['id']),
              name: _s(a['name']),
              role: _s(a['role']),
              head: a['headReview'] is Map ? WorkReviewEntry.fromJson(_m(a['headReview'])) : null,
            ),
        ],
      );
}
