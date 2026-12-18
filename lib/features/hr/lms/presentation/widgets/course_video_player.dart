import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:nizan_crm/features/hr/lms/data/youtube_link.dart';
import 'package:nizan_crm/features/hr/lms/presentation/widgets/youtube_video_dialog.dart';
import 'package:nizan_crm/features/hr/lms/service/lms_service.dart';
import 'package:nizan_crm/features/marketing/presentation/media/clip_player.dart';

// A course module's Dropbox video (2026-12-04), played with the same player and
// streaming as the Creative Portfolio: straight from Dropbox when the file is in
// the company's connected Dropbox, otherwise through our server (right file
// type, byte ranges, cached). When it cannot play, the reason in plain words and
// "Open in Dropbox".

Future<void> showCourseVideo(
  BuildContext context, {
  required String courseId,
  required int index,
  required String title,
  required String dropboxUrl,
}) {
  // A YouTube link (2026-12-17) plays in YouTube's own player; a Dropbox file as before.
  final yt = youtubeVideoId(dropboxUrl);
  return showDialog<void>(
    context: context,
    builder: (_) => yt.isNotEmpty
        ? YoutubeVideoDialog(videoId: yt, title: title)
        : CourseVideoDialog(courseId: courseId, index: index, title: title, dropboxUrl: dropboxUrl),
  );
}

class CourseVideoDialog extends ConsumerStatefulWidget {
  const CourseVideoDialog({super.key, required this.courseId, required this.index, required this.title, required this.dropboxUrl});
  final String courseId;
  final int index;
  final String title;
  final String dropboxUrl;

  @override
  ConsumerState<CourseVideoDialog> createState() => _CourseVideoDialogState();
}

class _CourseVideoDialogState extends ConsumerState<CourseVideoDialog> {
  ClipPlayer? _player;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final link = await ref.read(lmsServiceProvider).moduleVideo(widget.courseId, widget.index);
      if (!link.ok) throw link.message.isNotEmpty ? link.message : 'Dropbox would not send this video.';
      final sources = link.sources;
      if (sources.isEmpty) throw 'Video playback is not set up on the server.';
      final p = await openClip(ref.read(clipPlayerFactoryProvider), sources);
      if (!mounted) {
        p.dispose();
        return;
      }
      p.addListener(_tick);
      setState(() {
        _player = p;
        _loading = false;
      });
      await p.play();
    } on ClipOpenException catch (e) {
      _fail(clipFailureText(e.failure));
    } catch (e) {
      _fail(e is String ? e : 'The video could not be started here.');
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _error = message;
      _loading = false;
    });
  }

  void _tick() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _player?.removeListener(_tick);
    _player?.dispose();
    super.dispose();
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return d.inHours > 0 ? '${d.inHours}:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final p = _player;
    final size = MediaQuery.sizeOf(context);
    return Dialog(
      backgroundColor: Colors.black,
      insetPadding: const EdgeInsets.all(16),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 960, maxHeight: size.height * 0.9),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
            child: Row(children: [
              const Icon(Icons.ondemand_video_rounded, color: Color(0xFFC9A66B), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
              ),
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, color: Colors.white)),
            ]),
          ),
          Flexible(
            child: _loading
                ? const AspectRatio(aspectRatio: 16 / 9, child: Center(child: CircularProgressIndicator(color: Colors.white)))
                : _error != null || p == null
                    ? AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              const Icon(Icons.error_outline, color: Colors.white70, size: 36),
                              const SizedBox(height: 10),
                              Text(_error ?? 'The video could not be started here.',
                                  textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 13.5)),
                              const SizedBox(height: 14),
                              Wrap(spacing: 10, alignment: WrapAlignment.center, children: [
                                OutlinedButton(
                                  onPressed: _open,
                                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
                                  child: const Text('Try again'),
                                ),
                                FilledButton.icon(
                                  onPressed: () => launchUrl(Uri.parse(widget.dropboxUrl), mode: LaunchMode.externalApplication),
                                  icon: const Icon(Icons.open_in_new, size: 16),
                                  label: const Text('Open in Dropbox'),
                                ),
                              ]),
                            ]),
                          ),
                        ),
                      )
                    : GestureDetector(
                        onTap: () => p.isPlaying ? p.pause() : p.play(),
                        child: AspectRatio(aspectRatio: p.aspectRatio, child: p.buildView()),
                      ),
          ),
          if (p != null && _error == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 12, 8),
              child: Row(children: [
                IconButton(
                  tooltip: p.isPlaying ? 'Pause' : 'Play',
                  onPressed: () => p.isPlaying ? p.pause() : p.play(),
                  icon: Icon(p.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white),
                ),
                Text(_fmt(p.position), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                Expanded(
                  child: Slider(
                    value: p.duration.inMilliseconds == 0
                        ? 0
                        : (p.position.inMilliseconds / p.duration.inMilliseconds).clamp(0.0, 1.0),
                    onChanged: p.duration.inMilliseconds == 0
                        ? null
                        : (v) => p.seekTo(Duration(milliseconds: (v * p.duration.inMilliseconds).round())),
                    activeColor: const Color(0xFFC9A66B),
                    inactiveColor: Colors.white24,
                  ),
                ),
                Text(_fmt(p.duration), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                IconButton(
                  tooltip: p.isMuted ? 'Unmute' : 'Mute',
                  onPressed: () => p.setMuted(!p.isMuted),
                  icon: Icon(p.isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded, color: Colors.white),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}
