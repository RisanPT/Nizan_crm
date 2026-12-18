// HRMS → Artist Training (/hr/artist-training): every photo / video rejected from the portfolio with the artist and the assistant on it,
// their details and their training since; filters; one person's page; assigning a training. Backend: GET /api/lms/artist-training.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/auth/app_role.dart';
import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/models/employee.dart';
import 'package:nizan_crm/core/routing/app_router.dart' show isRouteAllowed;
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/hr/artist_training/data/artist_training_models.dart';
import 'package:nizan_crm/features/hr/artist_training/presentation/artist_training_screen.dart';
import 'package:nizan_crm/features/hr/artist_training/presentation/artist_training_widgets.dart';
import 'package:nizan_crm/features/hr/artist_training/presentation/assign_training_dialog.dart';
import 'package:nizan_crm/features/hr/artist_training/service/artist_training_service.dart';
import 'package:nizan_crm/features/hr/lms/data/lms_models.dart';
import 'package:nizan_crm/features/hr/lms/service/lms_service.dart';
import 'package:nizan_crm/features/hr/shared/hr_ui.dart' show HrCard;
import 'package:nizan_crm/services/employee_service.dart';

Access _a(
  String role, {
  Set<String> granted = const {},
  bool deptHead = false,
  bool artistHead = false,
}) => Access(
  AppRole.fromString(role),
  granted,
  roleKey: role,
  isDepartmentHead: deptHead,
  artistHead: artistHead,
);

Map<String, dynamic> _person(
  String id,
  String name, {
  String role = 'artist',
  String state = 'none',
  Map<String, dynamic>? training,
  String phone = '',
  String code = '',
}) => {
  'id': id,
  'name': name,
  'artistRole': role,
  'roleLabel': role == 'assistant' ? 'Assistant' : 'Artist',
  'employeeCode': code,
  'department': 'Artist',
  'phone': phone,
  'photo': '',
  'joined': '2025-06-01',
  'active': true,
  'training': training,
  'trainingState': state,
};

final _anuTraining = {
  'id': 't1',
  'courseTitle': 'Flawless Base',
  'trainerName': 'Hasna Head',
  'day': '2026-12-10',
  'time': '10:00',
  'status': 'assigned',
  'statusLabel': 'Assigned',
};

Map<String, dynamic> _item(
  String id, {
  String type = 'video',
  List<Map<String, String>> reasons = const [
    {'key': 'look_finish', 'label': 'The look is not finished to our standard'},
  ],
  String note = '',
  required List<Map<String, dynamic>> people,
  String client = 'Amina K',
  String number = 'BK-1',
  bool untrained = true,
}) => {
  'id': id,
  'mediaType': type,
  'fileName': 'w-$id.${type == 'video' ? 'mp4' : 'jpg'}',
  'title': 'Final look',
  'picture': '',
  'link': 'https://www.dropbox.com/scl/fi/x/$id?rlkey=k',
  'bookingId': 'b-$id',
  'artistIds': [for (final p in people) p['id']],
  'status': 'rejected',
  'rejected': true,
  'rejection': {
    'reasons': reasons,
    'note': note,
    'byName': 'Cyra CD',
    'at': '2026-12-03T04:30:00.000Z',
  },
  'work': {
    'bookingId': 'b-$id',
    'bookingNumber': number,
    'client': client,
    'day': '2026-12-01',
  },
  'addedByName': 'Cyra CD',
  'people': people,
  'untrained': untrained,
};

Map<String, dynamic> _report({List<Map<String, dynamic>>? items, int? total}) {
  final list =
      items ??
      [
        _item(
          'v1',
          note: 'Base patchy, lips uneven',
          people: [
            _person('n1', 'Nihala P T', phone: '9000000001', code: 'NZ-0007'),
            _person(
              'a1',
              'Anu',
              role: 'assistant',
              state: 'open',
              training: _anuTraining,
              phone: '9000000002',
              code: 'NZ-0011',
            ),
          ],
        ),
        _item(
          'p1',
          type: 'image',
          reasons: [
            {'key': 'editing', 'label': 'Editing (colour, cuts, music)'},
          ],
          client: 'Fathima Z',
          number: 'BK-2',
          untrained: false,
          people: [
            _person(
              'f1',
              'Fida',
              state: 'done',
              training: {
                ..._anuTraining,
                'id': 't2',
                'courseTitle': 'Reels editing',
                'status': 'approved',
                'statusLabel': 'Finished',
              },
            ),
          ],
        ),
      ];
  return {
    'from': '2026-09-10',
    'to': '2026-12-08',
    'items': list,
    'total': total ?? list.length,
    'totals': {
      'rejected': 2,
      'videos': 1,
      'photos': 1,
      'people': 3,
      'artists': 2,
      'assistants': 1,
      'untrained': 1,
      'trainingOpen': 1,
      'trained': 1,
    },
    'reasons': [
      {
        'key': 'look_finish',
        'label': 'The look is not finished to our standard',
        'count': 1,
      },
      {'key': 'editing', 'label': 'Editing (colour, cuts, music)', 'count': 1},
    ],
    'people': [
      {
        'id': 'a1',
        'name': 'Anu',
        'roleLabel': 'Assistant',
        'count': 1,
        'trainingState': 'open',
      },
      {
        'id': 'f1',
        'name': 'Fida',
        'roleLabel': 'Artist',
        'count': 1,
        'trainingState': 'done',
      },
      {
        'id': 'n1',
        'name': 'Nihala P T',
        'roleLabel': 'Artist',
        'count': 1,
        'trainingState': 'none',
      },
    ],
    'coursesByReason': {
      'look_finish': [
        {
          'id': 'c2',
          'title': 'Flawless Base',
          'subject': 'Makeup',
          'reason': 'look_finish',
        },
      ],
      'editing': [
        {
          'id': 'c1',
          'title': 'Reels editing',
          'subject': 'Video',
          'reason': 'editing',
        },
      ],
      'other': [],
    },
  };
}

Map<String, dynamic> _personPage() => {
  'from': '2026-09-10',
  'to': '2026-12-08',
  'person': _person('n1', 'Nihala P T', phone: '9000000001', code: 'NZ-0007'),
  'counts': {'rejected': 1, 'videos': 1, 'photos': 0},
  'reasons': [
    {
      'key': 'look_finish',
      'label': 'The look is not finished to our standard',
      'count': 1,
    },
  ],
  'items': [(_report()['items'] as List).first],
  'trainings': [
    {
      'id': 't0',
      'courseTitle': 'Bridal basics',
      'trainerName': 'Hasna Head',
      'day': '2026-10-01',
      'status': 'approved',
      'statusLabel': 'Finished',
    },
  ],
  'trainingState': 'none',
  'improvement': {
    'state': 'done',
    'course': 'Bridal basics',
    'since': '2026-10-02',
    'days': 60,
    'before': 3,
    'after': 1,
    'verdict': 'better',
  },
  'suggested': [
    {
      'id': 'c2',
      'title': 'Flawless Base',
      'subject': 'Makeup',
      'reason': 'look_finish',
    },
  ],
};

class _Fake extends ArtistTrainingService {
  _Fake({this.report0}) : super(Dio());
  final Map<String, dynamic>? report0;
  final asked = <({AtPeriod period, AtFilter filter})>[];
  final people = <String>[];
  final assigned = <Map<String, Object?>>[];
  Object? assignError;

  @override
  Future<ArtistTrainingReport> report(AtPeriod p, AtFilter f) async {
    asked.add((period: p, filter: f));
    return ArtistTrainingReport.fromJson(report0 ?? _report());
  }

  @override
  Future<ArtistTrainingPerson> person(String employeeId, AtPeriod p) async {
    people.add(employeeId);
    return ArtistTrainingPerson.fromJson(_personPage());
  }

  @override
  Future<void> assignTraining({
    required String courseId,
    required String trainerId,
    required String traineeId,
    required DateTime date,
    String time = '',
    String notes = '',
    String portfolioItemId = '',
  }) async {
    if (assignError != null) throw assignError!;
    assigned.add({
      'course': courseId,
      'trainer': trainerId,
      'trainee': traineeId,
      'date': date,
      'time': time,
      'notes': notes,
      'item': portfolioItemId,
    });
  }
}

final _courses = [
  const Course(id: 'c1', title: 'Reels editing'),
  const Course(id: 'c2', title: 'Flawless Base'),
  const Course(id: 'c3', title: 'Accounts basics'),
  const Course(id: 'c4', title: 'Old course', active: false),
];
final _staff = [
  Employee.fromJson({
    '_id': 'h1',
    'name': 'Hasna Head',
    'department': 'Artist',
    'status': 'active',
  }),
  Employee.fromJson({
    '_id': 'a1',
    'name': 'Anu',
    'department': 'Artist',
    'status': 'active',
  }),
  Employee.fromJson({
    '_id': 'x1',
    'name': 'Gone Trainer',
    'department': 'Artist',
    'status': 'inactive',
  }),
];

Future<_Fake> _pump(
  WidgetTester t, {
  Access? access,
  Size size = const Size(1440, 1400),
  _Fake? fake,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({});
  final f = fake ?? _Fake();
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        artistTrainingServiceProvider.overrideWithValue(f),
        effectiveAccessProvider.overrideWithValue(access ?? _a('hr')),
        coursesProvider.overrideWith((ref) async => _courses),
        employeesProvider.overrideWith((ref) async => _staff),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const ArtistTrainingScreen(),
      ),
    ),
  );
  await t.pumpAndSettle();
  return f;
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f.first);
  await t.pumpAndSettle();
  await t.tap(f.first);
  await t.pumpAndSettle();
}

Finder _in(String key, Finder f) =>
    find.descendant(of: find.byKey(Key(key)), matching: f);

void main() {
  group('the models', () {
    test(
      'a rejected video: the file as the gallery shows it, the work, the artist and the assistant with their training',
      () {
        final r = ArtistTrainingReport.fromJson(_report());
        final v = r.items.first;
        expect(v.post.isVideo, isTrue);
        expect(v.post.isDropbox, isTrue);
        expect(v.post.client, 'Amina K');
        expect(v.post.rejection!.note, 'Base patchy, lips uneven');
        expect(v.reasonKeys, ['look_finish']);
        expect(v.work.bookingNumber, 'BK-1');
        expect(
          v.people.map(
            (p) => (p.name, p.roleLabel, p.isAssistant, p.trainingState),
          ),
          [
            ('Nihala P T', 'Artist', false, 'none'),
            ('Anu', 'Assistant', true, 'open'),
          ],
        );
        expect(v.people[1].training!.courseTitle, 'Flawless Base');
        expect(r.items[1].people.single.training!.isFinished, isTrue);
        expect(r.totals.untrained, 1);
        expect(
          r
              .coursesFor(['look_finish', 'editing', 'look_finish'])
              .map((c) => c.id),
          ['c2', 'c1'],
        );
        expect(r.coursesFor(['other']), isEmpty);
      },
    );

    test('one person, the period, the note a training gets', () {
      final p = ArtistTrainingPerson.fromJson(_personPage());
      expect(p.person.employeeCode, 'NZ-0007');
      expect(p.rejected, 1);
      expect(p.improvement!.verdict, 'better');
      expect(p.suggested.single.title, 'Flawless Base');
      expect(atLastDays(90, now: DateTime(2026, 12, 8, 15)), (
        from: '2026-09-10',
        to: '2026-12-08',
      ));
      final v = ArtistTrainingReport.fromJson(_report()).items.first;
      // 2026-12-17: the reasons only — the trainer (a fellow artist) reads it too: no bride, no booking number
      expect(
        atNoteFor(v),
        'For a rejected video: The look is not finished to our standard',
      );
    });

    test('who opens it and who assigns; the route follows the same rule', () {
      for (final a in [
        _a('hr'),
        _a('admin'),
        _a('artist_head'),
        _a('artist', artistHead: true),
        _a('sales', deptHead: true),
        _a('custom', granted: {'lms'}),
      ]) {
        expect(canSeeArtistTraining(a), isTrue, reason: a.roleKey);
        expect(
          isRouteAllowed('/hr/artist-training', a),
          isTrue,
          reason: a.roleKey,
        );
      }
      for (final a in [
        _a('artist'),
        _a('employee', granted: {'leave'}),
        _a('marketing_admin', granted: {'marketing'}),
      ]) {
        expect(canSeeArtistTraining(a), isFalse, reason: a.roleKey);
        expect(
          isRouteAllowed('/hr/artist-training', a),
          isFalse,
          reason: a.roleKey,
        );
      }
      expect(canAssignArtistTraining(_a('hr')), isTrue);
      expect(
        canAssignArtistTraining(_a('artist', artistHead: true)),
        isFalse,
      ); // the server's trainingController refuses her too
    });
  });

  for (final size in const [Size(1440, 1400), Size(390, 2000)]) {
    testWidgets(
      'at ${size.width.toInt()}: each rejected video with why, the work, the artist AND the assistant, their details and training',
      (t) async {
        final f = await _pump(t, size: size);
        expect(t.takeException(), isNull);
        expect(f.asked.single.filter, atNoFilter);
        expect(f.asked.single.period, atLastDays(90));
        expect(_in('at_kpi_rejected', find.text('2')), findsOneWidget);
        expect(find.text('Rejected · 1 video, 1 photo'), findsOneWidget);
        expect(find.text('2 artists · 1 assistant'), findsOneWidget);
        // the video: why, by whom, the work
        expect(
          _in(
            'at_item_v1',
            find.text('The look is not finished to our standard'),
          ),
          findsOneWidget,
        );
        expect(
          _in('at_item_v1', find.text('"Base patchy, lips uneven"')),
          findsOneWidget,
        );
        expect(
          _in('at_item_v1', find.text('Rejected by Cyra CD · 3 Dec 2026')),
          findsOneWidget,
        );
        expect(
          _in('at_item_v1', find.text('Amina K · #BK-1 · 1 Dec 2026')),
          findsOneWidget,
        );
        expect(_in('at_item_v1', find.text('Play the video')), findsOneWidget);
        expect(_in('at_item_p1', find.text('View the photo')), findsOneWidget);
        // the artist and the assistant on it, with their details
        expect(_in('at_person_v1_n1', find.text('Nihala P T')), findsOneWidget);
        expect(_in('at_person_v1_n1', find.text('Artist')), findsWidgets);
        expect(
          _in('at_person_v1_n1', find.text('NZ-0007 · Artist')),
          findsOneWidget,
        );
        expect(_in('at_person_v1_n1', find.text('9000000001')), findsOneWidget);
        expect(_in('at_person_v1_a1', find.text('Assistant')), findsOneWidget);
        expect(_in('at_person_v1_a1', find.text('9000000002')), findsOneWidget);
        // their training since
        expect(
          _in(
            'at_training_v1_n1',
            find.text('No training since this rejection'),
          ),
          findsOneWidget,
        );
        expect(
          _in(
            'at_training_v1_a1',
            find.text(
              'Flawless Base · Assigned · 10 Dec 2026, 10:00 · Trainer Hasna Head',
            ),
          ),
          findsOneWidget,
        );
        expect(
          _in(
            'at_training_p1_f1',
            find.text('Trained: Reels editing — finished'),
          ),
          findsOneWidget,
        );
        expect(
          _in('at_assign_v1_n1', find.text('Assign training')),
          findsOneWidget,
        );
        expect(
          _in('at_assign_v1_a1', find.text('Assign another')),
          findsOneWidget,
        );
        // the video first, the photo after (the server's order)
        expect(
          t.getTopLeft(find.byKey(const Key('at_item_v1'))).dy,
          lessThan(t.getTopLeft(find.byKey(const Key('at_item_p1'))).dy),
        );
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets('the filters and the period ask the server again', (t) async {
    final f = await _pump(t);
    await _tap(t, find.byKey(const Key('at_type_video')));
    expect(f.asked.last.filter.type, 'video');
    await _tap(t, find.byKey(const Key('at_reason_editing')));
    expect(f.asked.last.filter, (
      type: 'video',
      reason: 'editing',
      person: '',
      untrained: false,
    ));
    await _tap(t, find.byKey(const Key('at_untrained')));
    expect(f.asked.last.filter.untrained, isTrue);
    await _tap(t, find.byKey(const Key('at_person_filter')));
    await _tap(t, find.text('Anu · Assistant (1)').last);
    expect(f.asked.last.filter.person, 'a1');
    await _tap(t, find.byKey(const Key('at_type_all')));
    await _tap(t, find.byKey(const Key('at_reason_all')));
    expect(f.asked.last.filter, (
      type: '',
      reason: '',
      person: 'a1',
      untrained: true,
    ));
    await _tap(t, find.byKey(const Key('at_period_30')));
    expect(f.asked.last.period, atLastDays(30));
    expect(
      find.byKey(const Key('at_kpi_rejected')),
      findsOneWidget,
      reason: 'the figures stay up while a filter loads',
    );
  });

  testWidgets(
    'nothing rejected: says so; more than shown: says how to see the rest',
    (t) async {
      await _pump(
        t,
        fake: _Fake(
          report0: {
            ..._report(items: const []),
            'totals': const {},
          },
        ),
      );
      expect(
        find.textContaining('No photo or video was rejected in these days'),
        findsOneWidget,
      );
      await _pump(t, fake: _Fake(report0: _report(total: 140)));
      expect(
        find.textContaining('Showing the latest 2 of 140'),
        findsOneWidget,
      );
    },
  );

  testWidgets('not for an artist: says who it is for and asks nothing', (
    t,
  ) async {
    final f = await _pump(t, access: _a('artist'));
    expect(find.textContaining('Artist Training is for HR'), findsOneWidget);
    expect(f.asked, isEmpty);
  });

  testWidgets(
    'the Artist Head flag on an artist: sees everything, no Assign (the server would refuse)',
    (t) async {
      await _pump(t, access: _a('artist', artistHead: true));
      expect(find.byKey(const Key('at_item_v1')), findsOneWidget);
      expect(find.byKey(const Key('at_assign_v1_n1')), findsNothing);
      expect(find.byKey(const Key('at_details_v1_n1')), findsOneWidget);
    },
  );

  testWidgets(
    'assign from the artist on a rejected video: its course suggested and chosen, the note says which video, a trainer needed',
    (t) async {
      final f = await _pump(t);
      await _tap(t, find.byKey(const Key('at_assign_v1_n1')));
      expect(find.byKey(const Key('at_assign_dialog')), findsOneWidget);
      expect(find.text('Assign training — Nihala P T'), findsOneWidget);
      expect(find.text('Flawless Base  · suggested'), findsOneWidget);
      final notes = t.widget<TextField>(
        find.byKey(const Key('at_assign_notes')),
      );
      expect(
        notes.controller!.text,
        'For a rejected video: The look is not finished to our standard',
      );
      await _tap(t, find.byKey(const Key('at_assign_save')));
      expect(find.text('Choose the course and the trainer.'), findsOneWidget);
      expect(f.assigned, isEmpty);
      await _tap(t, find.byKey(const Key('at_assign_trainer')));
      expect(find.text('Gone Trainer'), findsNothing);
      await _tap(t, find.text('Hasna Head').last);
      await _tap(t, find.byKey(const Key('at_assign_save')));
      expect(f.assigned.single['course'], 'c2');
      expect(f.assigned.single['trainer'], 'h1');
      expect(f.assigned.single['trainee'], 'n1');
      expect(f.assigned.single['time'], '10:00');
      expect(
        f.assigned.single['item'],
        'v1',
        reason: 'the rejected video goes with it — she sees it on My Training',
      );
      final day = f.assigned.single['date'] as DateTime;
      final now = DateTime.now();
      expect(
        DateTime(day.year, day.month, day.day),
        DateTime(now.year, now.month, now.day).add(const Duration(days: 1)),
      );
      expect(find.byKey(const Key('at_assign_dialog')), findsNothing);
      expect(find.text('Training assigned to Nihala P T'), findsOneWidget);
      expect(f.asked.length, 2, reason: 'the list asked again');
    },
  );

  testWidgets(
    'assign for the assistant: the trainer list leaves her out; a refusal stays in the dialog',
    (t) async {
      final f = _Fake()
        ..assignError = Exception('Anu is not in your department');
      await _pump(t, fake: f);
      await _tap(t, find.byKey(const Key('at_assign_v1_a1')));
      expect(find.text('Assign training — Anu'), findsOneWidget);
      await _tap(t, find.byKey(const Key('at_assign_trainer')));
      expect(
        find.descendant(
          of: find.byType(Dialog).last,
          matching: find.text('Anu'),
        ),
        findsNothing,
      );
      await _tap(t, find.text('Hasna Head').last);
      await _tap(t, find.byKey(const Key('at_assign_save')));
      expect(find.byKey(const Key('at_assign_error')), findsOneWidget);
      expect(find.byKey(const Key('at_assign_dialog')), findsOneWidget);
    },
  );

  for (final size in const [Size(1440, 1400), Size(390, 2200)]) {
    testWidgets(
      'her page at ${size.width.toInt()}: details, what was rejected and why, where she stands, trainings, the videos',
      (t) async {
        final f = await _pump(t, size: size);
        await _tap(t, find.byKey(const Key('at_details_v1_n1')));
        expect(find.byKey(const Key('at_person_screen')), findsOneWidget);
        expect(f.people.single, 'n1');
        expect(find.text('Nihala P T — training'), findsOneWidget);
        expect(
          find.text('NZ-0007 · Artist · Joined 1 Jun 2025'),
          findsOneWidget,
        );
        expect(find.text('9000000001'), findsWidgets);
        expect(
          find.textContaining(
            '1 rejected in 10 Sep 2026 – 8 Dec 2026: 1 video, 0 photos',
          ),
          findsOneWidget,
        );
        expect(
          find.text('The look is not finished to our standard × 1'),
          findsOneWidget,
        );
        expect(
          _in('at_person_state', find.text('No training since this rejection')),
          findsOneWidget,
        );
        expect(
          find.text(
            'Fewer rejections after Bridal basics: 3 → 1 (60 days before vs since)',
          ),
          findsOneWidget,
        );
        expect(
          _in('at_person_suggested', find.text('Flawless Base')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('at_person_assign')), findsOneWidget);
        await t.scrollUntilVisible(
          find.byKey(const Key('at_item_v1')),
          300,
          scrollable: find.byType(Scrollable).last,
        );
        expect(find.text('Trainings (1)'), findsOneWidget);
        expect(find.text('Bridal basics'), findsOneWidget);
        expect(find.text('Rejected photos & videos (1)'), findsOneWidget);
        expect(
          find.byKey(const Key('at_person_v1_a1')),
          findsOneWidget,
          reason: 'with the assistant she worked with',
        );
        expect(
          find.byKey(const Key('at_details_v1_n1')),
          findsNothing,
          reason: 'no "Details" to the page she is already on',
        );
        expect(find.byKey(const Key('at_details_v1_a1')), findsOneWidget);
        if (size.width > 1000) {
          // the header button sits at the right of the card, not right after her name
          final card = t.getRect(
            find
                .ancestor(
                  of: find.byKey(const Key('at_person_assign')),
                  matching: find.byType(HrCard),
                )
                .first,
          );
          expect(
            t.getRect(find.byKey(const Key('at_person_assign'))).right,
            greaterThan(card.right - 40),
          );
        }
        expect(t.takeException(), isNull);
      },
    );
  }

  // 2026-12-17: a department head is sent the details of her own people only — someone of another department on the work comes by name
  testWidgets(
    'someone not in the head\'s department: her name and part, "Not in your department" — no phone, no Details, no Assign',
    (t) async {
      final report = _report(
        items: [
          _item(
            'm1',
            people: [
              _person('n1', 'Nihala P T', phone: '9000000001', code: 'NZ-0007'),
              {
                'id': 'z1',
                'name': 'Zara',
                'artistRole': 'assistant',
                'roleLabel': 'Assistant',
                'limited': true,
                'training': null,
                'trainingState': 'none',
              },
            ],
          ),
        ],
      );
      await _pump(
        t,
        access: _a('artist', deptHead: true),
        fake: _Fake(report0: report),
      );
      expect(AtPerson.fromJson(const {'id': 'z1', 'limited': true}).limited, isTrue);
      expect(AtPerson.fromJson(const {'id': 'n1'}).limited, isFalse);
      expect(find.byKey(const Key('at_person_m1_z1')), findsOneWidget);
      expect(find.byKey(const Key('at_limited_m1_z1')), findsOneWidget);
      expect(find.text('Not in your department'), findsOneWidget);
      expect(find.byKey(const Key('at_details_m1_z1')), findsNothing);
      expect(find.byKey(const Key('at_assign_m1_z1')), findsNothing);
      // her own person: as before
      expect(find.byKey(const Key('at_limited_m1_n1')), findsNothing);
      expect(find.byKey(const Key('at_details_m1_n1')), findsOneWidget);
      expect(find.byKey(const Key('at_assign_m1_n1')), findsOneWidget);
      expect(find.text('9000000001'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
