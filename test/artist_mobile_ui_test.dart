// The artist login on a phone: the bottom tabs (each named, More for everything else), the profile's figures (real ones only) and her
// photo — an artist changes it from the Profile screen (the user, 2026-12-11: "set the profile picture can update by artist").
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/auth/app_role.dart';
import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/models/employee.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/story_widgets.dart' show isOwnProfilePhoto;
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';
import 'package:nizan_crm/features/portfolio/services/story_service.dart';
import 'package:nizan_crm/presentation/common_widgets/main_layout.dart' show artistDestinations, artistTabIndex;
import 'package:nizan_crm/presentation/screens/profile_screen.dart';

class _FakePortfolio extends PortfolioService {
  _FakePortfolio(this.json) : super(Dio());
  final Map<String, dynamic> json;
  @override
  Future<PortfolioMe> me(String month) async => PortfolioMe.fromJson(json);
}

class _FakeStories extends StoryService {
  _FakeStories() : super(Dio(), PortfolioService(Dio()));
  final calls = <String>[];
  @override
  Future<String> setProfilePhoto(StoryPick pick, {void Function(double)? onProgress}) async {
    calls.add('photo ${pick.name}');
    return 'https://api.test/api/artist-portfolio/photos/${'a' * 32}';
  }

  @override
  Future<void> removeProfilePhoto() async => calls.add('remove');
}

final StoryPick _selfie = (
  name: 'me.jpg',
  size: 2048,
  mediaType: 'photo',
  bytes: () async => Uint8List.fromList(const [0xff, 0xd8, 0xff, 0, 0, 0, 0, 0]),
  read: () => Stream.value(const [0xff, 0xd8, 0xff, 0, 0, 0, 0, 0]),
);

Employee _employee({DateTime? joined, String photo = ''}) => Employee(
      id: 'e1',
      name: 'Fayiza',
      email: 'f@x',
      type: 'artist',
      artistRole: 'artist',
      specialization: 'MUA Artist',
      phone: '',
      status: 'active',
      // what she does — NOT how many works she did (the old card counted these)
      works: const ['Airbrush', 'HD', 'Saree draping'],
      dateOfJoining: joined,
      regionId: '',
      regionName: '',
      category: '',
      profileImage: photo,
    );

Future<void> _profile(WidgetTester tester, {required String role, Employee? employee, Map<String, dynamic>? me, _FakeStories? stories}) async {
  tester.view.physicalSize = const Size(390, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      authSessionProvider.overrideWithValue(AuthSession(token: 't', userId: 'u', name: 'Fayiza', email: 'f@x', role: role, employeeId: 'e1')),
      currentEmployeeProvider.overrideWith((ref) async => employee),
      effectiveAccessProvider.overrideWithValue(Access(AppRole.fromString(role), const {}, roleKey: role)),
      portfolioServiceProvider.overrideWithValue(_FakePortfolio(me ?? const {'employeeId': 'e1'})),
      storyServiceProvider.overrideWithValue(stories ?? _FakeStories()),
      profilePhotoPickerProvider.overrideWithValue((source) async => _selfie),
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: const Scaffold(body: ProfileScreen())),
  ));
  await tester.pumpAndSettle();
}

String _value(WidgetTester tester, String key) {
  final texts = tester.widgetList<Text>(find.descendant(of: find.byKey(Key(key)), matching: find.byType(Text))).map((t) => t.data).toList();
  return texts.join(' | ');
}

void main() {
  group('the bottom tabs', () {
    test('Home, Works, Portfolio, Finance and More — each named, each its own icon', () {
      final tabs = artistDestinations();
      expect(tabs.map((t) => t.label), ['Home', 'Works', 'Portfolio', 'Finance', 'More']);
      final icons = tabs.map((t) => (t.icon as Icon).icon).toSet();
      expect(icons, hasLength(5), reason: 'no two tabs look alike');
    });

    test('a screen that is not one of the four lights More — never Home', () {
      expect(artistTabIndex('/'), 0);
      expect(artistTabIndex('/works'), 1);
      expect(artistTabIndex('/portfolio'), 2);
      expect(artistTabIndex('/finance'), 3);
      for (final path in ['/profile', '/calendar', '/hr/home', '/hr/leave', '/hr/my-payslips', '/monthly-objectives', '/notifications', '/inventory/my']) {
        expect(artistTabIndex(path), 4, reason: path);
      }
    });

    test('the theme names every tab (alwaysShow): the shell no longer hides the names of the ones not selected', () {
      expect(AppTheme.lightTheme.navigationBarTheme.labelBehavior, NavigationDestinationLabelBehavior.alwaysShow);
    });
  });

  group('the profile\'s figures', () {
    testWidgets('an artist: her works and client rating from her portfolio, her time with Team N from her joining date', (tester) async {
      final joined = DateTime.now().subtract(const Duration(days: 800));
      await _profile(tester, role: 'artist', employee: _employee(joined: joined), me: {
        'employeeId': 'e1',
        'totals': {'works': 17, 'posts': 4, 'clientReviews': 6, 'avgClientScore': 4.6},
      });
      expect(_value(tester, 'profile_stat_works'), contains('17'));
      expect(_value(tester, 'profile_stat_rating'), contains('4.6'));
      expect(_value(tester, 'profile_stat_rating'), contains('Rating (6)'));
      expect(_value(tester, 'profile_stat_tenure'), contains('2y'));
      expect(find.text('42'), findsNothing, reason: 'never the old made-up figures');
      expect(find.text('3y'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('no review and no joining date: a dash for the rating, no time-with-us card — nothing made up', (tester) async {
      await _profile(tester, role: 'artist', employee: _employee(), me: {
        'employeeId': 'e1',
        'totals': {'works': 3, 'posts': 0, 'clientReviews': 0},
      });
      expect(_value(tester, 'profile_stat_works'), contains('3'), reason: 'not the 3 kinds of work she does — her works');
      expect(_value(tester, 'profile_stat_rating'), contains('—'));
      expect(find.byKey(const Key('profile_stat_tenure')), findsNothing);
      expect(find.text('4.8'), findsNothing);
    });

    testWidgets('someone who is not an artist: no works or rating cards', (tester) async {
      await _profile(tester, role: 'sales', employee: _employee(joined: DateTime.now().subtract(const Duration(days: 100))));
      expect(find.byKey(const Key('profile_stat_works')), findsNothing);
      expect(find.byKey(const Key('profile_stat_rating')), findsNothing);
      expect(_value(tester, 'profile_stat_tenure'), contains('3m'));
    });
  });

  group('her photo on the Profile screen', () {
    testWidgets('an artist: 📷 on her photo → take or pick one → see it round → Save', (tester) async {
      final stories = _FakeStories();
      await _profile(tester, role: 'artist', employee: _employee(), stories: stories);
      expect(find.byKey(const Key('profile_change_photo')), findsOneWidget);
      await tester.tap(find.byKey(const Key('profile_change_photo')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('profile_photo_remove')), findsNothing, reason: 'no photo of hers to take off');
      expect(find.byKey(const Key('story_source_cameraPhoto')), findsOneWidget);
      expect(find.byKey(const Key('story_source_cameraVideo')), findsNothing, reason: 'a photo only');
      await tester.tap(find.byKey(const Key('story_source_galleryPhoto')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('profile_photo_dialog')), findsOneWidget);
      await tester.tap(find.byKey(const Key('profile_photo_save')));
      await tester.pumpAndSettle();
      expect(stories.calls, ['photo me.jpg']);
      expect(find.text('Your profile photo is changed.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the photo she set: change it, or remove it (asked first)', (tester) async {
      final stories = _FakeStories();
      final mine = 'https://api.test/api/artist-portfolio/photos/${'b' * 32}';
      await _profile(tester, role: 'artist', employee: _employee(photo: mine), stories: stories);
      await tester.tap(find.byKey(const Key('profile_change_photo')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('profile_photo_change')), findsOneWidget);
      await tester.tap(find.byKey(const Key('profile_photo_remove')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('remove_photo_confirm')), findsOneWidget);
      expect(stories.calls, isEmpty, reason: 'nothing until she says yes');
      await tester.tap(find.byKey(const Key('remove_photo_yes')));
      await tester.pumpAndSettle();
      expect(stories.calls, ['remove']);
      expect(find.text('Your photo is removed.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the screen is rebuilt from scratch under the open sheet (it happened in the app): the remove still goes through', (tester) async {
      tester.view.physicalSize = const Size(390, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final stories = _FakeStories();
      final generation = ValueNotifier(0);
      final mine = 'https://api.test/api/artist-portfolio/photos/${'d' * 32}';
      await tester.pumpWidget(ProviderScope(
        overrides: [
          authSessionProvider.overrideWithValue(AuthSession(token: 't', userId: 'u', name: 'Fayiza', email: 'f@x', role: 'artist', employeeId: 'e1')),
          currentEmployeeProvider.overrideWith((ref) async => _employee(photo: mine)),
          effectiveAccessProvider.overrideWithValue(Access(AppRole.fromString('artist'), const {}, roleKey: 'artist')),
          portfolioServiceProvider.overrideWithValue(_FakePortfolio(const {'employeeId': 'e1'})),
          storyServiceProvider.overrideWithValue(stories),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: ValueListenableBuilder<int>(
              valueListenable: generation,
              builder: (_, g, _) => KeyedSubtree(key: ValueKey(g), child: const ProfileScreen()),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile_change_photo')));
      await tester.pumpAndSettle();
      generation.value++; // a new Profile screen in place of the one the sheet was opened from
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile_photo_remove')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('remove_photo_yes')));
      await tester.pumpAndSettle();
      expect(stories.calls, ['remove']);
      expect(find.text('Your photo is removed.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a photo HR set: she can put her own (not take HR\'s off); a tap on the photo itself works too', (tester) async {
      await _profile(tester, role: 'artist', employee: _employee(photo: 'https://res.cloudinary.com/x/image/upload/v1/hr.jpg'));
      await tester.tap(find.byKey(const Key('profile_photo')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('story_source_galleryPhoto')), findsOneWidget);
      expect(find.byKey(const Key('profile_photo_remove')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('someone who is not an artist: no 📷 (HR sets their photo)', (tester) async {
      await _profile(tester, role: 'sales', employee: _employee());
      expect(find.byKey(const Key('profile_change_photo')), findsNothing);
      await tester.tap(find.byKey(const Key('profile_photo')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('story_source_galleryPhoto')), findsNothing);
    });

    test('her own photo is told from one HR set by its address', () {
      expect(isOwnProfilePhoto('https://api.teamnmakeovers.com/api/artist-portfolio/photos/${'c' * 32}'), isTrue);
      expect(isOwnProfilePhoto('https://res.cloudinary.com/x/image/upload/v1/hr.jpg'), isFalse);
      // set from the app since 21 Dec 2026: Cloudinary's own folder for it (HR's photos go to team_n_crm)
      expect(
        isOwnProfilePhoto('https://res.cloudinary.com/teamn/image/upload/v1766300000/team_n_profile_photos/artist_1_20261221_a1b2c3.jpg'),
        isTrue,
      );
      expect(isOwnProfilePhoto('https://res.cloudinary.com/teamn/image/upload/v1766300000/team_n_crm/staff_7.jpg'), isFalse);
      expect(isOwnProfilePhoto('https://evil.test/res.cloudinary.com/x/image/upload/team_n_profile_photos/a.jpg'), isFalse);
      expect(isOwnProfilePhoto('https://api.test/api/artist-portfolio/photos/short'), isFalse);
      expect(isOwnProfilePhoto(''), isFalse);
    });
  });
}
