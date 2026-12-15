import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/security/media_protection.dart';

/// Android's guard over the whole app window (FLAG_SECURE): on while at least one protected screen is open, off when the last one
/// closes — screens open over each other (the gallery, then its player), so it is counted.
class SecureWindow {
  SecureWindow._();
  static int _open = 0;

  /// How many protected screens are open now (tests).
  static int get openCount => _open;

  static void acquire() {
    if (_open++ == 0) _set(true);
  }

  static void release() {
    if (_open == 0) return;
    if (--_open == 0) _set(false);
  }

  static void _set(bool on) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    secureChannel.invokeMethod<void>('setSecure', on).catchError((_) {});
  }

  @visibleForTesting
  static void reset() => _open = 0;
}

/// A screen that shows the artists' portfolio videos, protected for those it is protected for ([mediaProtectedProvider]; [enabled]
/// decides instead when given): Android blocks screenshots and screen recording while it is open; an iPhone being recorded or mirrored
/// sees it covered (the player also pauses — video_player_view.dart). Everyone else: [child] as it is.
class SecureScreen extends ConsumerStatefulWidget {
  const SecureScreen({super.key, required this.child, this.enabled});
  final Widget child;
  final bool? enabled;
  @override
  ConsumerState<SecureScreen> createState() => _SecureScreenState();
}

class _SecureScreenState extends ConsumerState<SecureScreen> {
  bool _held = false;

  void _hold(bool on) {
    if (on == _held) return;
    _held = on;
    on ? SecureWindow.acquire() : SecureWindow.release();
  }

  @override
  void dispose() {
    _hold(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool on = widget.enabled ?? ref.watch<bool>(mediaProtectedProvider);
    _hold(on);
    final captured = on && ref.watch(screenCapturedProvider);
    if (!captured) return widget.child;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        Positioned.fill(
          child: ColoredBox(
            key: const Key('secure_cover'),
            color: Colors.black,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(Icons.videocam_off_outlined, color: Colors.white70, size: 40),
                    SizedBox(height: 14),
                    Text(
                      'Screen recording is on',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'The artists\' videos are hidden while the screen is recorded or mirrored. Stop the recording to watch.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 13.5),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The viewer's name over a protected video — faint, never in the way of a tap, moving to another spot every [every] so a crop does
/// not take it off. '' shows nothing.
class ViewerWatermark extends StatefulWidget {
  const ViewerWatermark({super.key, required this.text, this.every = const Duration(seconds: 25)});
  final String text;
  final Duration every;
  @override
  State<ViewerWatermark> createState() => _ViewerWatermarkState();
}

class _ViewerWatermarkState extends State<ViewerWatermark> {
  static const _spots = [Alignment(-0.7, -0.55), Alignment(0.65, -0.2), Alignment(-0.6, 0.15), Alignment(0.6, 0.45), Alignment(0, -0.05)];
  int _spot = 0;
  late final _ticker = Stream.periodic(widget.every).listen((_) {
    if (mounted) setState(() => _spot = (_spot + 1) % _spots.length);
  });

  @override
  void initState() {
    super.initState();
    _ticker; // starts it
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.text.isEmpty) return const SizedBox.shrink();
    return IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeInOut,
          alignment: _spots[_spot],
          child: Transform.rotate(
            angle: -0.26,
            child: Text(
              widget.text,
              key: const Key('viewer_watermark'),
              style: const TextStyle(
                color: Color(0x2EFFFFFF),
                fontSize: 15,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
                shadows: [Shadow(blurRadius: 2, color: Color(0x26000000))],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
