// Staff delete (2026-12-02): leavers can be deleted; the dialog lists what changes.
// Fake service only — no server, no database.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/employee.dart';
import 'package:nizan_crm/features/hr/shared/delete_employee_flow.dart';
import 'package:nizan_crm/services/employee_service.dart';

class _Fake extends EmployeeService {
  _Fake(this.plan) : super(Dio());
  final Map<String, dynamic> plan;
  int deletes = 0;

  @override
  Future<Map<String, dynamic>> previewDeleteEmployee(String id) async => plan;

  @override
  Future<void> deleteEmployee(String id) async => deletes++;
}

Future<(_Fake, ValueNotifier<bool?>)> _pump(WidgetTester tester, Map<String, dynamic> plan) async {
  final fake = _Fake(plan);
  final result = ValueNotifier<bool?>(null);
  final emp = Employee.fromJson({'_id': 'e1', 'name': 'Asha'});
  await tester.pumpWidget(ProviderScope(
    overrides: [employeeServiceProvider.overrideWithValue(fake)],
    child: MaterialApp(
      home: Scaffold(
        body: Consumer(
          builder: (context, ref, _) => TextButton(
            onPressed: () async => result.value = await confirmAndDeleteEmployee(context, ref, emp),
            child: const Text('go'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('go'));
  await tester.pumpAndSettle();
  return (fake, result);
}

void main() {
  testWidgets('active staff: shows the reason, never deletes', (tester) async {
    final (fake, result) = await _pump(tester, {
      'canDelete': false,
      'message': 'Asha has a CRM login. Mark them Inactive or complete Offboarding first, then delete.',
    });
    expect(find.text("Can't delete Asha"), findsOneWidget);
    expect(find.textContaining('complete Offboarding first'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(fake.deletes, 0);
    expect(result.value, false);
  });

  testWidgets('leaver: lists login, reports and department changes, then deletes', (tester) async {
    final (fake, result) = await _pump(tester, {
      'canDelete': true,
      'loginsRemoved': ['asha@x.in'],
      'reportsMoved': 3,
      'newManager': 'Boss',
      'departmentsCleared': ['Operations'],
    });
    expect(find.textContaining('(asha@x.in) will be removed'), findsOneWidget);
    expect(find.text('3 staff reporting to them will report to Boss.'), findsOneWidget);
    expect(find.text('Operations will have no department head.'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(fake.deletes, 1);
    expect(result.value, true);
  });

  testWidgets('leaver: Cancel deletes nothing', (tester) async {
    final (fake, result) = await _pump(tester, {'canDelete': true});
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(fake.deletes, 0);
    expect(result.value, false);
  });
}
