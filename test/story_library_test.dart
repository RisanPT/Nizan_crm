// The Creative Director's STORIES TAB of the Artist Gallery (lib/features/portfolio/presentation/story_library.dart): every story the
// artists posted, kept after its 24 hours; filters; details with its Dropbox file; take down (one still up) / delete (one past it).
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/portfolio/data/story_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/story_library.dart';
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';
import 'package:nizan_crm/features/portfolio/services/story_service.dart';

final _now = DateTime.now();

Map<String, dynamic> _story(
  String id, {
  required String who,
  required String name,
  String mediaType = 'photo',
  bool live = false,
  int hours = 80,
  bool inHighlight = false,
  int views = 0,
  String caption = '',
}) => {
  'id': id,
  'kind': 'own',
  'mediaType': mediaType,
  'caption': caption,
  'at': _now.subtract(Duration(hours: hours)).toUtc().toIso8601String(),
  'expiresAt': _now.subtract(Duration(hours: hours - 24)).toUtc().toIso8601String(),
  'live': live,
  'url': '', // no picture: a test's network pictures never arrive
  'poster': '',
  'seen': true,
  'mine': false,
  'employeeId': who,
  'name': name,
  'photo': '',
  'views': views,
  'inHighlight': inHighlight,
  'dropboxPath': '/Team N Works/Stories/2026-12/Story $id $name.${mediaType == 'video' ? 'mp4' : 'jpg'}',
};

class _Lib extends StoryService {
  _Lib({this.me = 'cd'}) : super(Dio(), PortfolioService(Dio()));
  final String me;
  final asked = <StoryLibraryQuery>[];
  final calls = <String>[];
  bool fail = false;
  List<Map<String, dynamic>> stories = [
    _story('now1', who: 'e1', name: 'Nihala P T', live: true, hours: 2, caption: 'Bridal trial', views: 4),
    _story('old1', who: 'e1', name: 'Nihala P T', mediaType: 'video', inHighlight: true, views: 12, caption: 'Saree draping'),
    _story('old2', who: 'e3', name: 'Fida Rahman', hours: 400),
  ];

  @override
  Future<StoriesFeed> feed() async => throw Exception('not here');

  @override
  Future<StoryLibrary> library(StoryLibraryQuery q) async {
    asked.add(q);
    if (fail) throw Exception('offline');
    final shown = [
      for (final s in stories)
        if ((q.artist.isEmpty || s['employeeId'] == q.artist) && (q.type.isEmpty || s['mediaType'] == q.type)) s,
    ];
    return StoryLibrary.fromJson({
      'stories': shown,
      'total': shown.length,
      'page': q.page,
      'hasMore': false,
      'artists': [
        {'employeeId': 'e3', 'name': 'Fida Rahman', 'count': 1},
        {'employeeId': 'e1', 'name': 'Nihala P T', 'count': 2},
      ],
      'months': [
        {'value': '2026-12', 'count': 2},
        {'value': '2025-11', 'count': 1},
      ],
      'me': me,
      'reasons': [
        {'key': 'privacy', 'label': 'Shows the bride or a client without their OK'},
        {'key': 'other', 'label': 'Something else'},
      ],
    });
  }

  @override
  Future<void> deleteFromLibrary(String id) async {
    calls.add('delete $id');
    stories.removeWhere((s) => s['id'] == id);
  }

  @override
  Future<void> remove(String id, {required String reason, String note = ''}) async {
    calls.add('remove $id $reason');
    stories.removeWhere((s) => s['id'] == id);
  }

  @override
  Future<void> seen(String id) async => calls.add('seen $id');
}

Future<_Lib> _pump(WidgetTester t, {_Lib? lib, Size size = const Size(1440, 1000)}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({});
  final svc = lib ?? _Lib();
  await t.pumpWidget(
    ProviderScope(
      overrides: [storyServiceProvider.overrideWithValue(svc)],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const Scaffold(body: SingleChildScrollView(child: StoryLibraryView())),
      ),
    ),
  );
  await t.pumpAndSettle();
  return svc;
}

/// Opens a tile's ⋯ menu (a long press, as on the gallery's tiles) and picks [item].
Future<void> _menu(WidgetTester t, String id, String item) async {
  await t.longPress(find.byKey(Key('story_library_$id')));
  await t.pumpAndSettle();
  await t.tap(find.text(item).last);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('every story the artists posted — up now (Live) or long past its 24 hours (its day) — with who posted it', (t) async {
    await _pump(t);
    expect(find.text('3 stories'), findsOneWidget);
    for (final id in ['now1', 'old1', 'old2']) {
      expect(find.byKey(Key('story_library_$id')), findsOneWidget);
    }
    expect(find.descendant(of: find.byKey(const Key('story_library_now1')), matching: find.text('Live')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('story_library_old2')), matching: find.text('Live')), findsNothing);
    expect(find.text('Fida Rahman'), findsWidgets);
    expect(find.textContaining('it stays here after its 24 hours'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('filters: an artist, videos only, a month — each from the first page', (t) async {
    final svc = await _pump(t);
    await t.tap(find.byKey(const Key('story_library_artist')));
    await t.pumpAndSettle();
    await t.tap(find.text('Fida Rahman · 1').last);
    await t.pumpAndSettle();
    expect(svc.asked.last.artist, 'e3');
    expect(find.text('1 story'), findsOneWidget);
    expect(find.byKey(const Key('story_library_old2')), findsOneWidget);

    await t.tap(find.byKey(const Key('story_library_artist')));
    await t.pumpAndSettle();
    await t.tap(find.text('Every artist').last);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('story_library_type')));
    await t.pumpAndSettle();
    await t.tap(find.text('Videos').last);
    await t.pumpAndSettle();
    expect(svc.asked.last.type, 'video');
    expect(svc.asked.last.params, {'type': 'video'});
    expect(find.byKey(const Key('story_library_old1')), findsOneWidget);
    expect(find.byKey(const Key('story_library_now1')), findsNothing);

    await t.tap(find.byKey(const Key('story_library_month')));
    await t.pumpAndSettle();
    await t.tap(find.text('Nov 2025 · 1').last);
    await t.pumpAndSettle();
    expect(svc.asked.last.month, '2025-11');
    expect(svc.asked.last.page, 1);
  });

  testWidgets('its details: who, when, kept after its 24 hours, seen by, in her Highlights, its file in Dropbox', (t) async {
    await _pump(t);
    await _menu(t, 'old1', 'Details');
    expect(find.byKey(const Key('story_library_details')), findsOneWidget);
    expect(find.text('Video story'), findsOneWidget);
    expect(find.text('Past its 24 hours — kept here'), findsOneWidget);
    expect(find.text('12 people'), findsOneWidget);
    expect(find.text('In her Highlights'), findsOneWidget);
    expect(find.text('Saree draping'), findsOneWidget);
    expect(
      t.widget<SelectableText>(find.byKey(const Key('story_library_path'))).data,
      '/Team N Works/Stories/2026-12/Story old1 Nihala P T.mp4',
    );
    // past its 24 hours: deleted, never taken down
    expect(find.byKey(const Key('story_library_delete')), findsOneWidget);
    expect(find.byKey(const Key('story_library_take_down')), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('one past its 24 hours: deleted for good after a yes (it leaves her Highlights too); gone from the tab', (t) async {
    final svc = await _pump(t);
    await _menu(t, 'old1', 'Delete');
    expect(find.text('Delete this story for good?'), findsOneWidget);
    expect(find.textContaining('leaves Nihala\'s Highlights'), findsOneWidget);
    await t.tap(find.text('Keep it'));
    await t.pumpAndSettle();
    expect(svc.calls, isEmpty, reason: 'kept');

    await _menu(t, 'old1', 'Delete');
    await t.tap(find.byKey(const Key('story_library_delete_yes')));
    await t.pumpAndSettle();
    expect(svc.calls, ['delete old1']);
    expect(find.byKey(const Key('story_library_deleted')), findsOneWidget);
    expect(find.byKey(const Key('story_library_old1')), findsNothing, reason: 'read again');
    expect(find.text('2 stories'), findsOneWidget);
  });

  testWidgets('one still up: taken down with a reason (she is told why), never deleted', (t) async {
    final svc = await _pump(t);
    await t.longPress(find.byKey(const Key('story_library_now1')));
    await t.pumpAndSettle();
    expect(find.text('Delete'), findsNothing);
    await t.tap(find.text('Take down…').last);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('story_take_down_dialog')), findsOneWidget);
    await t.tap(find.byKey(const Key('story_reason_privacy')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('story_take_down_yes')));
    await t.pumpAndSettle();
    expect(svc.calls, ['remove now1 privacy']);
    expect(find.text('Taken down — Nihala is told why.'), findsOneWidget);
    expect(find.byKey(const Key('story_library_now1')), findsNothing);
  });

  testWidgets('her own story (the Creative Director posts too): deleted, not taken down', (t) async {
    final svc = await _pump(t, lib: _Lib(me: 'e1'));
    await t.longPress(find.byKey(const Key('story_library_now1')));
    await t.pumpAndSettle();
    expect(find.text('Take down…'), findsNothing);
    await t.tap(find.text('Delete').last);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('story_library_delete_yes')));
    await t.pumpAndSettle();
    expect(svc.calls, ['delete now1']);
  });

  testWidgets('a tap plays it as a story — its day instead of "16d", and no view counted', (t) async {
    final svc = await _pump(t);
    await t.tap(find.byKey(const Key('story_library_old2')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('story_viewer')), findsOneWidget);
    expect(find.text('Fida Rahman'), findsWidgets);
    final day = _now.subtract(const Duration(hours: 400));
    expect(find.textContaining('${day.year}'), findsOneWidget);
    expect(svc.calls.where((c) => c.startsWith('seen')), isEmpty);
    await t.tap(find.byKey(const Key('story_close')).first);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('story_viewer')), findsNothing);
  });

  testWidgets('nothing yet / nothing with these filters; a failure can be tried again', (t) async {
    final svc = _Lib()..stories = [];
    await _pump(t, lib: svc);
    expect(find.textContaining('No stories yet'), findsOneWidget);
    svc.fail = true;
    await t.tap(find.byKey(const Key('story_library_type')));
    await t.pumpAndSettle();
    await t.tap(find.text('Photos').last);
    await t.pumpAndSettle();
    expect(find.text('Try again'), findsOneWidget);
    svc.fail = false;
    await t.tap(find.text('Try again'));
    await t.pumpAndSettle();
    expect(find.text('No stories with these filters.'), findsOneWidget);
  });

  testWidgets('a phone: three across, nothing overflows', (t) async {
    await _pump(t, size: const Size(390, 844));
    expect(find.byKey(const Key('story_library_old2')), findsOneWidget);
    expect(t.takeException(), isNull);
    await _menu(t, 'old1', 'Details');
    expect(t.takeException(), isNull);
  });
}
