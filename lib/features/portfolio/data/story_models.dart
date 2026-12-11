// The artists' STORIES (backend controllers/artistStoryController.js): a photo / short video an artist posts for 24 hours, her
// Highlights, who saw hers, and the Creative Director's Stories tab (every story, kept for good).

String _s(Object? v) => v?.toString() ?? '';
bool _b(Object? v) => v == true;
int _i(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
DateTime? _d(Object? v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
Map<String, dynamic> _m(Object? v) => v is Map ? Map<String, dynamic>.from(v) : const {};
List<Map<String, dynamic>> _l(Object? v) => [for (final x in (v is List ? v : const [])) _m(x)];

/// One story: a photo / video she posted herself ([url] plays it; [poster] its picture). A work uploaded / approved to the gallery is
/// never a story by itself (the user: "when upload video didn't need the also upload to story it was seperate logic").
class StoryItem {
  const StoryItem({
    required this.id,
    this.mediaType = 'photo',
    this.caption = '',
    this.at,
    this.expiresAt,
    this.live = true,
    this.url = '',
    this.poster = '',
    this.seen = false,
    this.mine = false,
    this.views = 0,
  });
  final String id, mediaType, caption, url, poster;
  final DateTime? at, expiresAt;
  final bool live, seen, mine;

  /// How many saw it (hers only).
  final int views;

  bool get isVideo => mediaType == 'video';

  StoryItem seenNow() => StoryItem(
    id: id,
    mediaType: mediaType,
    caption: caption,
    at: at,
    expiresAt: expiresAt,
    live: live,
    url: url,
    poster: poster,
    seen: true,
    mine: mine,
    views: views,
  );

  factory StoryItem.fromJson(Map<String, dynamic> j) => StoryItem(
    id: _s(j['id']),
    mediaType: _s(j['mediaType']) == 'video' ? 'video' : 'photo',
    caption: _s(j['caption']),
    at: _d(j['at']),
    expiresAt: _d(j['expiresAt']),
    live: j['live'] != false,
    url: _s(j['url']),
    poster: _s(j['poster']),
    seen: _b(j['seen']),
    mine: _b(j['mine']),
    views: _i(j['views']),
  );
}

/// One artist's ring: her stories now, oldest first (as they play). [seen] = the viewer saw them all.
class StoryRing {
  const StoryRing({
    required this.employeeId,
    this.name = '',
    this.photo = '',
    this.mine = false,
    this.seen = false,
    this.stories = const [],
  });
  final String employeeId, name, photo;
  final bool mine, seen;
  final List<StoryItem> stories;

  factory StoryRing.fromJson(Map<String, dynamic> j) => StoryRing(
    employeeId: _s(j['employeeId']),
    name: _s(j['name']),
    photo: _s(j['photo']),
    mine: _b(j['mine']),
    seen: _b(j['seen']),
    stories: [for (final s in _l(j['stories'])) StoryItem.fromJson(s)],
  );
}

/// Why a story is taken down (the server's list).
typedef StoryReason = ({String key, String label});

/// The rings at the top of the Artist Gallery and the Portfolio.
class StoriesFeed {
  const StoriesFeed({this.rings = const [], this.me, this.canPost = false, this.canRemove = false, this.reasons = const []});
  final List<StoryRing> rings;

  /// The viewer, when she is an artist: her own circle ("Your story") shows even with no story up.
  final ({String employeeId, String name, String photo})? me;

  /// She may post (an artist, and uploads are set up); the viewer may take others' down (the Creative Director / admin).
  final bool canPost, canRemove;
  final List<StoryReason> reasons;

  StoryRing? get mine => rings.where((r) => r.mine).firstOrNull;

  factory StoriesFeed.fromJson(Map<String, dynamic> j) => StoriesFeed(
    rings: [for (final r in _l(j['rings'])) StoryRing.fromJson(r)],
    me: j['me'] is Map ? (employeeId: _s(_m(j['me'])['employeeId']), name: _s(_m(j['me'])['name']), photo: _s(_m(j['me'])['photo'])) : null,
    canPost: _b(j['canPost']),
    canRemove: _b(j['canRemove']),
    reasons: [for (final r in _l(j['reasons'])) (key: _s(r['key']), label: _s(r['label']))],
  );
}

/// A Highlight as its circle: the name, the cover's picture, how many stories.
class HighlightCard {
  const HighlightCard({required this.id, this.title = '', this.cover = '', this.count = 0});
  final String id, title, cover;
  final int count;

  factory HighlightCard.fromJson(Map<String, dynamic> j) =>
      HighlightCard(id: _s(j['id']), title: _s(j['title']), cover: _s(j['cover']), count: _i(j['count']));
}

/// One artist's stories now and her Highlights (her Portfolio). [photoMine] = she set the photo herself (she may take it off).
class ArtistStories {
  const ArtistStories({
    required this.employeeId,
    this.name = '',
    this.photo = '',
    this.photoMine = false,
    this.mine = false,
    this.canRemove = false,
    this.stories = const [],
    this.highlights = const [],
  });
  final String employeeId, name, photo;
  final bool photoMine, mine, canRemove;
  final List<StoryItem> stories;
  final List<HighlightCard> highlights;

  bool get seen => stories.every((s) => s.seen);
  StoryRing get ring => StoryRing(employeeId: employeeId, name: name, photo: photo, mine: mine, seen: seen, stories: stories);

  factory ArtistStories.fromJson(Map<String, dynamic> j) => ArtistStories(
    employeeId: _s(j['employeeId']),
    name: _s(j['name']),
    photo: _s(j['photo']),
    photoMine: _b(j['photoMine']),
    mine: _b(j['mine']),
    canRemove: _b(j['canRemove']),
    stories: [for (final s in _l(j['stories'])) StoryItem.fromJson(s)],
    highlights: [for (final h in _l(j['highlights'])) HighlightCard.fromJson(h)],
  );
}

/// A Highlight opened: its stories in order.
class HighlightDetail {
  const HighlightDetail({
    required this.id,
    this.title = '',
    this.employeeId = '',
    this.name = '',
    this.photo = '',
    this.mine = false,
    this.stories = const [],
  });
  final String id, title, employeeId, name, photo;
  final bool mine;
  final List<StoryItem> stories;

  factory HighlightDetail.fromJson(Map<String, dynamic> j) => HighlightDetail(
    id: _s(j['id']),
    title: _s(j['title']),
    employeeId: _s(j['employeeId']),
    name: _s(j['name']),
    photo: _s(j['photo']),
    mine: _b(j['mine']),
    stories: [for (final s in _l(j['stories'])) StoryItem.fromJson(s)],
  );
}

/// Someone who saw her story.
typedef StorySeenBy = ({String name, String photo, DateTime? at});

StorySeenBy storyViewerFromJson(Map<String, dynamic> j) => (name: _s(j['name']), photo: _s(j['photo']), at: _d(j['at']));

/// "now", "5m", "3h", "1d" — how long ago a story went up.
String storyAge(DateTime? at, {DateTime? now}) {
  if (at == null) return '';
  final d = (now ?? DateTime.now()).difference(at);
  if (d.inMinutes < 1) return 'now';
  if (d.inHours < 1) return '${d.inMinutes}m';
  if (d.inDays < 1) return '${d.inHours}h';
  return '${d.inDays}d';
}

/// One story in the Creative Director's Stories tab: the story, who posted it, how many saw it, whether it is in her Highlights and
/// where its file is in the company Dropbox.
class LibraryStory {
  const LibraryStory({
    required this.story,
    required this.employeeId,
    this.name = '',
    this.photo = '',
    this.views = 0,
    this.inHighlight = false,
    this.dropboxPath = '',
  });
  final StoryItem story;
  final String employeeId, name, photo, dropboxPath;
  final int views;
  final bool inHighlight;

  String get id => story.id;

  /// Still up for its 24 hours (then it is taken down, not deleted).
  bool get live => story.live;

  factory LibraryStory.fromJson(Map<String, dynamic> j) => LibraryStory(
    story: StoryItem.fromJson(j),
    employeeId: _s(j['employeeId']),
    name: _s(j['name']),
    photo: _s(j['photo']),
    views: _i(j['views']),
    inHighlight: _b(j['inHighlight']),
    dropboxPath: _s(j['dropboxPath']),
  );
}

/// The Stories tab's filters: an artist, a month (YYYY-MM), photos or videos, the page.
class StoryLibraryQuery {
  const StoryLibraryQuery({this.artist = '', this.month = '', this.type = '', this.page = 1});
  final String artist, month, type;
  final int page;

  StoryLibraryQuery copyWith({String? artist, String? month, String? type, int? page}) => StoryLibraryQuery(
    artist: artist ?? this.artist,
    month: month ?? this.month,
    type: type ?? this.type,
    // a new filter starts at the first page
    page: page ?? (artist != null || month != null || type != null ? 1 : this.page),
  );

  Map<String, dynamic> get params => {
    if (artist.isNotEmpty) 'artist': artist,
    if (month.isNotEmpty) 'month': month,
    if (type.isNotEmpty) 'type': type,
    if (page > 1) 'page': page,
  };

  @override
  bool operator ==(Object other) =>
      other is StoryLibraryQuery && other.artist == artist && other.month == month && other.type == type && other.page == page;
  @override
  int get hashCode => Object.hash(artist, month, type, page);
}

/// A page of the Stories tab, with the artists and months to filter by.
class StoryLibrary {
  const StoryLibrary({
    this.stories = const [],
    this.total = 0,
    this.page = 1,
    this.hasMore = false,
    this.artists = const [],
    this.months = const [],
    this.me = '',
    this.reasons = const [],
  });
  final List<LibraryStory> stories;
  final int total, page;
  final bool hasMore;
  final List<({String employeeId, String name, int count})> artists;
  final List<({String value, int count})> months;

  /// The viewer's own employee id (her own story is deleted, never taken down).
  final String me;
  final List<StoryReason> reasons;

  factory StoryLibrary.fromJson(Map<String, dynamic> j) => StoryLibrary(
    stories: [for (final s in _l(j['stories'])) LibraryStory.fromJson(s)],
    total: _i(j['total']),
    page: _i(j['page']) < 1 ? 1 : _i(j['page']),
    hasMore: _b(j['hasMore']),
    artists: [for (final a in _l(j['artists'])) (employeeId: _s(a['employeeId']), name: _s(a['name']), count: _i(a['count']))],
    months: [for (final m in _l(j['months'])) (value: _s(m['value']), count: _i(m['count']))],
    me: _s(j['me']),
    reasons: [for (final r in _l(j['reasons'])) (key: _s(r['key']), label: _s(r['label']))],
  );
}
