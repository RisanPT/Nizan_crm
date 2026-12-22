// Audit row 47 (code reading: "the card date Text is not flexible"): not a bug. The card's top row puts the date first and
// lets the priority + status shrink, so even the longest status ("Pending Lost Approval", Hot) at 320 px with 1.3× text,
// or 360 px with 2× text, never cuts the date or overflows. This test keeps it that way.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/features/sales/presentation/screens/sales_workspace_screen.dart';

import '../layout_overflow/fixtures.dart';
import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

Object? _api(RequestOptions r) {
  if (r.path == '/leads') {
    final first = fakeApi(r)! as Map<String, dynamic>;
    return {
      ...first,
      ...page([
        for (var i = 0; i < 4; i++) {...lead(i), 'status': 'Pending Lost Approval', 'priority': 'Hot'},
      ]),
    };
  }
  return fakeApi(r);
}

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [
    PhoneConfig('320x700 @1.3x', Size(320, 700), 1.3),
    phone360Large,
    PhoneConfig('360x800 @2x', Size(360, 800), 2.0),
  ]) {
    testWidgets('${config.label}: the longest status never cuts the card date', (t) async {
      final run = await pumpPhoneScreen(
        t,
        PhoneScreen(
          name: 'sales leads',
          file: 'lib/features/sales/presentation/screens/sales_leads_screen.dart',
          route: '/sales/leads',
          session: session('sales'),
          api: _api,
          build: (_) => const SalesWorkspaceScreen(),
        ),
        config,
      );
      expect(run.summaries, isEmpty);
    });
  }
}
