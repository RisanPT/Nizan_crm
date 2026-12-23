// Audit row 42 (decided 18 Dec 2026): in the Sales EOD dialog the Team Ledger table is wider than a phone. On phones only the
// table scrolls sideways, with "Swipe for more →" under it until the last column is reached; the tab scrolls down. Desktop:
// same-day golden 'sales EOD team ledger'.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/models/crm_user.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/core/widgets/side_scroll_hint.dart';
import 'package:nizan_crm/features/sales/data/sales_eod_report.dart';
import 'package:nizan_crm/features/sales/presentation/widgets/sales_eod_dialog.dart';
import 'package:nizan_crm/features/sales/services/sales_eod_service.dart';
import 'package:nizan_crm/services/user_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../layout_overflow/phone_harness.dart' show loadRealFonts;

SalesEodReport _report() => SalesEodReport.fromJson({
  'date': '2025-11-11',
  'isTeam': true,
  'ledgerRows': [
    for (var i = 0; i < 4; i++)
      {
        'userId': 'u$i',
        'date': '2025-11-11',
        'salesPersonName': 'Anjali Menon $i',
        'whatsappLeads': 12 + i,
        'totalOrderValue': 125000,
        'advancePaid': 25000,
        'comment': 'Follow up on bridal leads',
      },
  ],
  'ledgerTotals': {
    'whatsappLeads': 54,
    'totalOrderValue': 500000,
    'advancePaid': 100000,
  },
});

Future<void> _open(WidgetTester t, double textScale) async {
  SharedPreferences.setMockInitialValues({});
  t.view.physicalSize = const Size(360, 800);
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        authSessionProvider.overrideWith(
          (ref) => const AuthSession(
            token: 't',
            userId: 'u0',
            name: 'Admin',
            email: 'a@example.com',
            role: 'admin',
          ),
        ),
        crmUsersProvider.overrideWith(
          (ref) async => [
            CrmUser.fromJson(const {
              '_id': 'u1',
              'name': 'Anjali',
              'email': 'x@example.com',
              'role': 'sales_executive',
            }),
          ],
        ),
        salesEodReportProvider.overrideWith((ref, q) async => _report()),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () =>
                    showSalesEodDialog(context, initialSalesPersonId: 'u1'),
                child: const Text('Open EOD'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('Open EOD'));
  await t.pumpAndSettle();
  await t.ensureVisible(find.text('Team Ledger'));
  await t.pumpAndSettle();
  await t.tap(find.text('Team Ledger'));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadRealFonts);

  for (final scale in const [1.0, 1.3]) {
    testWidgets(
      '360 px at ${scale}x: the ledger table scrolls sideways under its title, with "Swipe for more"',
      (t) async {
        await _open(t, scale);
        expect(t.takeException(), isNull);
        final title = find.text('TEAM DAILY SALES LEDGER');
        expect(t.getRect(title).left, greaterThanOrEqualTo(0));
        expect(find.text(SideScrollHint.hintText), findsOneWidget);
        // the title stays put while the table scrolls
        final before = t.getRect(title);
        await t.drag(find.byType(DataTable), const Offset(-300, 0));
        await t.pumpAndSettle();
        expect(t.getRect(title), before);
        expect(t.takeException(), isNull);
      },
    );
  }
}
