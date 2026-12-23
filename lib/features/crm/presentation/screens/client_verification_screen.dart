import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/crm/presentation/widgets/crm_booking_care_card.dart' show crmDayLabel;
import 'package:nizan_crm/features/crm/presentation/widgets/crm_widgets.dart';
import 'package:nizan_crm/features/crm/presentation/widgets/verification_pill.dart';
import 'package:nizan_crm/features/crm/services/crm_verification_service.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

/// CRM → Client Verification (/crm/verification): every coming confirmed booking, and whether its client has checked and filled in her
/// booking page. Filter by stage, search, tap to open the booking (its answers, photos and Approve are there).
class ClientVerificationScreen extends ConsumerStatefulWidget {
  const ClientVerificationScreen({super.key, this.initialStatus = 'pending'});
  final String initialStatus;

  @override
  ConsumerState<ClientVerificationScreen> createState() => _ClientVerificationScreenState();
}

class _ClientVerificationScreenState extends ConsumerState<ClientVerificationScreen> {
  late String _status = widget.initialStatus;
  String _search = '';
  bool _mine = false;
  final _sending = <String>{};

  Future<void> _send(ClientVerification v) async {
    setState(() => _sending.add(v.bookingId));
    try {
      await ref.read(dioProvider).post('/client-journey/booking/${v.bookingId}/resend-verification');
      if (mounted) showSuccessSnackBar(context, 'Sent to ${v.client} on WhatsApp.');
      ref.invalidate(clientVerificationsProvider);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, AppException(e, action: 'send the booking link'));
    } finally {
      if (mounted) setState(() => _sending.remove(v.bookingId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final async = ref.watch(clientVerificationsProvider);
    final list = async.value;
    final base = [for (final i in list?.items ?? const <ClientVerification>[]) if ((!_mine || i.mine) && i.matches(_search)) i];
    final rows = [for (final i in base) if (_status.isEmpty || i.status == _status) i];
    final border = OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: crm.border));
    return Scaffold(
      backgroundColor: crm.background,
      appBar: AppBar(
        title: const Text('Client Verification'),
        actions: [IconButton(tooltip: 'Refresh', onPressed: () => ref.invalidate(clientVerificationsProvider), icon: const Icon(Icons.refresh))],
      ),
      body: async.hasError && list == null
          ? AppErrorView(error: async.error!, onRetry: () => ref.invalidate(clientVerificationsProvider))
          : list == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: () => ref.refresh(clientVerificationsProvider.future),
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: rows.length + 1,
                    itemBuilder: (context, n) {
                      if (n > 0) return _row(crm, rows[n - 1], list.canWrite);
                      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        TextField(
                          key: const Key('verificationSearch'),
                          onChanged: (v) => setState(() => _search = v),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: 'Search client, phone, booking no.',
                            prefixIcon: const Icon(Icons.search),
                            filled: true,
                            fillColor: crm.surface,
                            border: border,
                            enabledBorder: border,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          for (final (k, l) in [...kVerificationStages, ('', 'All')])
                            ChoiceChip(
                              key: Key('verification_${k.isEmpty ? 'all' : k}'),
                              label: Text('$l (${k.isEmpty ? base.length : base.where((i) => i.status == k).length})'),
                              selected: _status == k,
                              onSelected: (_) => setState(() => _status = k),
                            ),
                          if (list.items.any((i) => i.mine))
                            FilterChip(key: const Key('verification_mine'), label: const Text('My clients'), selected: _mine, onSelected: (v) => setState(() => _mine = v)),
                        ]),
                        const SizedBox(height: 14),
                        if (rows.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 40),
                            child: Center(
                              child: Text(
                                _search.isNotEmpty ? 'No client found.' : (_status == 'pending' ? 'No verification is pending.' : 'No clients here.'),
                                style: TextStyle(color: crm.textSecondary),
                              ),
                            ),
                          ),
                      ]);
                    },
                  ),
                ),
    );
  }

  Widget _row(CrmTheme crm, ClientVerification v, bool canWrite) {
    final when = DateFormat('d MMM, h:mm a');
    final note = switch (v.status) {
      'pending' when v.missing.isNotEmpty => 'Needed again: ${v.missing.join(', ')}',
      'pending' when v.sentAt != null => 'Link sent ${when.format(v.sentAt!)}. She has not submitted yet.',
      'pending' => 'She has not submitted yet.',
      'review' when v.submittedAt != null => 'Submitted ${when.format(v.submittedAt!)}. Check and approve.',
      'not_sent' => v.failed ? 'The WhatsApp message failed. Check her number.' : 'She has not got the link yet.',
      'later' => 'The link goes out on ${crmDayLabel(v.sendsOn)}.',
      _ => 'Approved for the artists.',
    };
    return CrmPanel(
      key: Key('verificationRow_${v.bookingId}'),
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () async {
          await context.push('/booking/manage/${v.bookingId}');
          if (mounted) ref.invalidate(clientVerificationsProvider);
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(v.client.isEmpty ? 'No name' : v.client, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: crm.textPrimary)),
              VerificationPill(v.status),
            ]),
            const SizedBox(height: 6),
            Text(
              ['${crmDayLabel(v.day)}${v.moreDays > 0 ? ' + ${v.moreDays} more day${v.moreDays == 1 ? '' : 's'}' : ''}', v.packages].where((s) => s.isNotEmpty).join(' · '),
              style: TextStyle(fontSize: 13.5, color: crm.textPrimary),
            ),
            const SizedBox(height: 2),
            Text([v.bookingNumber, v.phone, if (v.ownerName.isNotEmpty) v.ownerName].where((s) => s.isNotEmpty).join(' · '),
                style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
            const SizedBox(height: 6),
            Text(note, style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
            if (canWrite && (v.status == 'not_sent' || (v.status == 'pending')))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: OutlinedButton.icon(
                  key: Key('verificationSend_${v.bookingId}'),
                  onPressed: _sending.contains(v.bookingId) ? null : () => _send(v),
                  icon: const Icon(Icons.send_outlined, size: 16),
                  label: Text(v.status == 'pending' ? 'Send the link again' : 'Send the link'),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
