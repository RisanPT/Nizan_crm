import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/marketing/presentation/media/clip_player.dart';

/// Plays one of her raw videos inside the app — from the short-lived Dropbox link the server made for a file in HER work's folder —
/// with the gallery's player ([openClip]). When it cannot play here (a .mov in some browsers, a device with no player), it says why
/// in plain words and offers to open the file in Dropbox instead ([onOpenOutside]).
Future<void> showRawVideo(BuildContext context, {required String url, required String name, required Future<void> Function() onOpenOutside}) =>
    showDialog<void>(context: context, builder: (_) => RawVideoViewer(url: url, name: name, onOpenOutside: onOpenOutside));

class RawVideoViewer extends ConsumerStatefulWidget {
  const RawVideoViewer({super.key, required this.url, required this.name, required this.onOpenOutside});
  final String url, name;
  final Future<void> Function() onOpenOutside;
  @override
  ConsumerState<RawVideoViewer> createState() => _RawVideoViewerState();
}

class _RawVideoViewerState extends ConsumerState<RawVideoViewer> {
  ClipPlayer? _player;
  ClipFailure? _failure;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      final p = await openClip(ref.read(clipPlayerFactoryProvider), [widget.url]);
      if (!mounted) {
        p.dispose();
        return;
      }
      p.addListener(_changed);
      setState(() => _player = p);
      await p.play();
    } on ClipOpenException catch (e) {
      if (mounted) setState(() => _failure = e.failure);
    } catch (e) {
      if (mounted) setState(() => _failure = classifyClipError(e));
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _player?.removeListener(_changed);
    _player?.dispose();
    super.dispose();
  }

  String _time(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final p = _player;
    return Dialog(
      key: const Key('raw_video_viewer'),
      insetPadding: const EdgeInsets.all(16),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820, maxHeight: 760),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
            child: Row(children: [
              Expanded(child: Text(widget.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
              IconButton(tooltip: 'Close', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
            ]),
          ),
          if (_failure != null)
            Padding(
              key: const Key('raw_video_failed'),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(clipFailureText(_failure!), style: const TextStyle(fontSize: 13.5, height: 1.4)),
                const SizedBox(height: 12),
                FilledButton.icon(
                  key: const Key('raw_video_open_outside'),
                  onPressed: () async {
                    await widget.onOpenOutside();
                    if (context.mounted) Navigator.pop(context);
                  },
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: const Text('Open in Dropbox'),
                ),
              ]),
            )
          else if (p == null)
            const SizedBox(height: 260, child: Center(child: CircularProgressIndicator()))
          else ...[
            Flexible(
              child: GestureDetector(
                onTap: () => p.isPlaying ? p.pause() : p.play(),
                child: Container(color: Colors.black, child: Center(child: AspectRatio(aspectRatio: p.aspectRatio, child: p.buildView()))),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 12, 8),
              child: Row(children: [
                IconButton(key: const Key('raw_video_play'), tooltip: p.isPlaying ? 'Pause' : 'Play', onPressed: () => p.isPlaying ? p.pause() : p.play(), icon: Icon(p.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded)),
                IconButton(tooltip: p.isMuted ? 'Sound on' : 'Mute', onPressed: () => p.setMuted(!p.isMuted), icon: Icon(p.isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded)),
                Expanded(
                  child: LinearProgressIndicator(
                    value: p.duration.inMilliseconds > 0 ? (p.position.inMilliseconds / p.duration.inMilliseconds).clamp(0.0, 1.0) : null,
                    minHeight: 3,
                    color: crm.primary,
                    backgroundColor: crm.border,
                  ),
                ),
                const SizedBox(width: 10),
                Text('${_time(p.position)} / ${_time(p.duration)}', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
              ]),
            ),
            if (p.errorText != null) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: Text(p.errorText!, style: TextStyle(fontSize: 12, color: crm.destructive))),
          ],
        ]),
      ),
    );
  }
}
