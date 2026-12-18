// Training Assignments (2026-12-08): HR / the Artist Head approves a submitted training or sends it back — never the trainer of that
// session (she runs it from My Training); only HR deletes one. HR's "Training to approve" notice opens this tab (/hr/lms?tab=assignments).
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/hr/lms/data/lms_models.dart';
import 'package:nizan_crm/features/hr/lms/presentation/screens/hr_lms_screen.dart';
import 'package:nizan_crm/features/hr/lms/service/lms_service.dart';
import 'package:nizan_crm/services/employee_service.dart';

class _Fake extends LmsService {
  _Fake() : super(Dio());
  final advanced = <String>[];
  final froms = <String>[];
  final reopened = <String>[];

  /// The server's answer to the next step, when it refuses (a 409 "This training changed — look again.").
  Object? failWith;
  @override
  Future<void> advanceTraining(String id, {String from = ''}) async {
    advanced.add(id);
    froms.add(from);
    if (failWith != null) throw failWith!;
  }

  @override
  Future<void> reopenTraining(String id, {String from = ''}) async =>
      reopened.add('$id from $from');
}

/// What the server answers when the training moved on since the screen showed it (2026-12-17).
AppException _changed() => AppException(
  DioException(
    requestOptions: RequestOptions(path: '/lms/training/s1/advance'),
    type: DioExceptionType.badResponse,
    response: Response(
      requestOptions: RequestOptions(path: '/lms/training/s1/advance'),
      statusCode: 409,
      data: {'message': 'This training changed — look again.'},
    ),
  ),
  action: 'update the training',
);

TrainingRow _row({String status = 'submitted', String traineeId = 'eN'}) =>
    TrainingRow.fromJson({
      '_id': 's1',
      'courseId': 'c1',
      'courseTitle': 'Flawless Base',
      'subject': 'Face Makeup',
      'trainerId': 'eTr',
      'trainerName': 'Fathima (senior artist)',
      'traineeId': traineeId,
      'traineeName': 'Neha (new joiner)',
      'date': '2026-12-08T12:00:00Z',
      'time': '10:00',
      'status': status,
      'photos': [
        {'url': 'https://res.cloudinary.com/test/image/upload/r/a.jpg'},
      ],
    });

final _rows = [
  TrainingRow.fromJson({
    '_id': 's1',
    'courseId': 'c1',
    'courseTitle': 'Flawless Base',
    'subject': 'Face Makeup',
    'trainerId': 'eTr',
    'trainerName': 'Fathima (senior artist)',
    'traineeId': 'eN',
    'traineeName': 'Neha (new joiner)',
    'date': '2026-12-08T12:00:00Z',
    'time': '10:00',
    'status': 'submitted',
    'photos': [
      {'url': 'https://res.cloudinary.com/test/image/upload/r/a.jpg'},
    ],
  }),
];

/// How many times the sheet was (re)loaded.
var _loads = 0;

Future<_Fake> _pump(
  WidgetTester t, {
  required String role,
  required String employeeId,
  String? initialTab = 'assignments',
  bool artistHead = false,
  List<TrainingRow> Function()? rows,
}) async {
  t.view.physicalSize = const Size(1440, 1600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  _loads = 0;
  final fake = _Fake();
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        authSessionProvider.overrideWith(
          (ref) => AuthSession(
            token: 't',
            userId: 'u',
            name: 'Hana',
            email: 'h@x.in',
            role: role,
            employeeId: employeeId,
            artistHead: artistHead,
          ),
        ),
        lmsServiceProvider.overrideWithValue(fake),
        coursesProvider.overrideWith((ref) async => <Course>[]),
        trainingsProvider.overrideWith((ref) async {
          _loads += 1;
          return rows?.call() ?? _rows;
        }),
        learningPathsProvider.overrideWith((ref) async => <LearningPath>[]),
        orientationPlansProvider.overrideWith(
          (ref) async => <OrientationPlan>[],
        ),
        activeOrientationsProvider.overrideWith(
          (ref) async => <OrientationAssignment>[],
        ),
        employeesProvider.overrideWith((ref) async => []),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: HrLmsScreen(initialTab: initialTab),
      ),
    ),
  );
  await t.pumpAndSettle();
  return fake;
}

Future<List<String>> _menu(WidgetTester t) async {
  await t.ensureVisible(find.byTooltip('More'));
  await t.pumpAndSettle();
  await t.tap(find.byTooltip('More'));
  await t.pumpAndSettle();
  final items = [
    for (final label in ['Send back to In training', 'Delete training'])
      if (find.text(label).evaluate().isNotEmpty) label,
  ];
  await t.tapAt(const Offset(5, 5));
  await t.pumpAndSettle();
  return items;
}

void main() {
  _more();
  testWidgets(
    'the notice link opens on Training Assignments; HR approves or sends back',
    (t) async {
      final fake = await _pump(t, role: 'hr', employeeId: 'eHR');
      expect(find.text('Training assignments'), findsOneWidget);
      expect(find.text('Neha (new joiner)'), findsOneWidget);
      expect(find.text('Waiting for HR approval'), findsNothing);
      expect(await _menu(t), ['Send back to In training', 'Delete training']);
      await t.tap(find.widgetWithText(FilledButton, 'Approve'));
      await t.pumpAndSettle();
      expect(fake.advanced, ['s1']);
      expect(fake.froms, ['submitted'], reason: 'the step it showed (2026-12-17)');
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'HR who is herself the trainer of a session: may not approve it or send it back (may delete it)',
    (t) async {
      await _pump(t, role: 'hr', employeeId: 'eTr');
      expect(find.widgetWithText(FilledButton, 'Approve'), findsNothing);
      expect(find.text('Waiting for HR approval'), findsOneWidget);
      expect(await _menu(t), ['Delete training']);
    },
  );

  testWidgets(
    'the trainer (an artist): waits for approval — no Approve, no send back, no delete',
    (t) async {
      await _pump(t, role: 'employee', employeeId: 'eTr');
      expect(find.text('My trainings'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Approve'), findsNothing);
      expect(find.text('Waiting for HR approval'), findsOneWidget);
      expect(find.byTooltip('More'), findsNothing);
    },
  );

  testWidgets('without the link it opens on the Orientation Plan as before', (
    t,
  ) async {
    await _pump(t, role: 'hr', employeeId: 'eHR', initialTab: null);
    expect(find.text('Training assignments'), findsNothing);
  });
}

// ── 2026-12-17 ────────────────────────────────────────────────────────────────

void _more() {
  testWidgets(
    'the Artist Head flag on an artist: Approve and Send back (the server now lets her) — the step it showed goes with them',
    (t) async {
      final fake = await _pump(
        t,
        role: 'artist',
        employeeId: 'eAH',
        artistHead: true,
      );
      expect(find.widgetWithText(FilledButton, 'Approve'), findsOneWidget);
      expect(find.text('Waiting for HR approval'), findsNothing);
      await t.ensureVisible(find.byTooltip('More'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('More'));
      await t.pumpAndSettle();
      await t.tap(find.text('Send back to In training'));
      await t.pumpAndSettle();
      expect(fake.reopened, ['s1 from submitted']);
    },
  );

  testWidgets(
    'HR who is herself the trainee: no Approve, no Send back — another HR approves it (the server refuses her too)',
    (t) async {
      await _pump(t, role: 'hr', employeeId: 'eN');
      expect(find.widgetWithText(FilledButton, 'Approve'), findsNothing);
      expect(find.text('Waiting for HR approval'), findsOneWidget);
      expect(await _menu(t), ['Delete training']);
    },
  );

  test('who approves: HR / a head — never the trainer, never the trainee', () {
    final r = _row();
    expect(trainingMayApprove(r, canManage: true, me: 'eHR'), isTrue);
    expect(trainingMayApprove(r, canManage: true, me: ''), isTrue);
    expect(trainingMayApprove(r, canManage: true, me: 'eTr'), isFalse);
    expect(trainingMayApprove(r, canManage: true, me: 'eN'), isFalse);
    expect(trainingMayApprove(r, canManage: false, me: 'eHR'), isFalse);
    expect(trainingPhotosEditable('in_training'), isTrue);
    for (final s in ['assigned', 'submitted', 'approved']) {
      expect(trainingPhotosEditable(s), isFalse, reason: s);
    }
  });

  testWidgets(
    'a stale Approve: the server says the training changed — the message shows and the sheet reloads',
    (t) async {
      var status = 'submitted';
      final fake = await _pump(
        t,
        role: 'hr',
        employeeId: 'eHR',
        rows: () => [_row(status: status)],
      );
      expect(_loads, 1);
      fake.failWith = _changed();
      status = 'in_training'; // sent back by someone else meanwhile
      await t.tap(find.widgetWithText(FilledButton, 'Approve'));
      await t.pumpAndSettle();
      expect(find.text('This training changed — look again.'), findsOneWidget);
      expect(_loads, 2, reason: 'reloaded');
      expect(find.widgetWithText(FilledButton, 'Approve'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Submit practical'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  for (final (status, upload) in const [
    ('assigned', false),
    ('in_training', true),
    ('submitted', false),
    ('approved', false),
  ]) {
    testWidgets(
      'result photos while $status: ${upload ? 'Upload' : 'no Upload'} (only while In training)',
      (t) async {
        await _pump(
          t,
          role: 'hr',
          employeeId: 'eHR',
          rows: () => [_row(status: status)],
        );
        expect(
          find.byKey(const Key('training_upload_s1')),
          upload ? findsOneWidget : findsNothing,
        );
        expect(t.takeException(), isNull);
      },
    );
  }
}
