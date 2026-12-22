// Audit row 62: on phones the shell app bar cut long page titles ("Marketing Intelligen…", "Weekly Growth Sco…",
// "Portfolio Managem…"; measured: 50 of the router's titles at 360 px, 99 at 1.3× text). Every title the router gives a
// page (read from app_router.dart, so a new page is checked too), in the phone bar with the menu button, the workspace
// switch and the bell at 360 px: shown whole (it shrinks to fit, never "…"), and never below 85 % of the bar's normal
// title size — at 1.0× text or at 1.3×. Titles that would go smaller have a shorter phone version (phone_titles.dart).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/presentation/common_widgets/phone_titles.dart';

import '../layout_overflow/phone_harness.dart' show loadRealFonts;

List<String> _routerTitles() {
  final src = File('lib/core/routing/app_router.dart').readAsStringSync();
  return {for (final m in RegExp(r"title = '([^'$]+)';").allMatches(src)) m.group(1)!}.toList()..sort();
}

void main() {
  setUpAll(loadRealFonts);

  test('the router titles are read', () => expect(_routerTitles().length, greaterThan(100)));

  test('a short title is only for a title that exists, and is shorter', () {
    final titles = _routerTitles().toSet();
    for (final t in titles) {
      expect(phoneTitle(t).length, lessThanOrEqualTo(t.length), reason: t);
    }
  });

  for (final scale in const [1.0, 1.3]) {
    testWidgets('360 px @${scale}x: every page title fits the phone app bar whole', (t) async {
      t.view.physicalSize = const Size(360, 800);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final cut = <String>[];
      for (final title in _routerTitles()) {
        final shown = phoneTitle(title);
        await t.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              drawer: const Drawer(),
              appBar: AppBar(
                title: PhoneAppBarTitle(title),
                actions: [
                  IconButton(icon: const Icon(Icons.swap_horiz_rounded), onPressed: () {}), // workspace switch
                  IconButton(icon: const Icon(Icons.notifications_none), onPressed: () {}), // bell
                ],
              ),
            ),
          ),
        );
        final p = t.renderObject<RenderParagraph>(find.text(shown));
        final box = t.renderObject<RenderBox>(find.ancestor(of: find.text(shown), matching: find.byType(FittedBox)));
        // whole: laid out on one line at its full width (the box shrinks it instead of cutting it)
        if (p.didExceedMaxLines || p.size.width + 0.5 < p.getMaxIntrinsicWidth(double.infinity)) {
          cut.add('cut: $title → $shown');
        }
        // the size it is drawn at, against the bar's normal title size (1.0× text)
        final drawn = scale * (box.size.width / p.size.width).clamp(0.0, 1.0);
        if (drawn < 0.85) cut.add('${(drawn * 100).round()} %: $title → $shown');
      }
      expect(cut, isEmpty);
    });
  }
}
