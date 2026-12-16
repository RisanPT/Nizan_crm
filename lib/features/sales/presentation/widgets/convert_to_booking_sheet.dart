import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/state/data_refresh.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/bookings/data/booking_form.dart';
import 'package:nizan_crm/features/bookings/presentation/widgets/booking_form_card.dart';
import 'package:nizan_crm/features/sales/data/lead.dart';

/// "Convert to booking" on a lead: send the client her booking confirmation
/// form (she fills her details, confirms the quoted package and uploads the
/// advance screenshot — a pending booking is made from it), or fill the
/// booking yourself as before.
class ConvertToBookingSheet extends ConsumerStatefulWidget {
  const ConvertToBookingSheet({super.key, required this.lead, required this.onFillMyself});
  final Lead lead;
  final VoidCallback onFillMyself;

  @override
  ConsumerState<ConvertToBookingSheet> createState() => _ConvertToBookingSheetState();
}

class _ConvertToBookingSheetState extends ConsumerState<ConvertToBookingSheet> {
  bool _busy = false;

  String get _id => widget.lead.id;

  Future<void> _run(Future<void> Function() f) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await f();
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copyLink() => _run(() async {
        final form = await ref.read(bookingFormServiceProvider).link(_id);
        await Clipboard.setData(ClipboardData(text: form.url));
        ref.invalidate(leadBookingFormProvider(_id));
        if (mounted) showSuccessSnackBar(context, 'Link copied. Paste it in the client\'s WhatsApp chat.');
      });

  Future<void> _retry() => _run(() async {
        await ref.read(bookingFormServiceProvider).retryBooking(_id);
        ref.invalidate(leadBookingFormProvider(_id));
        ref.refreshData.bookings();
        if (mounted) showSuccessSnackBar(context, 'Pending booking created.');
      });

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final async = ref.watch(leadBookingFormProvider(_id));
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
          child: Column(
            key: const Key('convertToBookingSheet'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(
                  child: Text('Convert to booking',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: crm.textPrimary)),
                ),
                if (_busy) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
              ]),
              Text(widget.lead.name, style: TextStyle(fontSize: 13, color: crm.textSecondary)),
              const SizedBox(height: 14),
              _panel(
                crm,
                icon: Icons.link,
                title: 'Send booking form to client',
                subtitle: 'She fills her details, confirms the quoted package and uploads the advance screenshot. '
                    'A pending booking is made from it for you to check and confirm.',
                child: async.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(12),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (e, _) => Row(children: [
                    Expanded(child: Text(friendlyErrorMessage(e), style: TextStyle(color: crm.textSecondary))),
                    TextButton(onPressed: () => ref.invalidate(leadBookingFormProvider(_id)), child: const Text('Retry')),
                  ]),
                  data: (form) => _formState(crm, form),
                ),
              ),
              const SizedBox(height: 12),
              _panel(
                crm,
                icon: Icons.edit_note,
                title: 'Fill booking myself',
                subtitle: 'Open the booking form and enter everything yourself (walk-in or phone booking).',
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton(
                    key: const Key('fillMyself'),
                    onPressed: widget.onFillMyself,
                    child: const Text('Fill booking myself'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _formState(CrmTheme crm, BookingForm? form) {
    final muted = TextStyle(fontSize: 12.5, color: crm.textSecondary);
    if (form == null || !form.hasQuote) {
      return Text(
        'No quote saved for this lead yet. In Quotes, fill her quote with the same phone number '
        '(${widget.lead.phone.isEmpty ? 'the lead\'s number' : widget.lead.phone}) and tap "Save quote to lead". '
        'Then come back here to copy the link.',
        style: muted,
      );
    }

    if (form.submitted) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (form.bookingId.isNotEmpty)
          Row(children: [
            Expanded(
              child: formChip(crm, 'Pending booking #${form.bookingNumber} created', crm.success, Icons.event_available),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                context.push('/booking/manage/${form.bookingId}');
              },
              child: const Text('Open booking'),
            ),
          ])
        else ...[
          formChip(crm, 'Booking not created', crm.destructive, Icons.error_outline),
          const SizedBox(height: 6),
          Text(form.bookingError, style: TextStyle(fontSize: 12.5, color: crm.destructive)),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(onPressed: _busy ? null : _retry, child: const Text('Create pending booking')),
          ),
        ],
        const SizedBox(height: 12),
        BookingFormSubmissionView(form: form),
      ]);
    }

    final String status;
    final Color color;
    if (form.linkCopyCount == 0) {
      status = 'Not sent yet';
      color = crm.textSecondary;
    } else if (form.openedAt != null) {
      status = 'Opened by the client ${formWhen(form.openedAt)} · not submitted yet';
      color = crm.warning;
    } else {
      status = 'Link copied ${formWhen(form.linkCopiedAt)}'
          '${form.linkCopyCount > 1 ? ' (${form.linkCopyCount} times)' : ''} · not opened yet';
      color = crm.textSecondary;
    }
    final q = form.quote!;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(
        'Quote${q.no.isNotEmpty ? ' ${q.no}' : ''} on this lead'
        '${q.savedByName.isNotEmpty ? ' (saved by ${q.savedByName})' : ''}:',
        style: muted,
      ),
      const SizedBox(height: 4),
      for (final o in q.options)
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Text(
            '• ${o.label}${o.recommended && q.options.length > 1 ? ' (recommended)' : ''} — ${formInr(o.total)}'
            '${o.advance > 0 ? ', advance ${formInr(o.advance)}' : ''}',
            style: TextStyle(fontSize: 13, color: crm.textPrimary),
          ),
        ),
      if (q.options.length > 1) Text('She picks one of these on the form.', style: muted),
      const SizedBox(height: 10),
      formChip(crm, status, color, Icons.schedule),
      const SizedBox(height: 10),
      FilledButton.icon(
        key: const Key('copyFormLink'),
        onPressed: _busy ? null : _copyLink,
        icon: const Icon(Icons.link, size: 18),
        label: const Text('Copy link for client'),
      ),
    ]);
  }

  Widget _panel(CrmTheme crm,
          {required IconData icon, required String title, required String subtitle, required Widget child}) =>
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: crm.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: crm.border),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(icon, size: 18, color: crm.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(title, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: crm.textPrimary)),
            ),
          ]),
          const SizedBox(height: 4),
          Text(subtitle, style: TextStyle(fontSize: 12, color: crm.textSecondary)),
          const SizedBox(height: 12),
          child,
        ]),
      );
}
