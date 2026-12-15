import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/bookings/data/booking_form.dart';

/// On a booking made from the client's "Booking confirmation form": what she
/// submitted (read-only) — the package and amounts she confirmed, her advance
/// with the payment screenshot, her dates, times and places, and what Sales
/// should check before confirming. Shows nothing for other bookings.
class BookingFormCard extends ConsumerWidget {
  const BookingFormCard({super.key, required this.bookingId});
  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final form = ref.watch(bookingFormProvider(bookingId)).value;
    if (form == null || !form.submitted) return const SizedBox.shrink();
    final crm = context.crmColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Container(
        key: const Key('bookingFormCard'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: crm.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: crm.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Icon(Icons.assignment_turned_in_outlined, size: 18, color: crm.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text("Client's booking form",
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: crm.textPrimary)),
              ),
            ]),
            const SizedBox(height: 4),
            Text(
              'This booking was made from what the client submitted. Check her details and the payment screenshot, '
              'then confirm the booking. Accounts verify the advance.',
              style: TextStyle(fontSize: 12, color: crm.textSecondary),
            ),
            const SizedBox(height: 12),
            BookingFormSubmissionView(form: form),
          ],
        ),
      ),
    );
  }
}

/// Her submission, read-only: check chips, what she confirmed, her advance
/// and screenshot, her answers. Used on the booking and in Convert to booking.
class BookingFormSubmissionView extends StatelessWidget {
  const BookingFormSubmissionView({super.key, required this.form});
  final BookingForm form;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final a = form.answers!;
    final issues = form.checkItems.where((i) => i.result == 'mismatch').toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(spacing: 8, runSpacing: 6, children: [
          formChip(crm, 'Submitted ${formWhen(a.submittedAt)}', crm.success, Icons.check_circle_outline),
          issues.isEmpty
              ? formChip(crm, 'Matches the quote', crm.success, Icons.verified_outlined)
              : formChip(crm, 'Please check — call the client', crm.destructive, Icons.warning_amber_rounded),
        ]),
        for (final i in issues) ...[
          const SizedBox(height: 6),
          Text('${i.label}: she gave ${i.client}; expected ${i.expected}',
              style: TextStyle(fontSize: 12.5, color: crm.destructive)),
        ],
        if (a.confirmedSummary != null) ...[
          const SizedBox(height: 12),
          _summary(crm, a.confirmedSummary!),
        ],
        const SizedBox(height: 12),
        _advance(context, crm, a),
        const SizedBox(height: 14),
        _answers(crm, a),
      ],
    );
  }

  /// The package and amounts as shown to her when she ticked "correct".
  Widget _summary(CrmTheme crm, BookingFormSummary sum) {
    Widget line(String label, String detail, double? amount, {Color? color, bool bold = false, double? was}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: crm.border))),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label,
                    style: TextStyle(
                        fontSize: 13, fontWeight: bold ? FontWeight.w800 : FontWeight.w500, color: color ?? crm.textPrimary)),
                if (detail.isNotEmpty) Text(detail, style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
              ]),
            ),
            if (amount != null && was != null && was > amount) ...[
              Text(formInr(was),
                  style: TextStyle(
                      fontSize: 12, color: crm.textSecondary, decoration: TextDecoration.lineThrough)),
              const SizedBox(width: 6),
            ],
            if (amount != null)
              Text(formInr(amount),
                  style: TextStyle(
                      fontSize: 13, fontWeight: bold ? FontWeight.w800 : FontWeight.w600, color: color ?? crm.textPrimary)),
          ]),
        );
    return Container(
      decoration: BoxDecoration(border: Border.all(color: crm.border), borderRadius: BorderRadius.circular(10)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          child: Text(
              'PACKAGE SHE CONFIRMED${sum.optionLabel.isNotEmpty ? ' · ${sum.optionLabel.toUpperCase()}' : ''}',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: crm.textSecondary, letterSpacing: 0.6)),
        ),
        for (final p in sum.packages) line(p.label, p.detail, p.amount, was: p.was),
        if (sum.coupon != null)
          line('Coupon ${sum.coupon!.code} (${sum.coupon!.percentText} off the package)', 'already taken off the package price',
              sum.coupon!.amount > 0 ? -sum.coupon!.amount : null,
              color: crm.success),
        for (final x in sum.addons) line(x.label, x.detail, x.amount),
        if (sum.discount > 0) line('Discount', '', -sum.discount),
        line('Final amount', '', sum.finalAmount, color: crm.primary, bold: true),
        if (sum.advance > 0) line('Advance in the quote', '', sum.advance),
        line('Balance after her advance', '', sum.balance, bold: true),
      ]),
    );
  }

  Widget _advance(BuildContext context, CrmTheme crm, BookingFormAnswers a) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: crm.success.withValues(alpha: 0.06),
        border: Border.all(color: crm.success.withValues(alpha: 0.3)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(children: [
        Icon(Icons.payments_outlined, size: 20, color: crm.success),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Advance she paid', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
            Text(formInr(a.advancePaid),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: crm.textPrimary)),
          ]),
        ),
        if (a.advanceProofUrl.isNotEmpty)
          OutlinedButton.icon(
            onPressed: () => showAdvanceScreenshot(context, a.advanceProofUrl),
            icon: const Icon(Icons.image_outlined, size: 18),
            label: const Text('Screenshot'),
          ),
      ]),
    );
  }

  Widget _answers(CrmTheme crm, BookingFormAnswers a) {
    Widget row(String label, String value, {String? link}) {
      if (value.trim().isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 120, child: Text(label, style: TextStyle(fontSize: 12.5, color: crm.textSecondary))),
          Expanded(
            child: link == null || link.isEmpty
                ? SelectableText(value, style: TextStyle(fontSize: 13, color: crm.textPrimary))
                : InkWell(
                    onTap: () => launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication),
                    child: Text(value,
                        style: TextStyle(fontSize: 13, color: crm.primary, decoration: TextDecoration.underline)),
                  ),
          ),
        ]),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('HER ANSWERS (READ-ONLY)',
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: crm.textSecondary, letterSpacing: 0.6)),
        const SizedBox(height: 8),
        row('Bride name', a.brideName),
        for (final (i, e) in a.events.indexed) ...[
          row(a.events.length > 1 ? 'Event ${i + 1}' : 'Event', formDay(e.date)),
          row('Ready by', formTime(e.readyTime)),
          row('Place', e.place),
          if (e.mapUrl.isNotEmpty) row('Google location', 'Open map', link: e.mapUrl),
        ],
        row('Outfit', a.outfit),
        row('Extra contact', a.extraContact),
        row('PIN code', a.pincode),
        row('Gmail', a.email),
        row('Notes accepted', a.accepted ? 'Yes — advance not refundable, add-ons extra' : 'No'),
        const SizedBox(height: 4),
        Text(
          'Ready times are not put in the booking schedule — set the work times yourself.',
          style: TextStyle(fontSize: 11.5, color: crm.textSecondary),
        ),
      ],
    );
  }
}

/// Opens her payment screenshot full size (pinch to zoom), with a link to
/// open it in the browser.
Future<void> showAdvanceScreenshot(BuildContext context, String url) => showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
            child: InteractiveViewer(
              child: Image.network(
                url,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Could not load the screenshot.'),
                ),
              ),
            ),
          ),
          OverflowBar(alignment: MainAxisAlignment.end, children: [
            TextButton(
              onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
              child: const Text('Open in browser'),
            ),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          ]),
        ]),
      ),
    );

Widget formChip(CrmTheme crm, String text, Color color, IconData icon) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 5),
        Flexible(child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color))),
      ]),
    );

String formWhen(DateTime? d) => d == null ? '' : 'on ${DateFormat('d MMM, h:mm a').format(d)}';

String formDay(String key) {
  final d = DateTime.tryParse(key);
  return d == null ? key : DateFormat('EEE, d MMM y').format(d);
}

String formTime(String hhmm) {
  final p = hhmm.split(':');
  if (p.length != 2) return hhmm;
  final h = int.tryParse(p[0]), m = int.tryParse(p[1]);
  if (h == null || m == null) return hhmm;
  return DateFormat('h:mm a').format(DateTime(2000, 1, 1, h, m));
}

String formInr(double? v) =>
    v == null ? '—' : NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0).format(v);
