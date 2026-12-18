// Pull-to-refresh on every page (2026-12-16, lib/core/widgets/app_pull_to_refresh.dart): pulling down at the top of a
// page's list reloads the data providers it shows and the spinner waits for them; filters / typed text stay; a page
// with its own RefreshIndicator keeps it; sideways, reversed, small inner lists and bottom sheets do not pull; inner
// lists and text fields still let the page scroll. Pages with nothing to scroll (empty, error, a fixed header) can be
// pulled too, but not through an open sheet, and not where a map or zoomable picture takes the drag.
import 'dart:async';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart' show StateProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:nizan_crm/core/widgets/app_pull_to_refresh.dart';

/// The shell: the pull-to-refresh around a navigator, as MainLayout does on a phone.
Future<PullRefreshObserver> _pump(WidgetTester t, Widget page, {bool enabled = true, Widget Function(Widget)? around}) async {
  t.view.physicalSize = const Size(390, 800);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final obs = PullRefreshObserver();
  await t.pumpWidget(
    ProviderScope(
      observers: [obs],
      child: MaterialApp(
        home: Scaffold(
          body: (around ?? (w) => w)(
            AppPullToRefresh(
              observer: obs,
              enabled: enabled,
              child: Navigator(onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => page)),
            ),
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
  return obs;
}

/// Pull down from [at] and let the spinner come and go.
Future<void> _pull(WidgetTester t, Finder at) async {
  await t.fling(at, const Offset(0, 300), 1000);
  await t.pump();
  await t.pump(const Duration(seconds: 1));
  await t.pump(const Duration(seconds: 1));
  await t.pump(const Duration(seconds: 1));
}

Widget _rows(int n) => Column(children: [for (var i = 0; i < n; i++) SizedBox(height: 60, child: Text('row $i'))]);

void main() {
  testWidgets('pulling a page down reloads the data it shows', (t) async {
    var fetches = 0;
    final data = FutureProvider.autoDispose<int>((ref) async => ++fetches);
    await _pump(
      t,
      Consumer(
        builder: (_, ref, _) => ListView(
          children: [
            Text('value ${ref.watch(data).value}', key: const Key('v')),
            _rows(20),
          ],
        ),
      ),
    );
    expect(fetches, 1);
    expect(find.text('value 1'), findsOneWidget);
    await _pull(t, find.byKey(const Key('v')));
    expect(fetches, 2);
    expect(find.text('value 2'), findsOneWidget);
    await _pull(t, find.byKey(const Key('v')));
    expect(fetches, 3, reason: 'still known after its rebuild: a second pull reloads it too');
  });

  testWidgets('the spinner stays until the data has come back', (t) async {
    var fetches = 0;
    final slow = Completer<int>();
    final data = FutureProvider.autoDispose<int>((ref) async => ++fetches == 1 ? 1 : slow.future);
    await _pump(t, Consumer(builder: (_, ref, _) => ListView(children: [Text('value ${ref.watch(data).value}'), _rows(20)])));
    await t.fling(find.text('value 1'), const Offset(0, 300), 1000);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(fetches, 2);
    expect(find.byType(RefreshProgressIndicator), findsOneWidget, reason: 'still waiting');
    expect(find.text('value 1'), findsOneWidget, reason: 'the old figures stay while it reloads');
    slow.complete(7);
    await t.pumpAndSettle();
    expect(find.byType(RefreshProgressIndicator), findsNothing);
    expect(find.text('value 7'), findsOneWidget);
  });

  testWidgets('a short page can be pulled too', (t) async {
    var fetches = 0;
    final data = FutureProvider.autoDispose<int>((ref) async => ++fetches);
    await _pump(t, Consumer(builder: (_, ref, _) => ListView(children: [Text('only ${ref.watch(data).value}')])));
    await _pull(t, find.text('only 1'));
    expect(fetches, 2);
    expect(find.text('only 2'), findsOneWidget);
  });

  testWidgets('filters and typed text stay; only the data reloads', (t) async {
    var fetches = 0;
    final data = FutureProvider.autoDispose<int>((ref) async => ++fetches);
    final filter = StateProvider<String>((ref) => 'All');
    final typed = TextEditingController();
    addTearDown(typed.dispose);
    await _pump(
      t,
      Consumer(
        builder: (_, ref, _) => ListView(
          children: [
            Text('filter ${ref.watch(filter)} · ${ref.watch(data).value}', key: const Key('head')),
            TextButton(onPressed: () => ref.read(filter.notifier).state = 'Paid', child: const Text('Paid')),
            TextField(controller: typed),
            _rows(15),
          ],
        ),
      ),
    );
    await t.tap(find.text('Paid'));
    await t.enterText(find.byType(TextField), 'half typed');
    await t.pump();
    await _pull(t, find.byKey(const Key('head')));
    expect(fetches, 2);
    expect(find.text('filter Paid · 2'), findsOneWidget);
    expect(typed.text, 'half typed');
  });

  testWidgets('a page with its own pull-to-refresh keeps it (one spinner, its own reload)', (t) async {
    var fetches = 0;
    var own = 0;
    final data = FutureProvider.autoDispose<int>((ref) async => ++fetches);
    await _pump(
      t,
      Consumer(
        builder: (_, ref, _) => RefreshIndicator(
          onRefresh: () async => own++,
          child: ListView(children: [Text('value ${ref.watch(data).value}'), _rows(20)]),
        ),
      ),
    );
    await _pull(t, find.text('value 1'));
    expect(own, 1);
    expect(fetches, 1, reason: 'the app-wide one stood aside');
  });

  testWidgets('reversed and small inner lists do not pull; a sideways list swipes sideways', (t) async {
    var fetches = 0;
    final data = FutureProvider.autoDispose<int>((ref) async => ++fetches);
    await _pump(
      t,
      Consumer(
        builder: (_, ref, _) => Column(
          children: [
            Text('value ${ref.watch(data).value}'),
            SizedBox(
              height: 80,
              child: ListView(
                key: const Key('side'),
                scrollDirection: Axis.horizontal,
                children: [for (var i = 0; i < 20; i++) Text('chip $i  ')],
              ),
            ),
            SizedBox(
              height: 100,
              child: ListView(key: const Key('small'), children: [_rows(10)]),
            ),
            Expanded(
              child: ListView(key: const Key('chat'), reverse: true, children: [_rows(20)]),
            ),
          ],
        ),
      ),
    );
    await t.fling(find.byKey(const Key('side')), const Offset(-300, 0), 1000);
    await t.pumpAndSettle();
    expect(find.text('chip 0  '), findsNothing, reason: 'it swiped sideways');
    await _pull(t, find.byKey(const Key('small')));
    await _pull(t, find.byKey(const Key('chat')));
    expect(fetches, 1);
    expect(find.byType(RefreshProgressIndicator), findsNothing);
    // the chips do not scroll up and down: pulling down over them pulls the page
    await _pull(t, find.byKey(const Key('side')));
    expect(fetches, 2);
  });

  testWidgets('a list in a bottom sheet does not pull the page behind it', (t) async {
    var fetches = 0;
    final data = FutureProvider.autoDispose<int>((ref) async => ++fetches);
    await _pump(
      t,
      Consumer(
        builder: (context, ref, _) => ListView(
          children: [
            Text('value ${ref.watch(data).value}'),
            TextButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                builder: (_) => ListView(key: const Key('sheetList'), children: [for (var i = 0; i < 30; i++) Text('pick $i')]),
              ),
              child: const Text('open'),
            ),
          ],
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.fling(find.text('pick 0'), const Offset(0, 120), 1000);
    await t.pumpAndSettle();
    expect(fetches, 1);
  });

  Future<ScrollController> pumpForm(WidgetTester t) async {
    final page = ScrollController();
    addTearDown(page.dispose);
    await _pump(
      t,
      SingleChildScrollView(
        controller: page,
        child: Column(
          children: [
            // (a primary ListView is always draggable on phones anyway — Flutter's own rule)
            ListView(primary: false, shrinkWrap: true, key: const Key('inner'), children: [for (var i = 0; i < 3; i++) Text('line $i')]),
            const TextField(key: Key('notes'), maxLines: 4),
            _rows(20),
          ],
        ),
      ),
    );
    return page;
  }

  testWidgets('dragging on an inner list still scrolls the page', (t) async {
    final page = await pumpForm(t);
    await t.drag(find.byKey(const Key('inner')), const Offset(0, -200));
    await t.pumpAndSettle();
    expect(page.offset, greaterThan(100), reason: 'the inner list did not keep the drag to itself');
  });

  testWidgets('dragging on a notes box still scrolls the page', (t) async {
    final page = await pumpForm(t);
    await t.drag(find.byKey(const Key('notes')), const Offset(0, -200));
    await t.pumpAndSettle();
    expect(page.offset, greaterThan(100), reason: 'the text field did not keep the drag to itself');
  });

  testWidgets('the spinner comes down below the page\'s own bar, at the top of its list', (t) async {
    final data = FutureProvider.autoDispose<int>((ref) async => 1);
    await _pump(
      t,
      Scaffold(
        appBar: AppBar(title: const Text('Detail')),
        body: Consumer(builder: (_, ref, _) => ListView(children: [Text('value ${ref.watch(data).value}'), _rows(20)])),
      ),
    );
    await t.fling(find.text('value 1'), const Offset(0, 300), 1000);
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    final edge = t.widget<RefreshIndicator>(find.byType(RefreshIndicator)).edgeOffset;
    expect(edge, closeTo(kToolbarHeight, 1));
    await t.pumpAndSettle();
  });

  testWidgets('a page that was closed is forgotten', (t) async {
    final data = FutureProvider.autoDispose<int>((ref) async => 1);
    final obs = await _pump(
      t,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => Consumer(builder: (_, ref, _) => Scaffold(body: Text('v ${ref.watch(data).value}'))),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    );
    final container = ProviderScope.containerOf(t.element(find.byType(Navigator).last));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(obs.aliveIn(container), 1);
    Navigator.of(t.element(find.text('v 1'))).pop();
    await t.pumpAndSettle();
    await t.pump(const Duration(milliseconds: 50)); // Riverpod lets go of it just after
    expect(obs.aliveIn(container), 0);
  });

  testWidgets('off (desktop): no pull-to-refresh at all', (t) async {
    var fetches = 0;
    final data = FutureProvider.autoDispose<int>((ref) async => ++fetches);
    await _pump(
      t,
      Consumer(builder: (_, ref, _) => ListView(children: [Text('value ${ref.watch(data).value}'), _rows(20)])),
      enabled: false,
    );
    expect(find.byType(RefreshIndicator), findsNothing);
    await _pull(t, find.text('value 1'));
    expect(fetches, 1);
  });

  // ── pages with nothing to scroll (2026-12-16) ─────────────────────────────────────────────────────────────────────

  testWidgets('an empty page (nothing to scroll) can be pulled; the spinner waits for the data', (t) async {
    var fetches = 0;
    final slow = Completer<int>();
    final data = FutureProvider.autoDispose<int>((ref) async => ++fetches == 1 ? 0 : slow.future);
    await _pump(t, Consumer(builder: (_, ref, _) => Center(child: Text('No coupons yet · ${ref.watch(data).value}'))));
    await t.fling(find.text('No coupons yet · 0'), const Offset(0, 300), 1000);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(fetches, 2);
    expect(find.byType(RefreshProgressIndicator), findsOneWidget, reason: 'still waiting');
    slow.complete(3);
    await t.pumpAndSettle();
    expect(find.byType(RefreshProgressIndicator), findsNothing);
    expect(find.text('No coupons yet · 3'), findsOneWidget);
    // from a blank spot too, not only the message
    await t.flingFrom(const Offset(195, 120), const Offset(0, 300), 1000);
    await t.pumpAndSettle();
    expect(fetches, 3);
  });

  testWidgets('a fixed header above a list can be pulled', (t) async {
    var fetches = 0;
    final data = FutureProvider.autoDispose<int>((ref) async => ++fetches);
    await _pump(
      t,
      Consumer(
        builder: (_, ref, _) => Column(
          children: [
            SizedBox(height: 120, child: Text('Coupons · ${ref.watch(data).value}')),
            Expanded(child: ListView(children: [_rows(30)])),
          ],
        ),
      ),
    );
    await _pull(t, find.text('Coupons · 1'));
    expect(fetches, 2);
  });

  testWidgets('an upward drag or a mouse drag on an empty page does nothing', (t) async {
    var fetches = 0;
    final data = FutureProvider.autoDispose<int>((ref) async => ++fetches);
    await _pump(t, Consumer(builder: (_, ref, _) => Center(child: Text('empty ${ref.watch(data).value}'))));
    await t.fling(find.text('empty 1'), const Offset(0, -300), 1000);
    await t.pumpAndSettle();
    await t.drag(find.text('empty 1'), const Offset(0, 300), kind: PointerDeviceKind.mouse);
    await t.pumpAndSettle();
    expect(fetches, 1);
    expect(find.byType(RefreshProgressIndicator), findsNothing);
  });

  testWidgets('with a sheet open, dragging the sheet or the dim page behind it does not pull', (t) async {
    var fetches = 0;
    final data = FutureProvider.autoDispose<int>((ref) async => ++fetches);
    await _pump(
      t,
      Consumer(
        builder: (context, ref, _) => Center(
          child: TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              enableDrag: false,
              builder: (_) => const SizedBox(height: 200, child: Center(child: Text('sheet body'))),
            ),
            child: Text('open ${ref.watch(data).value}'),
          ),
        ),
      ),
    );
    await t.tap(find.text('open 1'));
    await t.pumpAndSettle();
    await t.fling(find.text('sheet body'), const Offset(0, 120), 1000);
    await t.pumpAndSettle();
    await t.flingFrom(const Offset(195, 100), const Offset(0, 300), 1000);
    await t.pumpAndSettle();
    expect(fetches, 1);
    expect(find.text('sheet body'), findsOneWidget, reason: 'the sheet is still open');
    // closed: the page pulls again
    Navigator.of(t.element(find.text('sheet body'))).pop();
    await t.pumpAndSettle();
    await _pull(t, find.text('open 1'));
    expect(fetches, 2);
  });

  testWidgets('a zoomable picture and a map keep their drags', (t) async {
    var fetches = 0;
    final data = FutureProvider.autoDispose<int>((ref) async => ++fetches);
    final zoom = TransformationController();
    addTearDown(zoom.dispose);
    final map = MapController();
    await _pump(
      t,
      Consumer(
        builder: (_, ref, _) => Column(
          children: [
            Text('value ${ref.watch(data).value}'),
            SizedBox(
              height: 250,
              child: InteractiveViewer(
                key: const Key('picture'),
                transformationController: zoom,
                boundaryMargin: const EdgeInsets.all(double.infinity),
                child: const ColoredBox(color: Colors.amber, child: SizedBox(width: 390, height: 250)),
              ),
            ),
            SizedBox(
              key: const Key('map'),
              height: 250,
              child: FlutterMap(
                mapController: map,
                options: const MapOptions(initialCenter: LatLng(10, 76), initialZoom: 10),
                children: const [],
              ),
            ),
          ],
        ),
      ),
    );
    // a finger moves in small steps; whoever takes the drag moves from where it took it
    Future<void> slide(Finder on) async {
      final g = await t.startGesture(t.getCenter(on));
      for (var i = 0; i < 15; i++) {
        await g.moveBy(const Offset(0, 10));
        await t.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await t.pumpAndSettle();
    }

    await slide(find.byKey(const Key('picture')));
    expect(zoom.value.getTranslation().y, greaterThan(50), reason: 'the picture moved');
    final before = map.camera.center;
    await slide(find.byKey(const Key('map')));
    expect(map.camera.center.latitude, greaterThan(before.latitude), reason: 'the map panned');
    expect(fetches, 1);
  });

  testWidgets('the page\'s bars and the help tab do not hear a pull on an empty page', (t) async {
    var heard = 0;
    final data = FutureProvider.autoDispose<int>((ref) async => 1);
    await _pump(
      t,
      Consumer(builder: (_, ref, _) => Center(child: Text('empty ${ref.watch(data).value}'))),
      around: (w) => NotificationListener<ScrollNotification>(
        onNotification: (_) {
          heard++;
          return false;
        },
        child: w,
      ),
    );
    await _pull(t, find.text('empty 1'));
    expect(find.byType(RefreshProgressIndicator), findsNothing);
    expect(heard, 0);
  });
}
