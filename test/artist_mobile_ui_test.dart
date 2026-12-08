// The artist login on a phone: the bottom tabs (each named, More for everything else) and the profile's figures (real ones only).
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
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';
import 'package:nizan_crm/presentation/common_widgets/main_layout.dart' show artistDestinations, artistTabIndex;
import 'package:nizan_crm/presentation/screens/profile_screen.dart';

class _FakePortfolio extends PortfolioService {
  _FakePortfolio(this.json) : super(Dio());
  final Map<String, dynamic> json;
  @override
  Future<PortfolioMe> me(String month) async => PortfolioMe.fromJson(json);
}

Employee _employee({DateTime? joined}) => Employee(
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
    );

Future<void> _profile(WidgetTester tester, {required String role, Employee? employee, Map<String, dynamic>? me}) async {
  tester.view.physicalSize = const Size(390, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      authSessionProvider.overrideWithValue(AuthSession(token: 't', userId: 'u', name: 'Fayiza', email: 'f@x', role: role, employeeId: 'e1')),
      currentEmployeeProvider.overrideWith((ref) async => employee),
      effectiveAccessProvider.overrideWithValue(Access(AppRole.fromString(role), const {}, roleKey: role)),
      portfolioServiceProvider.overrideWithValue(_FakePortfolio(me ?? const {'employeeId': 'e1'})),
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
}
