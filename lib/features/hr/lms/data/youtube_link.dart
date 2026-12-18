// YouTube links for training course videos (2026-12-17). Same rules as the
// server (utils/youtubeLink.js): any pasted form of a link to one video gives its
// 11-character id; the thumbnail is YouTube's free preview image of that id.

const _hosts = {
  'youtube.com', 'www.youtube.com', 'm.youtube.com', 'music.youtube.com', 'youtu.be',
  'www.youtube-nocookie.com', 'youtube-nocookie.com',
};
final _id = RegExp(r'^[A-Za-z0-9_-]{11}$');

Uri? _parse(String link) {
  final u = Uri.tryParse(link.trim());
  if (u == null || !(u.scheme == 'https' || u.scheme == 'http')) return null;
  return u;
}

/// Is the link on a YouTube host at all?
bool isYoutubeLink(String link) => _hosts.contains(_parse(link)?.host.toLowerCase());

/// The video id of a YouTube link to one video, or '' (not YouTube / a playlist / a channel).
String youtubeVideoId(String link) {
  final u = _parse(link);
  if (u == null || !_hosts.contains(u.host.toLowerCase())) return '';
  final segs = u.pathSegments.where((s) => s.isNotEmpty).toList();
  var id = '';
  if (u.host.toLowerCase() == 'youtu.be') {
    id = segs.isEmpty ? '' : segs.first;
  } else if (segs.isNotEmpty && segs.first == 'watch') {
    id = u.queryParameters['v'] ?? '';
  } else if (segs.length > 1 && const ['shorts', 'embed', 'live', 'v', 'e'].contains(segs.first)) {
    id = segs[1];
  }
  return _id.hasMatch(id) ? id : '';
}

/// YouTube's preview picture of a video (480×360, always there for a public / unlisted video).
String youtubeThumbnailUrl(String id) => 'https://i.ytimg.com/vi/$id/hqdefault.jpg';

/// The video on youtube.com (for "Open in YouTube").
String youtubeWatchUrl(String id) => 'https://www.youtube.com/watch?v=$id';
