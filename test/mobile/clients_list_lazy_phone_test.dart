// Phase 4 performance pass: on phones the Clients page's clients (20 a page, up to 100) were rows of one card laid out in
// full — every card built on load and on each page. The results card is now a sliver of the page, so only the cards on
// screen are built; it looks the same (screens compared at 360 px: identical; at 1.3× under 25 anti-aliased pixels).
// Tablets and desktop: unchanged ("clients directory" golden).
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_overflow/fixtures.dart';
import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

const _clients = 60;

// a full page of clients (60 of the fixture's ~430-byte rows: under the 50 KB a widget test's dio decodes in time)
final Map<String, dynamic> _page = () {
  final base = (fakeApi(RequestOptions(path: '/customers', queryParameters: {'page': 1})) as Map).cast<String, dynamic>();
  final six = (base['items'] as List).cast<Map<String, dynamic>>();
  return {
    ...base,
    'items': [for (var i = 0; i < _clients; i++) {...six[i % six.length], '_id': 'cu$i'}],
    'limit': 100,
    'totalItems': _clients,
  };
}();

Object? _api(RequestOptions r) =>
    r.path == '/customers' && r.queryParameters.containsKey('page') ? _page : fakeApi(r);

void main() {
  setUpAll(loadRealFonts);

  test('the page fits one test response (under 50 KB)', () => expect(jsonEncode(_page).length, lessThan(50000)));

  for (final config in const [phone360, phone360Large]) {
    testWidgets('${config.label}: a page of $_clients clients builds the cards on screen, the rest as they scroll in',
        (t) async {
      late int builtAtTop, builtAtEnd;
      late bool pagerAtEnd;
      final screen = phoneScreens().firstWhere((s) => s.name == 'clients list');
      final run = await pumpPhoneScreen(
        t,
        PhoneScreen(
          name: screen.name,
          file: screen.file,
          route: screen.route,
          build: screen.build,
          location: screen.location,
          session: screen.session,
          api: _api,
          overrides: screen.overrides,
          shellAppBar: screen.shellAppBar,
          title: screen.title,
        ),
        config,
        inspect: (t) async {
          final calls = find.byTooltip('Call');
          builtAtTop = calls.evaluate().length;
          final list = t.state<ScrollableState>(
            find.descendant(of: find.byType(RefreshIndicator).first, matching: find.byType(Scrollable)).first,
          );
          for (var i = 0; i < 400 && list.position.pixels < list.position.maxScrollExtent; i++) {
            list.position.jumpTo((list.position.pixels + 600).clamp(0, list.position.maxScrollExtent));
            await t.pump();
          }
          builtAtEnd = calls.evaluate().length;
          pagerAtEnd = find.textContaining('per page').evaluate().isNotEmpty;
        },
      );
      expect(run.summaries, isEmpty);
      expect(builtAtTop, inInclusiveRange(1, 10), reason: 'only the cards near the screen are built');
      expect(builtAtEnd, inInclusiveRange(1, 10), reason: 'at the end, only the last cards');
      expect(pagerAtEnd, isTrue, reason: 'the pager still ends the card');
    });
  }
}
