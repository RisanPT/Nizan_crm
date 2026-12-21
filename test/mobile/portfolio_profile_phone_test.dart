// Phase 3 (Part B): on a phone the artist's Portfolio is an Instagram-style profile (lib/features/portfolio/presentation/mobile/).
// Her name in the top bar with search, ＋, the bell and a menu; her photo, the three numbers (Works · Posts · Rating), name, role,
// Instagram handle and buttons; her Highlights; a tab strip (her works · videos · To add · Reviews) that stays when the header
// scrolls away. Search opens today's view ("Explore"). Tablets and desktop keep today's layout (golden 'artist portfolio').
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/features/portfolio/presentation/portfolio_screen.dart';

import '../layout_overflow/fixtures.dart';
import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

PhoneScreen _screen({Map<String, dynamic> me = const {}}) {
  final base = phoneScreens().firstWhere((s) => s.name == 'artist portfolio');
  return PhoneScreen(
    name: base.name,
    file: base.file,
    route: base.route,
    session: base.session,
    shellAppBar: false,
    api: (RequestOptions r) => r.path == '/artist-portfolio/me'
        ? {...portfolioMe(), ...me}
        : fakeApi(r),
    build: (_) => const ArtistPortfolioScreen(),
  );
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.tap(f);
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _close(WidgetTester t) async {
  await t.tapAt(const Offset(180, 40));
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(loadRealFonts);
  setUp(() => WidgetController.hitTestWarningShouldBeFatal = true);
  tearDown(() => WidgetController.hitTestWarningShouldBeFatal = false);

  for (final config in const [phone360, phone360Large]) {
    testWidgets(
      '${config.label}: her profile — top bar, header, highlights, tabs that stay, the menus and Explore',
      (t) async {
        final run = await pumpPhoneScreen(
          t,
          _screen(),
          config,
          inspect: (t) async {
            // the top bar: her name; search, ＋, the bell, the menu
            expect(find.byKey(const Key('portfolio_top_name')), findsOneWidget);
            for (final k in [
              'portfolio_explore',
              'portfolio_submit',
              'portfolio_more',
            ]) {
              expect(find.byKey(Key(k)), findsOneWidget, reason: k);
            }
            expect(find.byTooltip('Notifications'), findsOneWidget);

            // the header: the three numbers, name, role, handle, buttons
            for (final s in ['142', '37', '4.8★', 'Works', 'Posts', 'Rating']) {
              expect(find.text(s), findsOneWidget, reason: s);
            }
            expect(find.byKey(const Key('portfolio_name')), findsOneWidget);
            expect(find.byKey(const Key('portfolio_role')), findsOneWidget);
            expect(
              find.text('@fathimathul.shifana.bridal.makeover'),
              findsOneWidget,
            );
            for (final k in [
              'portfolio_add_raw_edited',
              'portfolio_edit_profile',
              'portfolio_share',
            ]) {
              final r = t.getRect(find.byKey(Key(k)));
              expect(r.right, lessThanOrEqualTo(360), reason: '$k on screen');
              expect(r.height, greaterThanOrEqualTo(36), reason: k);
            }

            // the tab strip: four tabs of 44 px or more, in one row
            final tabs = [
              'portfolio_tab_works',
              'portfolio_tab_videos',
              'portfolio_tab_to_add',
              'portfolio_tab_reviews',
            ];
            final top = t.getRect(find.byKey(Key(tabs.first))).top;
            for (final k in tabs) {
              final r = t.getRect(find.byKey(Key(k)));
              expect(r.top, top, reason: '$k in the row');
              expect(r.height, greaterThanOrEqualTo(44), reason: k);
              expect(r.width, greaterThanOrEqualTo(44), reason: k);
            }

            // one scroll: the header goes, the tab strip stays under the top bar
            final barBottom = t.getRect(find.byType(AppBar).first).bottom;
            await t.drag(
              find.byKey(const Key('portfolio_phone_header')),
              const Offset(0, -700),
            );
            for (var i = 0; i < 8; i++) {
              await t.pump(const Duration(milliseconds: 100));
            }
            expect(
              t.getRect(find.byKey(Key(tabs.first))).top,
              closeTo(barBottom, 1),
            );
            expect(
              find.byKey(const Key('portfolio_name')).hitTestable(),
              findsNothing,
              reason: 'the header scrolled away',
            );
            await t.drag(find.byKey(Key(tabs.first)), const Offset(0, 700));
            for (var i = 0; i < 8; i++) {
              await t.pump(const Duration(milliseconds: 100));
            }

            // each tab shows its own part
            await _tap(t, find.byKey(const Key('portfolio_tab_to_add')));
            expect(
              find.byKey(const Key('portfolio_to_add_tab')),
              findsOneWidget,
            );
            await _tap(t, find.byKey(const Key('portfolio_tab_reviews')));
            expect(find.byKey(const Key('reviews_list')), findsOneWidget);
            await _tap(t, find.byKey(const Key('portfolio_tab_works')));

            // the menu: saved, filter, Autoplay, Instagram, the full menu
            await _tap(t, find.byKey(const Key('portfolio_more')));
            for (final k in [
              'portfolio_saved',
              'portfolio_filter',
              'portfolio_autoplay',
              'portfolio_more_instagram',
              'portfolio_full_menu',
            ]) {
              expect(find.byKey(Key(k)), findsOneWidget, reason: k);
            }
            await _close(t);

            // Edit profile: her photo and her Instagram handle
            await _tap(t, find.byKey(const Key('portfolio_edit_profile')));
            expect(
              find.byKey(const Key('portfolio_edit_photo')),
              findsOneWidget,
            );
            expect(
              find.byKey(const Key('portfolio_edit_instagram')),
              findsOneWidget,
            );
            await _close(t);

            // search: today's view, with its search box and pills
            await _tap(t, find.byKey(const Key('portfolio_explore')));
            expect(
              find.byKey(const Key('portfolio_explore_page')),
              findsOneWidget,
            );
            expect(find.byKey(const Key('portfolio_search')), findsOneWidget);
            expect(
              find.byKey(const Key('portfolio_tab_others')),
              findsOneWidget,
            );
            await t.pageBack();
            for (var i = 0; i < 8; i++) {
              await t.pump(const Duration(milliseconds: 100));
            }
          },
        );
        expect(run.summaries, isEmpty, reason: 'no overflow or layout error');
      },
    );
  }

  testWidgets(
    'no Instagram handle: no Share button; no Dropbox: no ＋ and no Add work',
    (t) async {
      await pumpPhoneScreen(
        t,
        _screen(me: {'instagram': '', 'dropbox': false}),
        phone360,
        inspect: (t) {
          expect(find.byKey(const Key('portfolio_share')), findsNothing);
          expect(find.byKey(const Key('portfolio_submit')), findsNothing);
          expect(
            find.byKey(const Key('portfolio_add_raw_edited')),
            findsNothing,
          );
          expect(
            find.byKey(const Key('portfolio_edit_profile')),
            findsOneWidget,
          );
          expect(find.text('Add your Instagram handle'), findsOneWidget);
        },
      );
    },
  );

  // The shell's pull-to-refresh takes the pull through the one scroll (the tab's list overscrolls into it). What a pull
  // reloads is app_pull_to_refresh_test's: this harness does not register main.dart's provider observer.
  testWidgets('pulling her profile down shows the shell\'s refresh spinner', (
    t,
  ) async {
    await pumpPhoneScreen(
      t,
      _screen(),
      phone360,
      inspect: (t) async {
        expect(find.byType(RefreshProgressIndicator), findsNothing);
        final g = await t.startGesture(
          t.getCenter(find.byKey(const Key('portfolio_phone_header'))),
        );
        for (var i = 0; i < 12; i++) {
          await g.moveBy(const Offset(0, 20));
          await t.pump(const Duration(milliseconds: 16));
        }
        expect(find.byType(RefreshProgressIndicator), findsOneWidget);
        await g.up();
        for (var i = 0; i < 20; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
      },
    );
  });

  testWidgets('a tablet keeps today\'s layout', (t) async {
    await pumpPhoneScreen(
      t,
      _screen(),
      const PhoneConfig('700x1000', Size(700, 1000), 1),
      inspect: (t) {
        expect(find.byKey(const Key('portfolio_tab_all')), findsOneWidget);
        expect(find.byKey(const Key('portfolio_tab_videos')), findsNothing);
        expect(find.byKey(const Key('portfolio_phone_header')), findsNothing);
      },
    );
  });
}
