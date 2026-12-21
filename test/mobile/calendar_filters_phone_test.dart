// Audit row 25: on phones the Day / Week / Month switch shared a row with the staff filter and the place filter, so the staff
// filter got ~80 px. Now the switch has its own line on every phone and the staff filter gets the width. Desktop: golden
// 'calendar (week of 17 November 2025)'.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

void main() {
  setUpAll(loadRealFonts);
  final screen = phoneScreens().firstWhere((s) => s.name == 'calendar');

  for (final config in const [
    phone360,
    PhoneConfig('430x932', Size(430, 932), 1),
  ]) {
    testWidgets(
      '${config.label}: the staff filter has the width; Day / Week / Month is on its own line',
      (t) async {
        final run = await pumpPhoneScreen(
          t,
          screen,
          config,
          inspect: (t) {
            final staff = find.byTooltip('Filter by artist');
            final views = find.byType(SegmentedButton<String>);
            expect(staff, findsOneWidget);
            expect(views, findsOneWidget);
            expect(
              t.getRect(staff).width,
              greaterThan(200),
              reason: 'was ~80 px at 360',
            );
            expect(
              t.getRect(views).top,
              greaterThanOrEqualTo(t.getRect(staff).bottom),
              reason: 'its own line',
            );
          },
        );
        expect(run.summaries, isEmpty, reason: 'no overflow');
      },
    );
  }
}
