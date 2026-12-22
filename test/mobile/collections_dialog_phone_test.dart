// Audit row 53: the fixed-width Accounts dialogs (380–460 px) were squeezed to 280 px on a 360 px phone by Material's
// 40 px dialog margin. PhoneFrame (main.dart's MaterialApp.builder, commit 40a5188) gives every phone dialog a 16 px
// margin. Checked here on real ones: Collections → Reports (430 px) and Artist Finance → Report (400 px), at 360 px,
// 1.0× and 1.3× text. Both had an Artist dropdown as wide as its longest name, which ran past the dialog (67 px on
// Collections); on phones it now takes the box's width and a long name ends in "…".
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/widgets/phone_frame.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/accounts_collections_screen.dart';
import 'package:nizan_crm/presentation/screens/artist_finance_screen.dart';

import '../layout_overflow/fixtures.dart' show fakeApi;
import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart' show session;

PhoneScreen _screen({required bool framed}) => PhoneScreen(
  name: 'accounts collections',
  file: 'lib/features/accounts/presentation/screens/accounts_collections_screen.dart',
  route: '/accounts/artist-collections',
  session: session('accounts'),
  api: fakeApi,
  // the app puts PhoneFrame above every route (MaterialApp.builder); the harness doesn't, so it is added here
  build: (_) => framed ? const PhoneFrame(child: AccountsCollectionsScreen()) : const AccountsCollectionsScreen(),
);

Future<double> _reportsDialogWidth(WidgetTester t) async {
  final button = find.widgetWithText(OutlinedButton, 'Reports');
  final list = t.state<ScrollableState>(
    find.descendant(of: find.byType(AccountsCollectionsScreen), matching: find.byType(Scrollable)).first,
  );
  for (var i = 0; i < 30 && button.evaluate().isEmpty; i++) {
    list.position.jumpTo((list.position.pixels + 300).clamp(0, list.position.maxScrollExtent));
    await t.pump(const Duration(milliseconds: 50));
  }
  await t.ensureVisible(button.first);
  await t.pump();
  await t.tap(button.first);
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  return t.getSize(find.descendant(of: find.byType(Dialog), matching: find.byType(Material)).first).width;
}

void main() {
  setUpAll(loadRealFonts);

  testWidgets('without the frame the dialog is squeezed to 280 px (what row 53 saw)', (t) async {
    late double width;
    await pumpPhoneScreen(t, _screen(framed: false), phone360, inspect: (t) async => width = await _reportsDialogWidth(t));
    expect(width, 280);
  });

  for (final config in const [phone360, phone360Large]) {
    testWidgets('${config.label}: in the app the Reports dialog is 328 px wide and nothing overflows', (t) async {
      late double width;
      final run = await pumpPhoneScreen(
        t,
        _screen(framed: true),
        config,
        inspect: (t) async => width = await _reportsDialogWidth(t),
      );
      expect(run.summaries, isEmpty);
      expect(width, 360 - 2 * PhoneFrame.dialogSideMargin);
    });
  }

  for (final config in const [phone360, phone360Large]) {
    testWidgets('${config.label}: Artist Finance → Report (Accounts, with the artist list) — 328 px, nothing overflows', (t) async {
      late double width;
      final run = await pumpPhoneScreen(
        t,
        PhoneScreen(
          name: 'artist finance',
          file: 'lib/presentation/screens/artist_finance_screen.dart',
          route: '/finance',
          session: session('accounts'),
          api: fakeApi,
          build: (_) => const PhoneFrame(child: ArtistFinanceScreen()),
        ),
        config,
        inspect: (t) async {
          await t.tap(find.byKey(const Key('reportButton')));
          for (var i = 0; i < 6; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
          expect(find.text('Select Artist / Staff'), findsOneWidget);
          width = t.getSize(find.descendant(of: find.byType(Dialog), matching: find.byType(Material)).first).width;
        },
      );
      expect(run.summaries, isEmpty);
      expect(width, 360 - 2 * PhoneFrame.dialogSideMargin);
    });
  }
}
