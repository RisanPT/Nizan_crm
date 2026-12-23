// Audit row 48: on Sales home the KPI cards went 3 to a row once the card area reached 520 px — so on large phones (about
// 552–599 px wide) six cards of ~170 px. Phones now always show 2 a row; the "under 520 px → 2" rule is kept for wider
// screens, so tablets and desktop are unchanged (same-day golden 'sales home').
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [
    phone360,
    PhoneConfig('560x900', Size(560, 900), 1.0),
    PhoneConfig('599x900', Size(599, 900), 1.0),
    PhoneConfig('599x900 @1.3x', Size(599, 900), 1.3),
  ]) {
    testWidgets('${config.label}: the KPI cards are 2 a row', (t) async {
      final rows = <double>{};
      final run = await pumpPhoneScreen(
        t,
        phoneScreens().firstWhere((s) => s.name == 'sales home'),
        config,
        inspect: (t) async {
          for (final label in const ['My Leads', 'New', 'Follow-up', 'Today', 'Overdue', 'Closed']) {
            rows.add(t.getRect(find.text(label).first).top.roundToDouble());
          }
        },
      );
      expect(run.summaries, isEmpty);
      expect(rows, hasLength(3), reason: '6 cards, 2 a row: 3 rows (tops: $rows)');
    });
  }
}
