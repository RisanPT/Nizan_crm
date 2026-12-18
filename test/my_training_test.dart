// My Training (lib/features/hr/my_training/): the signed-in employee's own trainings — what, when, with whom, where it stands, why it was
// set (the rejected video) and what it covers; the ones they give; the done ones. And the route every staff member may open.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/auth/app_role.dart';
import 'package:nizan_crm/core/routing/app_router.dart' show isRouteAllowed;
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/hr/lms/service/lms_service.dart';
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
  List<String> photos = const [],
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
  'photos': photos,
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
  List<Map<String, dynamic>> orientations = const [],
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
    'orientations': linked ? orientations : [],
    'counts': {
      'open': o.length,
      'done': d.length,
      'giving': g.length,
      'orientations': orientations.length,
    },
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

// ── The trainer runs her session; the new joiner's orientation (2026-12-08) ─────────────────────────────────────────────────────────────

/// Stands in for the server: the training moves on, photos go up / come off, as the backend does.
class _FakeLms extends LmsService {
  _FakeLms({this.status = 'assigned', List<String>? photos})
    : photos = photos ?? [],
      super(Dio());
  String status;
  final List<String> photos;
  final calls = <String>[];
  final froms = <String>[];
  Object? failWith;

  @override
  Future<void> advanceTraining(String id, {String from = ''}) async {
    calls.add('advance $id');
    froms.add(from);
    if (failWith != null) throw failWith!;
    // as the server (2026-12-17): the card's step is not where the training is now → 409, nothing moves
    if (from.isNotEmpty && from != status) {
      throw AppException(
        DioException(
          requestOptions: RequestOptions(path: '/lms/training/$id/advance'),
          type: DioExceptionType.badResponse,
          response: Response(
            requestOptions: RequestOptions(path: '/lms/training/$id/advance'),
            statusCode: 409,
            data: {'message': 'This training changed — look again.'},
          ),
        ),
        action: 'update the training',
      );
    }
    status = const {
      'assigned': 'in_training',
      'in_training': 'submitted',
      'submitted': 'approved',
    }[status]!;
  }

  @override
  Future<void> addTrainingPhoto(
    String id,
    List<int> bytes,
    String filename,
  ) async {
    calls.add('photo $id $filename ${bytes.length}');
    photos.add('https://res.cloudinary.com/test/image/upload/r/$filename');
  }

  @override
  Future<void> removeTrainingPhoto(String id, String url) async {
    calls.add('remove $id $url');
    photos.remove(url);
  }
}

const _labels = {
  'assigned': 'Assigned',
  'in_training': 'In training',
  'submitted': 'Submitted',
};
const _steps = {'assigned': 0, 'in_training': 1, 'submitted': 2};

/// My Training of a trainer giving one session ([lms] holds where it stands); returns what the photo picker was asked (camera?).
Future<List<bool>> _pumpTrainer(
  WidgetTester t,
  _FakeLms lms, {
  Size size = const Size(1440, 1600),
  bool camera = false,
  List<MtPickedPhoto>? pick,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({});
  final asked = <bool>[];
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        myTrainingProvider.overrideWith(
          (ref) async => MyTrainingReport.fromJson(
            _mine(
              open: [],
              done: [],
              giving: [
                _training(
                  'g1',
                  course: 'Flawless Base',
                  day: '2026-12-08',
                  trainee: 'Neha (new joiner)',
                  when: 'today',
                  status: lms.status,
                  label: _labels[lms.status]!,
                  step: _steps[lms.status]!,
                  photos: [...lms.photos],
                ),
              ],
            ),
          ),
        ),
        lmsServiceProvider.overrideWithValue(lms),
        mtCameraAvailableProvider.overrideWithValue(camera),
        mtPhotoPickerProvider.overrideWithValue(({required bool camera}) async {
          asked.add(camera);
          return pick ??
              [
                (bytes: const [1, 2, 3], name: 'a.jpg'),
                (bytes: const [4, 5], name: 'b.png'),
              ];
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

bool _enabled(WidgetTester t, String key) =>
    t.widget<ButtonStyleButton>(find.byKey(Key(key))).enabled;

Map<String, dynamic> _orientation({
  String id = 'o1',
  bool done = false,
  int current = 2,
}) => {
  'id': id,
  'roleTitle': 'Makeup Artist',
  'department': 'Artist',
  'trainerName': 'Fathima',
  'startDay': '2026-12-07',
  'currentDay': current,
  'totalDays': 3,
  'signedDays': done ? 3 : 1,
  'status': done ? 'Completed' : 'On track',
  'done': done,
  'days': [
    {
      'dayNumber': 1,
      'title': 'Welcome & kit',
      'objective': 'Know the team',
      'topics': [],
      'sessions': [
        {'time': '10:00', 'activity': 'Kit check', 'facilitator': 'Fathima'},
      ],
      'state': 'signed',
      'signedOffBy': 'Hema HR',
      'signedOffDay': '2026-12-07',
      'notes': '',
    },
    {
      'dayNumber': 2,
      'title': 'Skin prep',
      'objective': '',
      'topics': ['Cleanse', 'Prime'],
      'sessions': [
        {'time': '11:00', 'activity': 'Prep on a model', 'facilitator': ''},
      ],
      'state': done ? 'signed' : 'current',
      'signedOffBy': done ? 'Hema HR' : '',
      'signedOffDay': done ? '2026-12-08' : '',
      'notes': 'Bring your brushes',
    },
    {
      'dayNumber': 3,
      'title': 'Bridal look',
      'objective': '',
      'topics': [],
      'sessions': [],
      'state': done ? 'signed' : 'upcoming',
      'signedOffBy': done ? 'Hema HR' : '',
      'signedOffDay': done ? '2026-12-09' : '',
      'notes': '',
    },
  ],
};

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
    expect(
      find.text(
        'Trainings assigned to you show here. When HR assigns one, you also get a notification.',
      ),
      findsOneWidget,
    );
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

  group('the trainer and the new joiner (2026-12-08)', () {
    test(
      'an orientation and its days; a picked photo keeps a name the server takes',
      () {
        final r = MyTrainingReport.fromJson(
          _mine(open: [], done: [], giving: [], orientations: [_orientation()]),
        );
        expect(r.isEmpty, isFalse, reason: 'an orientation alone is something');
        final o = r.orientations.single;
        expect(
          [o.roleTitle, o.trainerName, o.startDay],
          ['Makeup Artist', 'Fathima', '2026-12-07'],
        );
        expect(
          [o.currentDay, o.totalDays, o.signedDays, o.done],
          [2, 3, 1, false],
        );
        expect(o.days.map((d) => d.state), ['signed', 'current', 'upcoming']);
        expect(o.days[1].topics, ['Cleanse', 'Prime']);
        expect(o.days[0].sessions.single.activity, 'Kit check');
        expect(mtPhotoName('a.JPG'), 'a.JPG');
        expect(mtPhotoName('blob', mime: 'image/png'), 'blob.png');
        expect(
          mtPhotoName('image_picker_1', mime: 'image/jpeg'),
          'image_picker_1.jpg',
        );
        expect(mtPhotoName('scan.heic'), 'scan.jpg');
        expect(mtPhotoName(''), 'result.jpg');
        expect(
          notificationLook('training_submitted').icon,
          Icons.fact_check_outlined,
        );
      },
    );

    for (final size in const [Size(1440, 1600), Size(390, 1800)]) {
      testWidgets(
        'at ${size.width.toInt()}: she starts the session, adds result photos, submits it — then waits for HR',
        (t) async {
          final lms = _FakeLms();
          final asked = await _pumpTrainer(t, lms, size: size);
          expect(
            _in('mt_give_g1', find.text('Neha (new joiner)')),
            findsOneWidget,
          );
          expect(find.byKey(const Key('mt_submit_g1')), findsNothing);
          await _tap(t, find.byKey(const Key('mt_start_g1')));
          expect(lms.calls, ['advance g1']);
          expect(lms.froms, ['assigned'], reason: 'the step the card shows (2026-12-17)');
          expect(
            find.text(
              'Training started — add the result photos when the practical is done',
            ),
            findsOneWidget,
          );

          // in training: Submit waits for a photo
          expect(_enabled(t, 'mt_submit_g1'), isFalse);
          expect(
            t.widget<Text>(find.byKey(const Key('mt_give_hint_g1'))).data,
            'Add at least one photo of the practical result to submit it.',
          );
          await _tap(t, find.byKey(const Key('mt_add_photos_g1')));
          expect(asked, [
            false,
          ], reason: 'no camera here: straight to the gallery / files');
          expect(lms.calls.skip(1), ['photo g1 a.jpg 3', 'photo g1 b.png 2']);
          expect(find.text('2 photos added'), findsOneWidget);
          expect(find.byKey(const Key('mt_photo_g1_0')), findsOneWidget);
          expect(find.byKey(const Key('mt_photo_g1_1')), findsOneWidget);
          expect(find.byKey(const Key('mt_photo_remove_g1_1')), findsOneWidget);

          expect(_enabled(t, 'mt_submit_g1'), isTrue);
          await _tap(t, find.byKey(const Key('mt_submit_g1')));
          expect(lms.calls.last, 'advance g1');
          expect(lms.froms.last, 'in_training');
          expect(
            find.text('Sent for approval — HR has been told'),
            findsOneWidget,
          );
          expect(find.byKey(const Key('mt_waiting_g1')), findsOneWidget);
          expect(_in('mt_give_g1', find.text('Submitted')), findsWidgets);
          // she cannot approve it, nor change the photos now
          expect(find.byKey(const Key('mt_submit_g1')), findsNothing);
          expect(find.byKey(const Key('mt_add_photos_g1')), findsNothing);
          expect(find.byKey(const Key('mt_photo_remove_g1_0')), findsNothing);
          expect(find.text('Approve'), findsNothing);
          expect(t.takeException(), isNull);
        },
      );
    }

    testWidgets('on a phone she may take the photo with the camera', (t) async {
      final lms = _FakeLms(status: 'in_training');
      final asked = await _pumpTrainer(
        t,
        lms,
        size: const Size(390, 1800),
        camera: true,
        pick: [
          (bytes: const [9], name: 'cam.jpg'),
        ],
      );
      await _tap(t, find.byKey(const Key('mt_add_photos_g1')));
      expect(find.text('Take a photo'), findsOneWidget);
      expect(find.text('Choose from gallery'), findsOneWidget);
      await _tap(t, find.byKey(const Key('mt_photo_camera')));
      expect(asked, [true]);
      expect(lms.calls, ['photo g1 cam.jpg 1']);
      expect(find.text('1 photo added'), findsOneWidget);
      expect(_enabled(t, 'mt_submit_g1'), isTrue);
    });

    testWidgets(
      'a photo can be taken off (after a yes) while the training runs',
      (t) async {
        const url = 'https://res.cloudinary.com/test/image/upload/r/x.jpg';
        final lms = _FakeLms(status: 'in_training', photos: [url]);
        await _pumpTrainer(t, lms);
        await _tap(t, find.byKey(const Key('mt_photo_remove_g1_0')));
        expect(find.text('Remove this photo?'), findsOneWidget);
        await _tap(t, find.text('Cancel'));
        expect(lms.calls, isEmpty);
        await _tap(t, find.byKey(const Key('mt_photo_remove_g1_0')));
        await _tap(t, find.byKey(const Key('mt_photo_remove_confirm')));
        expect(lms.calls, ['remove g1 $url']);
        expect(find.byKey(const Key('mt_photo_g1_0')), findsNothing);
        expect(_enabled(t, 'mt_submit_g1'), isFalse);
      },
    );

    testWidgets(
      'a stale card (it was submitted meanwhile): "This training changed — look again.", and it shows where it is now',
      (t) async {
        final lms = _FakeLms(status: 'in_training', photos: ['https://x/p.jpg']);
        await _pumpTrainer(t, lms);
        expect(find.byKey(const Key('mt_submit_g1')), findsOneWidget);
        lms.status = 'submitted'; // from another screen / a double tap
        await _tap(t, find.byKey(const Key('mt_submit_g1')));
        expect(lms.froms, ['in_training']);
        expect(lms.status, 'submitted', reason: 'nothing moved');
        expect(find.text('This training changed — look again.'), findsOneWidget);
        expect(
          find.byKey(const Key('mt_waiting_g1')),
          findsOneWidget,
          reason: 'reloaded: it waits for approval',
        );
        expect(find.byKey(const Key('mt_submit_g1')), findsNothing);
        expect(find.byKey(const Key('mt_photo_remove_g1_0')), findsNothing);
        expect(t.takeException(), isNull);
      },
    );

    testWidgets('a refused step says why, and nothing moves', (t) async {
      final lms = _FakeLms(status: 'in_training', photos: ['https://x/p.jpg'])
        ..failWith = Exception('boom');
      await _pumpTrainer(t, lms);
      await _tap(t, find.byKey(const Key('mt_submit_g1')));
      expect(lms.status, 'in_training');
      expect(find.byKey(const Key('mt_waiting_g1')), findsNothing);
      expect(find.byKey(const Key('mt_submit_g1')), findsOneWidget);
      expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    for (final size in const [Size(1440, 1600), Size(390, 1800)]) {
      testWidgets(
        'at ${size.width.toInt()}: the new joiner reads her orientation day by day — today open, read-only',
        (t) async {
          await _pump(
            t,
            size: size,
            json: _mine(
              open: [],
              done: [],
              giving: [],
              orientations: [_orientation()],
            ),
          );
          expect(find.byKey(const Key('mt_empty')), findsNothing);
          expect(_in('mt_kpi_orientation', find.text('1/3')), findsOneWidget);
          expect(
            _in('mt_orientation_o1', find.text('YOUR ORIENTATION')),
            findsOneWidget,
          );
          expect(
            _in('mt_orientation_o1', find.text('Makeup Artist')),
            findsOneWidget,
          );
          expect(
            _in(
              'mt_orientation_o1',
              find.text('Artist · With Fathima · Started 7 Dec 2026'),
            ),
            findsOneWidget,
          );
          expect(
            _in('mt_orientation_o1', find.text('Day 2 of 3')),
            findsOneWidget,
          );
          expect(find.text('1 of 3 days signed off'), findsOneWidget);
          expect(
            _in(
              'mt_oday_o1_1',
              find.text('Signed off · by Hema HR · 7 Dec 2026'),
            ),
            findsOneWidget,
          );
          // today's day is open: its topics, sessions and note
          expect(_in('mt_oday_o1_2', find.text('Today')), findsOneWidget);
          expect(find.text('Cleanse'), findsOneWidget);
          expect(find.text('11:00 · Prep on a model'), findsOneWidget);
          expect(find.text('Note: Bring your brushes'), findsOneWidget);
          // another day opens when asked
          expect(find.text('10:00 · Kit check · Fathima'), findsNothing);
          await _tap(t, find.text('Day 1 · Welcome & kit'));
          expect(find.text('10:00 · Kit check · Fathima'), findsOneWidget);
          expect(find.text('Goal: Know the team'), findsOneWidget);
          expect(_in('mt_oday_o1_3', find.text('Coming up')), findsOneWidget);
          // read-only: nothing to sign off here
          expect(find.textContaining('Sign off'), findsNothing);
          expect(t.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'a finished orientation goes below her trainings, marked Completed',
      (t) async {
        await _pump(
          t,
          json: _mine(giving: [], orientations: [_orientation(done: true)]),
        );
        expect(find.byKey(const Key('mt_kpi_orientation')), findsNothing);
        expect(
          _in('mt_orientation_o1', find.text('Completed')),
          findsOneWidget,
        );
        final card = t
            .getTopLeft(find.byKey(const Key('mt_orientation_o1')))
            .dy;
        final todo = t.getTopLeft(find.text('TO DO (2)')).dy;
        expect(card, greaterThan(todo));
        expect(
          find.text('Today'),
          findsNothing,
          reason: 'no day is open in a finished plan',
        );
      },
    );
  });
}
