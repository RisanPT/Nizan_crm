// A bride's works on several dates must each keep their own details (user 2026-12-22: a bride with 3 works — 2 on 26 Dec, 1 on
// 27 Dec — whose entered details did not match). One of her bookings held both dates in ONE record (no package lines), so its
// time, team, status, outfit, map and notes were shared: typing the 27th's details changed the 26th. Manage Booking and the
// calendar's work popup now give each such date its own package line first (Booking.withOneWorkPerItem); the bill stays the same.
//   flutter test test/booking_works_per_date_test.dart
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/models/trial.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/providers/trial_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/bookings/controllers/booking_provider.dart';
import 'package:nizan_crm/features/bookings/data/booking.dart';
import 'package:nizan_crm/features/bookings/data/bride_calendar.dart';
import 'package:nizan_crm/features/bookings/presentation/screens/calendar_screen.dart';
import 'package:nizan_crm/features/bookings/presentation/screens/manage_booking_screen.dart';
import 'package:nizan_crm/features/bookings/presentation/widgets/work_visit_card.dart';
import 'package:nizan_crm/features/bookings/services/work_visit_service.dart';
import 'package:nizan_crm/features/fleet/controllers/vehicle_controller.dart';
import 'package:nizan_crm/presentation/screens/artist_works_screen.dart';
import 'package:nizan_crm/services/addon_service_service.dart';
import 'package:nizan_crm/services/district_service.dart';
import 'package:nizan_crm/services/employee_service.dart';
import 'package:nizan_crm/services/package_service.dart';
import 'package:nizan_crm/services/region_service.dart';
import 'package:nizan_crm/services/state_service.dart';
import 'package:nizan_crm/services/zone_service.dart';

const _team = [
  {'employeeId': 'e1', 'artistName': 'Lead One', 'role': 'Lead Artist'},
  {'employeeId': 'e2', 'artistName': 'Assistant Two', 'role': 'Assistant'},
];

/// Her two-date booking as it is stored: dates 26 + 27 Dec, no package lines, one map per date, ₹35,000 + ₹3,000 for the 2nd date.
Booking _twoDates({List<Map<String, dynamic>> addons = const []}) =>
    Booking.fromJson({
      '_id': 'b1',
      'bookingNumber': '2607100001',
      'customerName': 'Bride A',
      'phone': '',
      'status': 'confirmed',
      'packageId': 'pkg-airbrush',
      'service': 'Airbrush',
      'eventSlot': 'mrng slot',
      'selectedDates': ['2026-12-26', '2026-12-27'],
      'bookingDate': '2026-12-26T00:00:00.000Z',
      'serviceStart': '2026-12-25T21:30:00.000Z',
      'serviceEnd': '2026-12-27T01:30:00.000Z',
      'totalPrice':
          38000 +
          addons.fold<num>(
            0,
            (s, a) => s + (a['amount'] as num) * (a['persons'] as num),
          ),
      'advanceAmount': 3000,
      'mapUrl': '',
      'dateMaps': {
        '2026-12-26': 'https://maps.example/hall-26',
        '2026-12-27': 'https://maps.example/home-27',
      },
      'outfitDetails': 'SAREE',
      'staffInstructions': 'saree draping and long hair extension',
      'internalRemarks': 'guest makeup on the 26th',
      'assignedStaff': _team,
      'addons': addons,
      'bookingItems': <Map<String, dynamic>>[],
    });

String _day(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String _hhmm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

class _Bookings extends BookingNotifier {
  _Bookings(this.list);
  final List<Booking> list;
  final saved = <Booking>[];
  @override
  FutureOr<List<Booking>> build() => list;
  @override
  Future<Booking> updateBooking(
    Booking booking, {
    bool confirmFleetConflict = false,
    bool confirmDriverDay = false,
    bool confirmArtistConflict = false,
    Map<String, dynamic>? extraBody,
  }) async {
    saved.add(booking);
    state = AsyncData([
      for (final b in state.value ?? const <Booking>[])
        b.id == booking.id ? booking : b,
    ]);
    return booking;
  }
}

void main() {
  group('Booking.withOneWorkPerItem', () {
    test(
      'a booking without package lines on 2 dates → one line per date; the bill, advance and each date stay the same',
      () {
        final b = _twoDates();
        expect(b.datesShareOneRecord, isTrue);
        final w = b.withOneWorkPerItem();
        expect(w.bookingItems.length, 2);
        final [d26, d27] = w.bookingItems;
        expect(d26.selectedDates.map(_day), ['2026-12-26']);
        expect(d27.selectedDates.map(_day), ['2026-12-27']);
        // the bill: the package on the first date, the ₹3,000 extra-date charge on the second (as a custom line the server keeps)
        expect(
          (d26.packageId, d26.totalPrice, d26.advanceAmount),
          ('pkg-airbrush', 35000.0, 3000.0),
        );
        expect(
          (d27.packageId, d27.totalPrice, d27.advanceAmount),
          ('', 3000.0, 0.0),
        );
        expect(
          w.bookingItems.fold<double>(0, (s, i) => s + i.totalPrice),
          b.totalPrice,
        );
        expect(
          (w.totalPrice, w.advanceAmount),
          (b.totalPrice, b.advanceAmount),
        );
        // every date keeps what the shared record had; each its own map
        for (final it in w.bookingItems) {
          expect(it.service, 'Airbrush');
          expect(it.eventSlot, 'mrng slot');
          expect(it.assignedStaff.map((s) => s.artistName), [
            'Lead One',
            'Assistant Two',
          ]);
          expect(it.outfitDetails, 'SAREE');
          expect(it.staffInstructions, 'saree draping and long hair extension');
          expect(it.internalRemarks, 'guest makeup on the 26th');
          expect(
            (it.startTime, it.endTime),
            (_hhmm(b.serviceStart), _hhmm(b.serviceEnd)),
          );
        }
        expect(d26.mapUrl, 'https://maps.example/hall-26');
        expect(d27.mapUrl, 'https://maps.example/home-27');
        // the calendar still shows the same 2 works at the same times
        expect(
          w.displayEntries
              .map(
                (e) => (
                  _day(e.calendarDate),
                  _hhmm(e.serviceStart),
                  _hhmm(e.serviceEnd),
                ),
              )
              .toList(),
          b.displayEntries
              .map(
                (e) => (
                  _day(e.calendarDate),
                  _hhmm(e.serviceStart),
                  _hhmm(e.serviceEnd),
                ),
              )
              .toList(),
        );
      },
    );

    test(
      "the booking's add-ons move onto the first date's line (a booking of several lines bills add-ons per line)",
      () {
        final b = _twoDates(
          addons: [
            {'service': 'Hair extension', 'amount': 1500, 'persons': 1},
            {'service': 'Guest makeup', 'amount': 2000, 'persons': 2},
          ],
        );
        final w = b.withOneWorkPerItem();
        expect(w.addons, isEmpty);
        expect(w.bookingItems[0].addons.map((a) => a.service), [
          'Hair extension',
          'Guest makeup',
        ]);
        expect(w.bookingItems[1].addons, isEmpty);
        expect(
          (w.bookingItems[0].totalPrice, w.bookingItems[1].totalPrice),
          (35000.0, 3000.0),
          reason: 'add-ons are not in the line price',
        );
        final billed = w.bookingItems.fold<double>(
          0,
          (s, i) =>
              s +
              i.totalPrice +
              i.addons.fold<double>(0, (a, x) => a + x.amount * x.persons),
        );
        expect(billed, b.totalPrice);
      },
    );

    test(
      'one package line on 2 dates + another line → 3 lines; the further date of the package is ₹0 (it was billed once)',
      () {
        final b = Booking.fromJson({
          '_id': 'b2',
          'customerName': 'Bride B',
          'status': 'confirmed',
          'selectedDates': ['2026-12-26', '2026-12-27'],
          'bookingDate': '2026-12-26T00:00:00.000Z',
          'serviceStart': '2026-12-26T03:30:00.000Z',
          'serviceEnd': '2026-12-27T05:30:00.000Z',
          'totalPrice': 55000,
          'advanceAmount': 8000,
          'bookingItems': [
            {
              'packageId': 'pkg-bridal',
              'service': 'Bridal',
              'selectedDates': ['2026-12-26', '2026-12-27'],
              'totalPrice': 35000,
              'advanceAmount': 5000,
              'startTime': '06:00',
              'endTime': '09:00',
              'internalRemarks': 'both days',
              'assignedStaff': _team,
            },
            {
              'packageId': 'pkg-party',
              'service': 'Party',
              'selectedDates': ['2026-12-26'],
              'totalPrice': 20000,
              'advanceAmount': 3000,
              'startTime': '13:00',
              'endTime': '16:00',
            },
          ],
        });
        expect(b.datesShareOneRecord, isTrue);
        final w = b.withOneWorkPerItem();
        expect(
          w.bookingItems
              .map(
                (i) => (
                  i.service,
                  i.packageId,
                  i.selectedDates.map(_day).single,
                  i.totalPrice,
                  i.advanceAmount,
                ),
              )
              .toList(),
          [
            ('Bridal', 'pkg-bridal', '2026-12-26', 35000.0, 5000.0),
            ('Bridal', '', '2026-12-27', 0.0, 0.0),
            ('Party', 'pkg-party', '2026-12-26', 20000.0, 3000.0),
          ],
        );
        expect(w.bookingItems[1].internalRemarks, 'both days');
        expect(
          (w.bookingItems[1].startTime, w.bookingItems[1].endTime),
          ('06:00', '09:00'),
        );
        // the works' ids → their own lines
        expect(b.displayEntries.map((e) => e.id).toList(), [
          'b2::0::0',
          'b2::0::1',
          'b2::1::0',
        ]);
        expect(
          b.displayEntries.map((e) => b.oneWorkPerItemEntryId(e.id)).toList(),
          ['b2::0::0', 'b2::1::0', 'b2::2::0'],
        );
        expect(
          [for (final e in b.displayEntries) b.oneWorkPerItemIndex(e.id)],
          [0, 1, 2],
        );
      },
    );

    test(
      "a booking where no date shares stays as it is; ids map to themselves",
      () {
        final one = Booking.fromJson({
          '_id': 'b3',
          'customerName': 'Bride C',
          'status': 'confirmed',
          'selectedDates': ['2026-12-26'],
          'bookingDate': '2026-12-26T00:00:00.000Z',
          'serviceStart': '2026-12-26T07:30:00.000Z',
          'serviceEnd': '2026-12-26T10:30:00.000Z',
          'totalPrice': 20000,
          'bookingItems': [
            {
              'packageId': 'p',
              'service': 'Platinum',
              'selectedDates': ['2026-12-26'],
              'totalPrice': 20000,
            },
          ],
        });
        expect(one.datesShareOneRecord, isFalse);
        expect(identical(one.withOneWorkPerItem(), one), isTrue);
        expect(one.oneWorkPerItemEntryId('b3::0::0'), 'b3::0::0');
        expect(one.oneWorkPerItemIndex('b3::0::0'), -1);
      },
    );

    test(
      'the ids of a booking without lines: the first date and each further date',
      () {
        final b = _twoDates();
        expect(b.displayEntries.map((e) => e.id).toList(), [
          'b1::0',
          'b1::0::1',
        ]);
        expect(b.oneWorkPerItemEntryId('b1::0'), 'b1::0::0');
        expect(b.oneWorkPerItemEntryId('b1::0::1'), 'b1::1::0');
        expect(
          b.oneWorkPerItemEntryId('other::0'),
          'other::0',
          reason: "not this booking's work",
        );
        expect(b.oneWorkPerItemEntryId(null), isNull);
      },
    );
  });

  group('Manage Booking', () {
    Future<_Bookings> open(WidgetTester t, Booking b, String entryId) async {
      t.view.physicalSize = const Size(1400, 2600);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final original = FlutterError.onError;
      FlutterError.onError = (d) {
        // the test font is wider than the real one
        if (!d.toString().contains('overflowed')) {
          original?.call(d);
        }
      };
      addTearDown(() => FlutterError.onError = original);
      final notifier = _Bookings([b]);
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => Scaffold(
              body: ManageBookingScreen(
                bookingId: b.id,
                bookingEntryId: entryId,
              ),
            ),
          ),
        ],
      );
      await t.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            bookingProvider.overrideWith(() => notifier),
            singleBookingProvider.overrideWith((ref, id) async => b),
            employeesProvider.overrideWith((ref) async => const []),
            packagesProvider.overrideWith((ref) async => const []),
            districtsProvider.overrideWith((ref) async => const []),
            vehiclesProvider.overrideWith((ref) async => const []),
            addonServicesProvider.overrideWith((ref) async => const []),
            authSessionProvider.overrideWithValue(
              const AuthSession(
                token: 't',
                userId: 'u',
                name: 'U',
                email: 'u@x',
                role: 'admin',
                employeeId: '',
              ),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            routerConfig: router,
          ),
        ),
      );
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      return notifier;
    }

    Finder field(String text) => find.byWidgetPredicate(
      (w) => w is EditableText && w.controller.text == text,
    );

    Future<void> save(WidgetTester t) async {
      await t.tap(
        find.byWidgetPredicate(
          (w) => w is FloatingActionButton && w.heroTag == 'manageBookingSave',
        ),
      );
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      if (find.text('Later').evaluate().isNotEmpty) {
        await t.tap(find.text('Later'));
        await t.pump(const Duration(milliseconds: 300));
      }
    }

    testWidgets(
      "the 27th's notes typed on its card stay on the 27th; the 26th keeps its own; the bill is unchanged",
      (t) async {
        final b = _twoDates();
        final bookings = await open(t, b, 'b1::0::1');
        // the 27th's card shows its own line: the ₹3,000 extra date, no advance of its own
        expect(field('3000'), findsWidgets);
        expect(field('guest makeup on the 26th'), findsOneWidget);
        await t.enterText(
          field('guest makeup on the 26th'),
          'no guest makeup on the 27th',
        );
        await save(t);

        final out = bookings.saved.single;
        expect(out.bookingItems.length, 2);
        final [d26, d27] = out.bookingItems;
        expect(
          (_day(d26.selectedDates.single), d26.internalRemarks),
          ('2026-12-26', 'guest makeup on the 26th'),
        );
        expect(
          (_day(d27.selectedDates.single), d27.internalRemarks),
          ('2026-12-27', 'no guest makeup on the 27th'),
        );
        expect(
          (
            d26.totalPrice,
            d26.advanceAmount,
            d27.totalPrice,
            d27.advanceAmount,
          ),
          (35000.0, 3000.0, 3000.0, 0.0),
        );
        expect((out.totalPrice, out.advanceAmount), (38000.0, 3000.0));
        expect(out.selectedDates.map(_day), ['2026-12-26', '2026-12-27']);
        expect(d26.mapUrl, 'https://maps.example/hall-26');
        expect(d27.mapUrl, 'https://maps.example/home-27');
        expect(d26.assignedStaff.length, 2);
        expect(
          out.internalRemarks,
          'guest makeup on the 26th',
          reason: 'the booking-level notes are not overwritten either',
        );
      },
    );

    testWidgets("the 26th's card (the first date) edits the 26th only", (
      t,
    ) async {
      final bookings = await open(t, _twoDates(), 'b1::0');
      await t.enterText(
        field('saree draping and long hair extension'),
        'saree draping only',
      );
      await save(t);
      final [d26, d27] = bookings.saved.single.bookingItems;
      expect(d26.staffInstructions, 'saree draping only');
      expect(d27.staffInstructions, 'saree draping and long hair extension');
      expect((d26.totalPrice, d27.totalPrice), (35000.0, 3000.0));
    });

    testWidgets(
      'after the save the screen stays on the 27th, and a second save does not touch the 26th',
      (t) async {
        final bookings = await open(t, _twoDates(), 'b1::0::1');
        await t.enterText(
          field('guest makeup on the 26th'),
          'first edit for the 27th',
        );
        await save(t);
        expect(
          field('first edit for the 27th'),
          findsOneWidget,
          reason: 'still the 27th card',
        );
        await t.enterText(
          field('first edit for the 27th'),
          'second edit for the 27th',
        );
        await save(t);
        expect(bookings.saved.length, 2);
        final [d26, d27] = bookings.saved.last.bookingItems;
        expect(d26.internalRemarks, 'guest makeup on the 26th');
        expect(d27.internalRemarks, 'second edit for the 27th');
        expect(bookings.saved.last.totalPrice, 38000.0);
      },
    );
  });

  group("the Calendar's work popup", () {
    testWidgets(
      "Edit → Save on the 27th's work keeps the 26th's notes; each date gets its own line",
      (t) async {
        t.view.physicalSize = const Size(1400, 1100);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final original = FlutterError.onError;
        FlutterError.onError = (d) {
          // the test font is wider than the real one
          if (!d.toString().contains('overflowed')) {
            original?.call(d);
          }
        };
        addTearDown(() => FlutterError.onError = original);
        final bookings = _Bookings([_twoDates()]);
        final router = GoRouter(
          routes: [
            GoRoute(
              path: '/',
              builder: (_, _) => Scaffold(
                body: CalendarScreen(initialFocusDate: DateTime(2026, 12, 27)),
              ),
            ),
          ],
        );
        await t.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              bookingProvider.overrideWith(() => bookings),
              employeesProvider.overrideWith((ref) async => const []),
              zonesProvider.overrideWith((ref) async => const []),
              statesProvider.overrideWith((ref) async => const []),
              regionsProvider.overrideWith((ref) async => const []),
              districtsProvider.overrideWith((ref) async => const []),
              allTrialsProvider.overrideWith((ref) async => const <Trial>[]),
              artistTrialsProvider.overrideWith((ref) async => const <Trial>[]),
              authSessionProvider.overrideWithValue(
                const AuthSession(
                  token: 't',
                  userId: 'u',
                  name: 'U',
                  email: 'u@x',
                  role: 'admin',
                  employeeId: '',
                ),
              ),
              calendarMarksProvider.overrideWith(
                (ref, range) async => CalendarMarks.fromJson(const {}),
              ),
            ],
            child: MaterialApp.router(
              theme: AppTheme.lightTheme,
              routerConfig: router,
            ),
          ),
        );
        await t.pumpAndSettle();
        // the month shows her 2 works (26 + 27 Dec), each as its lead artist's
        expect(find.text('LEAD ONE • MRNG SLOT'), findsNWidgets(2));
        // the Day view of the 27th: its work chip opens the work popup
        await t.tap(find.text('Day'));
        await t.pumpAndSettle();
        final chips = find.text('Lead One');
        expect(chips, findsNWidgets(2), reason: '26 Dec, then 27 Dec');
        await t.ensureVisible(chips.at(1));
        await t.pumpAndSettle();
        await t.tap(chips.at(1));
        await t.pumpAndSettle();
        expect(find.byType(Dialog), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.textContaining('27'),
          ),
          findsWidgets,
          reason: "the 27th's work",
        );
        await t.tap(find.text('Edit').first);
        await t.pumpAndSettle();
        final notes = find.byWidgetPredicate(
          (w) =>
              w is EditableText &&
              w.controller.text == 'guest makeup on the 26th',
        );
        expect(notes, findsOneWidget);
        await t.enterText(notes, 'no guest makeup on the 27th');
        final save = find.descendant(
          of: find.byType(Dialog),
          matching: find.text('Save'),
        );
        await t.ensureVisible(save);
        await t.pumpAndSettle();
        await t.tap(save);
        await t.pumpAndSettle();

        final out = bookings.saved.single;
        final [d26, d27] = out.bookingItems;
        expect(
          (_day(d26.selectedDates.single), d26.internalRemarks),
          ('2026-12-26', 'guest makeup on the 26th'),
        );
        expect(
          (_day(d27.selectedDates.single), d27.internalRemarks),
          ('2026-12-27', 'no guest makeup on the 27th'),
        );
        expect(
          (
            d26.totalPrice + d27.totalPrice,
            d26.advanceAmount + d27.advanceAmount,
          ),
          (38000.0, 3000.0),
        );
      },
    );
  });

  // ── 2026-12-22 (second round, "still facing the issue … multiple works and single work") ─────────────────────────────────────
  group('a booking with ONE work line', () {
    test(
      "the work reads the booking's own fields (status changes from requests / the timer are written only there)",
      () {
        final b = _oneLine();
        final e = b.displayEntries.single;
        expect(e.status, 'confirmed');
        expect(e.internalRemarks, 'newest note');
        expect(e.staffInstructions, 'booking instructions');
        expect(e.outfitDetails, 'LEHENGA');
        // several lines: each work reads its own line
        final w = _twoDates().withOneWorkPerItem();
        final [d26, d27] = w
            .copyWith(
              bookingItems: [
                w.bookingItems[0],
                w.bookingItems[1].copyWith(
                  internalRemarks: 'only the 27th',
                  status: 'postponed',
                ),
              ],
            )
            .displayEntries;
        expect(
          (d26.internalRemarks, d26.status),
          ('guest makeup on the 26th', 'confirmed'),
        );
        expect(
          (d27.internalRemarks, d27.status),
          ('only the 27th', 'postponed'),
        );
      },
    );

    testWidgets(
      "the Calendar's work popup saves to the line AND the booking (the line kept its old details before)",
      (t) async {
        final bookings = _Bookings([_oneLine()]);
        await _pumpCalendar(t, bookings, DateTime(2026, 12, 28));
        await t.tap(find.text('Day'));
        await t.pumpAndSettle();
        await t.ensureVisible(find.text('Lead One'));
        await t.pumpAndSettle();
        await t.tap(find.text('Lead One'));
        await t.pumpAndSettle();
        await t.tap(find.text('Edit').first);
        await t.pumpAndSettle();
        // it shows the booking's newest note, not the line's old one
        final notes = find.byWidgetPredicate(
          (w) => w is EditableText && w.controller.text == 'newest note',
        );
        expect(notes, findsOneWidget);
        await t.enterText(notes, 'typed in the calendar');
        final outfit = find.byWidgetPredicate(
          (w) => w is EditableText && w.controller.text == 'LEHENGA',
        );
        await t.enterText(outfit, 'GOWN');
        // (the test font is wider than the real one and pushes the popup's buttons past its edge: press Save itself)
        final save = find.ancestor(
          of: find.descendant(
            of: find.byType(Dialog),
            matching: find.text('Save'),
          ),
          matching: find.byType(FilledButton),
        );
        t.widget<FilledButton>(save).onPressed!();
        await t.pumpAndSettle();
        final out = bookings.saved.single;
        final line = out.bookingItems.single;
        expect(
          (out.internalRemarks, line.internalRemarks),
          ('typed in the calendar', 'typed in the calendar'),
        );
        expect((out.outfitDetails, line.outfitDetails), ('GOWN', 'GOWN'));
        expect(
          out.outfitLooks.single.outfitDetails,
          'GOWN',
          reason: 'the artists read the look',
        );
        expect(
          out.outfitLooks.single.mapUrl,
          'https://maps.example/venue',
          reason: "the look keeps its place",
        );
        expect((out.status, line.status), ('confirmed', 'confirmed'));
        expect(
          out.displayEntries.single.internalRemarks,
          'typed in the calendar',
        );
      },
    );
  });

  test(
    "accepting a request confirms the booking and each work that had its own status",
    () {
      final w = _twoDates().withOneWorkPerItem();
      final pending = w.copyWith(
        status: 'pending',
        bookingItems: [
          w.bookingItems[0].copyWith(status: 'pending'),
          w.bookingItems[1],
        ],
      );
      expect(pending.displayEntries.map((e) => e.status), [
        'pending',
        'pending',
      ]);
      final accepted = pending.withStatusForAllWorks('confirmed');
      expect(accepted.status, 'confirmed');
      expect(accepted.bookingItems.map((i) => i.status), [
        'confirmed',
        '',
      ], reason: "a line without its own follows the booking");
      expect(accepted.displayEntries.map((e) => e.status), [
        'confirmed',
        'confirmed',
      ]);
    },
  );

  group("Manage Booking's package list", () {
    test('a line of the split booking links to the work it becomes', () {
      // one package on 26 + 27 Dec, and a second package on 28 Dec
      final b = _twoDates().withOneWorkPerItem().copyWith(
        bookingItems: [
          _twoDates().withOneWorkPerItem().bookingItems.first.copyWith(
            selectedDates: [DateTime(2026, 12, 26), DateTime(2026, 12, 27)],
          ),
          _twoDates().withOneWorkPerItem().bookingItems.first.copyWith(
            service: 'Party',
            selectedDates: [DateTime(2026, 12, 28)],
          ),
        ],
      );
      expect(b.datesShareOneRecord, isTrue);
      final split = b.withOneWorkPerItem();
      for (var line = 0; line < split.bookingItems.length; line++) {
        final id = b.workLineEntryId(line);
        expect(b.oneWorkPerItemIndex(id), line, reason: 'line $line ($id)');
        expect(
          _day(
            split.displayEntries
                .firstWhere((e) => e.id == b.oneWorkPerItemEntryId(id))
                .calendarDate,
          ),
          ['2026-12-26', '2026-12-27', '2026-12-28'][line],
        );
      }
      expect(
        b.workLineEntryId(1),
        'b1::0::1',
        reason: "the package's 2nd date, not the 2nd package",
      );
      expect(_twoDates().workLineEntryId(1), 'b1::0::1');
      expect(_twoDates().workLineEntryId(0), 'b1::0');
      expect(_oneLine().workLineEntryId(0), 'b2::0::0');
    });
  });

  group("the artist's My Works", () {
    final addons = [
      {'service': 'Guest makeup', 'amount': 2000, 'persons': 2},
    ];
    test(
      "a day of a booking of several works shows THAT day's work (status, map, outfit, notes, add-ons)",
      () {
        final w = _twoDates(addons: addons).withOneWorkPerItem();
        final edited = w.copyWith(
          bookingItems: [
            w.bookingItems[0],
            w.bookingItems[1].copyWith(
              internalRemarks: 'only the 27th',
              outfitDetails: 'GOWN',
              status: 'postponed',
            ),
          ],
        );
        final d27 = edited.forArtistDay('2026-12-27', 'e1');
        expect(d27.internalRemarks, 'only the 27th');
        expect(d27.status, 'postponed');
        expect(d27.mapUrl, 'https://maps.example/home-27');
        expect(d27.outfitLooks.single.outfitDetails, 'GOWN');
        expect(d27.addons, isEmpty, reason: "the add-ons are the 26th's");
        final d26 = edited.forArtistDay('2026-12-26', 'e1');
        expect(d26.internalRemarks, 'guest makeup on the 26th');
        expect(d26.addons.single.service, 'Guest makeup');
        expect(d26.mapUrl, 'https://maps.example/hall-26');
        // without lines: the day's own map
        expect(
          _twoDates().forArtistDay('2026-12-27', 'e1').mapUrl,
          'https://maps.example/home-27',
        );
        // lines made before details were kept per line: the booking's details
        final legacy = w.copyWith(
          bookingItems: [
            for (final it in w.bookingItems)
              it.copyWith(
                internalRemarks: '',
                staffInstructions: '',
                outfitDetails: '',
                mapUrl: '',
                requiredRoomDetail: '',
              ),
          ],
        );
        expect(
          legacy.forArtistDay('2026-12-27', 'e1').internalRemarks,
          'guest makeup on the 26th',
        );
      },
    );

    test(
      'add-ons are changed where they are kept, and a new one goes on the work of that day',
      () {
        final w = _twoDates(addons: addons).withOneWorkPerItem();
        final guest = w.bookingItems[0].addons.single;
        final removed = w.withAddonChange(remove: guest, line: 0);
        expect(removed.bookingItems[0].addons, isEmpty);
        expect(removed.totalPrice, w.totalPrice - 4000);
        final extra = BookingAddon(
          service: 'Hair extension',
          amount: 1500,
          persons: 1,
        );
        final added = w.withAddonChange(add: extra, line: 1);
        expect(added.bookingItems[1].addons.single.service, 'Hair extension');
        expect(added.addons, isEmpty);
        final one = _oneLine();
        final onBooking = one.withAddonChange(add: extra);
        expect(onBooking.addons.map((a) => a.service), ['Hair extension']);
        final changed = onBooking.withAddonChange(
          remove: onBooking.addons.single,
          add: extra.copyWith(persons: 2),
        );
        expect(changed.addons.single.persons, 2);
        expect(changed.totalPrice, one.totalPrice + 3000);
      },
    );

    test(
      "finishing a day's work completes only that work; the booking once every work is done",
      () {
        final w = _twoDates().withOneWorkPerItem();
        final after26 = w.completeArtistDay('2026-12-26', 'e1');
        expect(after26.bookingItems.map((i) => i.status), ['completed', '']);
        expect(after26.status, 'confirmed');
        final after27 = after26.completeArtistDay('2026-12-27', 'e1');
        expect(after27.bookingItems.map((i) => i.status), [
          'completed',
          'completed',
        ]);
        expect(after27.status, 'completed');
        // dates still sharing one record get their own lines first
        final shared = _twoDates().completeArtistDay('2026-12-27', 'e1');
        expect(
          shared.bookingItems.map(
            (i) => (_day(i.selectedDates.single), i.status),
          ),
          [('2026-12-26', ''), ('2026-12-27', 'completed')],
        );
        expect(shared.status, 'confirmed');
        // one work: the booking and its line, as before
        final one = _oneLine().completeArtistDay('2026-12-28', 'e1');
        expect(
          (one.status, one.bookingItems.single.status),
          ('completed', 'completed'),
        );
        // two works on one day by different artists: only hers
        final twoSlots = w.copyWith(
          bookingItems: [
            w.bookingItems[0],
            w.bookingItems[1].copyWith(
              selectedDates: [DateTime(2026, 12, 26)],
              assignedStaff: [
                BookingAssignment.fromJson(const {
                  'employeeId': 'e9',
                  'artistName': 'Other',
                }),
              ],
            ),
          ],
        );
        expect(
          twoSlots
              .completeArtistDay('2026-12-26', 'e1')
              .bookingItems
              .map((i) => i.status),
          ['completed', ''],
        );
      },
    );

    test('visit card: a closed day completes only the works whose lead has closed', () {
      final w = _twoDates().withOneWorkPerItem();
      final d26 = w.completeVisitDay('2026-12-26', {'e1'}, bookingDone: false)!;
      expect(d26.bookingItems.map((i) => i.status), ['completed', '']);
      expect(d26.status, 'confirmed');
      expect(d26.totalPrice, w.totalPrice);
      // the last day, every lead closed (the server says so): the booking too
      final d27 = d26.completeVisitDay('2026-12-27', {'e1'}, bookingDone: true)!;
      expect(d27.bookingItems.map((i) => i.status), ['completed', 'completed']);
      expect(d27.status, 'completed');
      // nothing to save: not her line to close, already saved, or already completed
      expect(w.completeVisitDay('2026-12-26', {'e2'}, bookingDone: false), isNull);
      expect(d26.completeVisitDay('2026-12-26', {'e1'}, bookingDone: false), isNull);
      expect(d27.completeVisitDay('2026-12-27', {'e1'}, bookingDone: true), isNull);
      // one work waits until the server says every lead is done
      expect(_oneLine().completeVisitDay('2026-12-28', {'e1'}, bookingDone: false), isNull);
      final one = _oneLine().completeVisitDay('2026-12-28', {'e1'}, bookingDone: true)!;
      expect((one.status, one.bookingItems.single.status), ('completed', 'completed'));
      // a cancelled work stays cancelled
      final cancelled = w.copyWith(
        bookingItems: [w.bookingItems[0], w.bookingItems[1].copyWith(status: 'cancelled')],
      );
      expect(
        cancelled.completeVisitDay('2026-12-27', {'e1'}, bookingDone: true)!.bookingItems[1].status,
        'cancelled',
      );
    });

    testWidgets(
      "the visit card: closing the 26th leaves the 27th's work to do",
      (t) async {
        final w = _twoDates().withOneWorkPerItem();
        final bookings = _Bookings([w]);
        await t.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              bookingProvider.overrideWith(() => bookings),
              workVisitServiceProvider.overrideWithValue(_Visits()),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: Scaffold(
                body: SingleChildScrollView(
                  child: WorkVisitCard(booking: w, day: '2026-12-26'),
                ),
              ),
            ),
          ),
        );
        // (the card's clock keeps ticking: step frames rather than wait for it to settle)
        Future<void> frames() async {
          for (var i = 0; i < 10; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
        }

        await frames();
        await t.enterText(find.byType(TextField), '1234');
        await t.testTextInput.receiveAction(TextInputAction.done);
        await frames();
        final out = bookings.saved.single;
        expect(out.bookingItems.map((i) => i.status), ['completed', '']);
        expect(out.status, 'confirmed', reason: 'the 27th is still to do');
        expect(out.staffInstructions, w.staffInstructions);
        await t.pumpWidget(const SizedBox());
      },
    );
  });
}

/// The day-of flow of the 26th: waiting for the client's closing code, then closed.
class _Visits extends WorkVisitService {
  _Visits() : super(Dio());

  static WorkDayState _state(String stage) => WorkDayState.fromJson({
    'day': '2026-12-26',
    'serverNow': '2026-12-26T06:00:00.000Z',
    'mine': 'e1',
    'completeBooking': false,
    'leads': [
      {
        'id': 'v1',
        'stage': stage,
        'leadId': 'e1',
        'leadName': 'Lead One',
        'arrivedAt': '2026-12-26T02:00:00.000Z',
        'completeRequestedAt': '2026-12-26T05:00:00.000Z',
        'review': {'artistRating': 5, 'makeupRating': 5, 'submittedAt': '2026-12-26T05:30:00.000Z'},
        if (stage == 'done') 'closedAt': '2026-12-26T06:00:00.000Z',
      },
    ],
  });

  @override
  Future<WorkDayState> getDay(String bookingId, String day) async => _state('review_pending');

  @override
  Future<WorkDayState> close(String id, String otp) async => _state('done');
}

/// A booking of ONE package line on 28 Dec whose booking-level fields are newer than its line's (an older calendar edit, or a
/// status set by accepting the request, wrote only the booking).
Booking _oneLine() => Booking.fromJson({
  '_id': 'b2',
  'bookingNumber': '2612100002',
  'customerName': 'Bride B',
  'phone': '',
  'status': 'confirmed',
  'packageId': 'pkg-hd',
  'service': 'HD',
  'eventSlot': 'mrng slot',
  'selectedDates': ['2026-12-28'],
  'bookingDate': '2026-12-28T00:00:00.000Z',
  'serviceStart': '2026-12-28T01:30:00.000Z',
  'serviceEnd': '2026-12-28T04:30:00.000Z',
  'totalPrice': 20000,
  'advanceAmount': 3000,
  'mapUrl': 'https://maps.example/venue',
  'outfitDetails': 'LEHENGA',
  'outfitLooks': <Map<String, dynamic>>[
    {
      'lookLabel': 'Bridal',
      'outfitDetails': 'LEHENGA',
      'mapUrl': 'https://maps.example/venue',
    },
  ],
  'staffInstructions': 'booking instructions',
  'internalRemarks': 'newest note',
  'assignedStaff': _team,
  'addons': <Map<String, dynamic>>[],
  'bookingItems': <Map<String, dynamic>>[
    {
      'packageId': 'pkg-hd',
      'service': 'HD',
      'eventSlot': 'mrng slot',
      'selectedDates': ['2026-12-28'],
      'totalPrice': 20000,
      'advanceAmount': 3000,
      'assignedStaff': _team,
      'outfitDetails': 'SAREE',
      'mapUrl': 'https://maps.example/venue',
      'staffInstructions': 'old instructions',
      'internalRemarks': 'old note',
      'status': 'pending',
      'startTime': '07:00',
      'endTime': '10:00',
    },
  ],
});

Future<void> _pumpCalendar(
  WidgetTester t,
  _Bookings bookings,
  DateTime focus,
) async {
  t.view.physicalSize = const Size(1400, 1100);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final original = FlutterError.onError;
  FlutterError.onError = (d) {
    // the test font is wider than the real one
    if (!d.toString().contains('overflowed')) original?.call(d);
  };
  addTearDown(() => FlutterError.onError = original);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) =>
            Scaffold(body: CalendarScreen(initialFocusDate: focus)),
      ),
    ],
  );
  await t.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        bookingProvider.overrideWith(() => bookings),
        employeesProvider.overrideWith((ref) async => const []),
        zonesProvider.overrideWith((ref) async => const []),
        statesProvider.overrideWith((ref) async => const []),
        regionsProvider.overrideWith((ref) async => const []),
        districtsProvider.overrideWith((ref) async => const []),
        allTrialsProvider.overrideWith((ref) async => const <Trial>[]),
        artistTrialsProvider.overrideWith((ref) async => const <Trial>[]),
        authSessionProvider.overrideWithValue(
          const AuthSession(
            token: 't',
            userId: 'u',
            name: 'U',
            email: 'u@x',
            role: 'admin',
            employeeId: '',
          ),
        ),
        calendarMarksProvider.overrideWith(
          (ref, range) async => CalendarMarks.fromJson(const {}),
        ),
      ],
      child: MaterialApp.router(
        theme: AppTheme.lightTheme,
        routerConfig: router,
      ),
    ),
  );
  await t.pumpAndSettle();
}
