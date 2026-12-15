import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/features/notifications/services/notification_sound.dart';

void main() {
  test('only stylist call notifications make a sound', () {
    for (final t in ['consultation_reminder', 'consultation_assigned', 'consultation_changed']) {
      expect(NotificationSound.forType(t), isTrue, reason: t);
    }
    for (final t in ['new_lead', 'payment_received', 'booking_created', 'payslip_ready', '']) {
      expect(NotificationSound.forType(t), isFalse, reason: t);
    }
  });

  test('play never throws when switched off', () async {
    NotificationSound.enabled = false;
    await NotificationSound.play();
    await NotificationSound.stop();
  });
}
