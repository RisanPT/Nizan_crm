// An ARTIST sends her finished video of a work to the Creative Director — the edited film and its raw clips — and the CD approves it
// into Reels or SENDS IT BACK to re-edit; a video already in Reels can be sent back too. A sent-back video is seen only by its artists:
// locked, blurred, with why, till a new version is approved (the user, 2026-12-10). The rules are the server's
// (backend utils/portfolioSubmission.js); this file only reads what it sends.

import 'package:intl/intl.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart' show Credit;
import 'package:nizan_crm/features/portfolio/data/post_consent.dart';

int _i(dynamic v) => (v as num?)?.toInt() ?? 0;
String _s(dynamic v) => v?.toString() ?? '';
List<Map<String, dynamic>> _l(dynamic v) => ((v as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
DateTime? _d(dynamic v) => DateTime.tryParse(_s(v))?.toLocal();

/// Why a video goes back (backend SEND_BACK_REASONS) — the server sends the list with the CD's queue; this is the same, for before.
const kSendBackReasons = <(String, String)>[
  ('editing', 'Editing / cut'),
  ('audio', 'Music / sound'),
  ('colour', 'Colour'),
  ('quality', 'Quality (blur, shake, light)'),
  ('shots', 'Missing shots'),
  ('length', 'Length'),
  ('other', 'Other'),
];

/// The note must say this much (the server's rule) — unless notes are pinned on the video.
const kMinSendBackNote = 5;

/// Notes pinned on a video: at most this many, each this long (the server's rules — backend cleanPins).
const kMaxPins = 20;
const kMaxPinNote = 200;

/// A note PINNED to a moment of the video ([at] seconds in): "0:20 — music too loud here". The Creative Director pins it while she
/// watches; the artist sees it on the timeline of her sent-back video, and when the video reaches it.
class PinNote {
  const PinNote({required this.at, required this.note});
  final double at;
  final String note;
  Duration get time => Duration(milliseconds: (at * 1000).round());

  /// "0:20"
  String get label => pinLabel(time);
  Map<String, dynamic> toJson() => {'at': (at * 10).round() / 10, 'note': note.trim()};
  factory PinNote.fromJson(Map<String, dynamic> j) => PinNote(at: ((j['at'] as num?) ?? 0).toDouble(), note: _s(j['note']));
  @override
  bool operator ==(Object other) => other is PinNote && other.at == at && other.note == note;
  @override
  int get hashCode => Object.hash(at, note);
}

/// '0:20', '1:02:03' — a moment of a video (as the player shows it).
String pinLabel(Duration d) {
  final s = d.inSeconds < 0 ? 0 : d.inSeconds;
  String two(int n) => n.toString().padLeft(2, '0');
  final h = s ~/ 3600, m = (s % 3600) ~/ 60;
  return h > 0 ? '$h:${two(m)}:${two(s % 60)}' : '$m:${two(s % 60)}';
}

/// Why the Creative Director sent a video back: [kind] 'reedit' (fix this edit) or 'resubmit' (send a different video).
class SendBack {
  const SendBack({this.kind = 'reedit', this.reasons = const [], this.note = '', this.marks = const [], this.byName = '', this.at});
  final String kind, note, byName;
  final List<({String key, String label})> reasons;

  /// Notes pinned to moments of the video, in time order.
  final List<PinNote> marks;
  final DateTime? at;
  bool get newVideo => kind == 'resubmit';
  String get kindLabel => newVideo ? 'Send a new video' : 'Re-edit this video';
  String get reasonsText => reasons.map((r) => r.label).join(' · ');
  static SendBack? maybe(dynamic j) => j is Map ? SendBack.fromJson(Map<String, dynamic>.from(j)) : null;
  factory SendBack.fromJson(Map<String, dynamic> j) => SendBack(
    kind: _s(j['kind']).isEmpty ? 'reedit' : _s(j['kind']),
    reasons: [for (final r in _l(j['reasons'])) (key: _s(r['key']), label: _s(r['label']))],
    note: _s(j['note']),
    marks: [for (final m in _l(j['marks'])) PinNote.fromJson(m)]..sort((a, b) => a.at.compareTo(b.at)),
    byName: _s(j['byName']),
    at: _d(j['at']),
  );
}

/// Labels of the parts a video can show (backend utils/workParts.js PART_LABELS).
const kPartLabels = {'makeup': 'Makeup', 'hair': 'Hair', 'draping': 'Saree draping'};

/// What a video sent from a work shows (the user, 2026-12-16): 'full' = the whole look — the day's team is credited; 'part' = one part
/// (makeup / hair / saree) — only the artist who sent it is.
const kLookFull = 'full', kLookPart = 'part';

/// Where a video she sent stands, for her: waiting for the Creative Director, or sent back (and why).
class SubmissionReview {
  const SubmissionReview({
    required this.state,
    this.version = 1,
    this.title = '',
    this.sentBack,
    this.submittedAt,
    this.submittedByName = '',
    this.note = '',
    this.rawClips = 0,
    this.look = kLookFull,
    this.label = '',
    this.byMe = true,
  });
  final String state, title, submittedByName, note;

  /// [kLookFull] (her team's) or [kLookPart] (hers alone); [label] = "Full look" / "Hair".
  final String look, label;
  bool get onePart => look == kLookPart;

  /// She sent it (only the one who sent it takes it back) — an older server says nothing: hers.
  final bool byMe;
  final int version, rawClips;
  final SendBack? sentBack;
  final DateTime? submittedAt;
  bool get waiting => state == 'submitted';
  bool get returned => state == 'returned';
  static SubmissionReview? maybe(dynamic j) => j is Map ? SubmissionReview.fromJson(Map<String, dynamic>.from(j)) : null;
  factory SubmissionReview.fromJson(Map<String, dynamic> j) => SubmissionReview(
    state: _s(j['state']),
    version: _i(j['version']) < 1 ? 1 : _i(j['version']),
    title: _s(j['title']),
    sentBack: SendBack.maybe(j['sentBack']),
    submittedAt: _d(j['submittedAt']),
    submittedByName: _s(j['submittedByName']),
    note: _s(j['note']),
    rawClips: _i(j['rawClips']),
    look: _s(j['look']) == kLookPart ? kLookPart : kLookFull,
    label: _s(j['label']),
    byMe: j['byMe'] != false,
  );
}

/// One raw clip sent with a video ([n] = its place — it plays through GET /items/:id/raw/:n).
typedef RawClip = ({int n, String name, int size, DateTime? at});

/// One earlier file of a video ([n] = its place in the history, the newest first), with the send-back that asked for the next one.
typedef ItemVersion = ({int n, int version, String fileName, String picture, DateTime? at, String byName, SendBack? sentBack});

/// A video in the Creative Director's list: waiting for a decision, or sent back and waiting for the artist.
class Submission {
  const Submission({
    required this.id,
    this.status = 'submitted',
    this.title = '',
    this.picture = '',
    this.workDay = '',
    this.bookingId = '',
    this.bookingNumber = '',
    this.client = '',
    this.people = const [],
    this.submittedBy = '',
    this.submittedAt,
    this.note = '',
    this.version = 1,
    this.sentBack,
    this.raw = const [],
    this.versions = const [],
    this.credits = const [],
    this.mine = false,
    this.consent,
    this.look = kLookFull,
    this.lookLabel = '',
    this.canPutBack = false,
  });
  final String id, status, title, picture, workDay, bookingId, bookingNumber, client, submittedBy, note;

  /// Sent back from Reels: the Creative Director may put it back as it was.
  final bool canPutBack;

  /// What it shows: [kLookFull] (the day's team) or [kLookPart] (only the one who sent it); [lookLabel] = "Full look" / "Hair".
  final String look, lookLabel;

  /// May we post it — the bride's answer (backend utils/postConsent.js).
  final PostConsent? consent;
  final int version;
  final DateTime? submittedAt;

  /// Who is on it, each with her part.
  final List<Credit> people;

  /// The credits as the server keeps them (ids and parts) — what "Edit credits" starts from.
  final List<Credit> credits;
  final SendBack? sentBack;
  final List<RawClip> raw;
  final List<ItemVersion> versions;

  /// The Creative Director's own work: someone else decides on it.
  final bool mine;
  bool get waiting => status == 'submitted';
  bool get returned => status == 'returned';

  /// "Amina K · #BK-1 · 2026-12-05"
  String get workLine => [client, if (bookingNumber.isNotEmpty) '#$bookingNumber', _day(workDay)].where((t) => t.isNotEmpty).join(' · ');

  /// '2026-12-09' → 'Wed 9 Dec' (as the rest of the portfolio shows a day).
  static String _day(String day) {
    final d = DateTime.tryParse(day);
    return d == null ? day : DateFormat('EEE d MMM').format(d);
  }

  /// The last send-back (now, or the one that asked for this version).
  SendBack? get lastSendBack => sentBack ?? (versions.isEmpty ? null : versions.first.sentBack);

  factory Submission.fromJson(Map<String, dynamic> j) {
    final work = j['work'] is Map ? Map<String, dynamic>.from(j['work'] as Map) : const <String, dynamic>{};
    return Submission(
      id: _s(j['id']),
      status: _s(j['status']),
      title: _s(j['title']),
      picture: _s(j['picture']),
      workDay: _s(j['workDay']).isNotEmpty ? _s(j['workDay']) : _s(work['day']),
      bookingId: _s(j['bookingId']),
      bookingNumber: _s(work['bookingNumber']),
      client: _s(work['client']),
      people: [for (final p in _l(j['people'])) (id: _s(p['id']), name: _s(p['name']), part: _s(p['part']))],
      credits: [for (final c in _l(j['credits'])) (id: _s(c['employeeId'] ?? c['id']), name: _s(c['name']), part: _s(c['part']))],
      submittedBy: _s(j['submittedBy']),
      submittedAt: _d(j['submittedAt']),
      note: _s(j['note']),
      version: _i(j['version']) < 1 ? 1 : _i(j['version']),
      sentBack: SendBack.maybe(j['sentBack']),
      raw: [for (final r in _l(j['raw'])) (n: _i(r['n']), name: _s(r['name']), size: _i(r['size']), at: _d(r['at']))],
      versions: [
        for (final v in _l(j['versions']))
          (
            n: _i(v['n']),
            version: _i(v['version']),
            fileName: _s(v['fileName']),
            picture: _s(v['picture']),
            at: _d(v['at']),
            byName: _s(v['byName']),
            sentBack: SendBack.maybe(v['sentBack']),
          ),
      ],
      mine: j['mine'] == true,
      consent: PostConsent.maybe(j['consent']),
      look: _s(j['look']) == kLookPart ? kLookPart : kLookFull,
      lookLabel: _s(j['label']),
      canPutBack: j['canPutBack'] == true,
    );
  }
}

/// A page of the Creative Director's list, with how many wait for her and how many are with the artists.
class SubmissionsPage {
  const SubmissionsPage({
    this.state = 'submitted',
    this.page = 1,
    this.hasMore = false,
    this.waiting = 0,
    this.sentBack = 0,
    this.reasons = const [],
    this.items = const [],
  });
  final String state;
  final int page, waiting, sentBack;
  final bool hasMore;
  final List<({String key, String label})> reasons;
  final List<Submission> items;
  factory SubmissionsPage.fromJson(Map<String, dynamic> j) {
    final counts = j['counts'] is Map ? Map<String, dynamic>.from(j['counts'] as Map) : const <String, dynamic>{};
    final reasons = [for (final r in _l(j['reasons'])) (key: _s(r['key']), label: _s(r['label']))];
    return SubmissionsPage(
      state: _s(j['state']),
      page: _i(j['page']) < 1 ? 1 : _i(j['page']),
      hasMore: j['hasMore'] == true,
      waiting: _i(counts['submitted']),
      sentBack: _i(counts['returned']),
      reasons: reasons.isNotEmpty ? reasons : [for (final (key, label) in kSendBackReasons) (key: key, label: label)],
      items: [for (final i in _l(j['items'])) Submission.fromJson(i)],
    );
  }
}

/// What the Creative Director decides: approve it, or send it back with why — a note, notes pinned on the video ([marks]), or both.
class ReviewDecision {
  const ReviewDecision.approve({this.version}) : approve = true, putBack = false, kind = 'reedit', reasons = const [], note = '', marks = const [];
  const ReviewDecision.sendBack({this.kind = 'reedit', required this.reasons, required this.note, this.marks = const [], this.version})
    : approve = false,
      putBack = false;

  /// Undo a send-back of a video that was in Reels: back in Reels as it was.
  const ReviewDecision.putBack({this.version}) : approve = false, putBack = true, kind = 'reedit', reasons = const [], note = '', marks = const [];
  final bool approve, putBack;
  final String kind, note;
  final List<String> reasons;
  final List<PinNote> marks;

  /// The version the CD looked at (a newer one came in → the server refuses).
  final int? version;
  Map<String, dynamic> get body => {
    'action': approve ? 'approve' : (putBack ? 'put_back' : 'send_back'),
    if (version != null) 'version': version,
    if (!approve && !putBack) ...{
      'kind': kind,
      'reasons': reasons,
      'note': note.trim(),
      if (marks.isNotEmpty) 'marks': [for (final m in marks) m.toJson()],
    },
  };

  /// Why it cannot be sent yet (the server says the same) — null when it can.
  String? get problem {
    if (approve) return null;
    if (reasons.isEmpty) return 'Pick at least one reason.';
    if (marks.length > kMaxPins) return 'Up to $kMaxPins pinned notes on a video.';
    if (note.trim().length < kMinSendBackNote && marks.isEmpty) {
      return 'Write what to change, or pin a note on the video — the artist sees this on her video.';
    }
    return null;
  }
}
