// Harness for the phone layout audit in test/layout_overflow_test.dart.
//
// Each main phone screen is pumped the way the app shows it on a phone (the
// shell's app bar, bottom tabs, SafeArea and pull-to-refresh around it), at
// 360x800 logical px, with long realistic data. Every Flutter error reported
// while it builds, lays out and is scrolled through is collected, so a test
// can fail on any overflow or layout exception and list all of them.
//
// No network: the API is a fake Dio adapter (FakeApi) and google_fonts may
// not fetch. Text is drawn in Roboto from the Flutter SDK, registered under
// google_fonts' family names, so widths are close to the app's Inter (the
// default test font draws every glyph as a full square, about 1.8x too wide).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nizan_crm/presentation/common_widgets/phone_nav_labels.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/core/widgets/app_pull_to_refresh.dart';
import 'package:nizan_crm/providers/dio_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A phone size and system text scale.
class PhoneConfig {
  const PhoneConfig(this.label, this.size, this.textScale);

  final String label;
  final Size size;
  final double textScale;
}

const phone360 = PhoneConfig('360x800', Size(360, 800), 1.0);
const phone360Large = PhoneConfig('360x800 @1.3x', Size(360, 800), 1.3);

/// Answers an API call: return the JSON body, or null for "not handled".
typedef ApiRoute = Object? Function(RequestOptions request);

/// A Dio adapter that answers every call from [route] (no network).
///
/// Calls [route] does not handle get [fallback] (an empty list by default),
/// and are recorded in [unhandled] to help when writing a new fixture.
class FakeApi implements HttpClientAdapter {
  FakeApi(this.route, {this.fallback = const <Object?>[]});

  final ApiRoute route;
  final Object? fallback;
  final requests = <String>[];
  final unhandled = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final call = '${options.method} ${options.path}';
    requests.add(call);
    var body = route(options);
    if (body == null) {
      unhandled.add(call);
      body = fallback;
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// One screen of the audit.
class PhoneScreen {
  const PhoneScreen({
    required this.name,
    required this.file,
    required this.route,
    required this.build,
    this.location,
    this.session,
    this.api,
    this.overrides = const [],
    this.shellAppBar = true,
    this.title,
  });

  /// Shown in the test name and the known-failures list.
  final String name;

  /// The screen's source file (for the report).
  final String file;

  /// The go_router path the app shows it on, e.g. '/booking/manage/:id'.
  final String route;

  /// The concrete location to open when [route] has parameters.
  final String? location;

  /// The screen itself.
  final Widget Function(GoRouterState state) build;

  /// Who is signed in.
  final AuthSession? session;

  /// The fake API's answers.
  final ApiRoute? api;

  /// Provider overrides on top of the session and the fake API.
  final List<Override> overrides;

  /// The shell shows its own app bar on this route (false for routes with
  /// their own, like /sales/home).
  final bool shellAppBar;

  final String? title;
}

const _families = [
  'Roboto',
  'Inter',
  'PlusJakartaSans',
  'Archivo',
  'CormorantGaramond',
  'Italiana',
  'PlayfairDisplay',
  'RobotoMono',
  'NotoSans',
];
const _variants = [
  'regular',
  'italic',
  '300',
  '500',
  '600',
  '700',
  '800',
  '900',
];

/// Registers Roboto (from the Flutter SDK) under the app's font names. Returns
/// false when the SDK fonts are not found (text then uses the test font).
Future<bool> loadRealFonts() async {
  GoogleFonts.config.allowRuntimeFetching = false;
  var root = Platform.environment['FLUTTER_ROOT'] ?? '';
  if (root.isEmpty) {
    // .../flutter/bin/cache/artifacts/engine/<platform>/flutter_tester
    final exe = Platform.resolvedExecutable;
    final i = exe.indexOf(
      '${Platform.pathSeparator}bin${Platform.pathSeparator}cache',
    );
    if (i > 0) root = exe.substring(0, i);
  }
  final dir = '$root/bin/cache/artifacts/material_fonts';
  final files = [
    'Roboto-Regular.ttf',
    'Roboto-Medium.ttf',
    'Roboto-Bold.ttf',
    'Roboto-Black.ttf',
    'Roboto-Light.ttf',
  ].map((f) => File('$dir/$f')).where((f) => f.existsSync()).toList();
  if (files.isEmpty) return false;
  final bytes = [
    for (final f in files) ByteData.sublistView(f.readAsBytesSync()),
  ];
  for (final family in [
    for (final f in _families) ...[f, for (final v in _variants) '${f}_$v'],
  ]) {
    final loader = FontLoader(family);
    for (final b in bytes) {
      loader.addFont(Future.value(b));
    }
    await loader.load();
  }
  return true;
}

/// The phone shell around a screen: MainLayout's mobile branch without its
/// providers (app bar with the bell, SafeArea, pull-to-refresh, bottom tabs).
class PhoneShell extends StatelessWidget {
  const PhoneShell({
    super.key,
    required this.title,
    required this.appBar,
    required this.child,
  });

  final String title;
  final bool appBar;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar
          ? AppBar(
              title: Text(title),
              actions: [
                IconButton(
                  icon: const Icon(Icons.notifications_none),
                  onPressed: () {},
                ),
              ],
            )
          : null,
      body: SafeArea(child: AppPullToRefresh(child: child)),
      // as the app's bar (main_layout.dart): labels on one line on the smallest phones
      bottomNavigationBar: PhoneNavLabelsFit(bar: NavigationBar(
        selectedIndex: 0,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_add_alt_1_outlined),
            label: 'Leads',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            label: 'Calendar',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            label: 'Bookings',
          ),
          NavigationDestination(icon: Icon(Icons.menu), label: 'Menu'),
        ],
      )),
    );
  }
}

/// What a pump found.
class PhoneRun {
  PhoneRun(this.summaries, this.reports, this.api);

  /// One line per error: its first line and the app widget it points at.
  final List<String> summaries;

  /// Each error in full, as the console would print it.
  final List<String> reports;
  final FakeApi api;
}

/// Pumps [screen] in the phone shell at [config], lets it load, scrolls each
/// main list to its end, then disposes it. Returns every error reported.
Future<PhoneRun> pumpPhoneScreen(
  WidgetTester tester,
  PhoneScreen screen,
  PhoneConfig config, {
  FutureOr<void> Function(WidgetTester tester)? inspect,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = config.size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = config.textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  final api = FakeApi(screen.api ?? (_) => null);
  final dio = Dio(BaseOptions(baseUrl: 'http://fake.test/api'))
    ..httpClientAdapter = api;
  final session = screen.session;
  final router = GoRouter(
    initialLocation: screen.location ?? screen.route,
    routes: [
      GoRoute(
        path: screen.route,
        builder: (context, state) => PhoneShell(
          title: screen.title ?? screen.name,
          appBar: screen.shellAppBar,
          child: screen.build(state),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);

  // Described when reported: the widget it points at is gone once the screen
  // is disposed.
  final summaries = <String>[];
  final reports = <String>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (e) {
    reports.add(e.toString());
    summaries.add(describeError(e));
  };
  try {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(dio),
          if (session != null) authSessionProvider.overrideWithValue(session),
          ...screen.overrides,
        ],
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          routerConfig: router,
        ),
      ),
    );
    await _settle(tester);
    await inspect?.call(tester);
    await _scrollThrough(tester);
    // Dispose the screen so its timers and streams stop.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  } finally {
    FlutterError.onError = previous;
  }
  return PhoneRun(summaries, reports, api);
}

Future<void> _settle(WidgetTester tester) async {
  // Fixed steps, not pumpAndSettle: spinners and shimmers never settle.
  for (var i = 0; i < 25; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Scrolls every tall top-to-bottom list on screen to its end, a screenful at
/// a time, so rows built lazily below the fold are laid out too.
Future<void> _scrollThrough(WidgetTester tester) async {
  final states = tester
      .stateList<ScrollableState>(find.byType(Scrollable))
      .where((s) => s.mounted && s.position.axis == Axis.vertical)
      .where(
        (s) =>
            s.position.hasContentDimensions &&
            s.position.viewportDimension > 200,
      )
      .toList();
  for (final s in states) {
    for (var i = 0; i < 40; i++) {
      if (!s.mounted) break;
      final p = s.position;
      if (p.pixels >= p.maxScrollExtent) break;
      p.jumpTo(
        (p.pixels + p.viewportDimension * 0.8).clamp(
          p.minScrollExtent,
          p.maxScrollExtent,
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

final _location = RegExp(
  r'(?:package:nizan_crm/|file://[^\s]*/lib/)([^\s:]+\.dart):(\d+)(?::\d+)?',
);

/// First line of [e] and the first app file:line in its "relevant
/// error-causing widget" / "creator" lines (or its stack).
String describeError(FlutterErrorDetails e) {
  final text = e.toString();
  final lines = text
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();
  var first = e.exceptionAsString().split('\n').first.trim();
  if (first.isEmpty && lines.isNotEmpty) first = lines.first;
  String? where;
  final marker = lines.indexWhere(
    (l) =>
        l.contains('relevant error-causing widget') ||
        l.startsWith('creator:') ||
        l.contains('The overflowing Render'),
  );
  final search = marker >= 0 ? lines.sublist(marker) : lines;
  for (final l in search) {
    final m = _location.firstMatch(l);
    if (m != null) {
      where =
          'lib/${m.group(1)!.replaceFirst(RegExp(r'^lib/'), '')}:${m.group(2)}';
      break;
    }
  }
  if (where == null) {
    final m = _location.firstMatch(e.stack?.toString() ?? '');
    if (m != null) where = 'lib/${m.group(1)}:${m.group(2)} (stack)';
  }
  return '$first — ${where ?? 'no app location'}';
}
