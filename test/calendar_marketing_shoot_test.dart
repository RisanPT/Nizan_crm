// A Marketing shoot on the Calendar (user 2026-12-18: "when add marketing shoot … that reflect the shoot calendar"): it is there ONCE, as
// its SHOOT (the amber Shoot layer). Its makeup booking (made by the shoot's Makeup part) is not a work of its own on the calendar — the
// shoot's pill carries its makeup time, packages and artists, says when it still needs artists ("Not assigned" finds it) and opens the
// booking for the Artist Head / CRM team, the shoot for Marketing. Backend: services/calendarMarks.js.
//   flutter test test/calendar_marketing_shoot_test.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/models/employee.dart';
import 'package:nizan_crm/core/models/trial.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/providers/trial_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/bookings/controllers/booking_provider.dart';
import 'package:nizan_crm/features/bookings/data/booking.dart';
import 'package:nizan_crm/features/bookings/data/bride_calendar.dart';
import 'package:nizan_crm/features/bookings/data/shoot_link.dart';
import 'package:nizan_crm/features/bookings/presentation/screens/calendar_screen.dart';
import 'package:nizan_crm/features/bookings/presentation/widgets/calendar_marks.dart';
import 'package:nizan_crm/services/district_service.dart';
import 'package:nizan_crm/services/employee_service.dart';
import 'package:nizan_crm/services/region_service.dart';
import 'package:nizan_crm/services/state_service.dart';
import 'package:nizan_crm/services/zone_service.dart';

class _Bookings extends BookingNotifier {
  _Bookings(this.list);
  final List<Booking> list;
  @override
  FutureOr<List<Booking>> build() => list;
}

Map<String, dynamic> _shootJson({bool needsArtists = true}) => {
  'id': 's1',
  'date': '2026-11-19',
  'title': 'SH-0001 · Saree editorial',
  'shootType': 'Full Shoot',
  'status': 'planned',
  'time': '11:00 – 17:00',
  'place': 'Studio 4',
  'crew': [
    {'employeeId': 'c1', 'name': 'Camera person', 'role': 'DOP'},
    if (!needsArtists) {'employeeId': 'a1', 'name': 'Risan', 'role': 'Makeup artist'},
  ],
  'makeup': {'bookingId': 'mb1', 'bookingNumber': 'BK-77', 'time': '09:00 – 11:00', 'service': 'Airbrush', 'needsArtists': needsArtists},
};

Booking _work(String id, String name, {String workType = 'client', String? shootId}) => Booking.fromJson({
  '_id': id,
  'bookingNumber': 'BK-$id',
  'customerName': name,
  'phone': '',
  'status': 'confirmed',
  'service': 'Airbrush',
  'totalPrice': 0,
  'selectedDates': ['2026-11-19'],
  'bookingDate': '2026-11-19T03:30:00.000Z',
  'serviceStart': '2026-11-19T03:30:00.000Z',
  'serviceEnd': '2026-11-19T05:30:00.000Z',
  'workType': workType,
  'shootId': shootId,
  'assignedStaff': <Map<String, dynamic>>[],
  'bookingItems': <Map<String, dynamic>>[],
});

void main() {
  test('the shoot carries its makeup booking', () {
    final s = CalendarShoot.fromJson(_shootJson());
    expect([s.makeup!.bookingId, s.makeup!.bookingNumber, s.makeup!.needsArtists, s.makeup!.line], ['mb1', 'BK-77', true, 'Makeup 09:00 – 11:00 · Airbrush']);
    expect(CalendarShoot.fromJson(const {'id': 's2', 'date': '2026-11-19', 'title': 'Product stills'}).makeup, isNull, reason: 'no makeup booked');
    expect(isShootMakeupBooking('marketing_shoot', 's1'), isTrue);
    expect(isShootMakeupBooking('marketing_shoot', null), isFalse, reason: 'an older one with no shoot stays a work');
    expect(isShootMakeupBooking('influencer', 's1'), isFalse, reason: 'an influencer collaboration is a booking, shown as its work');
  });

  test('"Not assigned" finds a shoot whose makeup still needs artists; a person finds the shoot her makeup is on', () {
    final marks = CalendarMarks.fromJson({
      'shoots': [_shootJson(), {..._shootJson(needsArtists: false), 'id': 's9'}],
    });
    List<String> shown(String filter) => filterCalendarMarks(marks, layers: {CalendarLayer.shoots}, staffFilter: filter, associateIds: const {}).shoots.map((s) => s.id).toList();
    expect(shown('unassigned'), ['s1']);
    expect(shown('a1'), ['s9']);
    expect(shown('all'), ['s1', 's9']);
  });

  group('the Calendar', () {
    Employee e(String id, String name) =>
        Employee.fromJson({'_id': id, 'name': name, 'artistRole': 'artist', 'type': 'in-house', 'status': 'active', 'phone': '90000$id'});

    Future<void> open(WidgetTester t, {Size size = const Size(1400, 1100), String role = 'admin'}) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final original = FlutterError.onError;
      FlutterError.onError = (d) {
        if (!d.toString().contains('overflowed')) original?.call(d); // the test font is wider than the real one
      };
      addTearDown(() => FlutterError.onError = original);
      final router = GoRouter(routes: [
        GoRoute(path: '/', builder: (_, _) => Scaffold(body: CalendarScreen(initialFocusDate: DateTime(2026, 11, 19)))),
        GoRoute(path: '/booking/manage/:id', builder: (_, s) => Scaffold(body: Text('MANAGE ${s.pathParameters['id']}'))),
        GoRoute(path: '/marketing/portfolio', builder: (_, s) => Scaffold(body: Text('SHOOT ${s.uri.queryParameters['shoot']}'))),
      ]);
      await t.pumpWidget(ProviderScope(
        overrides: <Override>[
          bookingProvider.overrideWith(() => _Bookings([_work('mb1', 'SH-0001 · Saree editorial', workType: 'marketing_shoot', shootId: 's1'), _work('c1', 'Meera')])),
          employeesProvider.overrideWith((ref) async => [e('a1', 'Risan')]),
          zonesProvider.overrideWith((ref) async => const []),
          statesProvider.overrideWith((ref) async => const []),
          regionsProvider.overrideWith((ref) async => const []),
          districtsProvider.overrideWith((ref) async => const []),
          allTrialsProvider.overrideWith((ref) async => const <Trial>[]),
          artistTrialsProvider.overrideWith((ref) async => const <Trial>[]),
          authSessionProvider.overrideWithValue(AuthSession(token: 't', userId: 'u', name: 'U', email: 'u@x', role: role, employeeId: '')),
          calendarMarksProvider.overrideWith((ref, range) async => CalendarMarks.fromJson({'shoots': [_shootJson()]})),
        ],
        child: MaterialApp.router(theme: AppTheme.lightTheme, routerConfig: router),
      ));
      await t.pumpAndSettle();
    }

    final shootPill = find.byKey(const ValueKey('cal_shoot_s1'));

    for (final size in const [Size(1400, 1100), Size(390, 1100)]) {
      testWidgets('${size.width.toInt()}px: the Marketing shoot is on the calendar once — as its SHOOT, not also as its makeup work', (t) async {
        await open(t, size: size);
        expect(t.takeException(), isNull);
        if (size.width > 600) {
          expect(shootPill, findsOneWidget);
          expect(find.text('SHOOT • SH-0001 · SAREE EDITORIAL'), findsOneWidget);
          expect(find.text('MEERA • AIRBRUSH'), findsOneWidget, reason: 'a client work is shown as before');
          expect(find.textContaining('SAREE EDITORIAL'), findsOneWidget, reason: 'its makeup booking is not a work of its own here');
        } else {
          await t.tap(find.text('19').first);
          await t.pumpAndSettle();
          expect(find.byKey(const ValueKey('cal_shoot_card_s1')), findsOneWidget);
          expect(find.text('Makeup 09:00 – 11:00 · Airbrush · needs artists'), findsOneWidget);
          expect(find.textContaining('Saree editorial'), findsOneWidget, reason: 'its makeup booking is not a work of its own here');
        }
      });
    }

    testWidgets('the shoot opens with its makeup — "Assign artists" opens its booking for the Artist Head / CRM team', (t) async {
      await open(t);
      await t.tap(shootPill);
      await t.pumpAndSettle();
      expect(find.text('09:00 – 11:00 · Airbrush — needs artists'), findsOneWidget);
      expect(find.text('BK-77'), findsOneWidget);
      expect(find.byKey(const Key('cal_shoot_open_plan')), findsOneWidget, reason: 'an admin sees Marketing’s shoot too');
      await t.tap(find.byKey(const Key('cal_shoot_open_makeup')));
      await t.pumpAndSettle();
      expect(find.text('MANAGE mb1'), findsOneWidget);
    });

    testWidgets('Marketing opens the shoot from it', (t) async {
      await open(t, role: 'marketing_admin');
      await t.tap(shootPill);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('cal_shoot_open_plan')));
      await t.pumpAndSettle();
      expect(find.text('SHOOT s1'), findsOneWidget);
    });
  });
}
