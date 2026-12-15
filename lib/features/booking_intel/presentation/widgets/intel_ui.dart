import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/booking_intel/data/booking_intel_models.dart';
import 'package:nizan_crm/features/booking_intel/presentation/open_date_leads_tab.dart' show offerMessage;
import 'package:nizan_crm/features/booking_intel/presentation/widgets/level_style.dart';
import 'package:nizan_crm/features/booking_intel/services/booking_intel_service.dart';
import 'package:nizan_crm/features/marketing/presentation/leadreport/lead_report_widgets.dart' show telUri, whatsappNumber;
import 'package:nizan_crm/features/marketing/services/lead_report_service.dart' show leadLinkOpenerProvider;

// Booking Intelligence → pieces the Today board, the dead-slot table and Results share: money, a KPI tile, a panel, the lead lines
// (Call · WhatsApp · Offered) and the note dialog.

final _inr = NumberFormat.decimalPattern('en_IN');

/// ₹1,20,000 — or, [compact], ₹1.2L / ₹45k / ₹800.
String fmtInr(double v, {bool compact = false}) {
  if (!compact) return '₹${_inr.format(v.round())}';
  if (v >= 10000000) return '₹${(v / 10000000).toStringAsFixed(1)}Cr';
  if (v >= 100000) return '₹${(v / 100000).toStringAsFixed(v >= 1000000 ? 0 : 1)}L';
  if (v >= 1000) return '₹${(v / 1000).toStringAsFixed(0)}k';
  return '₹${v.round()}';
}

/// "One slot ≈ ₹15,000 (the average of 240 bookings, last 180 days)" — or the set figure when there are too few bookings.
String slotValueNote(SlotValue v) => v.learned
    ? 'One artist slot ≈ ${fmtInr(v.value)} (the average work over ${v.from} bookings, last 180 days).'
    : 'One artist slot ≈ ${fmtInr(v.value)} (a set figure until there are enough bookings to learn it).';

Color deadKindColor(CrmTheme crm, DeadKind k) => switch (k) {
      DeadKind.lateFreed => crm.destructive,
      DeadKind.quietDay => crm.accent,
      DeadKind.teamSlot => crm.primary,
    };

IconData deadKindIcon(DeadKind k) => switch (k) {
      DeadKind.lateFreed => Icons.notification_important_outlined,
      DeadKind.quietDay => Icons.wb_sunny_outlined,
      DeadKind.teamSlot => Icons.event_seat_outlined,
    };

/// "Slot freed late · morning · urgent", "Quiet day · 6 of 6 slots free", "Team Irfana · evening free". [short]: without the free count
/// (the dead-slot table has its own column for it).
String deadSlotTitle(DeadSlotItem s, {bool short = false}) => switch (s.kind) {
      DeadKind.lateFreed => 'Slot freed late · ${s.half}${s.hot ? ' · urgent' : ''}',
      DeadKind.quietDay => short ? 'Quiet day' : 'Quiet day · ${s.free} of ${s.planned} slots free',
      DeadKind.teamSlot => '${s.teamName} · ${s.half} free',
    };

String deadSlotRegion(DeadSlotItem s) => s.regionName.isNotEmpty ? s.regionName : 'Region not known';

/// A number with its label, for the strips on Today and Results.
class IntelKpi extends StatelessWidget {
  const IntelKpi({super.key, required this.label, required this.value, required this.color, this.sub, this.icon, this.width = 200});
  final String label, value;
  final String? sub;
  final Color color;
  final IconData? icon;
  final double width;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Container(
      width: width,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: crm.border)),
      child: Row(children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.13), shape: BoxShape.circle),
          child: Icon(icon ?? Icons.insights_rounded, size: 19, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 20, height: 1.15, fontWeight: FontWeight.w800, color: crm.textPrimary)),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: crm.textSecondary)),
            if (sub != null) Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: crm.textSecondary)),
          ]),
        ),
      ]),
    );
  }
}

/// A titled card: a coloured mark, the title with its count, one line on what to do, then the rows.
class IntelPanel extends StatelessWidget {
  const IntelPanel({super.key, required this.title, required this.color, required this.children, this.count, this.hint, this.trailing});
  final String title;
  final String? hint;
  final int? count;
  final Color color;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: crm.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(width: 4, height: 34, margin: const EdgeInsets.only(right: 10, top: 2), decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text.rich(TextSpan(children: [
                  TextSpan(text: title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: crm.textPrimary)),
                  if (count != null) TextSpan(text: '  $count', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: crm.textSecondary)),
                ])),
                if (hint != null) Text(hint!, style: TextStyle(fontSize: 12, color: crm.textSecondary)),
              ]),
            ),
            ?trailing,
          ]),
        ),
        Divider(height: 1, color: crm.border),
        ...children,
      ]),
    );
  }
}

class IntelBadge extends StatelessWidget {
  const IntelBadge({super.key, required this.text, required this.color});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: crm.textPrimary)),
    );
  }
}

/// The WhatsApp line for a lead who could fill [slot]: her own date when it is the slot's, else the slot's date as an option near hers.
String slotOfferMessage(DeadSlotItem slot, SlotLead l) {
  final first = l.name.trim().split(RegExp(r'\s+')).first;
  final hi = first.isEmpty ? 'Hello' : 'Hello $first';
  final slotDay = fmtIntelDay(slot.day);
  if (slot.kind == DeadKind.lateFreed && l.daysAway == 0) return '$hi, a slot just opened on $slotDay. Shall I hold it for you with the advance today?';
  if (l.daysAway == 0) return '$hi, good news: $slotDay is still open with us. Shall I block it for you with the advance?';
  return '$hi, we have an artist free on $slotDay, close to your date (${fmtIntelDay(l.day)}). Would that day work for you?';
}

/// Call · WhatsApp · Mark offered for one lead; each refreshes the lists it touches.
class _LeadActions extends ConsumerStatefulWidget {
  const _LeadActions({required this.leadId, required this.phone, required this.whatsapp, required this.message, required this.offerable, this.deadSlotId = '', this.keyPrefix = 'lead'});
  final String leadId, phone, whatsapp, message, deadSlotId, keyPrefix;
  final bool offerable;

  @override
  ConsumerState<_LeadActions> createState() => _LeadActionsState();
}

class _LeadActionsState extends ConsumerState<_LeadActions> {
  bool _busy = false;
  bool _done = false;

  Future<void> _open(Uri? uri) async {
    if (uri == null) return showErrorSnackBar(context, null, fallback: 'This lead has no number that can be dialled.');
    final ok = await ref.read(leadLinkOpenerProvider)(uri);
    if (!ok && mounted) showErrorSnackBar(context, null, fallback: 'Could not open that. Is there an app for it on this device?');
  }

  Future<void> _offered() async {
    setState(() => _busy = true);
    try {
      await ref.read(bookingIntelServiceProvider).markOffered(widget.leadId, channel: 'call or WhatsApp', deadSlotId: widget.deadSlotId);
      if (!mounted) return;
      setState(() => _done = true);
      showSuccessSnackBar(context, 'Marked as offered');
      ref.invalidate(deadSlotsProvider);
      ref.invalidate(intelTodayProvider);
      ref.invalidate(openDateLeadsProvider);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wa = whatsappNumber(widget.whatsapp.isNotEmpty ? widget.whatsapp : widget.phone);
    final can = widget.offerable && !_done;
    final p = '${widget.keyPrefix}_${widget.leadId}';
    return Row(mainAxisSize: MainAxisSize.min, children: [
      IconButton(key: Key('${p}_call'), tooltip: 'Call', visualDensity: VisualDensity.compact, onPressed: () => _open(telUri(widget.phone)), icon: const Icon(Icons.call_outlined, size: 19)),
      IconButton(
        key: Key('${p}_wa'),
        tooltip: 'WhatsApp with the offer filled in',
        visualDensity: VisualDensity.compact,
        onPressed: wa == null ? null : () => _open(Uri.parse('https://wa.me/$wa?text=${Uri.encodeComponent(widget.message)}')),
        icon: const Icon(Icons.chat_outlined, size: 19),
      ),
      TextButton(
        key: Key('${p}_offered'),
        onPressed: _busy || !can ? null : _offered,
        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
        child: Text(can ? 'Offered' : 'Offered ✓'),
      ),
    ]);
  }
}

/// One lead who could fill a dead slot: name, her date against the slot's, priority — and the actions when [canAct].
class SlotLeadLine extends StatelessWidget {
  const SlotLeadLine({super.key, required this.slot, required this.lead, required this.canAct});
  final DeadSlotItem slot;
  final SlotLead lead;
  final bool canAct;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final when = lead.daysAway == 0 ? 'wants this date' : '${fmtIntelDay(lead.day)} (${lead.daysAway > 0 ? '+' : ''}${lead.daysAway} day${lead.daysAway.abs() == 1 ? '' : 's'})';
    return Padding(
      key: Key('slot_lead_${slot.id}_${lead.leadId}'),
      padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
      child: Row(children: [
        Icon(Icons.person_outline_rounded, size: 17, color: crm.textSecondary),
        const SizedBox(width: 8),
        Expanded(
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: lead.name.isEmpty ? 'Lead' : lead.name, style: TextStyle(fontWeight: FontWeight.w700, color: crm.textPrimary)),
              TextSpan(text: '  ·  $when', style: TextStyle(color: crm.textSecondary)),
              if (lead.priority.isNotEmpty) TextSpan(text: '  ·  ${lead.priority}', style: TextStyle(fontWeight: FontWeight.w700, color: lead.priority == 'Hot' ? crm.destructive : crm.textSecondary)),
            ]),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12.5),
          ),
        ),
        if (canAct)
          _LeadActions(
            leadId: lead.leadId,
            phone: lead.phone,
            whatsapp: lead.whatsapp,
            message: slotOfferMessage(slot, lead),
            offerable: lead.offerable,
            deadSlotId: slot.id,
            keyPrefix: 'sl_${slot.id}',
          ),
      ]),
    );
  }
}

/// A worklist lead on the Today board (Hot on last slots, waitlisted): name, date, level — and the actions.
class OpenLeadLine extends StatelessWidget {
  const OpenLeadLine({super.key, required this.lead, this.note});
  final OpenDateLead lead;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Padding(
      key: Key('today_lead_${lead.leadId}'),
      padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(lead.name.isEmpty ? 'Lead' : lead.name, style: TextStyle(fontWeight: FontWeight.w700, color: crm.textPrimary)),
            Text(
              [
                '${fmtIntelDay(lead.day)} · ${daysOutText(lead.daysOut)}',
                lead.regionKnown ? lead.regionName : 'Region not known',
                ?note,
                if (lead.assignedToName.isNotEmpty) 'with ${lead.assignedToName}',
              ].join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: crm.textSecondary),
            ),
            const SizedBox(height: 3),
            LevelChip(level: lead.level, free: lead.free, dense: true),
          ]),
        ),
        _LeadActions(leadId: lead.leadId, phone: lead.phone, whatsapp: lead.whatsapp, message: offerMessage(lead), offerable: lead.offerable, keyPrefix: 'tl'),
      ]),
    );
  }
}

/// A short note. → the text ('' when optional and left empty), or null when cancelled.
Future<String?> askIntelNote(BuildContext context, {required String title, bool required = false}) =>
    showDialog<String>(context: context, builder: (_) => _NoteDialog(title: title, required: required));

class _NoteDialog extends StatefulWidget {
  const _NoteDialog({required this.title, required this.required});
  final String title;
  final bool required;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  final _ctrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title.isEmpty ? 'Note' : widget.title),
        content: SizedBox(
          width: 420,
          child: TextField(
            key: const Key('dead_note_text'),
            controller: _ctrl,
            autofocus: true,
            maxLength: 500,
            decoration: InputDecoration(border: const OutlineInputBorder(), errorText: _error),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          FilledButton(
            key: const Key('dead_note_save'),
            onPressed: () {
              if (widget.required && _ctrl.text.trim().isEmpty) return setState(() => _error = 'Write a few words');
              Navigator.of(context).pop(_ctrl.text.trim());
            },
            child: const Text('Save'),
          ),
        ],
      );
}

/// Open / Offered / Booked / Filler work / Passed / In quiet day.
class DeadStatusChip extends StatelessWidget {
  const DeadStatusChip({super.key, required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final (label, color) = switch (status) {
      'offered' => ('Offered', crm.primary),
      'filled' => ('Booked', crm.success),
      'filler' => ('Filler work', crm.accent),
      'expired' => ('Passed', crm.textSecondary),
      'merged' => ('In quiet day', crm.textSecondary),
      _ => ('Open', crm.warning),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: crm.textPrimary)),
    );
  }
}
