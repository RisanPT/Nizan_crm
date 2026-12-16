// THE BRIDE'S OWN PHOTOS AND VIDEOS of her day (the user, 2026-12-15): a Dropbox upload link per booking — she needs no app or
// sign-in — and the files she sent, read from the work's Dropbox folder (backend controllers/clientMediaController.js,
// /api/bookings/:id/client-media).

DateTime? _date(Object? v) => v is String && v.isNotEmpty ? DateTime.tryParse(v)?.toLocal() : null;
int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
Map<String, dynamic> _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : const {};

/// How many photos, videos and other files.
class ClientMediaCounts {
  const ClientMediaCounts({this.photos = 0, this.videos = 0, this.other = 0});
  factory ClientMediaCounts.fromJson(Map<String, dynamic> j) =>
      ClientMediaCounts(photos: _int(j['photos']), videos: _int(j['videos']), other: _int(j['other']));
  final int photos, videos, other;

  int get total => photos + videos + other;

  /// "3 photos · 1 video" ('' when none).
  String get label {
    String n(int c, String one, String many) => '$c ${c == 1 ? one : many}';
    return [
      if (photos > 0) n(photos, 'photo', 'photos'),
      if (videos > 0) n(videos, 'video', 'videos'),
      if (other > 0) n(other, 'other file', 'other files'),
    ].join(' · ');
  }
}

/// One file she sent (opened by its name: the server gives a 4-hour link).
class ClientMediaFile {
  const ClientMediaFile({required this.name, this.size = 0, this.sizeLabel = '', this.kind = 'other', this.at, this.showable = false});
  factory ClientMediaFile.fromJson(Map<String, dynamic> j) => ClientMediaFile(
    name: j['name']?.toString() ?? '',
    size: _int(j['size']),
    sizeLabel: j['sizeLabel']?.toString() ?? '',
    kind: j['kind']?.toString() ?? 'other',
    at: _date(j['at']),
    showable: j['showable'] == true,
  );
  final String name, sizeLabel, kind;
  final int size;
  final DateTime? at;

  /// The app shows it (a photo a browser shows / a video it plays); the rest (HEIC, camera RAW, …) are downloaded.
  final bool showable;

  bool get isPhoto => kind == 'picture';
  bool get isVideo => kind == 'video';
}

/// A booking's upload link and her files.
class ClientMedia {
  const ClientMedia({
    this.dropbox = false,
    this.url = '',
    this.files = const [],
    this.counts = const ClientMediaCounts(),
    this.checkedAt,
    this.sentCount = 0,
    this.lastSentAt,
    this.lastSentByName = '',
    this.consent = 'unknown',
    this.maySend = false,
    this.problem = '',
  });
  factory ClientMedia.fromJson(Map<String, dynamic> j) => ClientMedia(
    dropbox: j['dropbox'] == true,
    url: j['url']?.toString() ?? '',
    files: [for (final f in (j['files'] as List? ?? const [])) ClientMediaFile.fromJson(_map(f))],
    counts: ClientMediaCounts.fromJson(_map(j['counts'])),
    checkedAt: _date(j['checkedAt']),
    sentCount: _int(j['sentCount']),
    lastSentAt: _date(j['lastSentAt']),
    lastSentByName: j['lastSentByName']?.toString() ?? '',
    consent: j['consent']?.toString() ?? 'unknown',
    maySend: j['maySend'] == true,
    problem: j['problem']?.toString() ?? '',
  );

  /// The server's Dropbox app is connected (no link can be made without it).
  final bool dropbox;

  /// Her upload link ('' = not made yet).
  final String url;
  final List<ClientMediaFile> files;
  final ClientMediaCounts counts;
  final DateTime? checkedAt, lastSentAt;
  final int sentCount;
  final String lastSentByName;

  /// Her "OK to post": 'yes' | 'no' | 'unknown'.
  final String consent;

  /// This login sends her the link (the booking team).
  final bool maySend;

  /// Why the list is not new (Dropbox could not be read just now) — '' when fine.
  final String problem;
}

/// One row of "Client photos": a booking whose bride sent files.
class ClientMediaRow {
  const ClientMediaRow({
    required this.bookingId,
    this.bookingNumber = '',
    this.client = '',
    this.service = '',
    this.day = '',
    this.counts = const ClientMediaCounts(),
    this.lastFileAt,
    this.consent = 'unknown',
  });
  factory ClientMediaRow.fromJson(Map<String, dynamic> j) => ClientMediaRow(
    bookingId: j['bookingId']?.toString() ?? '',
    bookingNumber: j['bookingNumber']?.toString() ?? '',
    client: j['client']?.toString() ?? '',
    service: j['service']?.toString() ?? '',
    day: j['day']?.toString() ?? '',
    counts: ClientMediaCounts.fromJson(_map(j['counts'])),
    lastFileAt: _date(j['lastFileAt']),
    consent: j['consent']?.toString() ?? 'unknown',
  );
  final String bookingId, bookingNumber, client, service, day, consent;
  final ClientMediaCounts counts;
  final DateTime? lastFileAt;
}

class ClientMediaPage {
  const ClientMediaPage({this.items = const [], this.page = 1, this.total = 0, this.hasMore = false});
  factory ClientMediaPage.fromJson(Map<String, dynamic> j) => ClientMediaPage(
    items: [for (final r in (j['items'] as List? ?? const [])) ClientMediaRow.fromJson(_map(r))],
    page: _int(j['page']),
    total: _int(j['total']),
    hasMore: j['hasMore'] == true,
  );
  final List<ClientMediaRow> items;
  final int page, total;
  final bool hasMore;
}

/// The WhatsApp message that asks her for her photos and videos, with her upload link.
String clientMediaMessage(String customerName, String url) {
  final name = customerName.trim();
  return '''
Hi${name.isEmpty ? '' : ' *$name*'},

Thank you for choosing *Team N Makeovers*! 🌸

Do you have photos or videos of your look from the day? We would love to see them. Share them with us here — no app or sign-in needed:
$url

Thank you 💖''';
}
