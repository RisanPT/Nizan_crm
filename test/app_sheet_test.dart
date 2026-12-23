// showAppSheet (lib/core/widgets/app_sheet.dart): on a phone a sheet opens over the whole app and above the keyboard; on tablets
// and desktop it is exactly showModalBottomSheet with the same arguments.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nizan_crm/core/widgets/app_sheet.dart';

typedef _Opener =
    Future<void> Function(BuildContext context, WidgetBuilder builder);

Future<void> _openAppSheet(BuildContext c, WidgetBuilder b) =>
    showAppSheet<void>(context: c, builder: b);
Future<void> _openPlain(BuildContext c, WidgetBuilder b) =>
    showModalBottomSheet<void>(context: c, builder: b);

Widget _form(BuildContext _) => const Padding(
  padding: EdgeInsets.all(16),
  child: Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text('Sheet title'),
      TextField(key: Key('sheetField')),
    ],
  ),
);

/// The app's shape: a shell (app bar, bottom tabs) whose pages live in a nested navigator.
Future<void> _pumpShell(
  WidgetTester t,
  Size size,
  _Opener open, {
  WidgetBuilder builder = _form,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final router = GoRouter(
    routes: [
      ShellRoute(
        builder: (_, _, child) => Scaffold(
          appBar: AppBar(title: const Text('Shell')),
          body: child,
          bottomNavigationBar: NavigationBar(
            key: const Key('tabs'),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
              NavigationDestination(icon: Icon(Icons.list), label: 'List'),
            ],
          ),
        ),
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => Builder(
              builder: (context) => Center(
                child: TextButton(
                  key: const Key('open'),
                  onPressed: () => open(context, builder),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await t.pumpWidget(MaterialApp.router(routerConfig: router));
  await t.tap(find.byKey(const Key('open')));
  await t.pumpAndSettle();
}

Rect _sheet(WidgetTester t) => t.getRect(find.byType(BottomSheet));

void main() {
  group('on a phone (360×800)', () {
    const phone = Size(360, 800);

    testWidgets(
      'the sheet opens over the whole app: down to the screen edge over the bottom tabs, the barrier over the app bar',
      (t) async {
        await _pumpShell(t, phone, _openAppSheet);
        expect(_sheet(t).bottom, phone.height);
        // a tap on the app bar lands on the dimmed barrier and closes the sheet
        await t.tapAt(const Offset(300, 28));
        await t.pumpAndSettle();
        expect(find.byType(BottomSheet), findsNothing);
      },
    );

    testWidgets('before: showModalBottomSheet stopped above the bottom tabs', (
      t,
    ) async {
      await _pumpShell(t, phone, _openPlain);
      expect(
        _sheet(t).bottom,
        lessThan(t.getRect(find.byKey(const Key('tabs'))).top + 1),
      );
    });

    testWidgets('the field stays above the keyboard', (t) async {
      await _pumpShell(t, phone, _openAppSheet);
      t.view.viewInsets = const FakeViewPadding(bottom: 300);
      await t.pumpAndSettle();
      expect(
        t.getRect(find.byKey(const Key('sheetField'))).bottom,
        lessThanOrEqualTo(phone.height - 300),
      );
    });

    testWidgets(
      'content that pads itself by the keyboard is not padded twice',
      (t) async {
        await _pumpShell(
          t,
          phone,
          _openAppSheet,
          builder: (c) => Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
            child: _form(c),
          ),
        );
        t.view.viewInsets = const FakeViewPadding(bottom: 300);
        await t.pumpAndSettle();
        final field = t.getRect(find.byKey(const Key('sheetField')));
        expect(field.bottom, lessThanOrEqualTo(phone.height - 300));
        expect(
          field.bottom,
          greaterThan(phone.height - 300 - 80),
          reason: 'just above the keyboard, not 300 px higher',
        );
      },
    );

    testWidgets('a tall sheet stops at 90% of the screen', (t) async {
      await _pumpShell(
        t,
        phone,
        _openAppSheet,
        builder: (_) => ListView(
          children: [
            for (var i = 0; i < 80; i++) ListTile(title: Text('row $i')),
          ],
        ),
      );
      expect(_sheet(t).height, closeTo(phone.height * 0.9, 0.5));
    });
  });

  for (final size in const [Size(600, 900), Size(1440, 900)]) {
    testWidgets(
      '${size.width.toInt()} wide: the same sheet as showModalBottomSheet',
      (t) async {
        await _pumpShell(t, size, _openPlain);
        final before = _sheet(t);
        await t.pumpWidget(const SizedBox());
        await _pumpShell(t, size, _openAppSheet);
        expect(_sheet(t), before);
      },
    );
  }
}
