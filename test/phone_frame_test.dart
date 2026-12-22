// PhoneFrame (lib/core/widgets/phone_frame.dart): phone-only dialog margin and text size cap; tablets and desktop untouched.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/core/widgets/phone_frame.dart';

Future<void> _pump(
  WidgetTester t,
  Size size, {
  double textScale = 1.0,
  Widget? home,
  bool framed = true,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  await t.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      builder: framed ? (context, child) => PhoneFrame(child: child!) : null,
      home: home ?? const Scaffold(body: Text('page', key: Key('page'))),
    ),
  );
}

double _scaleOf(WidgetTester t) =>
    MediaQuery.textScalerOf(
      t.element(find.byKey(const Key('page'))),
    ).scale(10) /
    10;

Future<double> _dialogWidth(WidgetTester t) async {
  showDialog<void>(
    context: t.element(find.byKey(const Key('page'))),
    builder: (_) => const AlertDialog(
      title: Text('Title'),
      content: SizedBox(width: 460, child: Text('A fixed-width dialog body')),
    ),
  );
  await t.pumpAndSettle();
  // the dialog's card (the Dialog widget itself fills the screen around it)
  return t
      .getSize(
        find
            .descendant(
              of: find.byType(Dialog),
              matching: find.byType(Material),
            )
            .first,
      )
      .width;
}

void main() {
  group('on a phone (360 wide)', () {
    testWidgets('a dialog keeps a 16 px side margin (328 wide, not 280)', (
      t,
    ) async {
      await _pump(t, const Size(360, 800), framed: false);
      expect(
        await _dialogWidth(t),
        280,
        reason: 'without the frame: Material\'s 40 px margin',
      );
      await _pump(t, const Size(360, 800));
      expect(await _dialogWidth(t), 360 - 2 * PhoneFrame.dialogSideMargin);
    });

    testWidgets('the text size is capped at 1.3×', (t) async {
      await _pump(t, const Size(360, 800), textScale: 1.6);
      expect(_scaleOf(t), closeTo(PhoneFrame.maxTextScale, 1e-9));
    });

    testWidgets('narrower than 360: the cap shrinks with the width (text takes no more of the screen than at 360)',
        (t) async {
      await _pump(t, const Size(320, 640), textScale: 1.3);
      expect(_scaleOf(t), closeTo(1.3 * 320 / 360, 1e-9));
      await _pump(t, const Size(340, 700), textScale: 1.6);
      expect(_scaleOf(t), closeTo(1.3 * 340 / 360, 1e-9));
      await _pump(t, const Size(320, 640), textScale: 1.1);
      expect(_scaleOf(t), closeTo(1.1, 1e-9), reason: 'under the cap: kept');
      await _pump(t, const Size(240, 480), textScale: 1.3);
      expect(_scaleOf(t), closeTo(1.0, 1e-9), reason: 'never below the normal size');
      await _pump(t, const Size(390, 844), textScale: 1.6);
      expect(_scaleOf(t), closeTo(1.3, 1e-9), reason: 'wider phones: 1.3×');
    });

    testWidgets('a smaller or normal text size is kept', (t) async {
      await _pump(t, const Size(360, 800), textScale: 0.9);
      expect(_scaleOf(t), closeTo(0.9, 1e-9));
      await _pump(t, const Size(360, 800), textScale: 1.2);
      expect(_scaleOf(t), closeTo(1.2, 1e-9));
    });
  });

  group('tablet and desktop: unchanged', () {
    for (final size in const [
      Size(600, 900),
      Size(1024, 768),
      Size(1440, 900),
    ]) {
      testWidgets(
        '${size.width.toInt()} wide: the app theme as it is, the text size not capped, dialogs as before',
        (t) async {
          await _pump(t, size, textScale: 1.6);
          final page = t.element(find.byKey(const Key('page')));
          expect(
            Theme.of(page).dialogTheme.insetPadding,
            AppTheme.lightTheme.dialogTheme.insetPadding,
          );
          expect(Theme.of(page), Theme.of(t.element(find.byType(PhoneFrame))));
          expect(_scaleOf(t), closeTo(1.6, 1e-9));
          final framed = await _dialogWidth(t);
          await _pump(t, size, textScale: 1.6, framed: false);
          expect(
            framed,
            await _dialogWidth(t),
            reason: 'the same dialog as without the frame',
          );
        },
      );
    }
  });

  testWidgets('crossing 600 px keeps the page (its state is not lost)', (
    t,
  ) async {
    await _pump(
      t,
      const Size(700, 800),
      home: const Scaffold(body: _Counter()),
    );
    await t.tap(find.byKey(const Key('page')));
    await t.pump();
    expect(find.text('1'), findsOneWidget);
    t.view.physicalSize = const Size(360, 800);
    await t.pump();
    expect(find.text('1'), findsOneWidget);
    t.view.physicalSize = const Size(900, 800);
    await t.pump();
    expect(find.text('1'), findsOneWidget);
  });
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  var _n = 0;

  @override
  Widget build(BuildContext context) => TextButton(
    key: const Key('page'),
    onPressed: () => setState(() => _n++),
    child: Text('$_n'),
  );
}
