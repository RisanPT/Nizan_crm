// Lead Ads → "Facebook Pages": whether each Page's leads reach the CRM, and connecting them with one press (backend /api/meta/pages).
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/marketing/presentation/metaleads/meta_pages_card.dart';
import 'package:nizan_crm/features/marketing/services/meta_pages_service.dart';

class _FakePages extends MetaPagesService {
  _FakePages({this.connected = false, this.fail = false}) : super(Dio());
  bool connected;
  final bool fail;
  int connects = 0;
  MetaPagesState get _state => MetaPagesState.fromJson({
        'appName': 'Team N ERP',
        'pages': [
          {'id': '111', 'name': 'Team N Makeovers', 'connected': connected},
        ],
      });
  @override
  Future<MetaPagesState> pages() async => _state;
  @override
  Future<MetaPagesState> connect() async {
    connects += 1;
    if (fail) {
      return MetaPagesState.fromJson({
        'pages': [
          {'id': '111', 'name': 'Team N Makeovers', 'connected': false, 'problem': 'The token may not do this: give it pages_manage_metadata.'},
        ],
      });
    }
    connected = true;
    return MetaPagesState.fromJson({
      'pages': [
        {'id': '111', 'name': 'Team N Makeovers', 'connected': true, 'connectedNow': true},
      ],
    });
  }
}

Future<_FakePages> _pump(WidgetTester tester, {bool ready = true, bool canManage = true, bool connected = false, bool fail = false}) async {
  final fake = _FakePages(connected: connected, fail: fail);
  await tester.pumpWidget(ProviderScope(
    overrides: [metaPagesServiceProvider.overrideWithValue(fake)],
    child: MaterialApp(theme: AppTheme.lightTheme, home: Scaffold(body: SingleChildScrollView(child: MetaPagesCard(ready: ready, canManage: canManage)))),
  ));
  await tester.pumpAndSettle();
  return fake;
}

void main() {
  testWidgets('before the keys are on the server it says so, and asks Meta nothing', (tester) async {
    final fake = await _pump(tester, ready: false);
    expect(find.textContaining('Once the Meta keys are on the server'), findsOneWidget);
    expect(find.byKey(const Key('meta_page_111')), findsNothing);
    expect(fake.connects, 0);
  });

  testWidgets('a Page not connected: the Marketing Manager connects it with one press', (tester) async {
    final fake = await _pump(tester);
    expect(find.text('Team N Makeovers'), findsOneWidget);
    expect(find.text('Not connected'), findsOneWidget);
    await tester.tap(find.byKey(const Key('meta_pages_connect')));
    await tester.pumpAndSettle();
    expect(fake.connects, 1);
    expect(find.text('Leads connected'), findsOneWidget);
    expect(find.text('All connected'), findsOneWidget);
    expect(find.byKey(const Key('meta_pages_connect')), findsNothing, reason: 'nothing left to connect');
    expect(find.textContaining('now reach the CRM'), findsOneWidget);
  });

  testWidgets('Marketing staff see the state but not the button', (tester) async {
    await _pump(tester, canManage: false);
    expect(find.text('Not connected'), findsOneWidget);
    expect(find.byKey(const Key('meta_pages_connect')), findsNothing);
    expect(find.textContaining('Marketing Manager or an admin can connect'), findsOneWidget);
  });

  testWidgets('when Meta refuses, the reason shows under the Page', (tester) async {
    await _pump(tester, fail: true);
    await tester.tap(find.byKey(const Key('meta_pages_connect')));
    await tester.pumpAndSettle();
    expect(find.textContaining('pages_manage_metadata'), findsOneWidget);
    expect(find.text('Not connected'), findsOneWidget);
  });

  testWidgets('already connected: no button, all connected', (tester) async {
    await _pump(tester, connected: true);
    expect(find.text('Leads connected'), findsOneWidget);
    expect(find.byKey(const Key('meta_pages_connect')), findsNothing);
  });
}
