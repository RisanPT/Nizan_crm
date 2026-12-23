// Audit row 57: Inventory Stock's product cards sat in grid cells of exactly 262 px and overflowed 18 px at the bottom at
// 1.3× text; phones of 520–599 px got two cramped columns. On phones the cards are now one a row, each as tall as its
// content. Desktop and tablet: the grid as before (golden 'inventory stock').
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [
    phone360,
    phone360Large,
    PhoneConfig('560x900', Size(560, 900), 1),
  ]) {
    testWidgets('${config.label}: product cards one a row, no overflow', (
      t,
    ) async {
      final screen = phoneScreens().firstWhere(
        (s) => s.name == 'inventory stock',
      );
      final run = await pumpPhoneScreen(
        t,
        screen,
        config,
        inspect: (t) {
          expect(find.byType(SliverGrid), findsNothing);
          expect(find.byType(SliverList), findsWidgets);
        },
      );
      expect(run.summaries, isEmpty, reason: 'no overflow');
    });
  }
}
