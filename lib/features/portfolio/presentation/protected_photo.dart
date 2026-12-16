import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nizan_crm/core/security/media_protection.dart';
import 'package:nizan_crm/core/security/secure_screen.dart';

/// A full-size photo of an artist's work, protected as the video player is (core/security): the viewer's name moves over it, and it is
/// covered while the screen is recorded or mirrored (iPhone) / kept out of screenshots (Android). Its own cover, because a photo opens
/// in a dialog above the screen — the screen's cover does not reach it. For a viewer who is not protected (the Creative Director,
/// admin, Marketing, leadership) it is [child] as it is.
class ProtectedPhoto extends ConsumerWidget {
  const ProtectedPhoto({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mark = ref.watch(viewerWatermarkProvider);
    return SecureScreen(
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          child,
          if (mark.isNotEmpty)
            Positioned.fill(
              child: IgnorePointer(
                child: ViewerWatermark(key: const Key('photo_watermark'), text: mark),
              ),
            ),
        ],
      ),
    );
  }
}
