// Responsibilities editor in Generate Offer (2026-12-16).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/features/hr/recruitment/presentation/widgets/offer_responsibilities_editor.dart';

TextEditingValue _type(String before, String inserted) {
  const f = ResponsibilityBulletFormatter();
  final old = TextEditingValue(text: before, selection: TextSelection.collapsed(offset: before.length));
  final next = before + inserted;
  return f.formatEditUpdate(old, TextEditingValue(text: next, selection: TextSelection.collapsed(offset: next.length)));
}

Future<void> _pump(WidgetTester tester, TextEditingController c, {double width = 540}) async {
  tester.view.physicalSize = Size(width, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: OfferResponsibilitiesEditor(controller: c, footer: const Text('From the JD')),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  test('Enter after a point starts the next point', () {
    final v = _type('Campaign\n- Plan ads', '\n');
    expect(v.text, 'Campaign\n- Plan ads\n- ');
    expect(v.selection.baseOffset, v.text.length);
  });

  test('Enter on an empty point ends the list', () {
    final v = _type('Campaign\n- Plan ads\n- ', '\n');
    expect(v.text, 'Campaign\n- Plan ads\n');
  });

  test('Enter after a heading is a plain new line', () {
    expect(_type('Campaign Management', '\n').text, 'Campaign Management\n');
  });

  test('+ Point / + Heading add a line after the current one', () {
    final c = TextEditingController(text: 'Campaign');
    c.selection = const TextSelection.collapsed(offset: 3); // middle of the word
    insertResponsibilityLine(c, point: true);
    expect(c.text, 'Campaign\n- ');
    insertResponsibilityLine(c, point: false);
    expect(c.text, 'Campaign\n- \nNew heading');
    expect(c.selection.textInside(c.text), 'New heading'); // selected, ready to type over
  });

  test('count label', () {
    expect(responsibilityCountLabel(''), 'Empty');
    expect(responsibilityCountLabel('A\n- x\n- y\nB\n- z'), '2 headings · 3 points');
  });

  testWidgets('preview shows numbered headings with points; empty warns', (tester) async {
    final c = TextEditingController(text: 'Campaign Management\n- Plan ads\n- Manage budgets\nContent Creation\n- Reels');
    await _pump(tester, c);
    expect(find.text('2 headings · 3 points'), findsOneWidget);
    await tester.tap(find.text('Preview'));
    await tester.pumpAndSettle();
    expect(find.text('1.Campaign Management'), findsOneWidget);
    expect(find.text('2.Content Creation'), findsOneWidget);
    expect(find.text('Manage budgets'), findsOneWidget);
    c.clear();
    await tester.pumpAndSettle();
    expect(find.textContaining('general list of duties'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('+ Point button switches back to Edit and adds a point', (tester) async {
    final c = TextEditingController(text: 'Campaign Management');
    await _pump(tester, c);
    await tester.tap(find.text('Preview'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ Point'));
    await tester.pumpAndSettle();
    expect(c.text, 'Campaign Management\n- ');
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('Expand opens the large editor with the preview; edits are kept', (tester) async {
    final c = TextEditingController(text: 'Campaign Management\n- Plan ads');
    await _pump(tester, c, width: 1300);
    await tester.tap(find.text('Expand'));
    await tester.pumpAndSettle();
    expect(find.text('1.Campaign Management'), findsOneWidget); // live preview beside the box
    await tester.tap(find.text('+ Heading').last);
    await tester.pumpAndSettle();
    expect(find.text('2.New heading'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(c.text, 'Campaign Management\n- Plan ads\nNew heading');
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits a phone width without overflow', (tester) async {
    await _pump(tester, TextEditingController(text: 'A\n- b'), width: 360);
    expect(tester.takeException(), isNull);
  });
}
