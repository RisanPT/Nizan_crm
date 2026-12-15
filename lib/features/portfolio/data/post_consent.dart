// "CLIENT OK TO POST" (the user, 2026-12-10): may we post the bride's photos and videos? Her own tick in the review form and what staff
// recorded on the booking — the LATEST answer counts. It blocks nothing: the people who may take a video out of the app see her answer
// on it, and Open in Dropbox asks first without a yes. The rules are the server's (backend utils/postConsent.js); this only reads them.

import 'package:intl/intl.dart';

String _s(dynamic v) => v?.toString() ?? '';
DateTime? _d(dynamic v) => DateTime.tryParse(_s(v))?.toLocal();

/// A note staff may add, at most this long (the server's rule).
const kMaxConsentNote = 300;

/// One answer: hers in the review form ([fromReview]) or what staff recorded ([byName], [note]).
class ConsentAnswer {
  const ConsentAnswer({required this.answer, this.source = '', this.at, this.byName = '', this.note = '', this.mayTag = false});
  final String answer, source, byName, note;
  final DateTime? at;
  final bool mayTag;
  bool get yes => answer == 'yes';
  bool get fromReview => source == 'review';

  /// "her review form" / "Riya" — who gave it.
  String get from => fromReview ? 'her review form' : (byName.isEmpty ? 'staff' : byName);

  /// "9 Dec 2026"
  String get day => at == null ? '' : DateFormat('d MMM yyyy').format(at!);

  factory ConsentAnswer.fromJson(Map<String, dynamic> j) => ConsentAnswer(
    answer: _s(j['answer']),
    source: _s(j['source']),
    at: _d(j['at']),
    byName: _s(j['byName']),
    note: _s(j['note']),
    mayTag: j['mayTag'] == true,
  );
}

/// Where posting stands on a work: 'yes', 'no' or 'unknown' (never asked) — the latest answer, with every answer ([history], the newest
/// first, only on the booking's own call) and whether the viewer may record one ([mayRecord]).
class PostConsent {
  const PostConsent({
    this.state = 'unknown',
    this.source = '',
    this.at,
    this.byName = '',
    this.note = '',
    this.mayTag = false,
    this.history = const [],
    this.mayRecord = false,
  });
  final String state, source, byName, note;
  final DateTime? at;
  final bool mayTag, mayRecord;
  final List<ConsentAnswer> history;

  bool get isYes => state == 'yes';
  bool get isNo => state == 'no';
  bool get isUnknown => !isYes && !isNo;

  /// As a badge on the video.
  String get label => isYes
      ? 'Client OK to post'
      : isNo
      ? 'Client: not OK to post'
      : 'Client not asked yet';

  /// As a tag on a small tile.
  String get shortLabel => isYes
      ? 'OK to post'
      : isNo
      ? 'Not OK to post'
      : 'Not asked';

  /// "In her review form · 6 Dec 2026" / "Riya · 9 Dec 2026 — On WhatsApp".
  String get detail {
    if (isUnknown) return 'Nobody has asked her yet.';
    final a = ConsentAnswer(answer: state, source: source, at: at, byName: byName, note: note);
    final who = a.fromReview ? 'In her review form' : 'Recorded by ${a.from}';
    return [who, a.day].where((t) => t.isNotEmpty).join(' · ') + (note.isEmpty ? '' : ' — $note');
  }

  static PostConsent? maybe(dynamic j) => j is Map ? PostConsent.fromJson(Map<String, dynamic>.from(j)) : null;

  factory PostConsent.fromJson(Map<String, dynamic> j) => PostConsent(
    state: const ['yes', 'no'].contains(_s(j['state'])) ? _s(j['state']) : 'unknown',
    source: _s(j['source']),
    at: _d(j['at']),
    byName: _s(j['byName']),
    note: _s(j['note']),
    mayTag: j['mayTag'] == true,
    mayRecord: j['mayRecord'] == true,
    history: [for (final h in (j['history'] as List? ?? const []).whereType<Map>()) ConsentAnswer.fromJson(Map<String, dynamic>.from(h))],
  );
}
