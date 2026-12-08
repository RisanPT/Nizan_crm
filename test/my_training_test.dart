// My Training (lib/features/hr/my_training/): the signed-in employee's own trainings — what, when, with whom, where it stands, why it was
// set (the rejected video) and what it covers; the ones they give; the done ones. And the route every staff member may open.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/auth/app_role.dart';
import 'package:nizan_crm/core/routing/app_router.dart' show isRouteAllowed;
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/hr/my_training/data/my_training_models.dart';
import 'package:nizan_crm/features/hr/my_training/presentation/my_training_screen.dart';
import 'package:nizan_crm/features/hr/my_training/service/my_training_service.dart';
import 'package:nizan_crm/features/notifications/presentation/screens/notifications_screen.dart'
    show notificationLook;

Map<String, dynamic> _training(
  String id, {
  String course = 'Reels editing',
  String day = '2026-12-20',
  String time = '10:00',
  String timeText = '10:00 AM',
  String status = 'assigned',
  String label = 'Assigned',
  int step = 0,
  String when = 'upcoming',
  String trainee = 'Nihala P T',
  String notes = '',
  Map<String, dynamic>? work,
  Map<String, dynamic>? courseJson,
  String approvedDay = '',
}) => {
  'id': id,
  'courseId': 'c-$id',
  'courseTitle': course,
  'subject': 'Editing',
  'day': day,
  'time': time,
  'timeText': timeText,
  'status': status,
  'statusLabel': label,
  'step': step,
  'trainerId': 'h1',
  'trainerName': 'Hasna (Artist Head)',
  'traineeId': 'n1',
  'traineeName': trainee,
  'notes': notes,
  'photos': [],
  'approvedDay': approvedDay,
  'approvedByName': approvedDay.isEmpty ? '' : 'Hasna',
  'assignedDay': '2026-12-08',
  'when': when,
  'course': courseJson,
  'work': work,
};

final _work = {
  'id': 'v1',
  'source': 'dropbox',
  'mediaType': 'video',
  'fileName': 'work3.mp4',
  'title': 'Bridal reel',
  'picture': '',
  'link': 'https://www.dropbox.com/scl/fi/work3.mp4?rlkey=x',
  'bookingId': 'b1',
  'artistIds': ['n1', 'a1'],
  'status': 'rejected',
  'rejected': true,
  'rejection': {
    'reasons': [
      {'key': 'editing', 'label': 'Editing (colour, cuts, music)'},
    ],
    'note': 'Colour too warm, cuts off the beat',
    'byName': 'Cyra (Creative Director)',
    'at': '2026-12-06T04:30:00.000Z',
  },
  'work': {
    'bookingId': 'b1',
    'bookingNumber': 'BK-2425',
    'client': 'Riya Menon',
    'day': '2026-12-05',
  },
};

final _course = {
  'id': 'c-t1',
  'title': 'Reels editing',
  'subject': 'Editing',
  'description': 'Cut to the beat, warm but true colour.',
  'level': 'Beginner',
  'duration': '2h',
  'cover': '',
  'hasPresentation': true,
  'modules': [
    {'index': 0, 'title': 'Colour', 'duration': '20m', 'hasVideo': true},
    {
      'index': 1,
      'title': 'Cuts on the beat',
      'duration': '30m',
      'hasVideo': false,
    },
  ],
};

Map<String, dynamic> _mine({
  bool linked = true,
  List<Map<String, dynamic>>? open,
  List<Map<String, dynamic>>? done,
  List<Map<String, dynamic>>? giving,
}) {
  final o =
      open ??
      [
        _training(
          'late',
          course: 'Lighting for reels',
          day: '2026-12-06',
          time: '09:00',
          timeText: '9:00 AM',
          status: 'in_training',
          label: 'In training',
          step: 1,
          when: 'past',
        ),
        _training(
          't1',
          notes:
              'For the rejected video of Riya Menon (#BK-2425): Editing (colour, cuts, music)',
          work: _work,
          courseJson: _course,
        ),
      ];
  final d =
      done ??
      [
        _training(
          'd1',
          course: 'Bridal basics',
          day: '2026-10-01',
          status: 'approved',
          label: 'Approved',
          step: 3,
          when: 'past',
          approvedDay: '2026-10-02',
        ),
      ];
  final g =
      giving ??
      [
        _training(
          'g1',
          course: 'Flawless Base',
          day: '2026-12-09',
          time: '14:30',
          timeText: '2:30 PM',
          trainee: 'Safa',
          when: 'upcoming',
        ),
      ];
  return {
    'linked': linked,
    'today': linked ? '2026-12-08' : '',
    'taking': {'open': linked ? o : [], 'done': linked ? d : []},
    'giving': linked ? g : [],
    'counts': {'open': o.length, 'done': d.length, 'giving': g.length},
  };
}

Future<List<int>> _pump(
  WidgetTester t, {
  Map<String, dynamic>? json,
  Size size = const Size(1440, 1600),
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({});
  final asked = <int>[0];
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        myTrainingProvider.overrideWith((ref) async {
          asked[0] += 1;
          return MyTrainingReport.fromJson(json ?? _mine());
        }),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const Scaffold(body: MyTrainingScreen()),
      ),
    ),
  );
  await t.pumpAndSettle();
  return asked;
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
  group('the models and the words', () {
    test(
      'a training with its course, its rejected video; the ones given; done',
      () {
        final r = MyTrainingReport.fromJson(_mine());
        expect(r.linked, isTrue);
        expect(r.open.map((x) => x.id), ['late', 't1']);
        final t = r.open[1];
        expect(t.courseTitle, 'Reels editing');
        expect(t.timeText, '10:00 AM');
        expect(t.course!.modules.map((m) => m.title), [
          'Colour',
          'Cuts on the beat',
        ]);
        expect(t.course!.hasOutline, isTrue);
        expect(t.work!.post.isVideo, isTrue);
        expect(
          t.work!.post.rejection!.reasons.single.label,
          'Editing (colour, cuts, music)',
        );
        expect(t.work!.work.client, 'Riya Menon');
        expect(r.done.single.isDone, isTrue);
        expect(r.giving.single.traineeName, 'Safa');
        expect(MyTrainingReport.fromJson(_mine(linked: false)).linked, isFalse);
        expect(MyTrainingReport.fromJson(_mine(linked: false)).isEmpty, isTrue);
      },
    );

    test('its day against today', () {
      expect(mtRelative('2026-12-08', '2026-12-08'), 'Today');
      expect(mtRelative('2026-12-09', '2026-12-08'), 'Tomorrow');
      expect(mtRelative('2026-12-20', '2026-12-08'), 'In 12 days');
      expect(mtRelative('2026-12-07', '2026-12-08'), 'Was yesterday');
      expect(mtRelative('2026-12-01', '2026-12-08'), 'Was 7 days ago');
      expect(mtRelative('', '2026-12-08'), '');
      expect(mtDayText('2026-12-20'), 'Sun, 20 Dec 2026');
    });

    test('every signed-in staff member may open it — the artist first', () {
      for (final role in ['artist', 'sales', 'hr', 'driver', 'artist_head']) {
        expect(
          isRouteAllowed(
            '/hr/my-training',
            Access(AppRole.fromString(role), const {}, roleKey: role),
          ),
          isTrue,
          reason: role,
        );
      }
    });

    test('the training notification wears its own icon', () {
      expect(notificationLook('training_assigned').icon, Icons.school_outlined);
      // HR's notice of a rejected photo / video (opens Artist Training)
      expect(
        notificationLook('training_needed').icon,
        Icons.assignment_late_outlined,
      );
    });
  });

  for (final size in const [Size(1440, 1800), Size(390, 2600)]) {
    testWidgets(
      'at ${size.width.toInt()}: what, when, with whom, where it stands, why (the rejected video) and what it covers',
      (t) async {
        await _pump(t, size: size);
        expect(find.byKey(const Key('my_training_screen')), findsOneWidget);
        expect(_in('mt_kpi_open', find.text('2')), findsOneWidget);
        expect(_in('mt_kpi_done', find.text('1')), findsOneWidget);
        expect(_in('mt_kpi_giving', find.text('1')), findsOneWidget);
        expect(find.text('TO DO (2)'), findsOneWidget);

        // the next one
        expect(
          _in('mt_when_t1', find.text('Sun, 20 Dec 2026 · 10:00 AM')),
          findsOneWidget,
        );
        expect(_in('mt_rel_t1', find.text('In 12 days')), findsOneWidget);
        expect(
          _in('mt_training_t1', find.text('Trainer Hasna (Artist Head)')),
          findsOneWidget,
        );
        expect(_in('mt_steps_t1', find.text('Assigned')), findsOneWidget);
        expect(_in('mt_steps_t1', find.text('Approved')), findsOneWidget);
        expect(
          _in('mt_why_t1', find.text('Editing (colour, cuts, music)')),
          findsOneWidget,
        );
        expect(
          _in('mt_why_t1', find.text('"Colour too warm, cuts off the beat"')),
          findsOneWidget,
        );
        expect(
          _in('mt_why_t1', find.text('Riya Menon · #BK-2425 · 5 Dec 2026')),
          findsOneWidget,
        );
        expect(_in('mt_play_t1', find.text('Play the video')), findsOneWidget);
        expect(find.byKey(const Key('mt_note_t1')), findsOneWidget);

        // what it covers — folded until asked
        expect(find.text('Cuts on the beat'), findsNothing);
        expect(
          _in('mt_outline_t1', find.text('2 modules · 2h · Beginner')),
          findsOneWidget,
        );
        await _tap(t, find.text('What you will learn'));
        expect(find.byKey(const Key('mt_module_t1_1')), findsOneWidget);
        expect(find.text('Cuts on the beat'), findsOneWidget);
        expect(
          find.text('Cut to the beat, warm but true colour.'),
          findsOneWidget,
        );

        // one whose day has gone by
        expect(_in('mt_rel_late', find.text('Was 2 days ago')), findsOneWidget);
        expect(find.byKey(const Key('mt_late_late')), findsOneWidget);
        expect(find.byKey(const Key('mt_why_late')), findsNothing);

        // the ones she gives, and done
        await t.scrollUntilVisible(
          find.byKey(const Key('mt_done_d1')),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          _in(
            'mt_give_g1',
            find.text('Flawless Base · Wed, 9 Dec 2026 · 2:30 PM · Tomorrow'),
          ),
          findsOneWidget,
        );
        expect(_in('mt_give_g1', find.text('Safa')), findsOneWidget);
        expect(
          _in(
            'mt_done_d1',
            find.text(
              'Approved 2 Oct 2026 by Hasna · Trainer Hasna (Artist Head)',
            ),
          ),
          findsOneWidget,
        );
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets('nothing set yet: says so, and that a notification will come', (
    t,
  ) async {
    await _pump(
      t,
      json: _mine(open: [], done: [], giving: []),
    );
    expect(find.byKey(const Key('mt_empty')), findsOneWidget);
    expect(find.text('No training set for you yet'), findsOneWidget);
    // only a training HR assigns is notified (2026-12-08) — the screen does not promise one for the others
    expect(find.text('Trainings assigned to you show here. When HR assigns one, you also get a notification.'), findsOneWidget);
    expect(find.byKey(const Key('mt_kpi_open')), findsNothing);
  });

  testWidgets('a login with no employee record: says to contact HR', (t) async {
    await _pump(t, json: _mine(linked: false));
    expect(find.byKey(const Key('mt_not_linked')), findsOneWidget);
    expect(find.byKey(const Key('mt_empty')), findsNothing);
  });

  testWidgets(
    'Refresh asks again; no "trainings you give" when she gives none',
    (t) async {
      final asked = await _pump(t, json: _mine(giving: []));
      expect(asked.single, 1);
      expect(find.byKey(const Key('mt_kpi_giving')), findsNothing);
      expect(find.byKey(const Key('mt_giving')), findsNothing);
      await _tap(t, find.byKey(const Key('mt_refresh')));
      expect(asked.single, 2);
    },
  );
}
