// Audit row 65: the employee's page (Staff Details, /staff/:id) on phones. At 390 px six rows ran past the screen — the 5-Pillar
// Scorecard and Salary History headers (title + button side by side), the Timebox header, the info rows (long e-mail, department,
// emergency contact) and the amber "No Timebox Biometric Profile Linked" notice with its button. Phones only: the desktop is
// locked by the "staff details" desktop golden.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/employee.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/presentation/screens/staff_details_screen.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

import '../layout_overflow/fixtures.dart' show employee;
import '../layout_overflow/phone_screens.dart' show session;

/// An office employee (so the salary history shows), linked to Timebox, with an emergency contact and a birthday.
Map<String, dynamic> _office() => {
  ...employee(2),
  'type': 'staff',
  'category': 'administrative',
  'artistRole': '',
  'department': 'Bridal Styling & Makeup Operations',
  'role': 'Senior Customer Relationship Executive & Trainer',
  'email': 'sreelakshmi.unnikrishnan.office@teamnmakeovers.com',
  'emergencyContactName': 'Unnikrishnan Nair Parameswaran',
  'emergencyContactRelation': 'Father',
  'emergencyContactPhone': '+91 98470 55555',
  'dateOfBirth': '1996-02-11T00:00:00.000Z',
  'timeboxEmployeeId': 1042,
  'timeboxName': 'SREELAKSHMI UNNIKRISHNAN NAIR (OFFICE)',
  'baseSalary': 24000,
};

/// An artist not linked to Timebox (the amber notice).
Map<String, dynamic> _artist() => {...employee(1), 'timeboxEmployeeId': null};

class _Api implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? body, Future<void>? cancel) async {
    Object? out = const <Object?>[];
    if (o.path.startsWith('/performance/employee/')) {
      out = [
        {
          '_id': 'ev1',
          'employeeId': 'e2',
          'month': 11,
          'year': 2026,
          'learnability': 4.5,
          'responsibility': 4,
          'punctuality': 3.5,
          'commitment': 5,
          'leadership': 3,
          'composite': 4.1,
          'punctualitySource': 'timebox',
          'notes': 'Steady month; leads the new joiners well.',
          'evaluatorName': 'Hana Fathima',
          'updatedAt': '2026-12-02T10:00:00.000Z',
        },
      ];
    }
    if (o.path.endsWith('/increments')) {
      out = [
        {
          '_id': 'i1',
          'employeeId': 'e2',
          'previousSalary': 21000,
          'newSalary': 24000,
          'reason': 'Annual review — took over the bridal trainee batch',
          'effectiveDate': '2026-04-01T00:00:00.000Z',
          'appliedBy': {'name': 'Hana Fathima'},
        },
      ];
    }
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
}

/// Pumps the page for [json] at [width] × 844 and text scale [scale] → every Flutter error while it laid out (overflows included).
Future<List<String>> _pump(WidgetTester t, Map<String, dynamic> json, double width, double scale) async {
  t.view.physicalSize = Size(width, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final errors = <String>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (d) => errors.add(d.toString());
  addTearDown(() => FlutterError.onError = previous);
  final dio = Dio(BaseOptions(baseUrl: 'http://fake.test/api'))..httpClientAdapter = _Api();
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        dioProvider.overrideWithValue(dio),
        authSessionProvider.overrideWithValue(session('admin')),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: StaffDetailsScreen(employee: Employee.fromJson(json)),
      ),
    ),
  );
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  // scroll through the whole page, so every section is laid out
  final scroll = find.byType(Scrollable).first;
  for (var i = 0; i < 12; i++) {
    await t.drag(scroll, const Offset(0, -400));
    await t.pump(const Duration(milliseconds: 50));
  }
  FlutterError.onError = previous;
  // each as "<how much> @ <the widget's line>"
  return [
    for (final e in errors.where((e) => e.contains('overflowed')))
      '${RegExp(r'overflowed by [0-9.]+ pixels on the \w+').firstMatch(e)?.group(0)} @ '
          '${RegExp(r'[a-z_]+\.dart:\d+').allMatches(e).map((m) => m.group(0)).firstWhere((s) => !s!.startsWith('staff_details_phone'), orElse: () => '?')}',
  ];
}

void main() {
  for (final width in [360.0, 390.0]) {
    for (final scale in [1.0, 1.3]) {
      for (final (who, json) in [('an office employee linked to Timebox', _office), ('an artist not linked to Timebox', _artist)]) {
        testWidgets('${width.toInt()} px, text ×$scale: $who — nothing runs past the screen', (t) async {
          final overflows = await _pump(t, json(), width, scale);
          expect(overflows, isEmpty);
        });
      }
    }
  }

  testWidgets('390 px: every header keeps its button on the screen; a long e-mail wraps', (t) async {
    await _pump(t, _office(), 390, 1);
    for (final label in ['Evaluate', 'Add Increment', 'Manage Binding']) {
      final button = find.text(label);
      expect(button, findsOneWidget, reason: label);
      expect(t.getRect(button).right, lessThanOrEqualTo(390 - 16), reason: '$label is on the screen');
    }
    // the e-mail is shown whole, on more lines if it needs them
    final email = find.text('sreelakshmi.unnikrishnan.office@teamnmakeovers.com');
    expect(t.getRect(email).right, lessThanOrEqualTo(390 - 16));
  });

  testWidgets('390 px: the amber notice keeps Link Account (under its text); the page sides are 16 px', (t) async {
    await _pump(t, _artist(), 390, 1);
    final link = find.text('Link Account');
    expect(link, findsOneWidget);
    expect(t.getRect(link).right, lessThanOrEqualTo(390 - 16));
    expect(t.getRect(link).top, greaterThan(t.getRect(find.text('No Timebox Biometric Profile Linked')).bottom), reason: 'under the text');
    final card = find.ancestor(of: find.text('Contact & Role Information'), matching: find.byType(Card));
    expect(t.getRect(card).left, 16, reason: 'the phone page gutter');
  });
}
