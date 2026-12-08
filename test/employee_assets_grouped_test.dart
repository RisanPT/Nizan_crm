// Employee assets grouped by employee, multi-item issue, Return all (2026-12-04).
// Fake service — no server.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/employee.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/hr/assets/data/employee_asset_models.dart';
import 'package:nizan_crm/features/hr/assets/presentation/screens/hr_assets_screen.dart';
import 'package:nizan_crm/features/hr/assets/presentation/widgets/employee_assets_bulk.dart';
import 'package:nizan_crm/features/hr/assets/service/employee_asset_service.dart';
import 'package:nizan_crm/services/employee_service.dart';

class _Fake extends EmployeeAssetService {
  _Fake() : super(Dio());
  final issued = <String>[];
  final returned = <String>[];
  String? returnCondition;

  @override
  Future<void> issue({
    required String employeeId,
    required String item,
    String category = 'other',
    String serialNo = '',
    DateTime? issuedOn,
    String condition = '',
    String notes = '',
  }) async =>
      issued.add('$employeeId|$item|$category|$serialNo');

  @override
  Future<void> markReturned(String id, {DateTime? returnedOn, String returnCondition = '', String notes = ''}) async {
    returned.add(id);
    this.returnCondition = returnCondition;
  }
}

EmployeeAsset _a(String id, String emp, String name, String item, String status) => EmployeeAsset.fromJson({
      '_id': id,
      'employeeId': {'_id': emp, 'name': name, 'department': 'Bridal Styling'},
      'item': item,
      'category': 'laptop',
      'status': status,
      'issuedOn': '2026-11-01T00:00:00Z',
    });

final _assets = [
  _a('a1', 'e1', 'Sneha', 'Dell Latitude 5420', 'issued'),
  _a('a2', 'e1', 'Sneha', 'iPhone 13', 'issued'),
  _a('a3', 'e1', 'Sneha', 'ID card', 'returned'),
  _a('a4', 'e2', 'Divya', 'Makeup kit', 'issued'),
];

Future<_Fake> _pump(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(1200, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fake = _Fake();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      employeeAssetServiceProvider.overrideWithValue(fake),
      employeeAssetsProvider.overrideWith((ref) async => _assets),
      employeesProvider.overrideWith((ref) async => [
            Employee.fromJson({'_id': 'e1', 'name': 'Sneha', 'status': 'active'}),
            Employee.fromJson({'_id': 'e2', 'name': 'Divya', 'status': 'active'}),
          ]),
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: home),
  ));
  await tester.pumpAndSettle();
  return fake;
}

void main() {
  testWidgets('one card per employee with their items and counts', (tester) async {
    await _pump(tester, const HrAssetsScreen());
    // Default filter = Issued: Sneha's 2 issued items + Divya's 1.
    expect(find.text('Sneha'), findsOneWidget);
    expect(find.text('Divya'), findsOneWidget);
    expect(find.textContaining('3 items · 2 issued · 1 returned'), findsOneWidget);
    expect(find.text('Dell Latitude 5420'), findsOneWidget);
    expect(find.text('iPhone 13'), findsOneWidget);
    expect(find.text('ID card'), findsNothing); // returned → hidden by the Issued filter
    expect(find.text('Return all (2)'), findsOneWidget);
    expect(find.text('Return all (1)'), findsOneWidget);
    expect(find.text('Issue more'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Return all marks every issued item of that employee', (tester) async {
    final fake = await _pump(tester, const HrAssetsScreen());
    await tester.tap(find.text('Return all (2)'));
    await tester.pumpAndSettle();
    expect(find.text('Return all from Sneha'), findsOneWidget);
    expect(find.text('• Dell Latitude 5420'), findsOneWidget);
    await tester.tap(find.text('Return 2 items'));
    await tester.pumpAndSettle();
    expect(fake.returned, ['a1', 'a2']);
    expect(fake.returnCondition, 'Good');
  });

  testWidgets('Issue more: several items for the same employee in one go', (tester) async {
    final fake = await _pump(
      tester,
      Scaffold(
        body: Consumer(
          builder: (context, ref, _) => TextButton(
            onPressed: () => showIssueEmployeeAssetsDialog(context, ref, employeeId: 'e1'),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Item * (e.g. Dell Latitude 5420)').first, 'HP Laptop');
    await tester.tap(find.text('Add another item'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Item * (e.g. Dell Latitude 5420)').last, 'Jio SIM');
    await tester.enterText(find.widgetWithText(TextField, 'Serial / tag no.').last, 'SIM-42');
    await tester.pumpAndSettle();
    expect(find.text('Issue 2 items'), findsOneWidget);
    await tester.tap(find.text('Issue 2 items'));
    await tester.pumpAndSettle();
    expect(fake.issued, ['e1|HP Laptop|laptop|', 'e1|Jio SIM|laptop|SIM-42']);
    expect(tester.takeException(), isNull);
  });
}
