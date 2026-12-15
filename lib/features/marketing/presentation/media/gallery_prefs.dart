import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kAutoplayKey = 'marketing.gallery.autoplay';

/// "Autoplay previews" in the Gallery — each viewer's OWN choice, remembered on this device, off until they turn it on. When on, a video
/// opens playing, muted (a browser only lets a video start by itself when it is muted); the viewer can unmute or pause.
/// Another gallery keeps its own choice under its own [key], starting from [initial] (the Artist Gallery's is on to begin with).
class GalleryAutoplay extends Notifier<bool> {
  GalleryAutoplay({String key = _kAutoplayKey, bool initial = false})
      : _key = key,
        _initial = initial;
  final String _key;
  final bool _initial;

  @override
  bool build() {
    _load();
    return _initial;
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_key);
      if (saved != null && ref.mounted) state = saved;
    } catch (_) {
      // storage unavailable (a private window): the choice just does not persist
    }
  }

  Future<void> set(bool on) async {
    state = on;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key, on);
    } catch (_) {}
  }
}

final galleryAutoplayProvider = NotifierProvider<GalleryAutoplay, bool>(GalleryAutoplay.new);
