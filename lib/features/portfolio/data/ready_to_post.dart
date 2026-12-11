// READY TO POST (the user, 2026-12-10): the videos the Creative Director approved, for Marketing to post on Instagram — who did which
// part (with her Instagram handle), the bride, her "OK to post" and a draft caption. Marketing marks one POSTED (its Instagram link,
// which attaches back to the video) or NOT POSTING. The rules are the server's (backend utils/readyToPost.js); this file reads what it
// sends.

import 'package:intl/intl.dart';
import 'package:nizan_crm/features/portfolio/data/post_consent.dart';

int _i(dynamic v) => (v as num?)?.toInt() ?? 0;
int? _io(dynamic v) => (v as num?)?.toInt();
String _s(dynamic v) => v?.toString() ?? '';
List<Map<String, dynamic>> _l(dynamic v) => ((v as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
Map<String, dynamic>? _m(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : null;

/// The four lists: the bride said yes; she has not (Marketing may still post it, warned); posted; not posting.
const kReadyStates = <(String, String)>[
  ('ready', 'Ready to post'),
  ('waiting', 'Waiting for her OK'),
  ('posted', 'Posted'),
  ('skipped', 'Not posting'),
];

/// A "not posting" note may be this long (the server's rule).
const kMaxPostNote = 300;

/// Is [text] an Instagram post's or reel's link (as the server takes it: instagram.com/…/p|reel|tv/CODE)?
bool isInstagramPostLink(String text) {
  final t = text.trim();
  final u = Uri.tryParse(RegExp(r'^[a-z][a-z0-9+.-]*://', caseSensitive: false).hasMatch(t) ? t : 'https://$t');
  if (u == null || !(u.scheme == 'http' || u.scheme == 'https')) return false;
  if (!RegExp(r'(^|\.)instagram\.com$', caseSensitive: false).hasMatch(u.host)) return false;
  return RegExp(r'/(p|reel|reels|tv)/[A-Za-z0-9_-]{5,}(/|$)').hasMatch(u.path);
}

/// '2026-12-09' → 'Wed 9 Dec'.
String readyDay(String day) {
  final d = DateTime.tryParse(day);
  return d == null ? day : DateFormat('EEE d MMM').format(d);
}

/// One person on the video: her part and Instagram handle ('' = none saved).
class ReadyPerson {
  const ReadyPerson({required this.id, required this.name, this.handle = '', this.part = ''});
  final String id, name, handle, part;

  /// 'Makeup', 'Hair', 'Saree draping', '' (on the team, part not set).
  String get partLabel => switch (part) {
    'makeup' => 'Makeup',
    'hair' => 'Hair',
    'draping' => 'Saree draping',
    _ => '',
  };
  factory ReadyPerson.fromJson(Map<String, dynamic> j) =>
      ReadyPerson(id: _s(j['id']), name: _s(j['name']), handle: _s(j['handle']), part: _s(j['part']));
}

/// Marketing's answer: posted (its link, day, the Instagram figures once the sync has the post) or not posting (why).
class PostAnswer {
  const PostAnswer({
    required this.state,
    this.permalink = '',
    this.postedDay = '',
    this.byName = '',
    this.note = '',
    this.at,
    this.views,
    this.likes,
    this.comments,
  });
  final String state, permalink, postedDay, byName, note;
  final DateTime? at;
  final int? views, likes, comments;
  bool get posted => state == 'posted';
  bool get skipped => state == 'skipped';

  /// 'Posted Wed 9 Dec by Meera' / 'Not posting — by Meera'
  String get line => posted
      ? ['Posted', if (postedDay.isNotEmpty) readyDay(postedDay), if (byName.isNotEmpty) 'by $byName'].join(' ')
      : ['Not posting', if (byName.isNotEmpty) '— $byName'].join(' ');

  /// '1,200 views · 88 likes · 9 comments' ('' until the Instagram sync has the post).
  String get figures {
    final f = NumberFormat.decimalPattern('en_IN');
    return [
      if (views != null) '${f.format(views)} views',
      if (likes != null) '${f.format(likes)} likes',
      if (comments != null) '${f.format(comments)} comments',
    ].join(' · ');
  }

  static PostAnswer? maybe(dynamic j) => _m(j) == null || _s(_m(j)!['state']).isEmpty ? null : PostAnswer.fromJson(_m(j)!);
  factory PostAnswer.fromJson(Map<String, dynamic> j) => PostAnswer(
    state: _s(j['state']),
    permalink: _s(j['permalink']),
    postedDay: _s(j['postedDay']),
    byName: _s(j['byName']),
    note: _s(j['note']),
    at: DateTime.tryParse(_s(j['at']))?.toLocal(),
    views: _io(j['views']),
    likes: _io(j['likes']),
    comments: _io(j['comments']),
  );
}

/// An Instagram post of the same work that may be this video (the sync credited it to the work, after the approval).
class FoundPost {
  const FoundPost({required this.permalink, this.day = '', this.picture = '', this.views = 0});
  final String permalink, day, picture;
  final int views;
  static FoundPost? maybe(dynamic j) => _m(j) == null || _s(_m(j)!['permalink']).isEmpty
      ? null
      : FoundPost(permalink: _s(_m(j)!['permalink']), day: _s(_m(j)!['day']), picture: _s(_m(j)!['picture']), views: _i(_m(j)!['views']));
}

/// One approved video on the list.
class ReadyVideo {
  const ReadyVideo({
    required this.id,
    this.title = '',
    this.picture = '',
    this.link = '',
    this.bookingId = '',
    this.bookingNumber = '',
    this.client = '',
    this.workDay = '',
    this.people = const [],
    this.tags = const [],
    this.approvedByName = '',
    this.liveDay = '',
    this.caption = '',
    this.post,
    this.found,
    this.consent,
  });
  final String id, title, picture, link, bookingId, bookingNumber, client, workDay, approvedByName, liveDay, caption;
  final List<ReadyPerson> people;
  final List<String> tags;
  final PostAnswer? post;
  final FoundPost? found;
  final PostConsent? consent;

  /// The bride said yes.
  bool get okToPost => consent?.isYes ?? false;

  /// 'Amina K · #BK-1 · Sat 5 Dec'
  String get workLine =>
      [client, if (bookingNumber.isNotEmpty) '#$bookingNumber', readyDay(workDay)].where((t) => t.isNotEmpty).join(' · ');

  /// 'Makeup · Nihala (@nihala.mua)   Hair · Sana'
  String get peopleLine => people
      .map((p) => [if (p.partLabel.isNotEmpty) '${p.partLabel} ·', p.name, if (p.handle.isNotEmpty) '(@${p.handle})'].join(' '))
      .join('   ');

  factory ReadyVideo.fromJson(Map<String, dynamic> j) {
    final work = _m(j['work']) ?? const <String, dynamic>{};
    return ReadyVideo(
      id: _s(j['id']),
      title: _s(j['title']),
      picture: _s(j['picture']),
      link: _s(j['link']),
      bookingId: _s(j['bookingId']),
      bookingNumber: _s(work['bookingNumber']),
      client: _s(work['client']),
      workDay: _s(work['day']).isNotEmpty ? _s(work['day']) : _s(j['workDay']),
      people: [for (final p in _l(j['people'])) ReadyPerson.fromJson(p)],
      tags: [for (final t in (j['tags'] as List? ?? const [])) _s(t)],
      approvedByName: _s(j['approvedByName']),
      liveDay: _s(j['liveDay']),
      caption: _s(j['caption']),
      post: PostAnswer.maybe(j['post']),
      found: FoundPost.maybe(j['found']),
      consent: PostConsent.maybe(j['consent']),
    );
  }
}

class ReadyPage {
  const ReadyPage({this.state = 'ready', this.page = 1, this.hasMore = false, this.counts = const {}, this.items = const []});
  final String state;
  final int page;
  final bool hasMore;

  /// How many in each list (ready / waiting / posted / skipped).
  final Map<String, int> counts;
  final List<ReadyVideo> items;
  int countOf(String state) => counts[state] ?? 0;
  factory ReadyPage.fromJson(Map<String, dynamic> j) => ReadyPage(
    state: _s(j['state']),
    page: _i(j['page']) < 1 ? 1 : _i(j['page']),
    hasMore: j['hasMore'] == true,
    counts: {for (final e in (_m(j['counts']) ?? const {}).entries) e.key: _i(e.value)},
    items: [for (final i in _l(j['items'])) ReadyVideo.fromJson(i)],
  );
}
