// Audit row 36: on phones the Accounts dashboard's header (breadcrumb, title, subtitle, month, download, periods, tabs) put
// the first figure at ~45 % of the screen. On phones the breadcrumb line goes (the app bar names the page) and the month and
// "Report" share a row. Desktop: golden 'accounts dashboard (November 2025, picked as a custom range)'.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

void main() {
  setUpAll(loadRealFonts);
  final screen = phoneScreens().firstWhere(
    (s) => s.name == 'accounts dashboard',
  );

  for (final config in const [phone360, phone360Large]) {
    testWidgets('${config.label}: no breadcrumb; month and Report on one row', (
      t,
    ) async {
      final run = await pumpPhoneScreen(
        t,
        screen,
        config,
        inspect: (t) {
          expect(find.byKey(const Key('crumb_home')), findsNothing);
          final month = t.getRect(find.byKey(const Key('month_menu')));
          final report = t.getRect(find.byKey(const Key('download_report')));
          expect(report.top, month.top, reason: 'one row');
          expect(report.right, lessThanOrEqualTo(360 - 16 + 0.5));
          expect(find.text('Report'), findsOneWidget);
        },
      );
      expect(run.summaries, isEmpty, reason: 'no overflow');
    });
  }
}
