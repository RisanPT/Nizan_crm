import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// A short sound for stylist call notifications (consultation assigned /
/// changed / reminder). Those only ever go to the stylist the call is assigned
/// to, so only stylists hear it; every other notification stays silent.
///
/// Plays the bundled alarm tone once, cut off after [_playFor]. Never throws:
/// a muted device, a browser that blocks sound before the first click, or a
/// missing plugin (tests) just means no sound.
class NotificationSound {
  NotificationSound._();

  static const _asset = 'audio/alarm.mp3'; // under assets/ (AssetSource adds it)
  static const _playFor = Duration(seconds: 3);

  /// Tests switch this off so no audio plugin is touched.
  @visibleForTesting
  static bool enabled = true;

  static AudioPlayer? _player;
  static Timer? _stopTimer;

  /// Does a notification of [type] get the sound?
  static bool forType(String type) => type.startsWith('consultation_');

  /// Stops the sound now (the popup was closed or tapped). Safe to call when
  /// nothing is playing.
  static Future<void> stop() async {
    _stopTimer?.cancel();
    _stopTimer = null;
    final player = _player;
    if (!enabled || player == null) return;
    try {
      await player.stop();
    } catch (_) {}
  }

  static Future<void> play() async {
    if (!enabled) return;
    try {
      final player = _player ??= AudioPlayer();
      _stopTimer?.cancel();
      await player.stop();
      await player.setReleaseMode(ReleaseMode.stop);
      await player.play(AssetSource(_asset), volume: 1.0);
      _stopTimer = Timer(_playFor, () => player.stop().catchError((_) {}));
    } catch (e) {
      debugPrint('notification sound failed: $e');
    }
  }
}
