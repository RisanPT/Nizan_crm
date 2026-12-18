// Phase 2, audit row 11: on a phone an Accounts → Invoices row squeezed number, client, status and amount into four ~70 px
// columns: the "INVOICE PENDING" tag could not shrink and painted over the client name, and amounts and "Bal:" were cut.
// The row is now three lines on phones (number + tag · amount / date · balance / client · status), with the same widgets.
// (Desktop: test/goldens "accounts invoices" unchanged.)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/features/accounts/presentation/screens/accounts_invoices_screen.dart';

import '../layout_overflow/fixtures.dart';
import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

PhoneScreen _screen() => PhoneScreen(
  name: 'accounts invoices',
  file:
      'lib/features/accounts/presentation/screens/accounts_invoices_screen.dart',
  route: '/accounts/invoices',
  session: session('accounts'),
  api: fakeApi,
  build: (_) => const AccountsInvoicesScreen(),
);

bool _overlap(Rect a, Rect b) =>
    a.overlaps(b) && a.intersect(b).width > 0.5 && a.intersect(b).height > 0.5;

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large]) {
    testWidgets(
      '${config.label}: the pending tag, client name and amounts do not overlap or overflow',
      (t) async {
        final clashes = <String>[];
        var rows = 0;
        final run = await pumpPhoneScreen(
          t,
          _screen(),
          config,
          inspect: (t) {
            final tags = find.text('INVOICE PENDING');
            rows = tags.evaluate().length;
            for (final tag in tags.evaluate()) {
              final tile = find
                  .ancestor(
                    of: find.byWidget(tag.widget),
                    matching: find.byType(ListTile),
                  )
                  .first;
              final tagRect = t.getRect(find.byWidget(tag.widget));
              for (final e
                  in find
                      .descendant(of: tile, matching: find.byType(Text))
                      .evaluate()) {
                final w = e.widget as Text;
                if (w.data == null || w.data == 'INVOICE PENDING') continue;
                final r = t.getRect(find.byWidget(w));
                if (_overlap(tagRect, r)) clashes.add('tag over "${w.data}"');
              }
            }
          },
        );
        expect(
          rows,
          greaterThan(0),
          reason: 'the fixtures have bookings without an invoice number',
        );
        expect(run.summaries, isEmpty);
        expect(clashes, isEmpty);
      },
    );
  }
}
