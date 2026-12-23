import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

/// Where each coming booking's client verification stands (server: GET /api/client-journey/verifications).
class ClientVerification {
  ClientVerification.fromJson(Map<String, dynamic> j)
      : bookingId = '${j['bookingId'] ?? ''}',
        bookingNumber = '${j['bookingNumber'] ?? ''}',
        client = '${j['client'] ?? ''}',
        phone = '${j['phone'] ?? ''}',
        day = '${j['day'] ?? ''}',
        moreDays = (j['moreDays'] as num?)?.toInt() ?? 0,
        packages = '${j['packages'] ?? ''}',
        ownerName = '${j['ownerName'] ?? ''}',
        mine = j['mine'] == true,
        status = '${j['status'] ?? ''}',
        sendsOn = '${j['sendsOn'] ?? ''}',
        sentAt = DateTime.tryParse('${j['sentAt'] ?? ''}')?.toLocal(),
        submittedAt = DateTime.tryParse('${j['submittedAt'] ?? ''}')?.toLocal(),
        failed = j['failed'] == true,
        missing = [for (final m in (j['missing'] as List? ?? const [])) '$m'];
  final String bookingId, bookingNumber, client, phone, day, packages, ownerName, status, sendsOn;
  final int moreDays;
  final bool mine, failed;
  final DateTime? sentAt, submittedAt;
  final List<String> missing;

  /// Does [text] (a name, number or phone) match this row?
  bool matches(String text) {
    final q = text.trim().toLowerCase();
    if (q.isEmpty) return true;
    final digits = q.replaceAll(RegExp(r'\D'), '');
    return client.toLowerCase().contains(q) ||
        bookingNumber.toLowerCase().contains(q) ||
        (digits.length >= 4 && phone.replaceAll(RegExp(r'\D'), '').contains(digits));
  }
}

typedef VerificationList = ({List<ClientVerification> items, Map<String, int> counts, bool canWrite});

/// The last 10 digits of a phone number — how a client is matched to her bookings.
String phoneKey(String? phone) {
  final d = (phone ?? '').replaceAll(RegExp(r'\D'), '');
  return d.length < 10 ? '' : d.substring(d.length - 10);
}

final clientVerificationsProvider = FutureProvider.autoDispose<VerificationList>((ref) async {
  try {
    final j = Map<String, dynamic>.from((await ref.watch(dioProvider).get('/client-journey/verifications')).data as Map);
    return (
      items: [for (final x in (j['items'] as List? ?? const [])) ClientVerification.fromJson(Map<String, dynamic>.from(x as Map))],
      counts: {for (final e in Map<String, dynamic>.from(j['counts'] as Map? ?? const {}).entries) e.key: (e.value as num).toInt()},
      canWrite: j['canWrite'] == true,
    );
  } catch (e) {
    throw AppException(e, action: 'load the client verifications');
  }
});

/// The label of each client by [phoneKey]: her soonest booking that is due (one not due yet is not labelled).
final verificationByPhoneProvider = Provider.autoDispose<Map<String, String>>((ref) {
  final items = ref.watch(clientVerificationsProvider).value?.items ?? const <ClientVerification>[];
  final out = <String, String>{};
  for (final i in items) {
    final k = phoneKey(i.phone);
    if (k.isNotEmpty && i.status != 'later') out.putIfAbsent(k, () => i.status);
  }
  return out;
});
