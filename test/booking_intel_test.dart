// Booking intelligence (2026-12-02): the heat calendar, the dead slots, the "Leads for open dates" worklist (WhatsApp line filled in,
// offered, waitlist), the rules, the date chip (one server call for a page of chips) and who sees what.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/booking_intel/data/booking_intel_models.dart';
import 'package:nizan_crm/features/booking_intel/data/intel_calendar_filter.dart';
import 'package:nizan_crm/features/booking_intel/presentation/booking_intel_screen.dart';
import 'package:nizan_crm/features/booking_intel/presentation/open_date_leads_tab.dart';
import 'package:nizan_crm/features/booking_intel/presentation/widgets/level_style.dart';
import 'package:nizan_crm/features/booking_intel/services/booking_intel_service.dart';
import 'package:nizan_crm/features/marketing/services/lead_report_service.dart' show leadLinkOpenerProvider;

AuthSession _who(String role) => AuthSession(token: 't', userId: 'u', name: 'Sam', email: 'u@x', role: role);

Map<String, dynamic> _cell(int planned, int booked) => {'planned': planned, 'booked': booked, 'free': planned > booked ? planned - booked : 0, 'over': booked > planned ? booked - planned : 0};
Map<String, dynamic> _region(String id, String name, int planned, int booked, String level, {int leads = 0}) => {
      'regionId': id,
      'regionName': name,
      'morning': _cell(planned - 1, booked > 0 ? booked - 1 : 0),
      'evening': _cell(1, booked > 0 ? 1 : 0),
      'total': _cell(planned, booked),
      'level': level,
      'leads': leads,
      'weighted': leads * 0.25,
      'expected': booked + leads * 0.25,
      'lastYear': 2,
    };

Map<String, dynamic> _day(String day, int daysOut, {String north = 'quiet', int nb = 1, String aus = ''}) => {
      'day': day,
      'daysOut': daysOut,
      'window': daysOut <= 7 ? 'last_minute' : 'act',
      'blocked': false,
      'auspicious': aus.isEmpty ? null : {'name': aus},
      'trials': 1,
      'outsourced': 0,
      'holds': 0,
      'all': _region('', '', 9, nb + 1, north == 'full' ? 'last_slots' : 'quiet', leads: 3),
      'regions': [_region('r1', 'Kerala North', 6, nb, north, leads: 2), _region('r2', 'Kerala South', 3, 1, 'quiet', leads: 1)],
      'teams': [
        {'id': 't1', 'name': 'Team Irfana', 'regionName': 'Kerala North', 'leave': null, 'morning': {'of': 2, 'used': 1, 'free': 1}, 'evening': {'of': 1, 'used': 0, 'free': 1}},
        {'id': 't2', 'name': 'Team Nihala', 'regionName': 'Kerala North', 'leave': 'none', 'morning': {'of': 0, 'used': 0, 'free': 0}, 'evening': {'of': 0, 'used': 0, 'free': 0}},
      ],
    };

// The bookings of the calendar's days (and the 30 days before): Meera's two packages (a confirmed Bridal on the 14th and a pending
// Reception on the 15th, Team Irfana, balance to collect), Ayesha's influencer website request on the 14th (nobody on it yet), Kala's
// cancelled Bridal on the 16th (a repeat client), and one booking in November (the days before).
final _worksJson = <String, dynamic>{
  'works': [
    {'id': 'w0', 'bookingId': 'b9', 'client': 'Old', 'day': '2026-11-20', 'half': 'morning', 'eventType': 'Bridal', 'status': 'confirmed', 'regionId': 'r1'},
    {
      'id': 'w1', 'bookingId': 'b1', 'bookingNumber': 'BK-1', 'client': 'Meera', 'day': '2026-12-14', 'half': 'morning', 'eventType': 'Bridal', 'status': 'confirmed', //
      'regionId': 'r1', 'districtId': 'd1', 'teamId': 't1', 'artistIds': ['a1'], 'artists': ['Irfana'], 'amount': 50000, 'advance': 10000, 'advanceVerified': true,
      'owed': 40000, 'salesPersonId': 's1', 'culture': 'Muslim',
    },
    {
      'id': 'w2', 'bookingId': 'b1', 'bookingNumber': 'BK-1', 'client': 'Meera', 'day': '2026-12-15', 'half': 'evening', 'eventType': 'Reception', 'status': 'pending', //
      'regionId': 'r1', 'districtId': 'd1', 'teamId': 't1', 'artistIds': ['a1'], 'artists': ['Irfana'], 'amount': 50000, 'advance': 10000, 'advanceVerified': true,
      'owed': 40000, 'salesPersonId': 's1', 'culture': 'Muslim',
    },
    {'id': 'w3', 'bookingId': 'b2', 'client': 'Ayesha', 'day': '2026-12-14', 'half': 'morning', 'eventType': 'Party', 'status': 'pending', 'regionId': 'r2', 'unassigned': true, 'influencer': true, 'website': true, 'amount': 8000},
    {'id': 'w4', 'bookingId': 'b3', 'client': 'Kala', 'day': '2026-12-16', 'half': 'morning', 'eventType': 'Bridal', 'status': 'cancelled', 'regionId': 'r1', 'teamId': 't1', 'artistIds': ['a1'], 'artists': ['Irfana'], 'repeat': true, 'amount': 30000},
  ],
  'teams': [
    {'id': 't1', 'name': 'Team Irfana', 'regionId': 'r1', 'people': [{'id': 'a1', 'name': 'Irfana'}, {'id': 'a3', 'name': 'Asha'}]},
    {'id': 't2', 'name': 'Team Nihala', 'regionId': 'r1', 'people': [{'id': 'a2', 'name': 'Nihala'}]},
  ],
  'districts': [{'id': 'd1', 'name': 'Kozhikode', 'regionId': 'r1'}],
  'salespeople': [{'id': 's1', 'name': 'Sam'}],
};

// a slot freed late on the 20th, with two leads who want that date (one 1 day later)
const _d1 = <String, dynamic>{
  'id': 'd1', 'kind': 'late_freed', 'day': '2026-12-20', 'half': 'morning', 'daysOut': 6, 'hot': true, 'regionId': 'r1', 'regionName': 'Kerala North', 'free': 1, //
  'planned': 6, 'status': 'open', 'waitlisted': 2, 'atRisk': 15000, 'leadCount': 2,
  'leads': [
    {'leadId': 'L1', 'name': 'Ayisha Rahman', 'phone': '9876543210', 'priority': 'Hot', 'day': '2026-12-20', 'daysAway': 0, 'offerable': true},
    {'leadId': 'L3', 'name': 'Nisha P.', 'phone': '9876500001', 'priority': 'Warm', 'day': '2026-12-21', 'daysAway': 1, 'offerable': true},
  ],
};

class _Fake extends BookingIntelService {
  _Fake({this.canEdit = true, this.unknownRegion = false}) : super(Dio());
  final bool canEdit;

  /// Live data: some teams/places have no region (id ''), and a region can come twice.
  final bool unknownRegion;
  final calls = <String>[];
  int statusCalls = 0;

  @override
  Future<IntelWorks> works({required String from, required String to}) async {
    calls.add('works:$from:$to');
    return IntelWorks.fromJson(_worksJson);
  }

  @override
  Future<IntelGrid> grid({required String from, required String to}) async {
    calls.add('grid:$from:$to');
    return IntelGrid.fromJson({
      'from': from,
      'to': to,
      'today': from,
      'regions': [
        {'id': 'r1', 'name': 'Kerala North'},
        {'id': 'r2', 'name': 'Kerala South'},
        if (unknownRegion) ...[
          {'id': '', 'name': ''},
          {'id': 'r1', 'name': 'Kerala North'},
        ],
      ],
      'days': [
        for (final d in [_day('2026-12-14', 0, north: 'last_slots', nb: 5, aus: 'Muhurtham'), _day('2026-12-15', 1), _day('2026-12-16', 2, north: 'full', nb: 6)])
          if (unknownRegion) {...d, 'regions': [...(d['regions'] as List), _region('', '', 4, 0, 'quiet')]} else d,
      ],
    });
  }

  @override
  Future<Map<String, DayStatus>> dayStatuses(List<DayStatusQuery> items) async {
    statusCalls += 1;
    return {
      for (final q in items)
        dayStatusKey(q): DayStatus.fromJson({
          'day': q.day,
          'level': 'last_slots',
          'free': 1,
          'planned': 6,
          'regionName': 'Kerala North',
          'regionKnown': true,
          'daysOut': 12,
          'alternatives': [
            {'day': '2026-12-27', 'level': 'quiet', 'free': 5},
          ],
        }),
    };
  }

  @override
  Future<DeadSlotList> deadSlots({String status = 'active', String kind = '', String regionId = ''}) async {
    calls.add('dead:$status:$kind');
    return DeadSlotList.fromJson({
      'sweptAt': '2026-12-14T10:00:00Z',
      'counts': {'late_freed': 1, 'quiet_day': 1, 'team_slot': 1},
      'items': [
        _d1,
        {'id': 'd2', 'kind': 'quiet_day', 'day': '2026-12-22', 'half': '', 'daysOut': 8, 'regionId': 'r2', 'regionName': 'Kerala South', 'free': 3, 'planned': 3, 'status': 'offered', 'atRisk': 45000, 'leadCount': 0, 'notes': [{'byName': 'Mira', 'action': 'offered', 'text': 'Instagram story'}]},
        {'id': 'd3', 'kind': 'team_slot', 'day': '2026-12-24', 'half': 'evening', 'daysOut': 10, 'teamName': 'Team Irfana', 'regionId': 'r1', 'regionName': 'Kerala North', 'free': 1, 'planned': 1, 'status': 'open', 'atRisk': 15000, 'leadCount': 0},
      ].where((i) => kind.isEmpty || i['kind'] == kind).toList(),
      'slotValue': {'value': 15000, 'from': 240, 'learned': true},
      'atRiskTotal': 75000,
      'regions': [{'id': 'r1', 'name': 'Kerala North'}, {'id': 'r2', 'name': 'Kerala South'}],
    });
  }

  @override
  Future<({int done, List<String> skipped})> actOnDeadSlots(List<String> ids, String action, {String note = ''}) async {
    calls.add('bulk:$action:${ids.join(',')}:$note');
    return (done: ids.length, skipped: const <String>[]);
  }

  @override
  Future<TodayBoard> today() async {
    calls.add('today');
    return TodayBoard.fromJson({
      'today': '2026-12-14',
      'slotValue': {'value': 15000, 'from': 240, 'learned': true},
      'atRisk': {'next7': 15000, 'next30': 75000},
      'openSlots': 3,
      'lateFreed': [_d1],
      'soon': [],
      'hotLastSlots': [
        {'leadId': 'H1', 'name': 'Hiba K.', 'phone': '9876511111', 'priority': 'Hot', 'day': '2026-12-18', 'daysOut': 4, 'level': 'last_slots', 'free': 1, 'planned': 6, 'regionName': 'Kerala North', 'regionKnown': true, 'offerable': true},
      ],
      'waitlistReady': [],
      'month': {'found': 10, 'filled': 4, 'filler': 2, 'expired': 2, 'fillRate': 0.75},
    });
  }

  @override
  Future<IntelResults> results({int weeks = 8}) async {
    calls.add('results:$weeks');
    return IntelResults.fromJson({
      'from': '2026-11-23',
      'to': '2026-12-20',
      'weeks': [
        {'week': '2026-11-30', 'found': 6, 'filled': 3, 'filler': 1, 'expired': 2, 'open': 0, 'fillRate': 0.67},
        {'week': '2026-12-07', 'found': 4, 'filled': 1, 'filler': 0, 'expired': 0, 'open': 3, 'fillRate': 1},
        {'week': '2026-12-14', 'found': 3, 'filled': 0, 'filler': 0, 'expired': 0, 'open': 3, 'fillRate': null},
      ],
      'totals': {'found': 13, 'filled': 4, 'filler': 1, 'expired': 2, 'open': 6, 'fillRate': 0.71},
      'slotValue': {'value': 15000, 'from': 240, 'learned': true},
      'atRiskAhead': 75000,
      'topOfferers': [{'name': 'Mira', 'count': 7}, {'name': 'Sam', 'count': 3}],
    });
  }

  IntelHealth healthNow = const IntelHealth(teams: 5);
  @override
  Future<IntelHealth> health() async => healthNow;

  @override
  Future<void> actOnDeadSlot(String id, String action, {String note = ''}) async => calls.add('act:$id:$action:$note');

  @override
  Future<void> sweep() async => calls.add('sweep');

  @override
  Future<OpenDateLeads> openDateLeads({String regionId = '', bool includeFull = false, String from = '', String to = ''}) async {
    calls.add('leads:$regionId:$includeFull');
    return OpenDateLeads.fromJson({
      'total': 2,
      'items': [
        {'leadId': 'L1', 'name': 'Ayisha Rahman', 'phone': '9876543210', 'priority': 'Hot', 'day': '2026-12-20', 'daysOut': 6, 'level': 'quiet', 'free': 5, 'planned': 6, 'regionName': 'Kerala North', 'regionKnown': true, 'lateFreed': true, 'assignedToName': 'Sam', 'offerable': true},
        {'leadId': 'L2', 'name': 'Fathima', 'phone': '9876500000', 'priority': 'Warm', 'day': '2026-12-16', 'daysOut': 2, 'level': 'full', 'free': 0, 'planned': 6, 'regionName': 'Kerala North', 'regionKnown': true, 'offerable': false, 'lastOfferedAt': '2026-12-13T10:00:00Z', 'offerCount': 2},
      ],
    });
  }

  @override
  Future<void> markOffered(String leadId, {String channel = '', String deadSlotId = ''}) async => calls.add(deadSlotId.isEmpty ? 'offered:$leadId' : 'offered:$leadId@$deadSlotId');

  @override
  Future<List<String>> setWaitlist(String leadId, String day, {bool on = true}) async {
    calls.add('wait:$leadId:$day:$on');
    return [day];
  }

  @override
  Future<IntelSettings> settings() async => IntelSettings.fromJson({
        'watchDays': 60, 'actDays': 30, 'lastMinuteDays': 7, 'teamSlotWithinDays': 30, 'quietShare': 0.6, 'quietWithinDays': 45, 'lateQuietShare': 0.5, 'lateQuietWithinDays': 14,
        'lateFreedDays': 21, 'lateFreedHotDays': 7, 'lastSlotsMax': 2, 'lastSlotsShare': 0.2, 'fillingShare': 0.5, 'offerCooldownDays': 3,
        'rates': {'Hot': 0.5, 'Warm': 0.25, 'Nurture': 0.1, 'Cold': 0}, 'learnRates': true, 'countTrials': true, 'alertsOn': false, 'canEdit': canEdit,
        'learnedRates': {'Hot': 0.45}, 'learnedFrom': {'Hot': 40},
      });

  Map<String, dynamic>? saved;
  @override
  Future<IntelSettings> saveSettings(Map<String, dynamic> body) async {
    saved = body;
    return settings();
  }

  @override
  Future<List<AuspiciousDayItem>> auspiciousDays({String from = '', String to = ''}) async => const [AuspiciousDayItem(day: '2026-12-14', name: 'Muhurtham')];
}

Future<_Fake> _pump(WidgetTester t, {String role = 'sales_manager', String tab = 'calendar', Size size = const Size(1280, 1400), _Fake? fake, List<Uri>? opened}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final f = fake ?? _Fake();
  await t.pumpWidget(ProviderScope(
    overrides: [
      bookingIntelServiceProvider.overrideWithValue(f),
      authSessionProvider.overrideWithValue(_who(role)),
      leadLinkOpenerProvider.overrideWithValue((uri) async {
        opened?.add(uri);
        return true;
      }),
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: BookingIntelScreen(initialTab: tab, today: DateTime(2026, 12, 14))),
  ));
  await t.pumpAndSettle();
  return f;
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('calendar: each day by level with its free slots; the auspicious star; a day opens its regions and teams', (t) async {
    final f = await _pump(t);
    expect(f.calls.first, 'grid:2026-12-14:2027-01-12', reason: '30 days from today');
    expect(f.calls, contains('works:2026-11-14:2027-01-12'), reason: 'the bookings of those days and the 30 before');
    expect(find.byKey(const Key('intel_day_2026-12-14')), findsOneWidget);
    expect(find.text('★'), findsWidgets);
    expect(find.text('3/9'), findsOneWidget, reason: 'all regions on the 14th: 3 of 9 free');
    await _tap(t, find.byKey(const Key('intel_day_2026-12-14')));
    expect(find.byKey(const Key('intel_day_title')), findsOneWidget);
    expect(find.text('Kerala North'), findsWidgets);
    expect(find.text('Team Irfana'), findsOneWidget);
    expect(find.text('On leave'), findsOneWidget);
  });

  testWidgets('calendar: one region at a time', (t) async {
    await _pump(t);
    await _tap(t, find.byKey(const Key('intel_region')));
    await t.tap(find.text('Kerala North').last);
    await t.pumpAndSettle();
    expect(find.text('1/6'), findsOneWidget, reason: 'Kerala North on the 14th: 1 of 6 free');
  });

  testWidgets('a region with no id ("Region not known") or a region sent twice does not break the region menus', (t) async {
    final f = await _pump(t, fake: _Fake(unknownRegion: true));
    expect(t.takeException(), isNull);
    await _tap(t, find.byKey(const Key('intel_region')));
    expect(find.text('Region not known'), findsWidgets);
    expect(find.text('Kerala North'), findsWidgets);
    await t.tap(find.text('Region not known').last);
    await t.pumpAndSettle();
    expect(find.text('4/4'), findsWidgets, reason: 'the places with no region: 4 of 4 free');
    await _tap(t, find.text('Leads for open dates'));
    await _tap(t, find.byKey(const Key('odl_region')));
    await t.tap(find.text('Region not known').last);
    await t.pumpAndSettle();
    expect(f.calls, contains('leads:none:false'), reason: 'the server gets "none" for leads with no region');
    expect(t.takeException(), isNull);
  });

  testWidgets('dead slots: freed late first; mark offered; filler work needs a note', (t) async {
    final f = await _pump(t, tab: 'slots');
    expect(find.text('Slot freed late · morning · urgent'), findsOneWidget);
    expect(find.textContaining('2 waitlisted'), findsOneWidget);
    expect(find.text('Mira: Instagram story'), findsOneWidget);
    await _tap(t, find.byKey(const Key('dead_offered_d1')));
    expect(f.calls, contains('act:d1:offered:'));
    await _tap(t, find.byKey(const Key('dead_filler_d3')));
    await _tap(t, find.byKey(const Key('dead_note_save')));
    expect(find.text('Write a few words'), findsOneWidget);
    await t.enterText(find.byKey(const Key('dead_note_text')), 'Portfolio shoot');
    await _tap(t, find.byKey(const Key('dead_note_save')));
    expect(f.calls, contains('act:d3:filler:Portfolio shoot'));
    await _tap(t, find.byKey(const Key('dead_kind_quiet_day')));
    expect(f.calls, contains('dead:active:quiet_day'));
  });

  testWidgets('leads for open dates: WhatsApp opens with the line for her date; offered; a full date offers the waitlist', (t) async {
    final opened = <Uri>[];
    final f = await _pump(t, tab: 'leads', opened: opened);
    expect(find.text('Ayisha Rahman'), findsOneWidget);
    expect(find.text('Slot freed'), findsOneWidget);
    await _tap(t, find.byKey(const Key('odl_wa_L1')));
    expect(opened.single.toString(), startsWith('https://wa.me/919876543210?text='));
    expect(Uri.decodeComponent(opened.single.query), contains('a slot just opened on 20 Dec'));
    await _tap(t, find.byKey(const Key('odl_offered_L1')));
    expect(f.calls, contains('offered:L1'));
    expect(find.text('Offered recently'), findsOneWidget, reason: 'Fathima was offered within 3 days');
    await _tap(t, find.byKey(const Key('odl_wait_L2')));
    expect(f.calls, contains('wait:L2:2026-12-16:true'));
  });

  test('the WhatsApp line uses only real numbers', () {
    OpenDateLead l(String level, int free) => OpenDateLead.fromJson({'leadId': 'x', 'name': 'Ayisha Rahman', 'day': '2026-12-20', 'level': level, 'free': free});
    expect(offerMessage(l('last_slots', 1)), 'Hello Ayisha, only 1 artist slot is left for 20 Dec. Shall I send the payment link to hold it today?');
    expect(offerMessage(l('last_slots', 2)), contains('only 2 artist slots are left'));
    expect(offerMessage(l('full', 0)), contains('first on our waitlist'));
    expect(offerMessage(l('quiet', 5)), contains('is still open with us'));
  });

  testWidgets('settings: percentages shown and saved as shares; a login that can\'t edit sees them read-only', (t) async {
    final f = await _pump(t, tab: 'settings');
    expect(find.textContaining('Hot 45% (40 leads)'), findsOneWidget);
    await t.enterText(find.byKey(const Key('intel_set_quietShare')), '70');
    await _tap(t, find.byKey(const Key('intel_set_alerts')));
    await _tap(t, find.byKey(const Key('intel_set_save')));
    expect(f.saved?['quietShare'], 0.7);
    expect(f.saved?['alertsOn'], true);
    expect((f.saved?['rates'] as Map)['Hot'], 0.5);
  });

  testWidgets('settings read-only for a sales executive', (t) async {
    await _pump(t, tab: 'settings', role: 'sales_executive', fake: _Fake(canEdit: false));
    expect(find.byKey(const Key('intel_set_save')), findsNothing);
    final field = t.widget<TextField>(find.byKey(const Key('intel_set_quietShare')));
    expect(field.enabled, isFalse);
  });

  testWidgets('date chips: a page of chips asks the server once; hidden from logins that can\'t see it', (t) async {
    final f = _Fake();
    Widget app(String role) => ProviderScope(
          overrides: [bookingIntelServiceProvider.overrideWithValue(f), authSessionProvider.overrideWithValue(_who(role))],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: Column(children: [
                for (final d in const ['2026-12-20', '2026-12-21', '2026-12-22']) DateLevelChip(query: (day: d, regionId: '', districtId: 'k1', pincode: '')),
              ]),
            ),
          ),
        );
    await t.pumpWidget(app('sales'));
    await t.pumpAndSettle();
    expect(find.text('Last slots · 1 free'), findsNWidgets(3));
    expect(f.statusCalls, 1);
    await t.pumpWidget(app('artist'));
    await t.pumpAndSettle();
    expect(find.text('Last slots · 1 free'), findsNothing);
  });

  group('calendar filters', () {
    String cardValue(WidgetTester t, String key) =>
        t.widgetList<Text>(find.descendant(of: find.byKey(Key('intel_kpi_$key')), matching: find.byType(Text))).first.data!;
    String dayCount(WidgetTester t, String day) => t.widget<Text>(find.byKey(Key('intel_day_count_$day'))).data!;
    List<String> cards(WidgetTester t) => [for (final k in ['total', 'confirmed', 'pending', 'cancelled']) cardValue(t, k)];

    testWidgets('status cards: bookings in the dates shown (a booking once), against the 30 days before; bookings and leads per day', (t) async {
      await _pump(t);
      expect(cards(t), ['3', '1', '1', '1'], reason: 'Meera (confirmed + pending package → confirmed), Ayesha pending, Kala cancelled');
      expect(t.widget<Text>(find.byKey(const Key('intel_kpi_trend'))).data, '200%', reason: '3 against 1 the 30 days before');
      expect(dayCount(t, '2026-12-14'), '2 bookings · 3 leads');
      expect(dayCount(t, '2026-12-15'), '1 booking · 3 leads');
      expect(find.text('Dec 14, 2026 – Jan 12, 2027'), findsOneWidget);
    });

    testWidgets('a status card filters by its status and Total takes it off; the chip says what is on', (t) async {
      await _pump(t);
      await _tap(t, find.byKey(const Key('intel_kpi_pending')));
      expect(cards(t), ['2', '0', '2', '0']);
      expect(dayCount(t, '2026-12-14'), '1 booking · 3 leads');
      expect(find.text('Status: Pending'), findsOneWidget);
      await _tap(t, find.byKey(const Key('intel_kpi_total')));
      expect(cards(t), ['3', '1', '1', '1']);
      expect(find.byKey(const Key('intel_chip_status')), findsNothing);
    });

    testWidgets('an artist\'s team: the day shows that team\'s free slots and only its bookings; a person counts their own works', (t) async {
      await _pump(t);
      await _tap(t, find.byKey(const Key('intel_f_artist')));
      await _tap(t, find.byKey(const Key('intel_f_artist_team_t1')));
      expect(find.text('2/3'), findsWidgets, reason: 'Team Irfana on the 14th: morning 1 of 2 free, evening 1 of 1');
      expect(dayCount(t, '2026-12-14'), '1 booking', reason: 'no leads line for one team');
      expect(find.text('Free slots of Team Irfana'), findsOneWidget);
      await _tap(t, find.byKey(const Key('intel_f_artist')));
      await _tap(t, find.byKey(const Key('intel_f_artist_person_a3')));
      expect(find.text('Free slots of Asha (Team Irfana)'), findsOneWidget);
      expect(cardValue(t, 'total'), '0', reason: 'Asha is on none of these works');
    });

    testWidgets('event type, search, region; Reset brings everything back', (t) async {
      await _pump(t);
      await _tap(t, find.byKey(const Key('intel_f_event')));
      await _tap(t, find.byKey(const Key('intel_f_event_bridal')).first); // a tick-box menu item carries its key on its inner button too
      await t.tapAt(const Offset(5, 5));
      await t.pumpAndSettle();
      expect(cards(t), ['2', '1', '0', '1']);
      await t.enterText(find.byKey(const Key('intel_search')), 'kala');
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();
      expect(cards(t), ['1', '0', '0', '1']);
      await _tap(t, find.byKey(const Key('intel_filters_reset')));
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();
      expect(cards(t), ['3', '1', '1', '1']);
      expect(t.widget<TextField>(find.byKey(const Key('intel_search'))).controller!.text, isEmpty);
      await _tap(t, find.byKey(const Key('intel_region')));
      await t.tap(find.text('Kerala South').last);
      await t.pumpAndSettle();
      expect(cards(t), ['1', '0', '1', '0'], reason: 'only Ayesha is in Kerala South');
    });

    testWidgets('quick "Quiet days": the other days grey out and their bookings leave the cards (no "vs before" then)', (t) async {
      await _pump(t);
      await _tap(t, find.byKey(const Key('intel_quick_quiet')));
      expect(cards(t), ['2', '1', '1', '0'], reason: 'the 16th (last slots) is out, and Kala with it');
      expect(find.byKey(const Key('intel_kpi_trend')), findsNothing);
      final dim = t.widget<Opacity>(find.ancestor(of: find.byKey(const Key('intel_day_2026-12-16')), matching: find.byType(Opacity)).first);
      expect(dim.opacity, lessThan(1));
    });

    testWidgets('Advanced filters: payment applied, counted on the button, a chip to take it off', (t) async {
      await _pump(t);
      await _tap(t, find.byKey(const Key('intel_filters_advanced')));
      expect(find.byKey(const Key('intel_filters_dialog')), findsOneWidget);
      await _tap(t, find.byKey(const Key('intel_dlg_pay_balanceDue')));
      await _tap(t, find.byKey(const Key('intel_dlg_apply')));
      expect(cards(t), ['1', '1', '0', '0'], reason: 'only Meera still owes');
      expect(find.descendant(of: find.byKey(const Key('intel_filters_advanced')), matching: find.text('1')), findsOneWidget);
      await _tap(t, find.descendant(of: find.byKey(const Key('intel_chip_payment')), matching: find.byIcon(Icons.close)));
      expect(cards(t), ['3', '1', '1', '1']);
    });

    testWidgets('a day lists its bookings under the filters; the arrows move the dates on by 30 days', (t) async {
      final f = await _pump(t);
      await _tap(t, find.byKey(const Key('intel_day_2026-12-14')));
      expect(find.text('Bookings · 2'), findsOneWidget);
      expect(find.byKey(const Key('intel_work_w1')), findsOneWidget);
      expect(find.text('Party · Morning · No artist yet · Influencer · Website request'), findsOneWidget);
      Navigator.of(t.element(find.byKey(const Key('intel_day_title')))).pop();
      await t.pumpAndSettle();
      await _tap(t, find.byKey(const Key('intel_span_next')));
      expect(f.calls, contains('grid:2027-01-13:2027-02-11'));
      expect(find.text('Jan 13 – Feb 11, 2027'), findsOneWidget);
    });

    testWidgets('phone: search and one Filters dialog with everything, full screen', (t) async {
      await _pump(t, size: const Size(390, 1600));
      await _tap(t, find.byKey(const Key('intel_filters_all')));
      expect(find.byKey(const Key('intel_filters_dialog')), findsOneWidget);
      expect(find.byKey(const Key('intel_dlg_region')), findsOneWidget);
      await _tap(t, find.byKey(const Key('intel_dlg_status_cancelled')));
      await _tap(t, find.byKey(const Key('intel_dlg_apply')));
      expect(cardValue(t, 'total'), '1');
      expect(t.takeException(), isNull);
    });
  });

  group('today, the dead-slot table, results, the data warning', () {
    testWidgets('Today opens first: the money at risk, then what to do in order, each slot with its leads ready to call', (t) async {
      final opened = <Uri>[];
      final f = await _pump(t, tab: '', opened: opened);
      expect(f.calls, contains('today'));
      expect(find.byKey(const Key('intel_today')), findsOneWidget);
      expect(find.text('₹15,000'), findsOneWidget, reason: 'at risk in the next 7 days');
      expect(find.text('₹75,000'), findsOneWidget);
      expect(find.text('75%'), findsOneWidget, reason: 'filled this month');
      expect(find.byKey(const Key('today_late')), findsOneWidget);
      expect(find.byKey(const Key('today_hot')), findsOneWidget);
      expect(find.byKey(const Key('today_soon')), findsNothing, reason: 'an empty section is not shown');
      expect(find.text('2 leads want it'), findsOneWidget);
      await _tap(t, find.byKey(const Key('sl_d1_L1_wa')));
      expect(Uri.decodeComponent(opened.single.query), contains('a slot just opened on 20 Dec'));
      await _tap(t, find.byKey(const Key('sl_d1_L3_wa')));
      expect(Uri.decodeComponent(opened.last.query), contains('an artist free on 20 Dec, close to your date (21 Dec)'));
      await _tap(t, find.byKey(const Key('sl_d1_L1_offered')));
      expect(f.calls, contains('offered:L1@d1'), reason: 'the offer marks the slot offered too');
      await _tap(t, find.byKey(const Key('tl_H1_offered')));
      expect(f.calls, contains('offered:H1'));
      await _tap(t, find.byKey(const Key('today_filler_d1')));
      await _tap(t, find.byKey(const Key('dead_note_save')));
      expect(find.text('Write a few words'), findsOneWidget);
    });

    testWidgets('dead slots by week with the money at risk; a row opens its leads; tick several → one action', (t) async {
      final f = await _pump(t, tab: 'slots');
      expect(find.textContaining('₹75,000 at risk'), findsOneWidget);
      expect(find.textContaining('One artist slot ≈ ₹15,000'), findsOneWidget);
      expect(find.textContaining('Ayisha Rahman', findRichText: true), findsNothing, reason: 'the leads open with the row');
      await _tap(t, find.byKey(const Key('dead_leads_d1')));
      expect(find.textContaining('Ayisha Rahman', findRichText: true), findsOneWidget);
      await _tap(t, find.byKey(const Key('dead_pick_d1')));
      await _tap(t, find.byKey(const Key('dead_pick_d3')));
      expect(find.text('2 selected'), findsOneWidget);
      await _tap(t, find.byKey(const Key('dead_bulk_offered')));
      expect(f.calls, contains('bulk:offered:d1,d3:'));
      expect(find.byKey(const Key('dead_bulk_bar')), findsNothing, reason: 'cleared after the action');
      await _tap(t, find.byKey(const Key('dead_region')));
      await t.tap(find.text('Kerala South').last);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('dead_d1')), findsNothing);
      expect(find.byKey(const Key('dead_d2')), findsOneWidget);
    });

    testWidgets('HR sees the dead slots and the money, but no lead names and no actions', (t) async {
      await _pump(t, tab: 'slots', role: 'hr');
      expect(find.byKey(const Key('dead_pick_d1')), findsNothing);
      expect(find.byKey(const Key('dead_offered_d1')), findsNothing);
      expect(find.textContaining('₹75,000 at risk'), findsOneWidget);
    });

    testWidgets('Results: the fill rate and week by week, newest first; the weeks can be changed', (t) async {
      final f = await _pump(t, tab: 'results');
      expect(find.text('71%'), findsOneWidget);
      expect(find.text('₹75k'), findsOneWidget);
      expect(find.byKey(const Key('results_week_2026-12-14')), findsOneWidget);
      expect(find.text('67%'), findsOneWidget);
      expect(find.text('Mira'), findsOneWidget);
      await _tap(t, find.text('4 weeks'));
      expect(f.calls, contains('results:4'));
    });

    testWidgets('the data warning: teams with no region are named, with the way to fix them; hidden when the data is right', (t) async {
      final f = _Fake()..healthNow = const IntelHealth(teams: 3, teamsNoRegion: [('t1', 'Team Irfana'), ('t2', 'Team Nihala')], regionsWithoutTeams: [('r9', 'Kerala Central', 12)]);
      await _pump(t, tab: 'today', role: 'admin', fake: f);
      expect(find.byKey(const Key('intel_data_warning')), findsOneWidget);
      expect(find.textContaining('2 of 3 artist teams have no region (Team Irfana, Team Nihala)'), findsOneWidget);
      expect(find.textContaining('Kerala Central: 12 booked works'), findsOneWidget);
      expect(find.byKey(const Key('intel_fix_regions')), findsOneWidget);
      await _pump(t, tab: 'today');
      expect(find.byKey(const Key('intel_data_warning')), findsNothing);
    });
  });

  testWidgets('phone: every tab lays out without overflow', (t) async {
    for (final tab in const ['today', 'calendar', 'slots', 'leads', 'results', 'settings']) {
      await _pump(t, tab: tab, size: const Size(390, 1600));
      expect(t.takeException(), isNull, reason: tab);
    }
  });
}
