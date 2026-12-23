// The Sales EOD dialog's Team Ledger tab at 1440×900 (audit row 42: the ledger gets "Swipe for more" on phones; the desktop
// must not change). The dialog opens on today, so this is a same-day golden: run with --update-goldens before a phone change and
// without it after, the same day, with --dart-define=SAME_DAY_GOLDENS=<folder outside the repo>.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/models/crm_user.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/features/sales/data/sales_eod_report.dart';
import 'package:nizan_crm/features/sales/presentation/widgets/sales_eod_dialog.dart';
import 'package:nizan_crm/features/sales/services/sales_eod_service.dart';
import 'package:nizan_crm/services/user_service.dart';

import 'golden_harness.dart';

SalesEodReport _report() => SalesEodReport.fromJson({
  'date': '2025-11-11',
  'reportDateFormatted': 'Tuesday, 11 November 2025',
  'monthName': 'November 2025',
  'isTeam': true,
  'ledgerRows': [
    for (var i = 0; i < 4; i++)
      {
        'userId': 'u$i',
        'date': '2025-11-11',
        'salesPersonName': [
          'Anjali Menon',
          'Rahul Nair',
          'Fathima Shirin',
          'Neethu Joseph',
        ][i],
        'whatsappLeads': 12 + i,
        'totalOrderValue': 125000 * (i + 1),
        'advancePaid': 25000 * (i + 1),
        'comment': 'Follow up on bridal leads',
      },
  ],
  'ledgerTotals': {
    'whatsappLeads': 54,
    'totalOrderValue': 1250000,
    'advancePaid': 250000,
  },
});

void main() {
  testWidgets(
    'sales EOD team ledger (same day)',
    skip: kGoldensSkipped || kSameDayGoldens.isEmpty,
    variant: const TargetPlatformVariant({TargetPlatform.macOS}),
    (tester) async {
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, _) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () =>
                      showSalesEodDialog(context, initialSalesPersonId: 'u1'),
                  child: const Text('Open EOD'),
                ),
              ),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      await pumpDesktopRouter(
        tester,
        router,
        overrides: [
          authSessionProvider.overrideWith(
            (ref) => const AuthSession(
              token: 't',
              userId: 'u0',
              name: 'Admin',
              email: 'admin@example.com',
              role: 'admin',
            ),
          ),
          crmUsersProvider.overrideWith(
            (ref) async => [
              CrmUser.fromJson(const {
                '_id': 'u1',
                'name': 'Anjali Menon',
                'email': 'anjali@example.com',
                'role': 'sales_executive',
              }),
            ],
          ),
          salesEodReportProvider.overrideWith((ref, q) async => _report()),
        ],
      );
      await tester.tap(find.text('Open EOD'));
      await settle(tester);
      await tester.tap(find.text('Team Ledger'));
      await settle(tester);
      await expectSameDayDesktopGolden(tester, 'sales_eod_ledger');
    },
  );
}
