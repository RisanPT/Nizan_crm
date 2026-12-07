// Orientation plan PDF bar (2026-12-02). Fake data only — no server.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/hr/lms/data/lms_models.dart';
import 'package:nizan_crm/features/hr/lms/presentation/widgets/orientation_pdf_bar.dart';
import 'package:nizan_crm/features/hr/lms/service/lms_service.dart';

OrientationPlan _plan({bool pdf = true}) => OrientationPlan.fromJson({
      '_id': 'p1',
      'roleTitle': 'Bridal Makeup Artist',
      'department': 'Bridal Styling',
      if (pdf) ...{
        'documentUrl': 'https://res.cloudinary.com/x/raw/upload/v1/team_n_crm/orientation/b.pdf',
        'documentName': 'Bridal Orientation.pdf',
        'documentSize': 2 * 1024 * 1024,
        'documentUploadedAt': '2026-12-02T10:00:00Z',
        'documentUploadedBy': 'Hana HR',
      },
    });

Future<void> _pump(WidgetTester tester, OrientationPlan plan, {required bool canEdit, bool compact = false}) async {
  tester.view.physicalSize = const Size(900, 600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [orientationPlansProvider.overrideWith((ref) async => [plan])],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: OrientationPdfBar(plan: plan, canEdit: canEdit, compact: compact))),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  test('model reads the PDF fields', () {
    final p = _plan();
    expect(p.hasPdf, isTrue);
    expect(p.documentName, 'Bridal Orientation.pdf');
    expect(_plan(pdf: false).hasPdf, isFalse);
    expect(LmsService.orientationPdfUrl('p1', 'a b'), endsWith('/lms/orientations/plans/p1/document?token=a+b'));
  });

  testWidgets('HR with a PDF: Open, Replace and Remove', (tester) async {
    await _pump(tester, _plan(), canEdit: true);
    expect(find.text('Bridal Orientation.pdf'), findsOneWidget);
    expect(find.textContaining('2.0 MB · uploaded 2 Dec 2026 · by Hana HR'), findsOneWidget);
    expect(find.text('Open PDF'), findsOneWidget);
    expect(find.text('Replace PDF'), findsOneWidget);
    expect(find.byTooltip('Remove PDF'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HR without a PDF: Upload only', (tester) async {
    await _pump(tester, _plan(pdf: false), canEdit: true);
    expect(find.text('Upload PDF'), findsOneWidget);
    expect(find.text('Open PDF'), findsNothing);
    expect(find.byTooltip('Remove PDF'), findsNothing);
  });

  testWidgets('staff (not HR): Open only, no upload or remove', (tester) async {
    await _pump(tester, _plan(), canEdit: false, compact: true);
    expect(find.text('Open PDF'), findsOneWidget);
    expect(find.text('Replace PDF'), findsNothing);
    expect(find.byTooltip('Remove PDF'), findsNothing);
  });

  testWidgets('staff, no PDF, compact: shows nothing', (tester) async {
    await _pump(tester, _plan(pdf: false), canEdit: false, compact: true);
    expect(find.text('No PDF yet'), findsNothing);
    expect(find.text('Upload PDF'), findsNothing);
  });
}
