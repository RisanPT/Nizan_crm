// HR-editable offer letter (2026-12-23): layout rules, printing of edited
// sections, and the editor screen. OFFER_PDF_OUT saves the sample PDF.
import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/hr/letters/data/offer_letter_layout.dart';
import 'package:nizan_crm/features/hr/letters/presentation/widgets/offer_letter_editor.dart';
import 'package:nizan_crm/features/hr/letters/utils/nizan_hr_document_pdf.dart';
import 'package:nizan_crm/features/hr/recruitment/data/recruitment_models.dart';

String _d(List<Object> ops) => jsonEncode(ops);
int _pageCount(List<int> bytes) => RegExp(r'/Type\s*/Page\b(?!s)').allMatches(latin1.decode(bytes)).length;

Offer _offer({int probation = 2, double after = 0}) => Offer(
      id: 'o', candidateName: 'Asha Nair', designation: 'Makeup Artist', department: 'Artist', salary: 125000,
      probationMonths: probation, salaryAfterProbation: after, joiningDate: DateTime(2027, 1, 4), responsibilities: const ['Bridal makeup']);

class _Host {
  List<LetterSection>? saved;
  bool? result;
  Object? fail;
}

Future<_Host> _open(WidgetTester t, {Size size = const Size(1400, 1000), List<LetterSection> sections = const [], Future<List<Widget>> Function(Uint8List)? draw}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final h = _Host();
  await t.pumpWidget(ProviderScope(
    overrides: [offerLetterPagesProvider.overrideWithValue(draw ?? (b) async => [Text('PDF ${_pageCount(b)} pages')])],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      localizationsDelegates: const [FlutterQuillLocalizations.delegate],
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => h.result = await showOfferLetterEditor(context,
                title: 'Offer letter template', note: 'Used for every new offer.', sections: sections, offer: kSampleOffer,
                onSave: (s) async {
                  if (h.fail != null) throw h.fail!;
                  h.saved = s;
                },
                resetLabel: 'Use standard layout', onReset: () async => standardOfferLetterSections()),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  ));
  await t.tap(find.text('open'));
  await _settle(t);
  return h;
}

// The PDF is built with real async work.
Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 300));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
  }
  await t.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sections survive saving and loading', () {
    final a = standardOfferLetterSections();
    final b = LetterSection.listFrom(jsonDecode(jsonEncode([for (final s in a) s.toJson()])));
    expect(jsonEncode([for (final s in b) s.toJson()]), jsonEncode([for (final s in a) s.toJson()]));
    expect(letterProblems(a), isEmpty);
  });

  test('details are filled; capitals print capitals; unknown stays', () {
    final v = letterDetailValues(_offer(), DateTime(2026, 12, 23));
    expect(fillLetterDetails('{{NAME}} / {{name}} / {{ joining_date }} / {{salary}} / {{x}}', v), 'ASHA NAIR / Asha Nair / 04/01/2027 / 1,25,000 / {{x}}');
  });

  test('probation lines go when there is no probation', () {
    final none = letterDetailValues(_offer(probation: 0), DateTime(2026));
    final two = letterDetailValues(_offer(), DateTime(2026));
    final lines = letterLines(_d([{'insert': 'Probation Period: x\nServe {{probation}}\nThen {{salary_after_probation}}\nOther\n'}]));
    expect([for (final l in lines) skipLetterLine(l, none)], [true, true, true, false]);
    expect([for (final l in lines) skipLetterLine(l, two)], [false, false, true, false]);
  });

  test('warnings: unknown detail, split detail, unprintable letters, missing parts', () {
    final p = letterProblems([
      LetterSection(id: 'a', body: _d([{'insert': 'Hi {{nmae}} മലയാളം {{na'}, {'insert': 'me}}', 'attributes': {'bold': true}}, {'insert': '\n'}])),
    ]);
    expect(p.length, 4);
    expect(p.first, contains('{{nmae}}'));
    expect(letterPdfText('₹5 – “ok” മ'), 'Rs. 5 - "ok" ?');
  });

  test('edited letter prints: page break, numbered list, sizes, a paragraph longer than a page', () async {
    final sections = [
      LetterSection(id: '1', title: 'Welcome {{name}}', body: _d([
        {'insert': 'Centred big'}, {'insert': '\n', 'attributes': {'align': 'center', 'header': 1}},
        {'insert': 'Right side'}, {'insert': '\n', 'attributes': {'align': 'right'}},
        {'insert': 'First'}, {'insert': '\n', 'attributes': {'list': 'ordered'}},
        {'insert': 'Second'}, {'insert': '\n', 'attributes': {'list': 'ordered'}},
        {'insert': 'Inner'}, {'insert': '\n', 'attributes': {'list': 'bullet', 'indent': 1}},
        {'insert': 'Italic ', 'attributes': {'italic': true}}, {'insert': 'huge', 'attributes': {'size': 'huge', 'underline': true}}, {'insert': '\n'},
      ])),
      LetterSection(id: '2', title: 'Long', pageBreakBefore: true, body: _d([{'insert': '${'This is a long paragraph of terms. ' * 180}\n'}])),
      const LetterSection(id: '3', kind: LetterSectionKind.salary, title: 'Pay', spaceBefore: 300),
    ];
    final bytes = await generateOfferLetterPdf(offer: _offer(), sections: sections, issueDate: DateTime(2026, 12, 23));
    final dir = Platform.environment['OFFER_PDF_OUT'];
    if (dir != null && dir.isNotEmpty) await File('$dir/offer_custom.pdf').writeAsBytes(bytes);
    expect(_pageCount(bytes), greaterThanOrEqualTo(3));
  });

  testWidgets('space, new page and removing a section reach the save', (t) async {
    final h = await _open(t);
    expect(find.textContaining('PDF '), findsOneWidget);
    expect(find.text('NEW PAGE'), findsWidgets);
    final save = find.widgetWithText(FilledButton, 'Save');
    expect(t.widget<FilledButton>(save).onPressed, isNull); // nothing changed yet

    await t.tap(find.byTooltip('More space').at(1));
    await t.pump();
    await t.tap(find.text('Start on new page').first); // section 2
    await t.pump();
    await t.tap(find.byTooltip('More').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Remove section'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Remove'));
    await t.pumpAndSettle();
    await t.tap(save);
    await _settle(t);
    expect(h.result, isTrue);
    expect(h.saved!.first.id, 'intro');
    expect(h.saved!.first.spaceBefore, 33);
    expect(h.saved!.first.pageBreakBefore, isTrue);
  });

  testWidgets('quick clicks all count, and an edit made while drawing is drawn after', (t) async {
    final gate = Completer<void>();
    var draws = 0;
    final h = await _open(t, draw: (b) async {
      draws++;
      if (draws == 2) await gate.future; // the second drawing is slow
      return [Text('drawing $draws')];
    });
    final plus = find.byTooltip('More space').at(1);
    for (var i = 0; i < 3; i++) {
      await t.tap(plus); // no frame in between
    }
    await _settle(t);
    expect(draws, 2);
    await t.tap(plus);
    await _settle(t);
    expect(find.text('drawing 1'), findsOneWidget); // old pages stay meanwhile
    gate.complete();
    await _settle(t);
    expect(find.text('drawing 3'), findsOneWidget);
    await t.tap(find.widgetWithText(FilledButton, 'Save'));
    await _settle(t);
    expect(h.saved![1].spaceBefore, 48);
  });

  testWidgets('dragging the handle moves a section', (t) async {
    final h = await _open(t);
    final from = t.getCenter(find.byIcon(Icons.drag_indicator).at(0));
    final to = t.getCenter(find.byIcon(Icons.drag_indicator).at(2));
    final g = await t.startGesture(from);
    await t.pump(const Duration(milliseconds: 100));
    for (var i = 1; i <= 10; i++) {
      await g.moveTo(Offset(from.dx, from.dy + (to.dy - from.dy + 30) * i / 10));
      await t.pump(const Duration(milliseconds: 50));
    }
    await g.up();
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Save'));
    await _settle(t);
    expect(h.saved!.map((s) => s.id).take(3), ['intro', 'responsibilities', 'title']);
  });

  testWidgets('typing in a section and inserting a detail', (t) async {
    final h = await _open(t, sections: [LetterSection(id: 'a', title: 'Terms', body: _d([{'insert': 'Hello\n'}]))]);
    await t.tap(find.byTooltip('Edit section'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, 'New terms');
    await t.tap(find.text('Insert detail'));
    await t.pumpAndSettle();
    await t.tap(find.text('Joining date').last);
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Save'));
    await _settle(t);
    expect(h.saved!.single.title, 'New terms');
    expect(letterLines(h.saved!.single.body).first.text, '{{joining_date}}Hello');
  });

  testWidgets('a failed save keeps the editor and the changes; closing asks first', (t) async {
    final h = await _open(t)..fail = Exception('offline');
    await t.tap(find.byTooltip('More space').first);
    await t.pump();
    await t.tap(find.widgetWithText(FilledButton, 'Save'));
    await _settle(t);
    expect(h.result, isNull);
    await t.tap(find.descendant(of: find.byType(AppBar), matching: find.byTooltip('Close')));
    await t.pumpAndSettle();
    expect(find.text('Close without saving?'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(find.text('5'), findsOneWidget); // the space is still there
  });

  testWidgets('phone: edit and preview without overflow, signatures editable', (t) async {
    await _open(t, size: const Size(390, 800), sections: standardOfferLetterSections().where((s) => s.kind == LetterSectionKind.signatures).toList());
    await t.tap(find.byTooltip('Edit section'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Remove line').at(1)); // the CEO line
    await t.pumpAndSettle();
    expect(find.text('CEO'), findsNothing);
    expect(find.text('FEENIYA NIZAN'), findsOneWidget);
    await t.tap(find.text('Preview'));
    await _settle(t);
    expect(find.textContaining('PDF '), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
