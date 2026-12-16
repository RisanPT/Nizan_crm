import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/models/employee.dart';
import 'package:nizan_crm/core/models/trial.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/providers/trial_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/bookings/controllers/booking_provider.dart';
import 'package:nizan_crm/features/bookings/data/assignment_rules.dart';
import 'package:nizan_crm/features/bookings/data/booking.dart';
import 'package:nizan_crm/features/bookings/data/bride_calendar.dart';
import 'package:nizan_crm/features/bookings/presentation/screens/calendar_screen.dart';
import 'package:nizan_crm/features/bookings/presentation/widgets/bride_record_card.dart';
import 'package:nizan_crm/features/bookings/presentation/widgets/calendar_marks.dart';
import 'package:nizan_crm/features/hr/leave/presentation/widgets/leave_clash_warning.dart';
import 'package:nizan_crm/services/customer_service.dart';
import 'package:nizan_crm/services/district_service.dart';
import 'package:nizan_crm/services/employee_service.dart';
import 'package:nizan_crm/services/region_service.dart';
import 'package:nizan_crm/services/state_service.dart';
import 'package:nizan_crm/services/zone_service.dart';

// The CRM report's "Other points" 1, 2, 3 and 5 (2026-12-14): the bride record on her booking, her team on the client row and calendar
// entry, the leave clash warning, and the calendar's shoots + approved leave + export.

Map<String, dynamic> _person(String id, String name, {bool outsource = false}) => {'id': id, 'name': name, 'outsource': outsource};

final _teamJson = {
  'trial': [_person('a2', 'Chitra', outsource: true)],
  'makeup': [_person('a1', 'Anu')],
  'hair': [_person('a2', 'Chitra', outsource: true)],
  'draping': <Map<String, dynamic>>[],
  'others': <Map<String, dynamic>>[],
  'set': ['hair'],
};

class _FakeSvc extends BrideCalendarService {
  _FakeSvc() : super(Dio());
  final calls = <String>[];
  Map<String, dynamic>? saved;
  ({DateTime from, DateTime to, List<String> types, String artist, String format})? exported;

  @override
  Future<BrideRecord> saveBrideRecord(String bookingId, Map<String, dynamic> body) async {
    saved = body;
    calls.add('save $bookingId');
    return BrideRecord(bookingId: bookingId);
  }

  @override
  Future<(String, List<int>)> export({
    required DateTime from,
    required DateTime to,
    required List<String> types,
    required String artist,
    required String format,
  }) async {
    exported = (from: from, to: to, types: types, artist: artist, format: format);
    return ('Calendar.$format', <int>[1, 2, 3]);
  }
}

void main() {
  group('the rules', () {
    test('a team reads from the server and says itself in one line', () {
      final t = BrideTeam.fromJson(_teamJson);
      expect(t.line, 'Trial Chitra (outsource) · Makeup Anu · Hair Chitra (outsource)');
      expect(t.set, ['hair']);
      expect(BrideTeam.fromJson(null).isEmpty, isTrue);
      expect(BrideTeam.fromJson(const {}).line, '');
    });

    test('a leave covers its days; clashes come in day order', () {
      final l = CalendarLeave.fromJson({'id': 'l1', 'employeeId': 'a1', 'name': 'Anu', 'from': '2026-11-16', 'to': '2026-11-17'});
      expect([15, 16, 17, 18].map((d) => l.covers(DateTime(2026, 11, d, 14))), [false, true, true, false]);
      expect(l.dayPart, 'Full day');
      final c = LeaveClashes.fromJson({
        'name': 'Anu',
        'works': [
          {'day': '2026-11-17', 'client': 'Meera', 'bookingNumber': 'B-2'},
        ],
        'trials': [
          {'day': '2026-11-16', 'client': 'Riya', 'trialNumber': 'T-1', 'time': '10:00'},
        ],
        'shoots': [
          {'day': '2026-11-17', 'title': 'Reel'},
        ],
      });
      expect(c.items.map((i) => '${i.day.day} ${i.kind} ${i.title}'), ['16 trial Riya', '17 work Meera', '17 shoot Reel']);
    });

    test('the staff filter and the layers decide which shoots and leave show', () {
      final marks = CalendarMarks.fromJson({
        'shoots': [
          {
            'id': 's1',
            'date': '2026-11-19',
            'title': 'Reel',
            'crew': [
              {'employeeId': 'a2', 'name': 'Chitra'},
            ],
          },
        ],
        'leave': [
          {'id': 'l1', 'employeeId': 'a1', 'name': 'Anu', 'from': '2026-11-16', 'to': '2026-11-17'},
        ],
        'teams': {'b1': _teamJson},
      });
      CalendarMarks f(
        String staff, [
        Set<CalendarLayer> layers = const {CalendarLayer.shoots, CalendarLayer.leave},
        Set<String> a = const {},
      ]) => filterCalendarMarks(marks, layers: layers, staffFilter: staff, associateIds: a);
      expect([f('all').shoots.length, f('all').leave.length], [1, 1]);
      expect([f('a1').shoots.length, f('a1').leave.length], [0, 1]);
      expect([f('a2').shoots.length, f('a2').leave.length], [1, 0]);
      expect([f('unassigned').shoots.length, f('unassigned').leave.length], [0, 0]);
      expect(
        [
          f(kAssociatesFilter, const {}, {'a2'}).shoots.length,
        ],
        [0],
        reason: 'no layers on',
      );
      expect(
        [
          f(kAssociatesFilter, const {CalendarLayer.shoots}, {'a2'}).shoots.length,
        ],
        [1],
      );
      expect(f('a1', const {}).teams['b1']!.line, isNotEmpty, reason: 'teams stay whatever the layers');
    });

    test('a client row carries her team line', () {
      final row = ClientRow.fromJson({'_id': 'c1', 'name': 'Bride', 'email': 'b@x', 'teamLine': 'Makeup Anu', 'teamBookingId': 'b1'});
      expect([row.teamLine, row.teamBookingId], ['Makeup Anu', 'b1']);
      expect(ClientRow.fromJson({'_id': 'c2', 'name': 'X', 'email': 'x@x'}).teamLine, '');
    });
  });

  group('the bride record card', () {
    final record = BrideRecord.fromJson({
      'bookingId': 'b1',
      'bookingNumber': 'B-1',
      'bride': 'Meera',
      'instagramId': 'meera.bride',
      'outfitLink': 'https://drive.google.com/outfit',
      'ornamentsLink': '',
      'review': {'state': 'given', 'label': 'Given · 5★', 'stars': 5},
      'photos': {'state': 'pending', 'label': 'Pending — Editor on leave'},
      'team': _teamJson,
      'choices': [_person('a1', 'Anu'), _person('a2', 'Chitra', outsource: true)],
      'canEdit': true,
    });

    Future<_FakeSvc> open(WidgetTester t, {Size size = const Size(1440, 900), BrideRecord? r}) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final svc = _FakeSvc();
      await t.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            brideRecordProvider.overrideWith((ref, id) async => r ?? record),
            brideCalendarServiceProvider.overrideWithValue(svc),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(12),
                child: BrideRecordCard(bookingId: 'b1'),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      return svc;
    }

    for (final size in const [Size(390, 844), Size(1440, 900)]) {
      testWidgets('her team (team / outsource), review, photos and links — ${size.width.toInt()} px, no overflow', (t) async {
        await open(t, size: size);
        expect(t.takeException(), isNull);
        expect(find.descendant(of: find.byKey(const Key('bride_part_makeup')), matching: find.text('Anu')), findsOneWidget);
        expect(find.descendant(of: find.byKey(const Key('bride_part_hair')), matching: find.text('Outsource')), findsOneWidget);
        expect(find.descendant(of: find.byKey(const Key('bride_part_trial')), matching: find.text('Chitra')), findsOneWidget);
        expect(find.descendant(of: find.byKey(const Key('bride_part_draping')), matching: find.text('Not known yet')), findsOneWidget);
        expect(find.text('Given · 5★'), findsOneWidget);
        expect(find.text('Pending — Editor on leave'), findsOneWidget);
        expect(find.text('@meera.bride'), findsOneWidget);
        expect(find.descendant(of: find.byKey(const Key('bride_ornaments')), matching: find.text('Not added')), findsOneWidget);
      });
    }

    testWidgets('read only without the right: no Edit', (t) async {
      await open(t, r: BrideRecord.fromJson({'bookingId': 'b1', 'team': _teamJson, 'canEdit': false}));
      expect(find.byKey(const Key('bride_record_edit')), findsNothing);
    });

    testWidgets('Edit: the links, and who did a part — saved; a part left on "From the allocation" is sent as null', (t) async {
      final svc = await open(t);
      await t.tap(find.byKey(const Key('bride_record_edit')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('bride_record_dialog')), findsOneWidget);
      // hair was set by hand (Chitra) — it opens that way
      expect(t.widget<FilterChip>(find.byKey(const Key('bride_edit_hair_a2'))).selected, isTrue);
      await t.enterText(find.byKey(const Key('bride_edit_instagram')), '@meera.b');
      await t.enterText(find.byKey(const Key('bride_edit_ornaments')), 'https://drive.google.com/gold');
      await t.ensureVisible(find.byKey(const Key('bride_edit_draping_a1')));
      await t.tap(find.byKey(const Key('bride_edit_draping_a1')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('bride_edit_save')));
      await t.pumpAndSettle();
      expect(svc.calls, ['save b1']);
      expect(svc.saved, {
        'instagramId': '@meera.b',
        'outfitLink': 'https://drive.google.com/outfit',
        'ornamentsLink': 'https://drive.google.com/gold',
        'parts': {
          'makeup': null,
          'hair': ['a2'],
          'draping': ['a1'],
        },
      });
      expect(find.byKey(const Key('bride_record_dialog')), findsNothing);
    });
  });

  group('the leave clash warning', () {
    Future<void> open(WidgetTester t, LeaveClashes c) async {
      await t.pumpWidget(
        ProviderScope(
          overrides: <Override>[leaveClashesProvider.overrideWith((ref, id) async => c)],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(body: LeaveClashWarning(leaveId: 'l1')),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    testWidgets('lists the work, trial and shoot on the leave days', (t) async {
      await open(
        t,
        LeaveClashes.fromJson({
          'name': 'Anu',
          'works': [
            {'day': '2026-11-17', 'client': 'Meera', 'bookingNumber': 'B-2'},
          ],
          'shoots': [
            {'day': '2026-11-17', 'title': 'Reel', 'shootType': 'Reel'},
          ],
        }),
      );
      expect(find.byKey(const Key('leave_clash_warning')), findsOneWidget);
      expect(find.textContaining('Anu already has 2'), findsOneWidget);
      expect(find.text('17 Nov · Work · Meera (B-2)'), findsOneWidget);
      expect(find.text('17 Nov · Shoot · Reel (Reel)'), findsOneWidget);
    });

    testWidgets('says so when the days are free', (t) async {
      await open(t, const LeaveClashes(name: 'Anu'));
      expect(find.text('No work, trial or shoot on these days.'), findsOneWidget);
    });
  });

  group('the calendar: shoots, leave, teams, export', () {
    Map<String, dynamic> a(String id, String name) => {
      'employeeId': id,
      'artistName': name,
      'role': 'Lead Artist',
      'roleType': 'lead',
      'type': 'in-house',
    };
    final bookings = [
      Booking.fromJson({
        '_id': 'b1',
        'bookingNumber': 'BK-1',
        'customerName': 'Meera',
        'phone': '9895499872',
        'status': 'confirmed',
        'service': 'Bridal',
        'totalPrice': 10000,
        'advanceAmount': 1000,
        'selectedDates': ['2026-11-16'],
        'bookingDate': '2026-11-16T04:00:00.000Z',
        'serviceStart': '2026-11-16T04:00:00.000Z',
        'serviceEnd': '2026-11-16T08:00:00.000Z',
        'assignedStaff': [a('a1', 'Anu')],
        'bookingItems': <Map<String, dynamic>>[],
      }),
    ];
    final marks = CalendarMarks.fromJson({
      'shoots': [
        {
          'id': 's1',
          'date': '2026-11-19',
          'title': 'Brand reel',
          'time': '09:00 – 13:00',
          'crew': [
            {'employeeId': 'a2', 'name': 'Chitra'},
          ],
        },
      ],
      'leave': [
        {'id': 'l1', 'employeeId': 'a1', 'name': 'Anu', 'from': '2026-11-17', 'to': '2026-11-17'},
      ],
      'teams': {'b1': _teamJson},
    });
    Employee e(String id, String name) =>
        Employee.fromJson({'_id': id, 'name': name, 'artistRole': 'artist', 'type': 'in-house', 'status': 'active', 'phone': '90000$id'});

    Future<_FakeSvc> open(WidgetTester t, {Size size = const Size(1400, 1100), String? artistId}) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final original = FlutterError.onError;
      FlutterError.onError = (d) {
        if (!d.toString().contains('overflowed')) original?.call(d); // the test font is wider than the real one
      };
      addTearDown(() => FlutterError.onError = original);
      final svc = _FakeSvc();
      await t.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            bookingProvider.overrideWith(() => _Bookings(bookings)),
            employeesProvider.overrideWith((ref) async => [e('a1', 'Anu'), e('a2', 'Chitra')]),
            zonesProvider.overrideWith((ref) async => const []),
            statesProvider.overrideWith((ref) async => const []),
            regionsProvider.overrideWith((ref) async => const []),
            districtsProvider.overrideWith((ref) async => const []),
            allTrialsProvider.overrideWith((ref) async => const <Trial>[]),
            artistTrialsProvider.overrideWith((ref) async => const <Trial>[]),
            authSessionProvider.overrideWithValue(
              AuthSession(token: 't', userId: 'u', name: 'U', email: 'u@x', role: 'admin', employeeId: ''),
            ),
            calendarMarksProvider.overrideWith((ref, range) async => marks),
            brideCalendarServiceProvider.overrideWithValue(svc),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: CalendarScreen(initialFocusDate: DateTime(2026, 11, 16), initialArtistId: artistId),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      return svc;
    }

    final leavePill = find.byKey(const ValueKey('cal_leave_l1_2026-11-17'));
    final shootPill = find.byKey(const ValueKey('cal_shoot_s1'));

    testWidgets('Month: a slate leave pill and an amber shoot pill on their days; the key switches each off and on', (t) async {
      await open(t);
      expect(leavePill, findsOneWidget);
      expect(shootPill, findsOneWidget);
      expect(find.byKey(const Key('cal_layer_leave')), findsOneWidget);
      await t.tap(find.byKey(const Key('cal_layer_leave')));
      await t.pumpAndSettle();
      expect(leavePill, findsNothing);
      expect(shootPill, findsOneWidget);
      await t.tap(find.byKey(const Key('cal_layer_shoots')));
      await t.pumpAndSettle();
      expect(shootPill, findsNothing);
      await t.tap(find.byKey(const Key('cal_layer_leave')));
      await t.pumpAndSettle();
      expect(leavePill, findsOneWidget);
    });

    testWidgets('the staff filter: Chitra sees her shoot, not Anu\'s leave', (t) async {
      await open(t, artistId: 'a2');
      expect(shootPill, findsOneWidget);
      expect(leavePill, findsNothing);
    });

    testWidgets('a leave pill opens its details', (t) async {
      await open(t);
      await t.tap(leavePill);
      await t.pumpAndSettle();
      expect(find.text('Anu — on leave'), findsOneWidget);
      expect(find.text('17 Nov 2026'), findsOneWidget);
    });

    testWidgets('Day view: the leave card above the day\'s works, and the work says its team', (t) async {
      await open(t);
      await t.tap(find.text('Day'));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('cal_leave_card_l1')), findsOneWidget);
      expect(find.byKey(const ValueKey('cal_team_b1')), findsOneWidget);
      expect(
        t.widget<Text>(find.byKey(const ValueKey('cal_team_b1'))).data,
        'Trial Chitra (outsource) · Makeup Anu · Hair Chitra (outsource)',
      );
    });

    // (saving the file waits on the phone's share sheet, which never answers in a test: pump, never settle, after Export)
    testWidgets('Export: every type for the month on screen, as Excel', (t) async {
      final svc = await open(t);
      await t.tap(find.byKey(const Key('cal_export')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('cal_export_dialog')), findsOneWidget);
      await t.tap(find.text('Excel'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('cal_export_go')));
      await t.pump(const Duration(milliseconds: 300));
      expect(svc.exported!.types, ['works', 'trials', 'shoots', 'leave']);
      expect([svc.exported!.from, svc.exported!.to], [DateTime(2026, 11, 1), DateTime(2026, 11, 30)]);
      expect([svc.exported!.artist, svc.exported!.format], ['all', 'xlsx']);
    });

    testWidgets('Export: nothing picked → no Export; one type → just that one, as PDF', (t) async {
      final svc = await open(t);
      await t.tap(find.byKey(const Key('cal_export')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('cal_export_all')));
      await t.pumpAndSettle();
      expect(t.widget<FilledButton>(find.byKey(const Key('cal_export_go'))).onPressed, isNull);
      await t.tap(find.byKey(const Key('cal_export_leave')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('cal_export_go')));
      await t.pump(const Duration(milliseconds: 300));
      expect(
        [svc.exported!.types, svc.exported!.format],
        [
          ['leave'],
          'pdf',
        ],
      );
    });

    testWidgets('on a phone: the export button sits by the key, and the month opens', (t) async {
      await open(t, size: const Size(390, 844));
      expect(find.byKey(const Key('cal_export')), findsOneWidget);
      expect(find.byKey(const Key('cal_layer_shoots')), findsOneWidget);
    });

    testWidgets('on a phone, Day: the week strip dots a leave day (slate) and a shoot day (amber)', (t) async {
      await open(t, size: const Size(390, 844));
      await t.tap(find.text('Day'));
      await t.pumpAndSettle();
      Finder dot(Color c) => find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).shape == BoxShape.circle &&
            (w.decoration! as BoxDecoration).color == c,
      );
      expect(dot(kLeaveColor), findsOneWidget, reason: 'Anu on leave on the 17th');
      expect(dot(kShootColor), findsOneWidget, reason: 'the shoot on the 19th');
      await t.tap(find.byKey(const Key('cal_layer_leave')));
      await t.pumpAndSettle();
      expect(dot(kLeaveColor), findsNothing);
    });
  });
}

class _Bookings extends BookingNotifier {
  _Bookings(this.list);
  final List<Booking> list;
  @override
  FutureOr<List<Booking>> build() => list;
}
