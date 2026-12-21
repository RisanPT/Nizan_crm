// Audit row 46: on phones the admin Dashboard's tab row cut "Finance" off with no sign it scrolls, each tab's tap area was
// only its label (40 px tall), the page had 24 px sides and the map took 320 px. Phones only: the row shows "Swipe for more", each tab
// takes 48 px taps (same spacing and underline), 16 px sides, a 240 px map. Desktop: same-day golden 'admin dashboard'.
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/widgets/side_scroll_hint.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

void main() {
  setUpAll(loadRealFonts);
  final screen = phoneScreens().firstWhere((s) => s.name == 'admin dashboard');

  for (final config in const [phone360, phone360Large]) {
    testWidgets(
      '${config.label}: tabs swipe with a hint and take 48 px taps; 16 px sides; a shorter map',
      (t) async {
        final run = await pumpPhoneScreen(
          t,
          screen,
          config,
          inspect: (t) {
            // a tab past the screen edge has to come with the hint
            final cut =
                t.getRect(find.text('Finance')).right > config.size.width;
            expect(
              find.text(SideScrollHint.hintText),
              cut ? findsOneWidget : findsNothing,
              reason: 'swipe hint',
            );
            for (final label in ['Operations', 'Sales']) {
              final tap = find
                  .ancestor(
                    of: find.text(label),
                    matching: find.byType(GestureDetector),
                  )
                  .first;
              expect(
                t.getSize(tap).height,
                greaterThanOrEqualTo(48),
                reason: '"$label" tap height',
              );
              expect(
                t.getSize(tap).width,
                greaterThanOrEqualTo(t.getSize(find.text(label)).width + 32),
                reason: '"$label" tap width',
              );
            }
            expect(
              t.getTopLeft(find.textContaining('STAKEHOLDER')).dx,
              16,
              reason: '16 px page side',
            );
            expect(
              t.getSize(find.byType(FlutterMap)).height,
              lessThanOrEqualTo(240),
              reason: 'map height',
            );
          },
        );
        expect(run.summaries, isEmpty, reason: 'no overflow');
      },
    );
  }
}
