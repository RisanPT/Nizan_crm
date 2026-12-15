import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/booking_intel/data/booking_intel_models.dart';
import 'package:nizan_crm/features/booking_intel/presentation/widgets/level_style.dart';
import 'package:nizan_crm/features/booking_intel/services/booking_intel_service.dart';
import 'package:nizan_crm/features/marketing/presentation/leadreport/lead_report_widgets.dart' show telUri, whatsappNumber;
import 'package:nizan_crm/features/marketing/services/lead_report_service.dart' show leadLinkOpenerProvider;

/// The WhatsApp message for a lead on a date at [level] — the Sales guide's lines, with only numbers the ERP shows.
String offerMessage(OpenDateLead l) {
  final first = l.name.trim().split(RegExp(r'\s+')).first;
  final hi = first.isEmpty ? 'Hello' : 'Hello $first';
  final date = fmtIntelDay(l.day);
  if (l.lateFreed) return '$hi, a slot just opened on $date. Shall I hold it for you with the advance today?';
  return switch (l.level) {
    DayLevel.quiet || DayLevel.open => '$hi, good news: $date is still open with us. Shall I block it for you with the advance?',
    DayLevel.filling => '$hi, $date is filling up. Shall I send the payment link to block it for you?',
    DayLevel.lastSlots => '$hi, only ${l.free} artist slot${l.free == 1 ? ' is' : 's are'} left for $date. Shall I send the payment link to hold it today?',
    DayLevel.full || DayLevel.overflow => '$hi, $date is fully booked, but I can put you first on our waitlist. Shall I?',
    _ => '$hi, shall we fix your date with us?',
  };
}

/// "Leads for open dates": open leads whose event date still has free artist slots in their region, best first — a slot freed late on
/// her date, then the nearest selling window, the emptiest date, hotter leads, the longest without contact. Call, WhatsApp (the message
/// is filled in), mark offered (not again for 3 days), or put her on the waitlist for a full date.
class OpenDateLeadsTab extends ConsumerStatefulWidget {
  const OpenDateLeadsTab({super.key, required this.regions});
  final List<IntelRegion> regions;

  @override
  ConsumerState<OpenDateLeadsTab> createState() => _OpenDateLeadsTabState();
}

class _OpenDateLeadsTabState extends ConsumerState<OpenDateLeadsTab> {
  String _region = '';
  bool _includeFull = false;
  final Set<String> _busy = {};

  ({String regionId, bool includeFull}) get _key => (regionId: _region, includeFull: _includeFull);

  Future<void> _open(Uri? uri) async {
    if (uri == null) return showErrorSnackBar(context, null, fallback: 'This lead has no number that can be dialled.');
    final ok = await ref.read(leadLinkOpenerProvider)(uri);
    if (!ok && mounted) showErrorSnackBar(context, null, fallback: 'Could not open that. Is there an app for it on this device?');
  }

  Future<void> _run(String id, Future<String> Function() action) async {
    setState(() => _busy.add(id));
    try {
      final done = await action();
      ref.invalidate(openDateLeadsProvider);
      if (mounted && done.isNotEmpty) showSuccessSnackBar(context, done);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final async = ref.watch(openDateLeadsProvider(_key));
    return ListView(key: const Key('open_date_leads'), padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), children: [
      Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        DropdownButton<String>(
          key: const Key('odl_region'),
          value: regionChoices(widget.regions).any((r) => r.key == _region) ? _region : '',
          underline: const SizedBox.shrink(),
          items: [
            const DropdownMenuItem(value: '', child: Text('All regions')),
            for (final r in regionChoices(widget.regions)) DropdownMenuItem(value: r.key, child: Text(r.label)),
          ],
          onChanged: (v) => setState(() => _region = v ?? ''),
        ),
        FilterChip(key: const Key('odl_full'), label: const Text('Also full dates (waitlist)'), selected: _includeFull, onSelected: (v) => setState(() => _includeFull = v)),
      ]),
      const SizedBox(height: 6),
      Text(
        async.value == null ? '' : '${async.value!.total} lead${async.value!.total == 1 ? '' : 's'} with a date that can still be sold — work them top to bottom.',
        style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
      ),
      const SizedBox(height: 8),
      async.when(
        loading: () => const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
        error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(openDateLeadsProvider)),
        data: (list) => list.items.isEmpty
            ? Padding(padding: const EdgeInsets.all(32), child: Text('No open leads with a date in the next weeks.', textAlign: TextAlign.center, style: TextStyle(color: crm.textSecondary)))
            : Column(children: [for (final l in list.items) _row(crm, l)]),
      ),
    ]);
  }

  Widget _row(CrmTheme crm, OpenDateLead l) {
    final busy = _busy.contains(l.leadId);
    final wa = whatsappNumber(l.whatsapp.isNotEmpty ? l.whatsapp : l.phone);
    final waiting = l.waitlisted.contains(l.day);
    final badges = <Widget>[
      LevelChip(level: l.level, free: l.free, dense: true),
      if (l.lateFreed) _Badge(text: 'Slot freed', color: crm.destructive),
      if (l.auspicious.isNotEmpty) _Badge(text: '★ ${l.auspicious}', color: crm.warning),
      if (l.priority.isNotEmpty) _Badge(text: l.priority, color: l.priority == 'Hot' ? crm.destructive : crm.textSecondary),
      if (waiting) _Badge(text: 'Waitlisted', color: crm.primary),
    ];
    return Container(
      key: Key('odl_${l.leadId}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 6),
      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: crm.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(l.name.isEmpty ? 'Lead' : l.name, style: TextStyle(fontWeight: FontWeight.w800, color: crm.textPrimary))),
          Text('${fmtIntelDay(l.day)} · ${daysOutText(l.daysOut)}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: crm.textPrimary)),
        ]),
        const SizedBox(height: 4),
        Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: badges),
        const SizedBox(height: 4),
        Text(
          [
            l.regionKnown ? l.regionName : 'Region not known',
            if (l.assignedToName.isNotEmpty) 'with ${l.assignedToName}',
            if (l.lastOfferedAt != null) 'offered ${DateFormat('d MMM').format(l.lastOfferedAt!)}${l.offerCount > 1 ? ' (${l.offerCount}×)' : ''}',
          ].join(' · '),
          style: TextStyle(fontSize: 12, color: crm.textSecondary),
        ),
        Wrap(spacing: 2, children: [
          TextButton.icon(key: Key('odl_call_${l.leadId}'), onPressed: () => _open(telUri(l.phone)), icon: const Icon(Icons.call_outlined, size: 18), label: const Text('Call')),
          TextButton.icon(
            key: Key('odl_wa_${l.leadId}'),
            onPressed: wa == null ? null : () => _open(Uri.parse('https://wa.me/$wa?text=${Uri.encodeComponent(offerMessage(l))}')),
            icon: const Icon(Icons.chat_outlined, size: 18),
            label: const Text('WhatsApp'),
          ),
          TextButton(
            key: Key('odl_offered_${l.leadId}'),
            onPressed: busy || !l.offerable
                ? null
                : () => _run(l.leadId, () async {
                      await ref.read(bookingIntelServiceProvider).markOffered(l.leadId, channel: 'call or WhatsApp');
                      return 'Marked as offered';
                    }),
            child: Text(l.offerable ? 'Mark offered' : 'Offered recently'),
          ),
          if (l.level.isFull || l.level == DayLevel.lastSlots || waiting)
            TextButton(
              key: Key('odl_wait_${l.leadId}'),
              onPressed: busy
                  ? null
                  : () => _run(l.leadId, () async {
                        await ref.read(bookingIntelServiceProvider).setWaitlist(l.leadId, l.day, on: !waiting);
                        return waiting ? 'Taken off the waitlist' : 'Added to the waitlist';
                      }),
              child: Text(waiting ? 'Off waitlist' : 'Waitlist'),
            ),
        ]),
      ]),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: crm.textPrimary)),
    );
  }
}
