import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/crm/presentation/screens/client_verification_screen.dart';
import 'package:nizan_crm/features/crm/services/crm_verification_service.dart';

// Client Verification: the stage filter, the search, "My clients", and the label per client phone. No network.
ClientVerification _v(String id, String client, String status, {String phone = '9000000000', bool mine = false, List<String> missing = const []}) =>
    ClientVerification.fromJson({'bookingId': id, 'bookingNumber': 'TN-$id', 'client': client, 'phone': phone, 'day': '2026-12-30', 'moreDays': 1, 'packages': 'Bridal', 'status': status, 'sendsOn': '2027-07-01', 'mine': mine, 'missing': missing});

void main() {
  final items = [
    _v('1', 'Anjali', 'pending', phone: '+91 98765 43210', mine: true),
    _v('2', 'Fathima', 'pending', missing: ['hairstyle photo']),
    _v('3', 'Meera', 'review', phone: '9111111111'),
    _v('4', 'Diya', 'later', phone: '9222222222'),
    _v('5', 'Sara', 'not_sent', phone: '9333333333'),
  ];

  for (final size in const [Size(360, 900), Size(1200, 900)]) {
    testWidgets('filters by stage, search and owner at ${size.width}', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(ProviderScope(
        overrides: [clientVerificationsProvider.overrideWith((ref) async => (items: items, counts: <String, int>{}, canWrite: true))],
        child: MaterialApp(theme: AppTheme.lightTheme, home: const ClientVerificationScreen()),
      ));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.text('Verification pending (2)'), findsOneWidget);
      expect(find.text('Anjali'), findsOneWidget);
      expect(find.text('Meera'), findsNothing);
      expect(find.text('Needed again: hairstyle photo'), findsOneWidget);

      await t.tap(find.byKey(const Key('verification_mine')));
      await t.pumpAndSettle();
      expect(find.text('Fathima'), findsNothing);
      await t.tap(find.byKey(const Key('verification_mine')));

      await t.tap(find.byKey(const Key('verification_not_sent')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('verificationSend_5')), findsOneWidget);

      await t.tap(find.byKey(const Key('verification_all')));
      await t.enterText(find.byKey(const Key('verificationSearch')), '98765');
      await t.pumpAndSettle();
      expect(find.text('Anjali'), findsOneWidget);
      expect(find.text('Sara'), findsNothing);
    });
  }

  test('a client is labelled by phone; not-due bookings are not labelled', () async {
    final c = ProviderContainer(overrides: [clientVerificationsProvider.overrideWith((ref) async => (items: items, counts: <String, int>{}, canWrite: true))]);
    addTearDown(c.dispose);
    final sub = c.listen(verificationByPhoneProvider, (_, _) {});
    await c.read(clientVerificationsProvider.future);
    await c.pump();
    expect(sub.read()[phoneKey('09876543210')], 'pending');
    expect(sub.read()[phoneKey('9222222222')], isNull);
  });
}
