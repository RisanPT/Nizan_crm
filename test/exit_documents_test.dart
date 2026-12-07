// Exit documents panel (2026-12-03). Fake services — no server, no files.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/employee.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/hr/files/service/employee_document_service.dart';
import 'package:nizan_crm/features/hr/letters/service/letter_service.dart';
import 'package:nizan_crm/features/hr/letters/utils/nizan_hr_document_pdf.dart';
import 'package:nizan_crm/features/hr/offboarding/data/offboarding_models.dart';
import 'package:nizan_crm/features/hr/offboarding/presentation/widgets/exit_documents_panel.dart';
import 'package:nizan_crm/features/hr/offboarding/service/offboarding_service.dart';
import 'package:nizan_crm/services/employee_service.dart';

class _FakeOff extends OffboardingService {
  _FakeOff() : super(Dio());
  final marked = <String>[];
  @override
  Future<void> markDocumentIssued(String id, String key) async => marked.add(key);
}

class _FakeDocs extends EmployeeDocumentService {
  _FakeDocs() : super(Dio());
  final uploads = <String>[];
  @override
  Future<void> upload({
    required String employeeId,
    required String title,
    String category = 'other',
    String description = '',
    DateTime? expiresOn,
    List<int>? bytes,
    String? filePath,
    required String filename,
  }) async =>
      uploads.add('$category|$filename|${bytes?.length ?? 0}');
}

class _FakeEmp extends EmployeeService {
  _FakeEmp(this.base) : super(Dio());
  final double base;
  @override
  Future<Employee> getEmployeeById(String id) async => Employee.fromJson({
        '_id': id,
        'name': 'Sadik KTC',
        'role': 'Finance Manager',
        'department': 'Finance',
        'baseSalary': base,
        'allowances': 5000,
        'dateOfJoining': '2026-11-20',
      });
}

class _FakeLetters extends LetterService {
  _FakeLetters() : super(Dio());
  String? type;
  @override
  Future<void> generate({required String employeeId, String? templateId, String? body, String subject = '', String? type}) async =>
      this.type = type;
}

Offboarding _off({List<Map<String, dynamic>> issued = const []}) => Offboarding.fromJson({
      '_id': 'x1',
      'employeeId': {'_id': 'e1', 'name': 'Sadik KTC', 'department': 'Finance'},
      'lastWorkingDay': '2026-12-20T00:00:00Z',
      'status': 'in_progress',
      'issuedDocs': issued,
    });

OffboardingSettlement _settlement({bool withSlip = false}) => OffboardingSettlement.fromJson({
      'year': 2026, 'month': 12, 'daysInMonth': 31, 'daysWorked': 20,
      'baseSalary': 40000, 'allowances': 5000, 'proratedBase': 25806, 'proratedAllowances': 3226, 'amount': 29032,
      'lastWorkingDay': '2026-12-20', 'canCreateSlip': true,
      if (withSlip)
        'slip': {
          '_id': 's1', 'employeeId': 'e1', 'employeeName': 'Sadik KTC', 'month': 12, 'year': 2026,
          'baseSalary': 25806, 'allowances': 3226, 'netAmount': 29032, 'status': 'draft',
        },
    });

Future<(_FakeOff, _FakeDocs, _FakeLetters)> _pump(WidgetTester tester, Offboarding off,
    {bool withSlip = false, double base = 40000}) async {
  tester.view.physicalSize = const Size(900, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final o = _FakeOff(), d = _FakeDocs(), l = _FakeLetters();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      offboardingServiceProvider.overrideWithValue(o),
      employeeDocumentServiceProvider.overrideWithValue(d),
      employeeServiceProvider.overrideWithValue(_FakeEmp(base)),
      letterServiceProvider.overrideWithValue(l),
      offboardingSettlementProvider.overrideWith((ref, id) async => _settlement(withSlip: withSlip)),
    ],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(body: SingleChildScrollView(child: ExitDocumentsPanel(off: off, onExperience: () {}))),
    ),
  ));
  await tester.pumpAndSettle();
  return (o, d, l);
}

Finder _gen(String doc) => find.descendant(
      of: find.ancestor(of: find.text(doc), matching: find.byType(Row)).first,
      matching: find.byType(TextButton),
    );

void main() {
  testWidgets('lists the four documents; payslip waits for the final salary slip', (tester) async {
    await _pump(tester, _off());
    for (final d in kExitDocs.values) {
      expect(find.text(d), findsOneWidget);
    }
    expect(find.text('Create the final salary slip above first'), findsOneWidget);
    expect(tester.widget<TextButton>(_gen('Final payslip')).onPressed, isNull);
  });

  testWidgets('salary certificate: saved to documents, recorded in HR Letters, marked issued', (tester) async {
    final (o, d, l) = await tester.runAsync(() => _pump(tester, _off())) ?? (null, null, null);
    await tester.runAsync(() async {
      await tester.tap(_gen('Salary certificate'));
      for (var i = 0; i < 40 && o!.marked.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      }
    });
    expect(o!.marked, ['salary_certificate']);
    expect(d!.uploads.single, startsWith('certificate|Sadik_KTC_Salary_Certificate.pdf|'));
    expect(l!.type, 'salary_certificate');
  });

  testWidgets('no base salary → explains instead of issuing', (tester) async {
    final (o, _, _) = await _pump(tester, _off(), base: 0);
    await tester.tap(_gen('Salary certificate'));
    await tester.pumpAndSettle();
    expect(find.textContaining('has no base salary'), findsOneWidget);
    expect(o.marked, isEmpty);
  });

  testWidgets('issued documents show when and by whom', (tester) async {
    await _pump(tester, _off(issued: [
      {'key': 'settlement_statement', 'issuedAt': '2026-12-03T10:00:00Z', 'issuedByName': 'Hana'},
    ]));
    expect(find.textContaining('Issued 3 Dec 2026 by Hana'), findsOneWidget);
    expect(find.text('Issue again'), findsOneWidget);
  });

  test('settlement statement + salary certificate wording', () {
    final s = settlementStatementBody(
      employeeName: 'Sadik KTC', lastWorkingDay: DateTime(2026, 12, 20), daysWorked: 20, daysInMonth: 31,
      proratedBase: 25806, proratedAllowances: 3226, amount: 29032, paid: true,
    );
    expect(s, contains('20 of 31 days'));
    expect(s, contains('Net amount payable: ₹29,032'));
    expect(s, contains('Paid in full'));
    final c = salaryCertificateBody(employeeName: 'Sadik KTC', lastWorkingDay: DateTime(2026, 12, 20), monthlyGross: 45000);
    expect(c, contains('last drawn gross monthly salary was ₹45,000'));
  });
}
