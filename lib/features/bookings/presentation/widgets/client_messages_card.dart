import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

/// The client's journey messages on a booking (server: /api/client-journey): the T-30 details check (and her answer), the 48 h
/// greeting and the live "on the way / started / completed" updates — what went, by which way, and what failed. "Send again"
/// re-sends the details check.

class ClientMessageSend {
  ClientMessageSend({required this.via, required this.ok, required this.error, this.at});
  final String via;
  final bool ok;
  final String error;
  final DateTime? at;
}

class ClientMessage {
  ClientMessage({
    required this.kind,
    required this.key,
    required this.status,
    required this.updated,
    required this.sends,
    this.lastTriedAt,
    this.answer = '',
    this.note = '',
    this.answeredAt,
    this.caseId = '',
  });
  final String kind;
  final String key;
  final String status;
  final bool updated;
  final List<ClientMessageSend> sends;
  final DateTime? lastTriedAt;
  final String answer;
  final String note;
  final DateTime? answeredAt;
  final String caseId;
}

class ClientMessages {
  ClientMessages({required this.on, required this.messages});
  final bool on;
  final List<ClientMessage> messages;
}

DateTime? _date(Object? v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
String _s(Object? v) => v?.toString() ?? '';

final clientMessagesProvider = FutureProvider.autoDispose.family<ClientMessages, String>((ref, bookingId) async {
  final dio = ref.watch(dioProvider);
  try {
    final r = await dio.get('/client-journey/booking/$bookingId');
    final m = Map<String, dynamic>.from(r.data as Map);
    final list = (m['messages'] as List? ?? const []).whereType<Map>().map((raw) {
      final x = Map<String, dynamic>.from(raw);
      final resp = x['response'] is Map ? Map<String, dynamic>.from(x['response'] as Map) : null;
      return ClientMessage(
        kind: _s(x['kind']),
        key: _s(x['key']),
        status: _s(x['status']),
        updated: x['updated'] == true,
        lastTriedAt: _date(x['lastTriedAt']),
        sends: (x['sends'] as List? ?? const []).whereType<Map>().map((s) {
          return ClientMessageSend(via: _s(s['via']), ok: s['ok'] == true, error: _s(s['error']), at: _date(s['at']));
        }).toList(),
        answer: _s(resp?['answer']),
        note: _s(resp?['note']),
        answeredAt: _date(resp?['at']),
        caseId: _s(x['caseId']),
      );
    }).toList();
    return ClientMessages(on: m['on'] == true, messages: list);
  } on DioException catch (e) {
    throw AppException(e, action: 'load the client messages');
  }
});

const _kindLabel = {
  'verification': 'Booking details check',
  'details_reminder': 'Reminder to fill her details',
  'greeting': '48-hour greeting',
  'on_the_way': 'Team on the way',
  'work_started': 'Work started',
  'work_completed': 'Work completed',
};

class ClientMessagesCard extends HookConsumerWidget {
  const ClientMessagesCard({super.key, required this.bookingId});
  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final async = ref.watch(clientMessagesProvider(bookingId));
    final sending = useState(false);

    Future<void> resend() async {
      sending.value = true;
      try {
        final r = await ref.read(dioProvider).post('/client-journey/booking/$bookingId/resend-verification');
        if (context.mounted) showSuccessSnackBar(context, _s((r.data as Map?)?['message']).isEmpty ? 'Sent.' : _s((r.data as Map)['message']));
        ref.invalidate(clientMessagesProvider(bookingId));
      } catch (e) {
        if (context.mounted) showErrorSnackBar(context, e is DioException ? AppException(e, action: 'send the details check') : e);
      } finally {
        if (context.mounted) sending.value = false;
      }
    }

    return Container(
      key: const Key('clientMessagesCard'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: crm.border)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.forum_outlined, color: crm.primary),
            const SizedBox(width: 8),
            Expanded(child: Text('Client messages', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: crm.textPrimary))),
            TextButton.icon(
              key: const Key('clientMessagesResend'),
              onPressed: sending.value ? null : resend,
              icon: sending.value
                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.send_outlined, size: 18),
              label: const Text('Send details check'),
            ),
          ]),
          const SizedBox(height: 8),
          async.when(
            loading: () => const SizedBox(height: 40, child: Center(child: CircularProgressIndicator())),
            error: (e, _) => Text(friendlyErrorMessage(e), style: TextStyle(color: crm.textSecondary)),
            data: (d) {
              if (d.messages.isEmpty) {
                return Text(
                  d.on
                      ? 'Nothing sent yet. The details check goes on WhatsApp 30 days before the event (at once if it is closer), the greeting 48 hours before.'
                      : 'Automatic client WhatsApp messages are not switched on yet.',
                  style: TextStyle(color: crm.textSecondary),
                );
              }
              return Column(children: [for (final m in d.messages) _MessageRow(m: m)]);
            },
          ),
        ],
      ),
    );
  }
}

class _MessageRow extends StatelessWidget {
  const _MessageRow({required this.m});
  final ClientMessage m;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final fmt = DateFormat('d MMM, h:mm a');
    final (color, icon, label) = switch (m.status) {
      'sent' => (crm.success, Icons.check_circle, 'Sent'),
      'sending' => (crm.warning, Icons.schedule, 'Sending'),
      _ => (crm.destructive, Icons.error_outline, 'Not delivered'),
    };
    final ways = m.sends.where((s) => s.ok).map((s) => s.via == 'email' ? 'Email' : 'WhatsApp').toSet().join(' + ');
    final lastError = m.sends.lastWhere((s) => !s.ok, orElse: () => ClientMessageSend(via: '', ok: true, error: '')).error;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_kindLabel[m.kind] ?? m.kind}${m.updated ? ' (updated)' : ''}',
                  style: TextStyle(fontWeight: FontWeight.w600, color: crm.textPrimary),
                ),
                Text(
                  [
                    label,
                    if (ways.isNotEmpty) 'by $ways',
                    if (m.lastTriedAt != null) fmt.format(m.lastTriedAt!),
                  ].join(' · '),
                  style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
                ),
                if (m.status != 'sent' && lastError.isNotEmpty)
                  Text(lastError, style: TextStyle(fontSize: 12.5, color: crm.destructive)),
                if (m.answer == 'correct')
                  Text('Client confirmed the details${m.answeredAt != null ? ' · ${fmt.format(m.answeredAt!)}' : ''}',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: crm.success)),
                if (m.answer == 'change') ...[
                  Text('Client asked for a change: "${m.note}"',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: crm.warning)),
                  if (m.caseId.isNotEmpty)
                    TextButton(
                      style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 28)),
                      onPressed: () => context.push('/crm/cases/${m.caseId}'),
                      child: const Text('Open the CRM case'),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
