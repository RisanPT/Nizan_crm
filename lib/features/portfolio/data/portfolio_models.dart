// The artists' portfolio (backend /api/artist-portfolio — controllers/artistPortfolioController.js). Every rule is the server's; this
// file only reads what it sends.

import 'package:nizan_crm/features/portfolio/data/post_consent.dart';
import 'package:nizan_crm/features/portfolio/data/submission_models.dart';

export 'package:nizan_crm/features/portfolio/data/post_consent.dart';
export 'package:nizan_crm/features/portfolio/data/submission_models.dart';
export 'package:nizan_crm/features/portfolio/data/ready_to_post.dart';

int _i(dynamic v) => (v as num?)?.toInt() ?? 0;
double? _dN(dynamic v) => (v as num?)?.toDouble();
String _s(dynamic v) => v?.toString() ?? '';
String? _sN(dynamic v) => v == null || v.toString().isEmpty ? null : v.toString();
bool _b(dynamic v) => v == true;
Map<String, dynamic> _m(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> _l(dynamic v) => ((v as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
List<String> _ls(dynamic v) => ((v as List?) ?? const []).map(_s).toList();

/// The parts of a finished look (backend utils/workParts.js): each photo / video is credited part by part — the makeup artist, the one
/// who did the hair, the one who draped the saree — so each artist's and assistant's portfolio is her own part.
const kParts = <(String, String)>[('makeup', 'Makeup'), ('hair', 'Hair'), ('draping', 'Saree draping')];

/// 'hair' → 'Hair' ('' = part not set).
String partLabel(String part) => kParts.firstWhere((p) => p.$1 == part, orElse: () => (part, part.isEmpty ? 'Part not set' : part)).$2;

/// Who did one part of a work ([part] '' = on it, part not set).
typedef Credit = ({String id, String name, String part});

List<Credit> _credits(dynamic v) => [for (final c in _l(v)) (id: _s(c['id'] ?? c['employeeId']), name: _s(c['name']), part: _s(c['part']))];

/// "Makeup · Nihala  ·  Hair · Sana" — each part with who did it, in the parts' order; people with no part set last, by name.
String creditLine(List<Credit> credits) {
  if (credits.isEmpty) return '';
  final out = <String>[];
  for (final (key, label) in kParts) {
    final who = [for (final c in credits) if (c.part == key && c.name.isNotEmpty) c.name];
    if (who.isNotEmpty) out.add('$label · ${who.join(' & ')}');
  }
  final named = {for (final c in credits) if (c.part.isNotEmpty) c.name};
  final rest = [for (final c in credits) if (c.part.isEmpty && c.name.isNotEmpty && !named.contains(c.name)) c.name];
  if (rest.isNotEmpty) out.add(rest.join(', '));
  return out.join('   ');
}

/// The first name [creditLine] shows (makeup before hair before draping, then anyone with no part): '' when nobody is named.
String leadCredit(List<Credit> credits) => leadCreditOf(credits)?.name ?? '';

/// Who [leadCredit] names (null = nobody).
Credit? leadCreditOf(List<Credit> credits) {
  for (final (key, _) in kParts) {
    for (final c in credits) {
      if (c.part == key && c.name.isNotEmpty) return c;
    }
  }
  for (final c in credits) {
    if (c.name.isNotEmpty) return c;
  }
  return null;
}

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
  const MyPost({required this.id, this.title = '', this.contentType = '', this.mediaType = '', this.picture = '', this.permalink = '', this.publishedDay = '', this.likes = 0, this.views = 0, this.reach = 0, this.tags = const [], this.creditSource = '', this.source = 'instagram', this.fileName = '', this.rejected = false, this.rejection, this.myParts = const [], this.review, this.workDay = '', this.bookingId = '', this.look = ''});

  /// A video she sent the Creative Director: waiting for the decision, or SENT BACK to her (locked, with why) — null for one in the
  /// gallery.
  final SubmissionReview? review;
  bool get sentBack => review?.returned ?? false;
  bool get waitingForCd => review?.waiting ?? false;

  /// A Dropbox work's own day, and its work.
  final String workDay, bookingId;

  /// The part(s) she did on it ('makeup', 'hair', 'draping'); empty = her part is not set.
  final List<String> myParts;

  /// A video sent from the app: 'full' (the whole look, the day's team) or 'part' (one part, hers alone); '' = added by the CD.
  final String look;

  /// Kept OUT of the gallery as Rejected — for training: only she (and the heads) see it, with why ([rejection]).
  final bool rejected;
  final ItemRejection? rejection;
  final String id, title, contentType, mediaType, picture, permalink, publishedDay, creditSource;
  final int likes, views, reach;
  final List<String> tags;

  /// 'instagram' (a Team N post) or 'dropbox' (a photo / video the Creative Director or admin added from Dropbox).
  final String source;
  final String fileName;
  bool get isVideo => mediaType == 'video' || contentType == 'reel' || contentType == 'video';
  bool get isDropbox => source == 'dropbox';

  /// A Dropbox video plays a muted preview on its tile (an Instagram post has no file the app can play).
  String get previewId => isDropbox && isVideo ? id : '';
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
        source: _s(j['source']).isEmpty ? 'instagram' : _s(j['source']),
        fileName: _s(j['fileName']),
        rejected: _b(j['rejected']),
        rejection: ItemRejection.maybe(j['rejection']),
        myParts: _ls(j['myParts']),
        review: SubmissionReview.maybe(j['review']),
        workDay: _s(j['workDay']),
        bookingId: _s(j['bookingId']),
        look: _s(j['look']),
      );
}

/// Why ONE photo / video is kept out of the gallery (backend utils/portfolioRejection.js ITEM_REJECTION_REASONS) — the server's order.
const kItemRejectionReasons = <(String, String)>[
  ('look_finish', 'The look is not finished to our standard'),
  ('quality', 'Blurry, dark or badly lit'),
  ('angles', 'Bad framing or angles'),
  ('editing', 'Editing (colour, cuts, music)'),
  ('wrong_file', 'Wrong or mixed-up file'),
  ('other', 'Something else'),
];

/// A photo / video rejected for the gallery and kept for training: why, and who said so.
class ItemRejection {
  const ItemRejection({this.reasons = const [], this.note = '', this.byName = '', this.at});
  final List<({String key, String label})> reasons;
  final String note, byName;
  final DateTime? at;
  String get reasonsText => reasons.map((r) => r.label).join(' · ');
  static ItemRejection? maybe(dynamic j) => j is Map ? ItemRejection.fromJson(Map<String, dynamic>.from(j)) : null;
  factory ItemRejection.fromJson(Map<String, dynamic> j) => ItemRejection(
        reasons: [for (final r in _l(j['reasons'])) (key: _s(r['key']), label: _s(r['label']))],
        note: _s(j['note']),
        byName: _s(j['byName']),
        at: DateTime.tryParse(_s(j['at']))?.toLocal(),
      );
}

/// What the one adding (or judging) a photo / video decided: Approved (into the gallery) or Rejected with the reasons — for training.
class ItemOutcome {
  const ItemOutcome({this.rejected = false, this.reasons = const [], this.note = '', this.version});
  final bool rejected;
  final List<String> reasons;
  final String note;

  /// The file the head looked at (an artist's video sent to the Creative Director): a newer one came in → the server refuses.
  final int? version;
  static const approved = ItemOutcome();
  Map<String, dynamic> get body => {
    ...(rejected ? {'outcome': 'rejected', 'reasons': reasons, if (note.trim().isNotEmpty) 'note': note.trim()} : {'outcome': 'approved'}),
    if (version != null) 'version': version,
  };

  /// Why it cannot be sent yet (the server says the same) — null when it can.
  String? get problem {
    if (!rejected) return null;
    if (reasons.isEmpty) return 'Pick at least one reason, so she knows what to change.';
    if (reasons.contains('other') && note.trim().length < 3) return 'Say what is wrong ("Something else" needs a note).';
    return null;
  }
}

/// Why the Artist Head rejects a work (backend utils/portfolioRejection.js REJECTION_REASONS) — in the order the server keeps them.
const kRejectionReasons = <(String, String)>[
  ('photos_unclear', 'Photos blurry, dark or badly lit'),
  ('photos_missing', 'Not enough photos or angles'),
  ('look_finish', 'The look is not finished to our standard'),
  ('wrong_files', 'Wrong or mixed-up files'),
  ('other', 'Something else'),
];

/// One step of a rejection's story: rejected, sent again, accepted.
class RejectionStep {
  const RejectionStep({this.at, required this.action, this.label = '', this.byName = '', this.reasons = const [], this.note = ''});
  final DateTime? at;
  final String action, label, byName, note;
  final List<String> reasons;
  factory RejectionStep.fromJson(Map<String, dynamic> j) => RejectionStep(
        at: DateTime.tryParse(_s(j['at']))?.toLocal(),
        action: _s(j['action']),
        label: _s(j['label']),
        byName: _s(j['byName']),
        reasons: _ls(j['reasons']),
        note: _s(j['note']),
      );
}

/// An artist's work rejected for the portfolio (backend utils/portfolioRejection.js rejectionView): rejected (waiting for her), sent
/// again (waiting for the head), or accepted. While it is open her finished work of it is out of the portfolio for everyone else.
class WorkRejection {
  const WorkRejection({required this.state, this.label = '', this.reasons = const [], this.note = '', this.byName = '', this.at, this.round = 1, this.resubmittedAt, this.resubmitNote = '', this.history = const []});
  final String state, label, note, byName, resubmitNote;
  final List<({String key, String label})> reasons;
  final DateTime? at, resubmittedAt;
  final int round;
  final List<RejectionStep> history;
  bool get rejected => state == 'rejected';
  bool get resubmitted => state == 'resubmitted';
  bool get open => rejected || resubmitted;
  factory WorkRejection.fromJson(Map<String, dynamic> j) => WorkRejection(
        state: _s(j['state']),
        label: _s(j['label']),
        reasons: [for (final r in _l(j['reasons'])) (key: _s(r['key']), label: _s(r['label']))],
        note: _s(j['note']),
        byName: _s(j['byName']),
        at: DateTime.tryParse(_s(j['at']))?.toLocal(),
        round: _i(j['round']) < 1 ? 1 : _i(j['round']),
        resubmittedAt: DateTime.tryParse(_s(j['resubmittedAt']))?.toLocal(),
        resubmitNote: _s(j['resubmitNote']),
        history: [for (final h in _l(j['history'])) RejectionStep.fromJson(h)],
      );
  static WorkRejection? maybe(dynamic v) => v is Map ? WorkRejection.fromJson(_m(v)) : null;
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
  const PortfolioWork({required this.bookingId, this.client = '', this.services = const [], this.place = '', this.status = '', this.days = const [], this.team = const [], this.posts = const [], this.clientReview, this.headReview, this.rejection, this.myParts = const []});
  final String bookingId, client, place, status;
  final List<String> services;

  /// The part(s) she did on it as the booking / her skills say ('makeup', 'hair', 'draping') — empty = nothing says.
  final List<String> myParts;
  final List<WorkDayRaw> days;
  final List<({String id, String name, String role})> team;
  final List<MyPost> posts;
  final ClientReviewView? clientReview;
  final WorkReviewEntry? headReview;

  /// Rejected for the portfolio and not yet accepted again (null = not).
  final WorkRejection? rejection;
  String get firstDay => days.isEmpty ? '' : days.last.day;
  String get lastDay => days.isEmpty ? '' : days.first.day;
  bool get photosDue => days.any((d) => d.photosDue);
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
        rejection: WorkRejection.maybe(j['rejection']),
        myParts: _ls(j['myParts']),
      );
}

class PortfolioMe {
  const PortfolioMe({required this.employeeId, this.name = '', this.photo = '', this.instagram = '', this.artistRole = '', this.works = const [], this.month = '', this.today = '', this.dropbox = false, this.totalWorks = 0, this.totalPosts = 0, this.clientReviews = 0, this.avgClientScore, this.skills = const []});
  final String employeeId, name, photo, instagram, artistRole, month, today;

  /// What she does on a work ('makeup', 'hair', 'draping') — set by HR or the Creative Director.
  final List<String> skills;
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
      skills: _ls(j['skills']),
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
  const OthersPost({required this.id, this.contentType = '', this.mediaType = '', this.picture = '', this.permalink = '', this.publishedDay = '', this.likes = 0, this.views = 0, this.tags = const [], this.artists = const [], this.myReviews = const {}, this.source = 'instagram', this.fileName = '', this.bookingId = '', this.title = '', this.workDay = '', this.client = '', this.rejected = false, this.rejection, this.mine = false, this.credits = const [], this.locked = false, this.sentBack, this.version = 1, this.consent, this.instagram = '', this.status = '', this.photos = const {}});
  final String id, contentType, mediaType, picture, permalink, publishedDay;

  /// Where a Dropbox work is (published / rejected / submitted / returned) — sent with one the Creative Director or a head just changed.
  final String status;

  /// A Dropbox work, for those who may take it out of the app only: may we post it — the bride's answer (null = not sent to this viewer).
  final PostConsent? consent;

  /// A Dropbox video Marketing posted on Instagram: the post's public link (backend utils/readyToPost.js) — '' when not posted.
  final String instagram;

  /// Reels only, hers only: a video the Creative Director SENT BACK to her — shown locked and blurred, with why ([sentBack]), never
  /// played by itself.
  final bool locked;
  final SendBack? sentBack;

  /// Which file of it this is (1 = the first; a new one after a send-back is 2…).
  final int version;

  /// Who did which part (see [creditLine]).
  final List<Credit> credits;

  /// Reels only: the viewer is one of its artists (her own work).
  final bool mine;

  /// A photo / video kept out of the gallery for training (the Training list): why.
  final ItemRejection? rejection;

  /// Rejected for the portfolio (only the reviewers above the artists are sent these — marked; everyone else never sees them).
  final bool rejected;

  /// The Artist Gallery's own view only (never an artist's Other Artists): the work it shows, its bride, and a Dropbox work's own name
  /// ("Full film", "Reel") and event day.
  final String bookingId, title, workDay, client;

  /// 'instagram' or 'dropbox' (see [MyPost.source]).
  final String source;
  final String fileName;
  bool get isDropbox => source == 'dropbox';
  final int likes, views;
  final List<String> tags;
  final List<({String id, String name})> artists;

  /// artist id → her profile photo (only the ones that have one): the video player's avatar.
  final Map<String, String> photos;

  /// The photo of the artist the player's avatar names ([leadCredit]; with no credits, the first artist): '' = her initials.
  String get avatarPhoto {
    final lead = leadCreditOf(credits);
    final id = lead?.id ?? (artists.isEmpty ? '' : artists.first.id);
    return photos[id] ?? '';
  }

  /// artist id → the stars the viewer gave her on this post
  final Map<String, int> myReviews;
  bool get isVideo => mediaType == 'video' || contentType == 'reel' || contentType == 'video';

  /// A Dropbox video plays a muted preview on its tile (an Instagram post has no file the app can play).
  String get previewId => isDropbox && isVideo ? id : '';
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
        photos: {for (final e in _m(j['photos']).entries) if (_s(e.value).isNotEmpty) e.key: _s(e.value)},
        myReviews: {for (final r in _l(j['myReviews'])) _s(r['artistId']): _i(r['overall'])},
        source: _s(j['source']).isEmpty ? 'instagram' : _s(j['source']),
        fileName: _s(j['fileName']),
        bookingId: _s(j['bookingId']),
        title: _s(j['title']),
        workDay: _s(j['workDay']),
        client: _s(j['client']),
        status: _s(j['status']),
        mine: j['mine'] == true,
        rejected: _b(j['rejected']),
        rejection: ItemRejection.maybe(j['rejection']),
        credits: _creditsOf(j),
        locked: j['locked'] == true,
        sentBack: SendBack.maybe(j['sentBack']),
        version: _i(j['version']) < 1 ? 1 : _i(j['version']),
        consent: PostConsent.maybe(j['consent']),
        instagram: _s(j['instagram']),
      );
}

/// A post's credits with names: as sent, else (an item from the Training list / an outcome change: ids only) named from its artists.
List<Credit> _creditsOf(Map<String, dynamic> j) {
  final names = {for (final a in _l(j['artists'])) _s(a['id']): _s(a['name'])};
  return [for (final c in _credits(j['credits'])) (id: c.id, name: c.name.isNotEmpty ? c.name : names[c.id] ?? '', part: c.part)];
}

class OthersPage {
  const OthersPage({this.page = 1, this.pageSize = 24, this.total = 0, this.posts = const []});
  final int page, pageSize, total;
  final List<OthersPost> posts;
  bool get hasMore => page * pageSize < total;
  factory OthersPage.fromJson(Map<String, dynamic> j) => OthersPage(page: _i(j['page']), pageSize: _i(j['pageSize']), total: _i(j['total']), posts: [for (final p in _l(j['posts'])) OthersPost.fromJson(p)]);
}

/// A page of Reels (GET /artist-portfolio/reels): every artist's finished videos, the last uploaded first — as Other Artists shows them
/// (never the bride, the work or a file's own name); [OthersPost.mine] marks hers.
class ReelsPage {
  const ReelsPage({this.page = 1, this.hasMore = false, this.posts = const []});
  final int page;
  final bool hasMore;
  final List<OthersPost> posts;
  factory ReelsPage.fromJson(Map<String, dynamic> j) =>
      ReelsPage(page: _i(j['page']), hasMore: j['hasMore'] == true, posts: [for (final p in _l(j['posts'])) OthersPost.fromJson(p)]);
}

class PortfolioArtist {
  const PortfolioArtist({required this.id, required this.name, this.photo = '', this.instagram = '', this.artistRole = '', this.posts = 0, this.skills = const []});
  final String id, name, photo, instagram, artistRole;
  final int posts;
  final List<String> skills;
  factory PortfolioArtist.fromJson(Map<String, dynamic> j) => PortfolioArtist(
      id: _s(j['id']), name: _s(j['name']), photo: _s(j['photo']), instagram: _s(j['instagram']), artistRole: _s(j['artistRole']), posts: _i(j['posts']), skills: _ls(j['skills']));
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
  const ArtistReviews({this.client = const [], this.head = const [], this.peer = const [], this.panel = const [], this.clientAverage, this.headAverages = const {}, this.peerAverages = const {}, this.panelAverage, this.artistName = ''});
  final List<ClientReviewRow> client;
  final List<WorkReviewEntry> head, peer;

  /// The review panel's — people of every department the Creative Director chose, rating her reels blind (each with their name).
  final List<PanelReviewEntry> panel;
  final double? clientAverage;
  final Map<String, double?> headAverages, peerAverages;
  final double? panelAverage;
  final String artistName;
  factory ArtistReviews.fromJson(Map<String, dynamic> j) {
    final a = _m(j['averages']);
    return ArtistReviews(
      client: [for (final c in _l(j['client'])) ClientReviewRow.fromJson(c)],
      head: [for (final r in _l(j['head'])) WorkReviewEntry.fromJson(r)],
      peer: [for (final r in _l(j['peer'])) WorkReviewEntry.fromJson(r)],
      panel: [for (final r in _l(j['panel'])) PanelReviewEntry.fromJson(r)],
      clientAverage: _dN(a['client']),
      headAverages: _avgs(a['head']),
      peerAverages: _avgs(a['peer']),
      panelAverage: _dN(a['panel']),
      artistName: _s(_m(j['artist'])['name']),
    );
  }
}

/// One review of one of her reels by the review panel: who (their full name and department), her own stars (her part's, else the
/// overall), the stars of each part she did, the comment.
class PanelReviewEntry {
  const PanelReviewEntry({required this.id, this.itemId = '', this.picture = '', this.title = '', this.day = '', this.reviewerName = '', this.reviewerDept = '', this.overall = 0, this.stars, this.parts = const [], this.comment = '', this.at});
  final String id, itemId, picture, title, day, reviewerName, reviewerDept, comment;
  final int overall;
  final double? stars;
  final List<({String part, int stars})> parts;
  final DateTime? at;
  factory PanelReviewEntry.fromJson(Map<String, dynamic> j) => PanelReviewEntry(
        id: _s(j['id']),
        itemId: _s(j['itemId']),
        picture: _s(j['picture']),
        title: _s(j['title']),
        day: _s(j['day']),
        reviewerName: _s(j['reviewerName']),
        reviewerDept: _s(j['reviewerDept']),
        overall: _i(j['overall']),
        stars: _dN(j['stars']),
        parts: [for (final p in _l(j['parts'])) (part: _s(p['part']), stars: _i(p['stars']))],
        comment: _s(j['comment']),
        at: DateTime.tryParse(_s(j['at']))?.toLocal(),
      );
}

/// One work waiting for the Artist Head's review.
class HeadQueueItem {
  const HeadQueueItem({required this.bookingId, this.client = '', this.services = const [], this.place = '', this.days = const [], this.artists = const [], this.rawOwed = const [], this.posts = 0, this.resubmitted = 0, this.rejected = 0});
  final String bookingId, client, place;
  final List<String> services, days, rawOwed;
  // head = YOUR review of her on it; reviewedBy = the other heads who did; gone = left the booking since her work was rejected (2026-12-17)
  final List<({String id, String name, String role, WorkReviewEntry? head, WorkRejection? rejection, List<String> reviewedBy, bool gone})> artists;
  final int posts;

  /// Artists who sent their rejected work again (to check), and who are rejected and not back yet.
  final int resubmitted, rejected;
  factory HeadQueueItem.fromJson(Map<String, dynamic> j) => HeadQueueItem(
        bookingId: _s(j['bookingId']),
        client: _s(j['client']),
        services: _ls(j['services']),
        place: _s(j['place']),
        days: _ls(j['days']),
        rawOwed: _ls(j['rawOwed']),
        posts: _i(j['posts']),
        resubmitted: _i(j['resubmitted']),
        rejected: _i(j['rejected']),
        artists: [
          for (final a in _l(j['artists']))
            (
              id: _s(a['id']),
              name: _s(a['name']),
              role: _s(a['role']),
              head: a['headReview'] is Map ? WorkReviewEntry.fromJson(_m(a['headReview'])) : null,
              rejection: WorkRejection.maybe(a['rejection']),
              reviewedBy: [for (final n in _l(a['reviewedBy'])) if (_s(n).isNotEmpty) _s(n)],
              gone: a['gone'] == true,
            ),
        ],
      );
}

// ── the Artist Gallery's two ways in (backend controllers/artistGalleryController.js) ──

/// One of Team N's Instagram posts in the Meta picker, with whose work it is credited to now.
class IgPickPost {
  const IgPickPost({required this.id, this.picture = '', this.mediaType = '', this.permalink = '', this.publishedDay = '', this.caption = '', this.creditSource = '', this.bookingId, this.work = '', this.artists = const []});
  final String id, picture, mediaType, permalink, publishedDay, caption, creditSource, work;
  final String? bookingId;
  final List<({String id, String name})> artists;
  bool get credited => artists.isNotEmpty;
  bool get isVideo => mediaType == 'video';
  factory IgPickPost.fromJson(Map<String, dynamic> j) => IgPickPost(
        id: _s(j['id']),
        picture: _s(j['picture']),
        mediaType: _s(j['mediaType']),
        permalink: _s(j['permalink']),
        publishedDay: _s(j['publishedDay']),
        caption: _s(j['caption']),
        creditSource: _s(j['creditSource']),
        bookingId: _sN(j['bookingId']),
        work: _s(j['work']),
        artists: [for (final a in _l(j['artists'])) (id: _s(a['id']), name: _s(a['name']))],
      );
}

class IgPickPage {
  const IgPickPage({this.page = 1, this.pageSize = 24, this.total = 0, this.posts = const []});
  final int page, pageSize, total;
  final List<IgPickPost> posts;
  bool get hasMore => page * pageSize < total;
  factory IgPickPage.fromJson(Map<String, dynamic> j) => IgPickPage(page: _i(j['page']), pageSize: _i(j['pageSize']), total: _i(j['total']), posts: [for (final p in _l(j['posts'])) IgPickPost.fromJson(p)]);
}

/// What adding Dropbox links did: the works added, and each link left out with why.
class DropboxAddResult {
  const DropboxAddResult({this.work = '', this.day = '', this.artists = const [], this.added = const [], this.skipped = const []});
  final String work;

  /// The event day it was added for ('' = the whole booking) and who got it (that day's artists).
  final String day;
  final List<String> artists;
  final List<({String id, String fileName, String mediaType, String title, bool rejected})> added;
  final List<({String link, String reason})> skipped;
  factory DropboxAddResult.fromJson(Map<String, dynamic> j) => DropboxAddResult(
        work: _s(j['work']),
        day: _s(j['day']),
        artists: _ls(j['artists']),
        added: [for (final a in _l(j['added'])) (id: _s(a['id']), fileName: _s(a['fileName']), mediaType: _s(a['mediaType']), title: _s(a['title']), rejected: _b(a['rejected']))],
        skipped: [for (final x in _l(j['skipped'])) (link: _s(x['link']), reason: _s(x['reason']))],
      );
}

/// A row of the gallery's WORK FINDER (backend GET /artist-portfolio/manage/works): one event DAY of a booking — a bride with two
/// events (engagement + wedding) has two rows, each with that day's packages and artists — and what the gallery holds for it already.
class GalleryWork {
  const GalleryWork({
    required this.bookingId,
    required this.day,
    this.bookingNumber = '',
    this.client = '',
    this.packages = const [],
    this.district = '',
    this.dayIndex = 1,
    this.dayCount = 1,
    this.otherDays = const [],
    this.artists = const [],
    this.videos = 0,
    this.photos = 0,
    this.instagram = 0,
    this.files = const [],
  });
  final String bookingId, day, bookingNumber, client, district;
  final List<String> packages, otherDays;
  final int dayIndex, dayCount, videos, photos, instagram;

  /// That day's people: each one's likely part(s) on it (the role typed on the work, her skills, the lead → makeup; empty = nothing says)
  /// and her skills.
  final List<({String id, String name, String role, List<String> parts, List<String> skills})> artists;

  /// The Dropbox photos / videos already added for this day (the first 12): their names, so a second video is not added twice.
  final List<({String id, String fileName, String title, String mediaType})> files;

  /// Nobody is on this day yet: nothing can be added to it (add the artists to the booking first).
  bool get hasArtists => artists.any((a) => a.id.isNotEmpty);
  bool get inGallery => videos + photos + instagram > 0;
  String get key => '$bookingId|$day';
  String get label => [if (client.isNotEmpty) client, if (bookingNumber.isNotEmpty) '#$bookingNumber'].join(' · ');

  factory GalleryWork.fromJson(Map<String, dynamic> j) {
    final g = j['gallery'] is Map ? Map<String, dynamic>.from(j['gallery'] as Map) : const <String, dynamic>{};
    return GalleryWork(
      bookingId: _s(j['bookingId']),
      day: _s(j['day']),
      bookingNumber: _s(j['bookingNumber']),
      client: _s(j['client']),
      packages: _ls(j['packages']),
      district: _s(j['district']),
      dayIndex: _i(j['dayIndex']) == 0 ? 1 : _i(j['dayIndex']),
      dayCount: _i(j['dayCount']) == 0 ? 1 : _i(j['dayCount']),
      otherDays: _ls(j['otherDays']),
      artists: [for (final a in _l(j['artists'])) (id: _s(a['id']), name: _s(a['name']), role: _s(a['role']), parts: _ls(a['parts']), skills: _ls(a['skills']))],
      videos: _i(g['videos']),
      photos: _i(g['photos']),
      instagram: _i(g['instagram']),
      files: [for (final f in _l(g['files'])) (id: _s(f['id']), fileName: _s(f['fileName']), title: _s(f['title']), mediaType: _s(f['mediaType']))],
    );
  }
}

class GalleryWorkPage {
  const GalleryWorkPage({this.page = 1, this.pageSize = 30, this.total = 0, this.from = '', this.to = '', this.capped = false, this.works = const []});
  final int page, pageSize, total;

  /// The days the server read (the last 45 days when nothing was asked).
  final String from, to;

  /// More bookings matched than the finder reads — narrow the search.
  final bool capped;
  final List<GalleryWork> works;
  bool get hasMore => page * pageSize < total;
  factory GalleryWorkPage.fromJson(Map<String, dynamic> j) => GalleryWorkPage(
        page: _i(j['page']) == 0 ? 1 : _i(j['page']),
        pageSize: _i(j['pageSize']) == 0 ? 30 : _i(j['pageSize']),
        total: _i(j['total']),
        from: _s(j['from']),
        to: _s(j['to']),
        capped: j['capped'] == true,
        works: [for (final w in _l(j['works'])) GalleryWork.fromJson(w)],
      );
}

/// What the work finder asks for: the bride's name / phone / booking number, an artist, the days, only works with nothing yet.
class GalleryWorkQuery {
  const GalleryWorkQuery({this.q = '', this.artist = '', this.from = '', this.to = '', this.empty = false, this.page = 1});
  final String q, artist, from, to;
  final bool empty;
  final int page;
  Map<String, dynamic> get query => {
        if (q.trim().isNotEmpty) 'q': q.trim(),
        if (artist.isNotEmpty) 'artist': artist,
        if (from.isNotEmpty) 'from': from,
        if (to.isNotEmpty) 'to': to,
        if (empty) 'empty': '1',
        'page': page,
      };
  @override
  bool operator ==(Object other) => other is GalleryWorkQuery && other.q == q && other.artist == artist && other.from == from && other.to == to && other.empty == empty && other.page == page;
  @override
  int get hashCode => Object.hash(q, artist, from, to, empty, page);
}

/// Where the app shows / plays a Dropbox work: [stream] (the server's relay, a path under the API) and [direct] (Dropbox itself, first).
class GalleryMedia {
  const GalleryMedia({required this.id, this.mediaType = '', this.fileName = '', this.picture = '', this.link = '', this.stream = '', this.directUrl = ''});
  final String id, mediaType, fileName, picture, link, stream, directUrl;
  bool get isVideo => mediaType == 'video';
  factory GalleryMedia.fromJson(Map<String, dynamic> j) => GalleryMedia(
        id: _s(j['id']),
        mediaType: _s(j['mediaType']),
        fileName: _s(j['fileName']),
        picture: _s(j['picture']),
        link: _s(j['link']),
        stream: _s(j['stream']),
        directUrl: _s(_m(j['direct'])['url']),
      );
}

/// The Training list (backend GET /artist-portfolio/training): every photo / video kept out of the gallery as Rejected, newest first —
/// the heads' only.
class TrainingPage {
  const TrainingPage({this.page = 1, this.pageSize = 24, this.total = 0, this.reasons = const [], this.items = const []});
  final int page, pageSize, total;

  /// Each reason with how many carry it (whatever reason is picked).
  final List<({String key, String label, int count})> reasons;
  final List<OthersPost> items;
  bool get hasMore => page * pageSize < total;
  factory TrainingPage.fromJson(Map<String, dynamic> j) => TrainingPage(
        page: _i(j['page']),
        pageSize: _i(j['pageSize']),
        total: _i(j['total']),
        reasons: [for (final r in _l(j['reasons'])) (key: _s(r['key']), label: _s(r['label']), count: _i(r['count']))],
        // an item as the gallery's own view has it: the bride, the artists, the day — and why it is out
        items: [for (final x in _l(j['items'])) OthersPost.fromJson({...x, 'source': 'dropbox', 'permalink': x['link'], 'rejected': true})],
      );
}

class TrainingQuery {
  const TrainingQuery({this.reason = '', this.type = '', this.artist = '', this.page = 1});
  final String reason, type, artist;
  final int page;
  Map<String, dynamic> get query => {if (reason.isNotEmpty) 'reason': reason, if (type.isNotEmpty) 'type': type, if (artist.isNotEmpty) 'artist': artist, 'page': page};
  TrainingQuery copyWith({String? reason, String? type, String? artist, int? page}) => TrainingQuery(reason: reason ?? this.reason, type: type ?? this.type, artist: artist ?? this.artist, page: page ?? this.page);
  @override
  bool operator ==(Object other) => other is TrainingQuery && other.reason == reason && other.type == type && other.artist == artist && other.page == page;
  @override
  int get hashCode => Object.hash(reason, type, artist, page);
}

/// A file going into Dropbox in pieces (backend utils/portfolioUpload.js uploadView): where the next piece starts and how big they are.
class UploadTicket {
  const UploadTicket({required this.id, required this.size, this.offset = 0, this.chunkBytes = 4 * 1024 * 1024});
  final String id;
  final int size, offset, chunkBytes;
  factory UploadTicket.fromJson(Map<String, dynamic> j) => UploadTicket(id: _s(j['id']), size: _i(j['size']), offset: _i(j['offset']), chunkBytes: _i(j['chunkBytes']) > 0 ? _i(j['chunkBytes']) : 4 * 1024 * 1024);
}
