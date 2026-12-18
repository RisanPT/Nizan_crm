// Test setup for test/goldens/ ONLY (Flutter applies a flutter_test_config.dart to its own folder and below). It must never move
// to test/: it changes how text and icons draw, and the ~268 tests there expect the default test setup.
//
// Fonts in these goldens:
//  • The app's text fonts (Inter, Plus Jakarta Sans) come from google_fonts at RUN time over the network; they are not bundled in
//    pubspec assets. Runtime fetching is switched OFF here so a test never touches the network; google_fonts then fails quietly
//    and every text draws in Flutter's default test font ("FlutterTest": each glyph a box). That is consistent on every run.
//  • The icon fonts the app DOES bundle (MaterialIcons, CupertinoIcons — listed in the test build's FontManifest.json) are loaded
//    from the local test bundle, so icons draw as real glyphs instead of boxes.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  await _loadBundledFonts();
  await testMain();
}

/// Loads every font family in the test bundle's FontManifest.json (no network: the files are in the local test build).
Future<void> _loadBundledFonts() async {
  final manifest = json.decode(await rootBundle.loadString('FontManifest.json')) as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(entry['family'] as String);
    for (final font in (entry['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}
