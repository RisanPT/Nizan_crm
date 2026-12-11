// AN ARTIST'S VIDEOS TO THE CREATIVE DIRECTOR (the user, 2026-12-10): how often one is approved the first time, how many versions it
// takes, how many days after the work she hands it in. Every artist on a video gets it (as with the client's reviews). The server works
// it out (backend utils/videoScorecard.js); Marketing's Artist Quality tab and the HR 5-Pillar hint show it.

int _i(dynamic v) => (v as num?)?.toInt() ?? 0;
int? _io(dynamic v) => (v as num?)?.toInt();
double? _dn(dynamic v) => (v as num?)?.toDouble();
String _s(dynamic v) => v?.toString() ?? '';

/// 1.0 → '1', 2.5 → '2.5'.
String scoreNumber(double v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

class VideoScore {
  const VideoScore({
    this.id = '',
    this.name = '',
    this.sent = 0,
    this.decided = 0,
    this.approved = 0,
    this.firstTime = 0,
    this.firstTimePct,
    this.avgVersions,
    this.avgHandInDays,
    this.slowest,
    this.waiting = 0,
    this.withArtist = 0,
  });
  final String id, name;

  /// Sent (her videos for works in the period), decided by the Creative Director, approved, approved the first time.
  final int sent, decided, approved, firstTime;

  /// Approved the first time, of those decided (null: nothing decided yet).
  final int? firstTimePct;

  /// Versions it took, over the approved ones; days from the work to her first send (null: none).
  final double? avgVersions, avgHandInDays;
  final int? slowest;

  /// Waiting for the Creative Director now; sent back and with her now.
  final int waiting, withArtist;

  bool get isEmpty => sent == 0;

  /// 'good' (75%+ approved the first time), 'fair' (50–74%), 'low' (under 50%), '' (nothing decided).
  String get band => firstTimePct == null
      ? ''
      : firstTimePct! >= 75
      ? 'good'
      : firstTimePct! >= 50
      ? 'fair'
      : 'low';

  /// '67% approved the first time (2 of 3)'
  String get firstTimeText => firstTimePct == null ? 'None decided yet' : '$firstTimePct% approved the first time ($firstTime of $decided)';

  /// '1.5 versions on average'
  String get versionsText =>
      avgVersions == null ? '' : '${scoreNumber(avgVersions!)} ${avgVersions == 1 ? 'version' : 'versions'} on average';

  /// 'Hands in 2.5 days after the work (slowest 6)'
  String get handInText {
    if (avgHandInDays == null) return '';
    final d = avgHandInDays!;
    final days = d == 0 ? 'the same day as the work' : '${scoreNumber(d)} ${d == 1 ? 'day' : 'days'} after the work';
    return 'Hands in $days${slowest != null && slowest! > d.ceil() ? ' (slowest $slowest)' : ''}';
  }

  /// '3 videos sent · 1 waiting · 1 sent back'
  String get countsText => [
    '$sent ${sent == 1 ? 'video' : 'videos'} sent',
    if (waiting > 0) '$waiting waiting',
    if (withArtist > 0) '$withArtist sent back, with her',
  ].join(' · ');

  factory VideoScore.fromJson(Map<String, dynamic> j) => VideoScore(
    id: _s(j['id']),
    name: _s(j['name']),
    sent: _i(j['sent']),
    decided: _i(j['decided']),
    approved: _i(j['approved']),
    firstTime: _i(j['firstTime']),
    firstTimePct: _io(j['firstTimePct']),
    avgVersions: _dn(j['avgVersions']),
    avgHandInDays: _dn(j['avgHandInDays']),
    slowest: _io(j['slowest']),
    waiting: _i(j['waiting']),
    withArtist: _i(j['withArtist']),
  );
}
