import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/models/addon_service.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/models/blocked_date.dart';
import 'package:nizan_crm/core/models/pincode_lookup.dart';
import 'package:nizan_crm/core/models/service_package.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/allocation/data/allocation_models.dart';
import 'package:nizan_crm/features/allocation/presentation/widgets/allocation_sheet.dart';
import 'package:nizan_crm/features/allocation/presentation/widgets/artist_step.dart';
import 'package:nizan_crm/features/allocation/services/allocation_service.dart';
import 'package:nizan_crm/features/bookings/controllers/booking_provider.dart';
import 'package:nizan_crm/features/bookings/data/booking.dart';
import 'package:nizan_crm/features/bookings/presentation/screens/add_booking_screen.dart';
import 'package:nizan_crm/services/addon_service_service.dart';
import 'package:nizan_crm/services/blocked_date_service.dart';
import 'package:nizan_crm/services/district_service.dart';
import 'package:nizan_crm/services/package_service.dart';
import 'package:nizan_crm/services/pincode_service.dart';

// Add Booking's "Artist" step (2026-12-01): after the booking details, every team ranked for each package with the ERP's pick chosen;
// the executive keeps it, changes it (a reason asked), or leaves it for CRM — and the choice goes with the save. A salesperson chooses
// only at booking time (choosing again right after the save if her team was just taken); after that, CRM.

Finder _k(String key) => find.byKey(Key(key));
AuthSession _who(String role) => AuthSession(token: 't', userId: 'u', name: 'Sam', email: 'u@x', role: role);

Map<String, dynamic> _cand(String id, String name, String tier, {bool rec = false, String reason = '', Map<String, dynamic>? base, bool approval = false}) => {
      'teamId': id,
      'teamName': name,
      'lead': {'id': 'L$id', 'name': name.replaceFirst('Team ', '')},
      'assistants': [
        {'id': 'A$id', 'name': '${name.replaceFirst('Team ', '')}\'s assistant'},
      ],
      'tier': tier,
      'rank': 1,
      'recommended': rec,
      'reason': reason,
      'slots': [
        {'day': '2026-12-12', 'half': 'morning', 'used': 0, 'of': 2},
      ],
      'needsApproval': approval,
      'base': ?base,
    };

Map<String, dynamic> _unit(String key, String label, {bool autoOk = true, String? autoTeam = 't1', String autoReason = 'Starts a new route — prefers Kozhikode', List<Map<String, dynamic>>? candidates, String day = '2026-12-12', String start = '10:00'}) => {
      'unitKey': key,
      'label': label,
      'fingerprint': '$label|$day|$start',
      'days': [
        {'day': day, 'start': start, 'end': '12:00', 'half': 'morning', 'timeSet': true, 'place': {'label': 'Kozhikode', 'precision': 'pincode'}},
      ],
      'auto': {'ok': autoOk, 'teamId': autoOk ? autoTeam : null, 'reason': autoReason},
      'candidates': candidates ??
          [
            _cand('t1', 'Team Nihala', 'new_route', rec: true, reason: 'Starts a new route — prefers Kozhikode'),
            _cand('t2', 'Team Irfana', 'new_route', reason: 'Starts a new route — next in rotation'),
            _cand('t3', 'Team Sandra', 'blocked', reason: 'Already on #2611 9:00 AM–11:00 AM'),
          ],
    };

Map<String, dynamic> _draft({List<Map<String, dynamic>>? units, bool canForce = false, Map<String, dynamic>? day}) => {
      'on': true,
      'auto': true,
      'canPick': true,
      'canForce': canForce,
      'units': units ?? [_unit('i:0', 'Bridal Makeup')],
      'day': ?day,
    };

DioException _refusal(int status, Map<String, dynamic> body) => DioException(requestOptions: RequestOptions(path: '/x'), response: Response(requestOptions: RequestOptions(path: '/x'), statusCode: status, data: body), type: DioExceptionType.badResponse);

class _FakeAlloc extends AllocationService {
  _FakeAlloc() : super(Dio());
  Map<String, dynamic> Function(Map<String, dynamic> draft) draftScript = (_) => _draft();
  final drafts = <Map<String, dynamic>>[];
  Map<String, dynamic> pickOpts = {};
  final picks = <({List<Map<String, dynamic>> picks, bool conflicts})>[];
  Object? Function(int call)? pickScript;
  final left = <String>[];

  @override
  Future<DraftCandidates> draftCandidates(Map<String, dynamic> draft) async {
    drafts.add(draft);
    return DraftCandidates.fromJson(draftScript(draft));
  }

  @override
  Future<BookingAllocation> pickOptions(String bookingId) async => BookingAllocation.fromJson(pickOpts);
  @override
  Future<Map<String, dynamic>> pickAtBooking({required String bookingId, String? updatedAt, required List<Map<String, dynamic>> picks, bool confirmConflicts = false}) async {
    this.picks.add((picks: picks, conflicts: confirmConflicts));
    final err = pickScript?.call(this.picks.length);
    if (err != null) throw AllocationRefusal.of(AppException(err)) ?? err;
    return {
      'results': [
        {'unitKey': 'i:0', 'teamName': 'Team Irfana', 'pending': false},
      ],
    };
  }

  @override
  Future<void> leaveForCrm(String bookingId, {List<String> unitKeys = const []}) async => left.add(bookingId);

  final dayViews = <String>[];
  @override
  Future<DayView> dayView(String day, {String districtId = '', String pincode = ''}) async {
    dayViews.add(day);
    return DayView.fromJson({
      'day': day,
      'on': true,
      'region': {'id': 'R1', 'name': 'Calicut'},
      'summary': {'planned': 6, 'booked': 2, 'free': 4},
      'teams': [
        {
          'id': 't1', 'name': 'Team Nihala', 'regionName': 'Calicut', 'sameRegion': true, 'lead': {'name': 'Nihala'}, 'status': 'has_room', 'used': 1, 'of': 3,
          'slots': [
            {'key': 'M1', 'half': 'morning', 'job': {'start': '07:00', 'end': '09:00', 'place': 'Feroke', 'package': 'Bridal Makeup'}},
            {'key': 'M2', 'half': 'morning', 'job': null},
            {'key': 'E1', 'half': 'evening', 'job': null},
          ],
        },
        {
          'id': 't3', 'name': 'Team Sandra', 'regionName': 'South', 'sameRegion': false, 'lead': {'name': 'Sandra'}, 'status': 'has_room', 'used': 1, 'of': 3,
          'slots': [
            {'key': 'M1', 'half': 'morning', 'job': {'start': '10:00', 'end': '12:00', 'place': 'Kollam', 'package': 'Reception'}},
          ],
        },
      ],
    });
  }
}

/// The step on its own, as Add Booking shows it; what it saved lands in [saved].
class _Host extends StatefulWidget {
  const _Host({required this.initial});
  final DraftCandidates initial;
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  ArtistChoice? saved;
  int backs = 0;
  @override
  Widget build(BuildContext context) => Column(children: [
        Text('backs:$backs', key: const Key('backs')),
        Expanded(
          child: ArtistStep(
            draft: const {'pincode': '673001', 'selectedDates': ['2026-12-12']},
            initial: widget.initial,
            summary: 'Amina K · 12 Dec',
            onBack: () => setState(() => backs++),
            onSave: (c) async => setState(() => saved = c),
          ),
        ),
      ]);
}

Future<_FakeAlloc> _pump(WidgetTester t, Widget child, {_FakeAlloc? f, AuthSession? who, Size size = const Size(1200, 1800)}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final fake = f ?? _FakeAlloc();
  await t.pumpWidget(ProviderScope(
    overrides: [
      allocationServiceProvider.overrideWithValue(fake),
      authSessionProvider.overrideWithValue(who ?? _who('sales')),
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: Scaffold(body: child)),
  ));
  await t.pumpAndSettle();
  return fake;
}

ArtistChoice? _saved(WidgetTester t) => t.state<_HostState>(find.byType(_Host)).saved;

/// The step for a booking over two days.
class _HostDays extends StatelessWidget {
  const _HostDays();
  @override
  Widget build(BuildContext context) => ArtistStep(
        draft: const {'pincode': '673001', 'selectedDates': ['2026-12-12', '2026-12-13']},
        initial: DraftCandidates.fromJson(_draft()),
        onBack: () {},
        onSave: (_) async {},
      );
}

void main() {
  test('what the server sends reads into the models', () {
    final d = DraftCandidates.fromJson(_draft(units: [
      _unit('i:0', 'Bridal Makeup', candidates: [_cand('t1', 'Team Nihala', 'new_route', rec: true, base: {'known': true, 'km': 24, 'minutes': 35, 'near': false})]),
    ]));
    final u = d.units.single;
    expect([d.on, d.canPick, d.canForce, u.fingerprint, u.autoOk, u.autoTeamId], [true, true, false, 'Bridal Makeup|2026-12-12|10:00', true, 't1']);
    expect([u.candidates.single.baseKm, u.candidates.single.baseMinutes, u.candidates.single.baseNear], [24, 35, false]);
    final r = ArtistPickResult.fromJson({
      'repick': true,
      'units': [
        {'unitKey': 'i:0', 'label': 'Bridal', 'status': 'assigned', 'teamName': 'Team Nihala'},
        {'unitKey': 'i:1', 'label': 'Reception', 'status': 'failed', 'code': 'ARTIST_CONFLICT', 'reason': 'taken'},
      ],
    })!;
    expect([r.repick, r.assignedTeams, r.anyFailed, r.anyLeft], [true, ['Team Nihala'], true, false]);
    expect(ArtistPickResult.fromJson(null), isNull);
    final team = ArtistTeamView.fromJson({'id': 't1', 'name': 'Team Irfana', 'lead': {'id': 'L', 'name': 'Irfana'}, 'base': {'pincode': '673631', 'label': 'Feroke, Kozhikode', 'lat': 11.18, 'lng': 75.84}});
    expect([team.basePincode, team.baseLabel, team.basePlaced], ['673631', 'Feroke, Kozhikode', true]);
    expect(ArtistTeamView.fromJson({'id': 't', 'name': 'x', 'lead': {'id': 'L', 'name': 'y'}}).basePlaced, isFalse);
    expect(AllocationSettings.fromJson({'baseLocation': 'on'}).baseLocation, 'on');
    final pin = PincodeLookup.fromJson({'code': '560034', 'found': false, 'source': 'none', 'via': 'post_office', 'postal': {'area': 'Koramangala', 'district': 'Bangalore', 'state': 'Karnataka'}});
    expect([pin.postalLine, pin.via], ['Koramangala, Bangalore, Karnataka', 'post_office']);
  });

  test('a salesperson chooses the artist at booking time, never changes it later on Manage Booking; CRM does both', () {
    final sales = Access.of(_who('sales'));
    expect([sales.canPickArtistAtBooking, sales.canEditBookingArtists, sales.canAllocateArtists], [true, false, false]);
    final crm = Access.of(_who('crm'));
    expect([crm.canPickArtistAtBooking, crm.canEditBookingArtists], [true, true]);
    final artist = Access.of(_who('artist'));
    expect(artist.canPickArtistAtBooking, isFalse);
  });

  group('the Artist step', () {
    testWidgets('the ERP\'s pick is chosen; Save sends it with its fingerprint — no reason asked', (t) async {
      await _pump(t, _Host(initial: DraftCandidates.fromJson(_draft())));
      expect(_k('artist_step'), findsOneWidget);
      expect(find.text('Choose the artist'), findsOneWidget);
      expect(_k('as_chosen_i:0'), findsOneWidget);
      expect(find.textContaining('The ERP chose Team Nihala'), findsOneWidget);
      await t.tap(_k('as_save'));
      await t.pumpAndSettle();
      final c = _saved(t)!;
      expect(c.picks.single, {'unitKey': 'i:0', 'fingerprint': 'Bridal Makeup|2026-12-12|10:00', 'teamId': 't1'});
      expect([c.leave, c.confirmConflicts], [<String>[], false]);
    });

    testWidgets('changing to another team asks why; the reason and the assistants taken off go with it', (t) async {
      await _pump(t, _Host(initial: DraftCandidates.fromJson(_draft())));
      await t.tap(_k('as_change_i:0'));
      await t.pumpAndSettle();
      await t.tap(_k('alloc_cand_i:0_t2'));
      await t.pumpAndSettle();
      expect(find.text('Why Team Irfana rather than the suggestion?'), findsOneWidget);
      await t.tap(_k('as_save'));
      await t.pumpAndSettle();
      expect(_saved(t), isNull, reason: 'a reason is needed first');
      expect(t.widget<Text>(_k('as_error')).data, contains('Say why Team Irfana'));
      await t.tap(_k('as_reason_i:0_0'));
      await t.tap(_k('as_asst_i:0_At2'));
      await t.pumpAndSettle();
      await t.tap(_k('as_save'));
      await t.pumpAndSettle();
      expect(_saved(t)!.picks.single, {'unitKey': 'i:0', 'fingerprint': 'Bridal Makeup|2026-12-12|10:00', 'teamId': 't2', 'assistantIds': <String>[], 'overrideReason': 'Client asked for her'});
    });

    testWidgets('no clean pick: the list is open and Save waits for a choice; "Leave for CRM" sends it left', (t) async {
      final d = _draft(units: [_unit('i:0', 'Party makeup', autoOk: false, autoReason: 'No free artist has Kollam as a preferred location')]);
      await _pump(t, _Host(initial: DraftCandidates.fromJson(d)));
      expect(find.textContaining('No automatic choice: No free artist has Kollam'), findsOneWidget);
      expect(_k('alloc_cand_i:0_t1'), findsOneWidget, reason: 'the list is open');
      expect(t.widget<FilledButton>(_k('as_save')).onPressed, isNull);
      await t.tap(_k('as_leave_i:0'));
      await t.pumpAndSettle();
      expect(_k('as_left_i:0'), findsOneWidget);
      await t.tap(_k('as_save'));
      await t.pumpAndSettle();
      expect([_saved(t)!.picks, _saved(t)!.leave], [<Map<String, dynamic>>[], ['i:0']]);
    });

    testWidgets('"Save without artist" leaves every package; Back goes back to the details', (t) async {
      await _pump(t, _Host(initial: DraftCandidates.fromJson(_draft())));
      await t.tap(_k('as_back'));
      await t.pumpAndSettle();
      expect(find.text('backs:1'), findsOneWidget);
      await t.tap(_k('as_save_without'));
      await t.pumpAndSettle();
      expect([_saved(t)!.picks, _saved(t)!.leave], [<Map<String, dynamic>>[], ['i:0']]);
    });

    testWidgets('a team that is not free: a salesperson can\'t choose it; CRM can, after "assign anyway"', (t) async {
      final d = _draft(units: [_unit('i:0', 'Bridal Makeup', autoOk: false, autoReason: 'No team is free for it')]);
      await _pump(t, _Host(initial: DraftCandidates.fromJson(d)));
      expect(_k('alloc_cand_i:0_t3'), findsNothing, reason: 'sales never see a busy team to choose');
      expect(_k('as_show_all_i:0'), findsNothing, reason: 'nothing more to show them');
      final crm = _draft(canForce: true, units: [_unit('i:0', 'Bridal Makeup', autoOk: false, autoReason: 'No team is free for it')]);
      await _pump(t, _Host(initial: DraftCandidates.fromJson(crm)), who: _who('crm'));
      await t.tap(_k('as_show_all_i:0'));
      await t.pumpAndSettle();
      await t.tap(_k('alloc_cand_i:0_t3'));
      await t.pumpAndSettle();
      expect(find.text('Team Sandra is not free'), findsOneWidget);
      await t.tap(_k('as_force_yes'));
      await t.pumpAndSettle();
      await t.tap(_k('as_reason_i:0_1'));
      await t.pumpAndSettle();
      await t.tap(_k('as_save'));
      await t.pumpAndSettle();
      expect([_saved(t)!.picks.single['teamId'], _saved(t)!.confirmConflicts], ['t3', true]);
    });

    testWidgets('a full date: a salesperson can\'t save (the message says what to do); CRM gets the 4th-work team chosen', (t) async {
      final fullSales = _draft(units: [_unit('i:0', 'Bridal Makeup', autoOk: false, autoReason: 'x')], day: {'full': true, 'canBook': false, 'message': 'That date is fully booked (20/20). A 4th work is possible — Team Irfana at 10:00 AM. Ask CRM to book it.', 'units': []});
      await _pump(t, _Host(initial: DraftCandidates.fromJson(fullSales)));
      expect(find.textContaining('Ask CRM to book it'), findsOneWidget);
      await t.tap(_k('alloc_cand_i:0_t2'));
      await t.pumpAndSettle();
      expect(t.widget<FilledButton>(_k('as_save')).onPressed, isNull);
      expect(t.widget<OutlinedButton>(_k('as_save_without')).onPressed, isNull);
      final fullCrm = _draft(units: [_unit('i:0', 'Bridal Makeup', autoOk: false, autoReason: 'x')], day: {
        'full': true,
        'canBook': true,
        'message': 'A 4th work is possible — Team Irfana at 10:00 AM.',
        'units': [
          {'unitKey': 'i:0', 'fit': {'teamId': 't2', 'teamName': 'Team Irfana', 'lead': 'Irfana', 'assistants': [], 'reason': 'x', 'needsOk': true}, 'options': []},
        ],
      });
      await _pump(t, _Host(initial: DraftCandidates.fromJson(fullCrm)), who: _who('crm'));
      expect(_k('as_chosen_i:0'), findsOneWidget);
      expect(find.descendant(of: _k('as_chosen_i:0'), matching: find.text('Team Irfana')), findsOneWidget);
    });

    testWidgets('a phone: the step fits a 390-wide screen (the chosen team, the list, the reasons, the footer)', (t) async {
      await _pump(t, _Host(initial: DraftCandidates.fromJson(_draft())), size: const Size(390, 844));
      // the day's artists start folded on a phone (one line), so the package choice stays in view
      expect(find.text('M2 · Free'), findsNothing);
      expect(find.textContaining('2 of 6 slots booked'), findsOneWidget);
      await t.ensureVisible(_k('as_change_i:0'));
      await t.tap(_k('as_change_i:0'));
      await t.pumpAndSettle();
      await t.ensureVisible(_k('alloc_cand_i:0_t2'));
      await t.tap(_k('alloc_cand_i:0_t2'));
      await t.pumpAndSettle();
      expect(find.text('Why Team Irfana rather than the suggestion?'), findsOneWidget);
      expect(t.takeException(), isNull, reason: 'no overflow');
      expect(_k('as_save'), findsOneWidget);
      // opened: the slots fit the phone too
      await t.ensureVisible(_k('as_day_view_toggle'));
      await t.tap(_k('as_day_view_toggle'));
      await t.pumpAndSettle();
      expect(find.text('M2 · Free'), findsOneWidget);
      expect(t.takeException(), isNull, reason: 'no overflow with the day open');
    });

    testWidgets('two packages: choosing for the first asks again with it counted, and the second follows the new pick', (t) async {
      final two = [_unit('i:0', 'Bridal', start: '08:00'), _unit('i:1', 'Reception', start: '17:00')];
      final f = _FakeAlloc()
        ..draftScript = (d) {
          final assumed = (d['assume'] as List? ?? const []).cast<Map>();
          final firstIsIrfana = assumed.any((a) => a['unitKey'] == 'i:0' && a['teamId'] == 't2');
          // with Irfana on the morning, the ERP keeps her day one route: the evening goes to her too
          return _draft(units: [two[0], firstIsIrfana ? _unit('i:1', 'Reception', start: '17:00', autoTeam: 't2', autoReason: 'Same area as her 8:00 AM job') : two[1]]);
        };
      await _pump(t, _Host(initial: DraftCandidates.fromJson(_draft(units: two))), f: f);
      await t.tap(_k('as_change_i:0'));
      await t.pumpAndSettle();
      await t.tap(_k('alloc_cand_i:0_t2'));
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpAndSettle();
      expect(f.drafts.last['assume'], [
        {'unitKey': 'i:0', 'teamId': 't2'},
        {'unitKey': 'i:1', 'teamId': 't1'},
      ]);
      expect(find.descendant(of: _k('as_chosen_i:1'), matching: find.text('Team Irfana')), findsOneWidget, reason: 'the untouched package follows the ERP');
    });
  });

  group('the day\'s artists on the Artist step', () {
    testWidgets('every team\'s slots that day: booked ones show time · place · package (no client), free ones say so; the venue\'s region first', (t) async {
      final f = await _pump(t, _Host(initial: DraftCandidates.fromJson(_draft())));
      expect(_k('as_day_view'), findsOneWidget);
      expect(find.textContaining('2 of 6 slots booked, 4 free'), findsOneWidget);
      expect(find.text('M1 · 7:00 AM–9:00 AM · Feroke · Bridal Makeup'), findsOneWidget);
      expect(find.text('M2 · Free'), findsOneWidget);
      expect(find.text("CALICUT REGION (THE VENUE'S)"), findsOneWidget);
      expect(find.text('OTHER TEAMS'), findsOneWidget);
      // Nihala's team (the venue's region) is listed above Sandra's
      expect(t.getTopLeft(_k('as_dv_team_t1')).dy < t.getTopLeft(_k('as_dv_team_t3')).dy, isTrue);
      expect(f.dayViews, ['2026-12-12']);
    });

    testWidgets('a booking over several days: a day chip for each', (t) async {
      final f = _FakeAlloc();
      await _pump(
        t,
        const _HostDays(),
        f: f,
      );
      expect(_k('as_day_2026-12-12'), findsOneWidget);
      await t.tap(_k('as_day_2026-12-13'));
      await t.pumpAndSettle();
      expect(f.dayViews.last, '2026-12-13');
    });
  });

  group('choosing again right after the save (a team was just taken)', () {
    Map<String, dynamic> opts() => {
          'mode': 'suggest',
          'eligible': true,
          'canConfirm': true,
          'canForce': false,
          'bookingId': 'b1',
          'bookingNumber': 'BK-2701',
          'customerName': 'Second',
          'updatedAt': '2026-12-01T05:00:00.000Z',
          'units': [_unit('i:0', 'Bridal Makeup')..remove('auto')],
        };
    testWidgets('the at-booking routes are used; a clash is not forced for a salesperson; "Leave for CRM" tells CRM', (t) async {
      final f = _FakeAlloc()
        ..pickOpts = opts()
        ..pickScript = (n) => n == 1 ? _refusal(409, {'code': 'ARTIST_CONFLICT', 'message': 'Team Nihala: Already on #2611'}) : null;
      await _pump(t, Builder(builder: (context) => ElevatedButton(key: const Key('open'), onPressed: () => showAllocationSheet(context, bookingId: 'b1', atBooking: true, primaryLabel: 'Use this team', secondaryLabel: 'Leave for CRM', onSecondary: () => f.leaveForCrm('b1')), child: const Text('open'))), f: f);
      await t.tap(_k('open'));
      await t.pumpAndSettle();
      await t.tap(_k('alloc_confirm'));
      await t.pumpAndSettle();
      expect(find.text('Choose anyway?'), findsNothing);
      expect(t.widget<Text>(_k('alloc_error')).data, 'Team Nihala: Already on #2611', reason: 'sales may not assign anyway: the refusal is shown');
      expect(f.picks.single.conflicts, isFalse);
      await t.tap(_k('alloc_secondary'));
      await t.pumpAndSettle();
      expect(f.left, ['b1']);
    });

    testWidgets('only the packages still without a team are offered — never one already given at booking', (t) async {
      final two = opts();
      two['units'] = [
        {..._unit('i:0', 'Bride')..remove('auto'), 'current': {'leadId': 'Lt1', 'leadName': 'Nihala', 'teamId': 't1', 'teamName': 'Team Nihala'}},
        _unit('i:1', 'Reception', start: '17:00')..remove('auto'),
      ];
      final f = _FakeAlloc()..pickOpts = two;
      await _pump(t, Builder(builder: (context) => ElevatedButton(key: const Key('open'), onPressed: () => showAllocationSheet(context, bookingId: 'b1', atBooking: true, primaryLabel: 'Use this team'), child: const Text('open'))), f: f);
      await t.tap(_k('open'));
      await t.pumpAndSettle();
      expect(_k('alloc_unit_i:0'), findsNothing, reason: 'the Bride kept her team');
      expect(_k('alloc_unit_i:1'), findsOneWidget);
      await t.tap(_k('alloc_confirm'));
      await t.pumpAndSettle();
      expect(f.picks.single.picks.map((p) => p['unitKey']), ['i:1']);
    });
  });

  group('Add Booking with the Artist step', () {
    const pkg = ServicePackage(id: 'p1', name: 'Bridal Makeup', price: 20000, advanceAmount: 3000, description: '', regionPrices: [], districtPrices: []);

    Future<({_FakeAlloc alloc, _Bookings bookings})> open(WidgetTester t, {Map<String, dynamic> Function(Map<String, dynamic>)? draftScript, String role = 'sales', bool decideTime = true}) async {
      t.view.physicalSize = const Size(1200, 2600);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final alloc = _FakeAlloc();
      if (draftScript != null) alloc.draftScript = draftScript;
      final bookings = _Bookings();
      final router = GoRouter(routes: [
        GoRoute(path: '/', builder: (_, _) => const Scaffold(body: AddBookingScreen())),
        GoRoute(path: '/calendar', builder: (_, _) => const Scaffold(body: Text('calendar'))),
      ]);
      await t.pumpWidget(ProviderScope(
        overrides: <Override>[
          packagesProvider.overrideWith((ref) async => <ServicePackage>[pkg]),
          blockedDatesProvider.overrideWith((ref) async => <BlockedDate>[]),
          districtsProvider.overrideWith((ref) async => const []),
          addonServicesProvider.overrideWith((ref) async => <AddonService>[]),
          pincodeLookupProvider.overrideWith((ref, code) async => PincodeLookup.fromJson({'code': code, 'found': false, 'source': 'none'})),
          allocationServiceProvider.overrideWithValue(alloc),
          authSessionProvider.overrideWithValue(_who(role)),
          bookingProvider.overrideWith(() => bookings),
        ],
        child: MaterialApp.router(theme: AppTheme.lightTheme, routerConfig: router),
      ));
      await t.pumpAndSettle();
      // the client
      await t.enterText(find.widgetWithText(TextFormField, 'Full name'), 'Amina K');
      await t.enterText(find.widgetWithText(TextFormField, 'Phone'), '9876543210');
      await t.enterText(find.widgetWithText(TextFormField, 'Email'), 'amina@client.test');
      await t.enterText(find.widgetWithText(TextFormField, 'Venue / address'), 'Hall, Feroke');
      await t.enterText(find.widgetWithText(TextFormField, 'Pincode'), '673631');
      await t.pump(const Duration(milliseconds: 450));
      // one day, one package
      await t.ensureVisible(find.text('Add event day'));
      await t.tap(find.text('Add event day'));
      await t.pumpAndSettle();
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      final pkgField = find.ancestor(of: find.text('Choose package'), matching: find.byType(DropdownButtonFormField<String>));
      await t.ensureVisible(pkgField);
      await t.tap(pkgField);
      await t.pumpAndSettle();
      await t.tap(find.textContaining('Bridal Makeup ·').last);
      await t.pumpAndSettle();
      if (decideTime) {
        // the time is a decision now: "Time not fixed yet" (no 9:00 default ever reaches the allocation)
        await t.ensureVisible(find.text('Time not fixed yet'));
        await t.tap(find.text('Time not fixed yet'));
        await t.pumpAndSettle();
      }
      return (alloc: alloc, bookings: bookings);
    }

    testWidgets('Next shows the Artist step; Back keeps every detail; Save sends the choice with the booking', (t) async {
      final w = await open(t);
      expect(find.text('Next: Artist'), findsOneWidget);
      await t.tap(_k('ab_primary'));
      await t.pumpAndSettle();
      expect(_k('artist_step'), findsOneWidget);
      final sent = w.alloc.drafts.single;
      final item = (sent['bookingItems'] as List).single as Map;
      expect([sent['pincode'], item['service'], item['startTime'], item['timeNotFixed']], ['673631', 'Bridal Makeup', '', true]);
      expect(find.textContaining('Amina K'), findsWidgets, reason: 'the header says what is being booked');
      // back: nothing is lost
      await t.tap(_k('as_back'));
      await t.pumpAndSettle();
      expect(find.widgetWithText(TextFormField, 'Amina K'), findsOneWidget);
      await t.tap(_k('ab_primary'));
      await t.pumpAndSettle();
      await t.tap(_k('as_save'));
      await t.pumpAndSettle();
      expect(w.bookings.extras.single, {
        'artistAllocation': {
          'picks': [
            {'unitKey': 'i:0', 'fingerprint': 'Bridal Makeup|2026-12-12|10:00', 'teamId': 't1'},
          ],
          'leave': <String>[],
        },
      });
      expect(w.bookings.created.single.customerName, 'Amina K');
    });

    testWidgets('a package time nobody set stops "Next" — set it, or tick "Time not fixed yet" (no silent 9:00 AM)', (t) async {
      final w = await open(t, decideTime: false);
      expect(find.text('Set the time'), findsOneWidget);
      await t.tap(_k('ab_primary'));
      await t.pumpAndSettle();
      expect(find.textContaining('or tick "Time not fixed yet"'), findsWidgets);
      expect(w.alloc.drafts, isEmpty);
      expect(_k('artist_step'), findsNothing);
      t.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).hideCurrentSnackBar();
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Time not fixed yet'));
      await t.tap(find.text('Time not fixed yet'));
      await t.pumpAndSettle();
      await t.tap(_k('ab_primary'));
      await t.pumpAndSettle();
      expect(_k('artist_step'), findsOneWidget);
    });

    testWidgets('the allocation off: "Next" saves straight away, with no choice sent', (t) async {
      final w = await open(t, draftScript: (_) => {'on': false, 'units': []});
      await t.tap(_k('ab_primary'));
      await t.pumpAndSettle();
      expect(_k('artist_step'), findsNothing);
      expect(w.bookings.extras.single, isNull);
    });

    testWidgets('a login without the step (an accountant) saves as before', (t) async {
      final w = await open(t, role: 'accounts');
      expect(find.text('Next: Artist'), findsNothing);
      await t.tap(_k('ab_primary'));
      await t.pumpAndSettle();
      expect([w.alloc.drafts.length, w.bookings.extras.single], [0, null]);
    });
  });
}

/// The bookings store: records each create and what rode along with it.
class _Bookings extends BookingNotifier {
  final created = <Booking>[];
  final extras = <Map<String, dynamic>?>[];
  @override
  Future<List<Booking>> build() async => const [];
  @override
  Future<Booking> addBooking(Booking booking, {bool allowDuplicate = false, Map<String, dynamic>? extraBody}) async {
    created.add(booking);
    extras.add(extraBody);
    return Booking.fromJson({...booking.toJson(), '_id': 'new1', 'artistPick': {'units': [], 'repick': false}});
  }
}
