// Protecting the artists' portfolio videos: who it is for, the phone's guard (counted over screens), the iPhone's recording cover, and
// the name over the video.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/auth/app_role.dart';
import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/security/media_protection.dart';
import 'package:nizan_crm/core/security/secure_screen.dart';

Access _a(String role, {bool cd = false}) => Access(AppRole.fromString(role), const {}, creativeDirector: cd, roleKey: role);

void main() {
  final calls = <String>[];
  setUp(() {
    calls.clear();
    SecureWindow.reset();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(secureChannel, (c) async {
      calls.add('${c.method}:${c.arguments}');
      return c.method == 'isCaptured' ? false : null;
    });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(secureChannel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test('protected: the artists, the Artist Head, HR, anyone else — not the Creative Director, management, Marketing, leadership', () {
    bool protectedFor(Access a) {
      final c = ProviderContainer(overrides: [effectiveAccessProvider.overrideWithValue(a)]);
      addTearDown(c.dispose);
      return c.read(mediaProtectedProvider);
    }

    for (final r in ['artist', 'artist_head', 'hr', 'sales', 'accounts']) {
      expect(protectedFor(_a(r)), isTrue, reason: r);
    }
    for (final a in [_a('artist', cd: true), _a('admin'), _a('manager'), _a('marketing_admin'), _a('ceo'), _a('executive_director')]) {
      expect(protectedFor(a), isFalse, reason: a.roleKey);
    }
  });

  test('the name over the video: name · the end of the login\'s id · the day; nothing for those not protected', () {
    expect(watermarkText('Nihala P T', '665f00aa11bb22cc334f9a21', DateTime(2026, 12, 9)), 'Nihala P T · 4f9a21 · 9 Dec 2026');
    expect(watermarkText('', 'abc', DateTime(2026, 1, 2)), 'abc · 2 Jan 2026');
    expect(watermarkText(' ', '', DateTime(2026)), '');
    String mark(Access a) {
      final c = ProviderContainer(
        overrides: [
          effectiveAccessProvider.overrideWithValue(a),
          authSessionProvider.overrideWithValue(
            const AuthSession(token: 't', userId: 'u00123456', name: 'Anu', email: 'a@x', role: 'artist'),
          ),
        ],
      );
      addTearDown(c.dispose);
      return c.read(viewerWatermarkProvider);
    }

    expect(mark(_a('artist')), startsWith('Anu · 123456 · '));
    expect(mark(_a('marketing_admin')), '');
  });

  Widget app(List<Widget> screens, {List overrides = const []}) => ProviderScope(
    overrides: [...overrides.cast()],
    child: MaterialApp(
      home: Column(children: [for (final s in screens) Expanded(child: s)]),
    ),
  );

  testWidgets('Android: the guard is on while any protected screen is open — once, however many — and off when the last closes', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    const a = SecureScreen(key: Key('a'), enabled: true, child: Text('gallery'));
    const b = SecureScreen(key: Key('b'), enabled: true, child: Text('player'));
    await t.pumpWidget(app([a, b]));
    expect(
      [calls, SecureWindow.openCount],
      [
        ['setSecure:true'],
        2,
      ],
    );
    await t.pumpWidget(app([a]));
    expect(calls, ['setSecure:true'], reason: 'the gallery is still open');
    await t.pumpWidget(app([const Text('elsewhere')]));
    expect(
      [calls, SecureWindow.openCount],
      [
        ['setSecure:true', 'setSecure:false'],
        0,
      ],
    );
    // not protected for this login: never asked
    await t.pumpWidget(app([const SecureScreen(enabled: false, child: Text('gallery'))]));
    expect(calls.length, 2);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('it follows the login: protected for an artist, not for Marketing', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await t.pumpWidget(
      app([const SecureScreen(child: Text('x'))], overrides: [effectiveAccessProvider.overrideWithValue(_a('marketing_admin'))]),
    );
    expect(calls, isEmpty);
    await t.pumpWidget(app([const SecureScreen(child: Text('x'))], overrides: [effectiveAccessProvider.overrideWithValue(_a('artist'))]));
    expect(calls, ['setSecure:true']);
    await t.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('iPhone: asked whether the screen is recorded; while it is, a protected screen is covered — never one that is not', (
    t,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: const MaterialApp(
          home: Row(
            children: [
              Expanded(child: SecureScreen(enabled: true, child: Text('video'))),
              Expanded(child: SecureScreen(enabled: false, child: Text('open'))),
            ],
          ),
        ),
      ),
    );
    await t.pump();
    expect(calls, ['isCaptured:null'], reason: 'iOS has no window guard: only asked');
    expect(find.byKey(const Key('secure_cover')), findsNothing);
    c.read(screenCapturedProvider.notifier).debugSet(true);
    await t.pump();
    expect(find.byKey(const Key('secure_cover')), findsOneWidget);
    expect(find.text('Screen recording is on'), findsOneWidget);
    // the phone says the recording stopped
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
      secureChannel.name,
      secureChannel.codec.encodeMethodCall(const MethodCall('captureChanged', false)),
      (_) {},
    );
    await t.pump();
    expect(find.byKey(const Key('secure_cover')), findsNothing);
    await t.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('the name moves to another spot now and then, and never takes a tap', (t) async {
    var taps = 0;
    await t.pumpWidget(
      MaterialApp(
        home: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: () => taps++,
                child: const ColoredBox(color: Colors.black),
              ),
            ),
            const ViewerWatermark(text: 'Anu · 123456 · 9 Dec 2026', every: Duration(seconds: 5)),
          ],
        ),
      ),
    );
    final at = t.getCenter(find.byKey(const Key('viewer_watermark')));
    await t.tapAt(at);
    expect(taps, 1, reason: 'the tap goes through to the video');
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(t.getCenter(find.byKey(const Key('viewer_watermark'))), isNot(at));
    await t.pumpWidget(const MaterialApp(home: ViewerWatermark(text: '')));
    expect(find.byKey(const Key('viewer_watermark')), findsNothing);
  });
}
