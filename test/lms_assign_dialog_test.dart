// Orientation & Training → Assign orientation (2026-12-03): long employee names
// no longer overflow, and picking an employee pre-selects their role's plan.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/models/employee.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/hr/lms/data/lms_models.dart';
import 'package:nizan_crm/features/hr/lms/presentation/screens/hr_lms_screen.dart';
import 'package:nizan_crm/features/hr/lms/service/lms_service.dart';
import 'package:nizan_crm/services/employee_service.dart';

void main() {
  for (final w in [1200.0, 390.0]) {
    testWidgets('assign dialog at width $w', (tester) async {
      tester.view.physicalSize = Size(w, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          authSessionProvider.overrideWith((ref) => const AuthSession(token: 't', userId: 'u', name: 'Hana', email: 'h@x.in', role: 'admin')),
          employeesProvider.overrideWith((ref) async => [
                Employee.fromJson({
                  '_id': 'e1',
                  'name': 'ABHIRAMI KRISHNANKUTTY MENON',
                  'role': 'Client Relationship & Bridal Sales Lead Executive',
                  'department': 'Sales',
                  'status': 'active',
                }),
                Employee.fromJson({'_id': 'e2', 'name': 'SADIK KTC', 'role': 'Finance Manager', 'department': 'Finance', 'status': 'active'}),
              ]),
          orientationPlansProvider.overrideWith((ref) async => [
                OrientationPlan.fromJson({'_id': 'p1', 'roleTitle': 'Accountant', 'department': 'Accounts', 'days': [{'dayNumber': 1, 'title': 'Mon'}]}),
                OrientationPlan.fromJson({'_id': 'p2', 'roleTitle': 'Finance Manager', 'department': 'Finance', 'days': [{'dayNumber': 1, 'title': 'Mon'}]}),
              ]),
          activeOrientationsProvider.overrideWith((ref) async => <OrientationAssignment>[]),
          coursesProvider.overrideWith((ref) async => []),
        ],
        child: MaterialApp(theme: AppTheme.lightTheme, home: const HrLmsScreen()),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Assign orientation'));
      await tester.pumpAndSettle();
      expect(find.text('Assign Orientation'), findsOneWidget);

      await tester.tap(find.text('Choose employee'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('ABHIRAMI').last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'long name in the field');

      await tester.tap(find.textContaining('ABHIRAMI').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('SADIK KTC (Finance Manager)').last);
      await tester.pumpAndSettle();
      expect(find.text('Finance Manager (Finance)'), findsOneWidget); // plan pre-selected
      expect(tester.takeException(), isNull);
    });
  }
}
