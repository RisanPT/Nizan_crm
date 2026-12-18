import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import 'package:nizan_crm/features/hr/lms/data/youtube_link.dart';

// A course module's YouTube video (2026-12-17), played inside the ERP in
// YouTube's own embedded player (web, Android, iOS). The Windows desktop app
// has no embedded browser, so there it shows the thumbnail and opens YouTube.
// "Open in YouTube" is always there as a backup (private / no-embedding videos).

/// Tests set this (there is no embedded browser in a widget test).
@visibleForTesting
bool? debugYoutubePlaysInApp;

/// Can YouTube's player run inside the app on this platform?
bool get youtubePlaysInApp =>
    debugYoutubePlaysInApp ??
    (kIsWeb || defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

class YoutubeVideoDialog extends StatefulWidget {
  const YoutubeVideoDialog({super.key, required this.videoId, required this.title, this.playInApp});
  final String videoId;
  final String title;

  /// Tests override the platform check.
  final bool? playInApp;

  @override
  State<YoutubeVideoDialog> createState() => _YoutubeVideoDialogState();
}

class _YoutubeVideoDialogState extends State<YoutubeVideoDialog> {
  YoutubePlayerController? _c;

  bool get _inApp => widget.playInApp ?? youtubePlaysInApp;

  @override
  void initState() {
    super.initState();
    if (!_inApp) return;
    // If the player cannot start (e.g. the app was not fully restarted after the
    // package was added, so the browser player was never registered), fall back
    // to the thumbnail + "watch on YouTube" instead of an error screen.
    try {
      _c = YoutubePlayerController.fromVideoId(
        videoId: widget.videoId,
        autoPlay: true,
        params: const YoutubePlayerParams(
          showFullscreenButton: true,
          strictRelatedVideos: true, // "more videos" at the end only from the same channel
          showVideoAnnotations: false,
        ),
      );
    } catch (_) {
      _c = null;
    }
  }

  @override
  void dispose() {
    _c?.close();
    super.dispose();
  }

  void _openOnYoutube() => launchUrl(Uri.parse(youtubeWatchUrl(widget.videoId)), mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final c = _c;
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
              const Icon(Icons.smart_display_rounded, color: Color(0xFFFF4444), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
              ),
              TextButton.icon(
                onPressed: _openOnYoutube,
                icon: const Icon(Icons.open_in_new, size: 15, color: Colors.white70),
                label: const Text('Open in YouTube', style: TextStyle(color: Colors.white70, fontSize: 12)),
              ),
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, color: Colors.white)),
            ]),
          ),
          Flexible(
            child: c != null
                ? YoutubePlayer(controller: c, aspectRatio: 16 / 9)
                : AspectRatio(
                    aspectRatio: 16 / 9,
                    child: InkWell(
                      onTap: _openOnYoutube,
                      child: Stack(fit: StackFit.expand, children: [
                        Image.network(youtubeThumbnailUrl(widget.videoId), fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const ColoredBox(color: Colors.black)),
                        const ColoredBox(color: Color(0x66000000)),
                        const Center(
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 64),
                            SizedBox(height: 8),
                            Text('The video can\'t play here — tap to watch on YouTube',
                                textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 13)),
                          ]),
                        ),
                      ]),
                    ),
                  ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: Text(
              'Not playing? The video must be Public or Unlisted on YouTube with embedding allowed — or use Open in YouTube.',
              style: TextStyle(color: Colors.white54, fontSize: 11.5),
            ),
          ),
        ]),
      ),
    );
  }
}
