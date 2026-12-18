// Manage Booking (user 2026-12-18, the shoot audit fixes):
//   • only a manager deletes a booking (admin, manager, sales manager, regional manager, the CRM Head) — Access.canDeleteBookings, the
//     same list as the server (backend utils/bookingDelete.js); everyone else has no Delete;
//   • a Marketing shoot's makeup booking has no client — no Send Review, "Client OK to post" or client photos — and no Delete (it is
//     removed from its shoot); a banner says what its shoot decides, and the day, time, place, packages and cancelling are shown, not
//     edited, here (the server refuses them too).
//   flutter test test/manage_booking_shoot_makeup_test.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/bookings/controllers/booking_provider.dart';
import 'package:nizan_crm/features/bookings/data/booking.dart';
import 'package:nizan_crm/features/bookings/presentation/screens/manage_booking_screen.dart';
import 'package:nizan_crm/features/fleet/controllers/vehicle_controller.dart';
import 'package:nizan_crm/services/addon_service_service.dart';
import 'package:nizan_crm/services/district_service.dart';
import 'package:nizan_crm/services/employee_service.dart';
import 'package:nizan_crm/services/package_service.dart';

class _Bookings extends BookingNotifier {
  _Bookings(this.list);
  final List<Booking> list;
  @override
  FutureOr<List<Booking>> build() => list;
}

AuthSession _as(String role, {bool head = false}) =>
    AuthSession(token: 't', userId: 'u', name: 'U', email: 'u@x', role: role, employeeId: '', isDepartmentHead: head);

Booking _booking({String workType = 'client', String? shootId, String status = 'confirmed', String name = 'Meera'}) => Booking.fromJson({
  '_id': 'b1',
  'bookingNumber': 'BK-77',
  'customerName': name,
  'phone': '',
  'status': status,
  'service': 'Airbrush',
  'totalPrice': 0,
  'selectedDates': ['2026-12-20'],
  'bookingDate': '2026-12-20T03:30:00.000Z',
  'serviceStart': '2026-12-20T03:30:00.000Z',
  'serviceEnd': '2026-12-20T05:30:00.000Z',
  'address': 'Studio 4, MG Road',
  'workType': workType,
  'shootId': shootId,
  'assignedStaff': <Map<String, dynamic>>[],
  'bookingItems': <Map<String, dynamic>>[],
});

void main() {
  test('only a manager deletes a booking — the same list as the server', () {
    for (final role in ['admin', 'manager', 'sales_manager', 'regional_manager', 'crm_manager']) {
      expect(Access.of(_as(role)).canDeleteBookings, isTrue, reason: role);
    }
    expect(Access.of(_as('crm', head: true)).canDeleteBookings, isTrue, reason: 'a CRM login marked as head is the CRM Head');
    for (final role in ['crm', 'sales', 'sales_executive', 'artist', 'artist_head', 'accounts', 'hr', 'marketing_admin', 'ceo']) {
      expect(Access.of(_as(role)).canDeleteBookings, isFalse, reason: role);
    }
  });

  test("a live Marketing shoot's makeup booking is the shoot's to change; done or cancelled, or no shoot, it is not", () {
    expect(shootDecidesMakeup(_booking(workType: 'marketing_shoot', shootId: 's1')), isTrue);
    expect(shootDecidesMakeup(_booking(workType: 'marketing_shoot', shootId: 's1', status: 'completed')), isFalse);
    expect(shootDecidesMakeup(_booking(workType: 'marketing_shoot', shootId: 's1', status: 'cancelled')), isFalse);
    expect(shootDecidesMakeup(_booking(workType: 'marketing_shoot')), isFalse, reason: 'an older one with no shoot');
    expect(shootDecidesMakeup(_booking(workType: 'influencer', shootId: 's1')), isFalse, reason: 'a sales booking leads its plan');
  });

  group('the screen', () {
    Future<void> open(WidgetTester t, Booking b, {String role = 'admin', Size size = const Size(1400, 2400)}) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final original = FlutterError.onError;
      FlutterError.onError = (d) {
        if (!d.toString().contains('overflowed')) original?.call(d); // the test font is wider than the real one
      };
      addTearDown(() => FlutterError.onError = original);
      final router = GoRouter(routes: [
        GoRoute(path: '/', builder: (_, _) => const Scaffold(body: ManageBookingScreen(bookingId: 'b1'))),
        GoRoute(path: '/marketing/portfolio', builder: (_, s) => Scaffold(body: Text('SHOOT ${s.uri.queryParameters['shoot']}'))),
      ]);
      await t.pumpWidget(ProviderScope(
        overrides: <Override>[
          bookingProvider.overrideWith(() => _Bookings([b])),
          singleBookingProvider.overrideWith((ref, id) async => b),
          employeesProvider.overrideWith((ref) async => const []),
          packagesProvider.overrideWith((ref) async => const []),
          districtsProvider.overrideWith((ref) async => const []),
          vehiclesProvider.overrideWith((ref) async => const []),
          addonServicesProvider.overrideWith((ref) async => const []),
          authSessionProvider.overrideWithValue(_as(role)),
        ],
        child: MaterialApp.router(theme: AppTheme.lightTheme, routerConfig: router),
      ));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
    }

    testWidgets("a Marketing shoot's makeup booking: a banner, no client actions, no Delete; the shoot's fields are not edited here", (t) async {
      await open(t, _booking(workType: 'marketing_shoot', shootId: 's1', name: 'SH-0001 · Saree editorial'));
      expect(find.byKey(const Key('mb_shoot_makeup_banner')), findsOneWidget);
      expect(find.byKey(const Key('mb_send_review')), findsNothing);
      expect(find.text('Send Review'), findsNothing);
      expect(find.byKey(const Key('mb_delete')), findsNothing, reason: 'removed from its shoot, even by the admin');
      final address = find.ancestor(of: find.text('ADDRESS'), matching: find.byWidgetPredicate((w) => w is IgnorePointer && w.ignoring));
      expect(address, findsWidgets, reason: 'its place is shown, not edited');
      await t.tap(find.byKey(const Key('mb_banner_open_shoot')));
      await t.pumpAndSettle();
      expect(find.text('SHOOT s1'), findsOneWidget);
    });

    testWidgets('a client booking: the admin sees Send Review and Delete; nothing is locked', (t) async {
      await open(t, _booking());
      expect(find.byKey(const Key('mb_shoot_makeup_banner')), findsNothing);
      expect(find.byKey(const Key('mb_send_review')), findsOneWidget);
      expect(find.byKey(const Key('mb_delete')), findsOneWidget);
      expect(find.ancestor(of: find.text('ADDRESS'), matching: find.byWidgetPredicate((w) => w is IgnorePointer && w.ignoring)), findsNothing);
    });

    testWidgets('a client booking: the CRM team (not the head) has no Delete — it cancels instead', (t) async {
      await open(t, _booking(), role: 'crm');
      expect(find.byKey(const Key('mb_send_review')), findsOneWidget);
      expect(find.byKey(const Key('mb_delete')), findsNothing);
    });
  });
}
