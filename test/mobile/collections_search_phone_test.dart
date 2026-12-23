// Audit row 54: the Collections search box was 38 px tall, under the 44 px a finger needs. On phones it is now 44 px.
// Desktop keeps 38 px (desktop golden for Collections unchanged).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large]) {
    testWidgets('${config.label}: the search box is 44 px tall and its hint is inside it', (t) async {
      late Rect box, hint;
      final run = await pumpPhoneScreen(
        t,
        phoneScreens().firstWhere((s) => s.name == 'accounts collections'),
        config,
        inspect: (t) async {
          final field = find.byKey(const Key('searchField'));
          // the page is a lazy list: scroll it (the tallest list) until the search box is built
          final page = t
              .stateList<ScrollableState>(find.byType(Scrollable))
              .where((s) => s.position.axis == Axis.vertical)
              .reduce((a, b) => a.position.viewportDimension >= b.position.viewportDimension ? a : b);
          for (var i = 0; i < 30 && field.evaluate().isEmpty; i++) {
            page.position.jumpTo(page.position.pixels + 250);
            await t.pump(const Duration(milliseconds: 50));
          }
          await t.ensureVisible(field);
          await t.pump();
          box = t.getRect(field);
          hint = t.getRect(find.text('Search client, artist, booking no., notes…'));
        },
      );
      expect(run.summaries, isEmpty);
      expect(box.height, greaterThanOrEqualTo(44));
      expect(hint.top, greaterThanOrEqualTo(box.top), reason: 'hint $hint inside the box $box');
      expect(hint.bottom, lessThanOrEqualTo(box.bottom), reason: 'hint $hint inside the box $box');
    });
  }
}
