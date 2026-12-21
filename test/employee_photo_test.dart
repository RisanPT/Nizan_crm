// Every employee's photo (the user, 2026-12-21): HR adds / changes / removes it in the employee form and on the employee's page, which
// shows it big and opens it full screen (lib/features/hr/shared/employee_photo.dart).
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/employee.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/hr/onboarding/presentation/widgets/complete_onboarding_dialog.dart';
import 'package:nizan_crm/features/hr/shared/employee_photo.dart';
import 'package:nizan_crm/presentation/screens/staff_details_screen.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

import 'layout_overflow/fixtures.dart' show employee;
import 'layout_overflow/phone_screens.dart' show session;

const _photo =
    'https://res.cloudinary.com/t/image/upload/v1/team_n_crm/sree.jpg';
const _newPhoto =
    'https://res.cloudinary.com/t/image/upload/v1/team_n_crm/new.jpg';

/// The server: what was asked (method, path, what was sent) and its answers.
class _Api implements HttpClientAdapter {
  final asked = <({String method, String path, Object? data})>[];
  Map<String, dynamic> saved = {...employee(1), 'profileImage': _photo};

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? body,
    Future<void>? cancel,
  ) async {
    asked.add((method: o.method, path: o.path, data: o.data));
    Object? out = const <Object?>[];
    if (o.method == 'POST' && o.path == '/upload') {
      out = {'url': _newPhoto, 'public_id': 'team_n_crm/new'};
    }
    if (o.method == 'PUT' && o.path == '/employees/e1') {
      saved = {...saved, ...Map<String, dynamic>.from(o.data as Map)};
      out = saved;
    }
    if (o.method == 'GET' && o.path == '/employees/e1') out = saved;
    return ResponseBody.fromString(
      jsonEncode(out),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}

  Iterable<Map> get puts => asked
      .where((a) => a.method == 'PUT' && a.path == '/employees/e1')
      .map((a) => a.data as Map);
}

Future<_Api> _pumpPage(
  WidgetTester t,
  Size size, {
  String photo = _photo,
  bool picks = true,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final api = _Api()..saved = {...employee(1), 'profileImage': photo};
  final dio = Dio(BaseOptions(baseUrl: 'http://fake.test/api'))
    ..httpClientAdapter = api;
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        dioProvider.overrideWithValue(dio),
        authSessionProvider.overrideWithValue(session('admin')),
        employeePhotoPickerProvider.overrideWithValue(
          () async => picks
              ? (
                  name: 'new.jpg',
                  bytes: Uint8List.fromList(const [0xff, 0xd8, 0xff, 1, 2, 3]),
                )
              : null,
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: StaffDetailsScreen(employee: Employee.fromJson(api.saved)),
      ),
    ),
  );
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  return api;
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Runs [body] collecting every Flutter error (overflows included) → them. Restored before the test ends.
Future<List<String>> _errorsDuring(Future<void> Function() body) async {
  final errors = <String>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (d) => errors.add(d.toString());
  try {
    await body();
  } finally {
    FlutterError.onError = previous;
  }
  return errors;
}

void main() {
  group('the employee\'s page', () {
    for (final (size, big) in const [
      (Size(1440, 1000), 240.0),
      (Size(390, 844), 200.0),
    ]) {
      testWidgets(
        'shows the photo big (${big.toInt()} px at ${size.width.toInt()} wide); a tap opens it full screen',
        (t) async {
          final errors = await _errorsDuring(() async {
            await _pumpPage(t, size);
            final photo = find.byKey(const Key('staff_photo'));
            expect(photo, findsOneWidget);
            expect(t.getSize(photo), Size(big, big));
            final img = t.widget<Image>(
              find.descendant(of: photo, matching: find.byType(Image)),
            );
            expect((img.image as NetworkImage).url, _photo);

            await t.tap(photo);
            await _settle(t);
            final viewer = find.byKey(const Key('employee_photo_viewer'));
            expect(viewer, findsOneWidget);
            final full = t.widget<Image>(
              find.descendant(of: viewer, matching: find.byType(Image)),
            );
            expect((full.image as NetworkImage).url, _photo);
            expect(
              full.fit,
              BoxFit.contain,
              reason: 'the whole photo, not cut',
            );
            final fullSize = t.getSize(
              find.descendant(of: viewer, matching: find.byType(Image)),
            );
            expect(
              fullSize.width,
              size.width - 32,
              reason: 'as big as the screen allows',
            );
            expect(fullSize.height, size.height - 72);
            expect(
              find.descendant(
                of: viewer,
                matching: find.byType(InteractiveViewer),
              ),
              findsOneWidget,
            );
            await t.tap(find.byTooltip('Close'));
            await _settle(t);
            expect(viewer, findsNothing);
          });
          if (size.width >= 600) {
            expect(errors, isEmpty);
          } else {
            // the page's other sections overflow on a phone already (audit row 65, fixed separately) — never the photo
            expect(
              errors.where(
                (e) =>
                    !e.contains('overflowed') ||
                    e.contains('employee_photo.dart'),
              ),
              isEmpty,
            );
          }
        },
      );
    }

    testWidgets(
      'no photo: the initial shows (no viewer); the camera button adds one — uploaded, then saved as the photo',
      (t) async {
        final api = await _pumpPage(t, const Size(1440, 1000), photo: '');
        expect(
          find.descendant(
            of: find.byKey(const Key('staff_photo')),
            matching: find.text('S'),
          ),
          findsOneWidget,
        );
        await t.tap(find.byKey(const Key('staff_photo')));
        await _settle(t);
        expect(find.byKey(const Key('employee_photo_viewer')), findsNothing);

        await t.tap(find.byKey(const Key('staff_photo_edit')));
        await _settle(t);
        final upload = api.asked.singleWhere((a) => a.path == '/upload');
        final form = upload.data as FormData;
        expect(form.files.single.key, 'image');
        expect(form.files.single.value.filename, 'new.jpg');
        expect(api.puts.single['profileImage'], _newPhoto);
        expect(
          api.puts.single['name'],
          'Sreelakshmi Unnikrishnan Nair',
          reason: 'the rest go as they are',
        );
        expect(find.text('Photo updated'), findsOneWidget);
        final img = t.widget<Image>(
          find.descendant(
            of: find.byKey(const Key('staff_photo')),
            matching: find.byType(Image),
          ),
        );
        expect((img.image as NetworkImage).url, _newPhoto);
        t.takeException();
      },
    );

    testWidgets(
      'a photo: Change uploads a new one; Remove asks first, then takes it off',
      (t) async {
        final api = await _pumpPage(t, const Size(1440, 1000));
        await t.tap(find.byKey(const Key('staff_photo_edit')));
        await _settle(t);
        await t.tap(find.text('Change photo'));
        await _settle(t);
        expect(api.puts.last['profileImage'], _newPhoto);

        await t.tap(find.byKey(const Key('staff_photo_edit')));
        await _settle(t);
        await t.tap(find.text('Remove photo'));
        await _settle(t);
        expect(find.text('Remove photo?'), findsOneWidget);
        await t.tap(find.text('Cancel'));
        await _settle(t);
        expect(api.puts.length, 1, reason: 'nothing saved when HR backs out');

        await t.tap(find.byKey(const Key('staff_photo_edit')));
        await _settle(t);
        await t.tap(find.text('Remove photo'));
        await _settle(t);
        await t.tap(find.widgetWithText(FilledButton, 'Remove'));
        await _settle(t);
        expect(api.puts.last['profileImage'], '');
        expect(find.text('Photo removed'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('staff_photo')),
            matching: find.text('S'),
          ),
          findsOneWidget,
        );
        t.takeException();
      },
    );

    testWidgets('HR backs out of picking: nothing is uploaded or saved', (
      t,
    ) async {
      final api = await _pumpPage(
        t,
        const Size(1440, 1000),
        photo: '',
        picks: false,
      );
      await t.tap(find.byKey(const Key('staff_photo_edit')));
      await _settle(t);
      expect(
        api.asked.where((a) => a.path == '/upload' || a.method == 'PUT'),
        isEmpty,
      );
    });
  });

  group('the photo in the employee form', () {
    Future<List<String>> pumpField(WidgetTester t, String url) async {
      final changes = <String>[];
      final api = _Api();
      final dio = Dio(BaseOptions(baseUrl: 'http://fake.test/api'))
        ..httpClientAdapter = api;
      var current = url;
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            dioProvider.overrideWithValue(dio),
            employeePhotoPickerProvider.overrideWithValue(
              () async =>
                  (name: 'new.jpg', bytes: Uint8List.fromList(const [1, 2, 3])),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: StatefulBuilder(
                builder: (_, setState) => EmployeePhotoField(
                  url: current,
                  name: 'Anu Joseph',
                  onChanged: (u) => setState(() {
                    changes.add(u);
                    current = u;
                  }),
                ),
              ),
            ),
          ),
        ),
      );
      await t.pump();
      return changes;
    }

    testWidgets(
      '"Add photo" uploads it at once; then "Change photo" and "Remove"',
      (t) async {
        final changes = await pumpField(t, '');
        expect(find.text('A'), findsOneWidget);
        expect(find.text('Remove'), findsNothing);
        await t.tap(find.text('Add photo'));
        await _settle(t);
        expect(changes, [_newPhoto]);
        expect(find.text('Change photo'), findsOneWidget);
        await t.tap(find.text('Remove'));
        await t.pump();
        expect(changes, [_newPhoto, '']);
        expect(find.text('Add photo'), findsOneWidget);
        t.takeException();
      },
    );
  });

  group('the employee form (Edit staff)', () {
    Future<_Api> openForm(WidgetTester t) async {
      t.view.physicalSize = const Size(1440, 1000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final api = _Api();
      final dio = Dio(BaseOptions(baseUrl: 'http://fake.test/api'))
        ..httpClientAdapter = api;
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            dioProvider.overrideWithValue(dio),
            authSessionProvider.overrideWithValue(session('admin')),
            employeePhotoPickerProvider.overrideWithValue(
              () async =>
                  (name: 'new.jpg', bytes: Uint8List.fromList(const [1, 2, 3])),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: Builder(
                builder: (ctx) => TextButton(
                  onPressed: () => showCompleteOnboardingDialog(
                    ctx,
                    employee: Employee.fromJson(api.saved),
                    startOnboardingChecklist: false,
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await _settle(t);
      return api;
    }

    testWidgets(
      'the photo is on the first tab; a new one is saved with the form',
      (t) async {
        final api = await openForm(t);
        expect(find.byKey(const Key('employee_photo_field')), findsOneWidget);
        await t.tap(find.text('Change photo'));
        await _settle(t);
        await t.tap(find.text('Save Changes'));
        await _settle(t);
        expect(api.puts.single['profileImage'], _newPhoto);
        t.takeException();
      },
    );

    testWidgets(
      'saved without touching the photo: it is not sent (one set elsewhere meanwhile stays)',
      (t) async {
        final api = await openForm(t);
        await t.tap(find.text('Save Changes'));
        await _settle(t);
        expect(api.puts.single.containsKey('profileImage'), isFalse);
        t.takeException();
      },
    );
  });
}
