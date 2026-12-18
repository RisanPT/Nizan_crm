// SideScrollHint (lib/core/widgets/side_scroll_hint.dart) and the dashboards' DashTable that uses it: on a phone a table wider
// than the screen says "Swipe for more →" until it is scrolled to its end; tablets and desktop show the plain sideways scroll.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/core/widgets/side_scroll_hint.dart';
import 'package:nizan_crm/features/dashboard/presentation/widgets/dashboard_widgets.dart';

Future<void> _pump(WidgetTester t, Size size, Widget child) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    ),
  );
  await t.pump();
}

final _hint = find.text(SideScrollHint.hintText);

Widget _wide(double width) => SideScrollHint(
  child: SizedBox(key: const Key('content'), width: width, height: 120),
);

DashTable _table() => DashTable(
  columns: const ['Artist', 'Works', 'Revenue', 'Advance', 'Balance', 'Rating'],
  rows: [
    for (var i = 0; i < 4; i++)
      [
        const Text('Sreelakshmi Unnikrishnan Nair'),
        const Text('12'),
        const Text('₹4,50,000'),
        const Text('₹67,500'),
        const Text('₹3,82,500'),
        const Text('4.8'),
      ],
  ],
  numericColumns: const {1, 2, 3, 4, 5},
);

void main() {
  group('on a phone (360)', () {
    const phone = Size(360, 800);

    testWidgets(
      'wider than the screen: the hint shows, and goes once scrolled to the end',
      (t) async {
        await _pump(t, phone, _wide(900));
        expect(_hint, findsOneWidget);
        await t.drag(
          find.byType(SingleChildScrollView),
          const Offset(-1000, 0),
        );
        await t.pumpAndSettle();
        expect(_hint, findsNothing);
        await t.drag(find.byType(SingleChildScrollView), const Offset(300, 0));
        await t.pumpAndSettle();
        expect(
          _hint,
          findsOneWidget,
          reason: 'scrolled back: there is more again',
        );
      },
    );

    testWidgets('fits the screen: no hint', (t) async {
      await _pump(t, phone, _wide(300));
      expect(_hint, findsNothing);
    });

    testWidgets("the dashboards' table shows the hint", (t) async {
      await _pump(t, phone, SingleChildScrollView(child: _table()));
      expect(_hint, findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });

  for (final size in const [Size(600, 900), Size(1440, 900)]) {
    testWidgets(
      '${size.width.toInt()} wide: the plain sideways scroll, no hint',
      (t) async {
        await _pump(t, size, _wide(3000));
        expect(_hint, findsNothing);
        expect(
          find.descendant(
            of: find.byType(SideScrollHint),
            matching: find.byType(Stack),
          ),
          findsNothing,
          reason: 'no fade over the edge',
        );
        expect(find.byType(SingleChildScrollView), findsOneWidget);
      },
    );
  }
}
