import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';

// PROTECTING THE ARTISTS' PORTFOLIO VIDEOS (the user, 2026-12-09: "restrict the video download and screen record option"; "Artists +
// reviewers only"). The server keeps the works' Dropbox links from everyone but the Creative Director, management, Marketing and
// leadership (backend middleware/portfolioLinkGuard.js) and binds each play address to the login. Here, for the same people:
//   • their name over the video, moving now and then (a copy still says whose it was);
//   • Android: screenshots and screen recordings of the screen come out black while it is open (secure_screen.dart, FLAG_SECURE);
//   • iPhone / iPad: a recording cannot be blocked — while the screen is recorded or mirrored the video is covered and paused;
//   • web: no Download, Picture-in-picture or Cast on the video, no right-click "Save video as…" (web/index.html). A browser cannot stop
//     a screenshot or a screen recording.

/// The channel to the phone's own guard (android MainActivity.kt, ios AppDelegate.swift).
const secureChannel = MethodChannel('teamn/secure');

/// This login sees the portfolio's works only inside the app, protected — the artists and assistants, the Artist Head, HR, the review
/// panel. Not the Creative Director, management, Marketing or leadership (backend utils/portfolioAccess.js opensPortfolioOutside).
final mediaProtectedProvider = Provider<bool>((ref) {
  final a = ref.watch(effectiveAccessProvider);
  return !(a.canManageArtistGallery || a.canSeeCreativeWork || a.isCeo);
});

/// The text over a protected video: whose login watches it ("Nihala P T · 4f9a21 · 9 Dec 2026"). '' = none.
String watermarkText(String name, String userId, DateTime when) {
  final n = name.trim();
  if (n.isEmpty && userId.isEmpty) return '';
  final tail = userId.length > 6 ? userId.substring(userId.length - 6) : userId;
  return [if (n.isNotEmpty) n, if (tail.isNotEmpty) tail, DateFormat('d MMM yyyy').format(when)].join(' · ');
}

/// The watermark for this login, or '' when it is not protected.
final viewerWatermarkProvider = Provider<String>((ref) {
  if (!ref.watch(mediaProtectedProvider)) return '';
  final s = ref.watch(authSessionProvider);
  if (s == null) return '';
  return watermarkText(s.name, s.userId, DateTime.now());
});

/// Is the screen being recorded or mirrored right now? Only an iPhone / iPad says so (elsewhere: always false — Android blocks it
/// instead, a browser cannot tell).
class ScreenCaptured extends Notifier<bool> {
  @override
  bool build() {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return false;
    secureChannel.setMethodCallHandler((call) async {
      if (call.method == 'captureChanged') state = call.arguments == true;
    });
    secureChannel.invokeMethod<bool>('isCaptured').then((v) => state = v == true, onError: (_) {});
    return false;
  }

  /// For tests: as if the phone said so.
  void debugSet(bool on) => state = on;
}

final screenCapturedProvider = NotifierProvider<ScreenCaptured, bool>(ScreenCaptured.new);
