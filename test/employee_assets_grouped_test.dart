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
import 'package:nizan_crm/features/hr/assets/presentation/widgets/employee_assets_panel.dart';
import 'package:nizan_crm/features/hr/assets/service/employee_asset_service.dart';
import 'package:nizan_crm/services/employee_service.dart';

class _Fake extends EmployeeAssetService {
  _Fake() : super(Dio());
  final issued = <String>[];
  final details = <Map<String, dynamic>>[];
  final returned = <String>[];
  String? returnCondition;
  List<String>? returnedAccessories;

  @override
  Future<String> issue({
    required String employeeId,
    required String item,
    String category = 'other',
    String serialNo = '',
    DateTime? issuedOn,
    String condition = '',
    String notes = '',
    Map<String, dynamic> details = const {},
  }) async {
    issued.add('$employeeId|$item|$category|$serialNo');
    this.details.add(details);
    return 'new${issued.length}';
  }

  @override
  Future<void> markReturned(String id,
      {DateTime? returnedOn, String returnCondition = '', String notes = '', List<String>? returnedAccessories}) async {
    returned.add(id);
    this.returnCondition = returnCondition;
    this.returnedAccessories = returnedAccessories;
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
    await tester.enterText(find.widgetWithText(TextField, 'Item name (optional)').first, 'HP Laptop');
    await tester.tap(find.text('Add another item'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Item name (optional)').last, 'Dell laptop');
    await tester.enterText(find.widgetWithText(TextField, 'Serial no. / Device ID').last, 'SN-42');
    await tester.pumpAndSettle();
    expect(find.text('Issue 2 items'), findsOneWidget);
    await tester.tap(find.text('Issue 2 items'));
    await tester.pumpAndSettle();
    expect(fake.issued, ['e1|HP Laptop|laptop|', 'e1|Dell laptop|laptop|SN-42']);
    expect(tester.takeException(), isNull);
  });

  // ── Category fields (2026-12-14) ──────────────────────────────────────
  Future<_Fake> openIssue(WidgetTester tester) async {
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
    return fake;
  }

  Future<void> pickCategory(WidgetTester tester, int row, String label) async {
    await tester.tap(find.widgetWithText(DropdownButtonFormField<String>, 'Laptop').at(row));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  testWidgets('laptop shows charger + accessories; phone shows IMEI; SIM shows number/operator', (tester) async {
    await openIssue(tester);
    expect(find.widgetWithText(TextField, 'Charger model'), findsOneWidget);
    expect(find.text('Accessories given with it'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'IMEI 1'), findsNothing);
    await pickCategory(tester, 0, 'Phone');
    expect(find.widgetWithText(TextField, 'IMEI 1'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'IMEI 2 (dual SIM)'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Charger model'), findsNothing);
    expect(find.widgetWithText(FilterChip, 'Earphones'), findsOneWidget);
    await tester.tap(find.widgetWithText(DropdownButtonFormField<String>, 'Phone'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SIM').last);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Mobile number *'), findsOneWidget);
    expect(find.text('In phone'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'IMEI'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'IMEI 2 (if two)'), findsOneWidget);
    expect(find.text('Accessories given with it'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone + its SIM in one go: names auto-built, SIM linked to the new phone', (tester) async {
    final fake = await openIssue(tester);
    // Row 1 → SIM, row 2 → phone (SIM listed first on purpose: phone must be saved first).
    await pickCategory(tester, 0, 'SIM');
    await tester.enterText(find.widgetWithText(TextField, 'Mobile number *'), '90724 24282');
    await tester.tap(find.widgetWithText(DropdownButtonFormField<String>, 'Operator'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('VI').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'IMEI'), '8628 8805 2552 911');
    await tester.tap(find.text('Add another item'));
    await tester.pumpAndSettle();
    await pickCategory(tester, 0, 'Phone'); // the only Laptop dropdown left is row 2
    await tester.enterText(find.widgetWithText(TextField, 'Brand'), 'Oppo');
    await tester.enterText(find.widgetWithText(TextField, 'Model'), 'Reno 6');
    await tester.enterText(find.widgetWithText(TextField, 'IMEI 1'), '862888052552911');
    await tester.tap(find.widgetWithText(FilterChip, 'Charger'));
    await tester.pumpAndSettle();
    // Link the SIM to "Item 2: Oppo Reno 6".
    await tester.tap(find.widgetWithText(DropdownButtonFormField<String>, 'In phone'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Item 2: Oppo Reno 6').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Issue 2 items'));
    await tester.pumpAndSettle();
    expect(fake.issued, ['e1|Oppo Reno 6|phone|', 'e1|SIM · VI · 9072424282|sim|']);
    expect(fake.details[0]['imei1'], '862888052552911');
    expect(fake.details[0]['accessories'], ['Charger']);
    expect(fake.details[0]['simNumber'], '');
    expect(fake.details[1]['simOperator'], 'VI');
    expect(fake.details[1]['imei1'], '8628 8805 2552 911'); // backend strips the spaces
    expect(fake.details[1]['linkedAssetId'], 'new1');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a bad IMEI is caught before anything is sent', (tester) async {
    final fake = await openIssue(tester);
    await pickCategory(tester, 0, 'Phone');
    await tester.enterText(find.widgetWithText(TextField, 'Brand'), 'Vivo');
    await tester.enterText(find.widgetWithText(TextField, 'IMEI 1'), '12345');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Issue item'));
    await tester.pumpAndSettle();
    expect(find.text('Item 1: IMEI 1 should be 15 digits'), findsOneWidget);
    expect(fake.issued, isEmpty);
  });

  testWidgets('tile shows IMEI, accessories and what was not returned', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final a = EmployeeAsset.fromJson({
      '_id': 'p1', 'employeeId': 'e1', 'item': 'Vivo V25 Pro', 'category': 'phone', 'status': 'returned',
      'brand': 'Vivo', 'model': 'V25 Pro', 'imei1': '868519061239091',
      'accessories': ['Charger', 'Cover'], 'missingAccessories': ['Cover'],
    });
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(theme: AppTheme.lightTheme, home: Scaffold(body: EmployeeAssetTile(asset: a))),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('IMEI 868519061239091'), findsOneWidget);
    expect(find.textContaining('V25 Pro  ·'), findsNothing); // model already in the item name
    expect(find.text('With: Charger, Cover'), findsOneWidget);
    expect(find.text('Not returned: Cover'), findsOneWidget);
  });

  testWidgets('Mark returned: untick a missing accessory → only the rest are sent', (tester) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final fake = _Fake();
    final a = EmployeeAsset.fromJson({
      '_id': 'l1', 'employeeId': 'e1', 'item': 'HP laptop', 'category': 'laptop', 'status': 'issued',
      'accessories': ['Charger', 'Mouse'],
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [employeeAssetServiceProvider.overrideWithValue(fake)],
      child: MaterialApp(theme: AppTheme.lightTheme, home: Scaffold(body: EmployeeAssetTile(asset: a))),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark returned'));
    await tester.pumpAndSettle();
    expect(find.text('Accessories returned — untick anything missing'), findsOneWidget);
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Mouse'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Mark returned'));
    await tester.pumpAndSettle();
    expect(fake.returned, ['l1']);
    expect(fake.returnedAccessories, ['Charger']);
    expect(find.text('Marked returned · missing: Mouse'), findsOneWidget);
  });
}
