import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/booking_intel/data/booking_intel_models.dart';
import 'package:nizan_crm/features/booking_intel/presentation/widgets/level_style.dart';
import 'package:nizan_crm/features/booking_intel/services/booking_intel_service.dart';

String _iso(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The rules (every value is a default for the owner to sign — Implementation Guide decisions 17–30), the alerts switch, the auspicious
/// days, and a check of today's studio-wide slot count against the team count.
class IntelSettingsTab extends ConsumerWidget {
  const IntelSettingsTab({super.key, this.today});
  final DateTime? today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(intelSettingsProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(intelSettingsProvider)),
      data: (s) => ListView(key: const Key('intel_settings'), padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), children: [
        _RulesCard(key: ValueKey('rules-${s.values['updatedAt']}'), settings: s),
        _AuspiciousCard(canEdit: s.canEdit),
        _ShadowCard(today: today),
      ]),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.child, this.subtitle = ''});
  final String title, subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: crm.border)),
      // its own surface, so the switches and chips inside show their ink
      child: Material(
        type: MaterialType.transparency,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: crm.textPrimary)),
          if (subtitle.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(subtitle, style: TextStyle(fontSize: 12.5, color: crm.textSecondary))),
          const SizedBox(height: 12),
          child,
        ]),
      ),
    );
  }
}

/// One number field: (key, label, unit, is a share shown as %).
typedef _Field = ({String key, String label, String unit, bool percent});

const List<_Field> _fields = [
  (key: 'watchDays', label: 'Watch window', unit: 'days out', percent: false),
  (key: 'actDays', label: 'Act window', unit: 'days out', percent: false),
  (key: 'lastMinuteDays', label: 'Last-minute window', unit: 'days out', percent: false),
  (key: 'teamSlotWithinDays', label: 'Empty team slots from', unit: 'days out', percent: false),
  (key: 'quietShare', label: 'Quiet day', unit: '% free', percent: true),
  (key: 'quietWithinDays', label: 'Quiet day within', unit: 'days', percent: false),
  (key: 'lateQuietShare', label: 'Quiet day, close in', unit: '% free', percent: true),
  (key: 'lateQuietWithinDays', label: 'Close in = within', unit: 'days', percent: false),
  (key: 'lateFreedDays', label: 'Slot freed late', unit: 'days before', percent: false),
  (key: 'lateFreedHotDays', label: 'Urgent when freed', unit: 'days before', percent: false),
  (key: 'lastSlotsMax', label: 'Last slots at', unit: 'free or fewer', percent: false),
  (key: 'lastSlotsShare', label: 'Last slots under', unit: '% free', percent: true),
  (key: 'fillingShare', label: 'Filling under', unit: '% free', percent: true),
  (key: 'offerCooldownDays', label: 'Offer a lead again after', unit: 'days', percent: false),
];

class _RulesCard extends ConsumerStatefulWidget {
  const _RulesCard({super.key, required this.settings});
  final IntelSettings settings;

  @override
  ConsumerState<_RulesCard> createState() => _RulesCardState();
}

class _RulesCardState extends ConsumerState<_RulesCard> {
  late final Map<String, TextEditingController> _ctrl = {
    for (final f in _fields) f.key: TextEditingController(text: _show(widget.settings.n(f.key), f.percent)),
    for (final p in const ['Hot', 'Warm', 'Nurture', 'Cold']) 'rate$p': TextEditingController(text: _show(widget.settings.rates[p] ?? 0, true)),
  };
  late bool _alerts = widget.settings.flag('alertsOn');
  late bool _trials = widget.settings.flag('countTrials');
  late bool _learn = widget.settings.flag('learnRates');
  bool _saving = false;

  static String _show(num v, bool percent) => percent ? '${(v * 100).round()}' : '${v.round()}';

  @override
  void dispose() {
    for (final c in _ctrl.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final body = <String, dynamic>{'alertsOn': _alerts, 'countTrials': _trials, 'learnRates': _learn, 'rates': <String, double>{}};
    for (final f in _fields) {
      final v = num.tryParse(_ctrl[f.key]!.text.trim());
      if (v == null) return showErrorSnackBar(context, null, fallback: '${f.label}: enter a number');
      body[f.key] = f.percent ? v / 100 : v;
    }
    for (final p in const ['Hot', 'Warm', 'Nurture', 'Cold']) {
      final v = num.tryParse(_ctrl['rate$p']!.text.trim());
      if (v == null) return showErrorSnackBar(context, null, fallback: '$p chance: enter a number');
      (body['rates'] as Map<String, double>)[p] = v / 100;
    }
    setState(() => _saving = true);
    try {
      await ref.read(bookingIntelServiceProvider).saveSettings(body);
      ref.invalidate(intelSettingsProvider);
      refreshBookingIntel(ref);
      if (mounted) showSuccessSnackBar(context, 'Saved');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final s = widget.settings;
    final edit = s.canEdit;
    Widget field(String key, String label, String unit) => SizedBox(
          width: 210,
          child: TextField(
            key: Key('intel_set_$key'),
            controller: _ctrl[key],
            enabled: edit,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
            decoration: InputDecoration(isDense: true, labelText: label, suffixText: unit, border: const OutlineInputBorder()),
          ),
        );
    return _Card(
      title: 'Rules',
      subtitle: edit
          ? 'Defaults from the plan, for the owner to sign. Changes apply at the next check.'
          : 'Managers, the CRM Head, the Artist Head and the Sales Manager change these.',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 12, runSpacing: 12, children: [for (final f in _fields) field(f.key, f.label, f.unit)]),
        const SizedBox(height: 16),
        Text('A lead\'s chance of booking, by priority', style: TextStyle(fontWeight: FontWeight.w700, color: crm.textPrimary)),
        const SizedBox(height: 8),
        Wrap(spacing: 12, runSpacing: 12, children: [
          for (final p in const ['Hot', 'Warm', 'Nurture', 'Cold']) field('rate$p', p, '%'),
        ]),
        if (s.learnedFrom.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Learned from the last 12 months: ${s.learnedFrom.entries.map((e) => '${e.key} ${((s.learnedRates[e.key] ?? 0) * 100).round()}% (${e.value} leads)').join(', ')}',
              style: TextStyle(fontSize: 12, color: crm.textSecondary),
            ),
          ),
        SwitchListTile(key: const Key('intel_set_learn'), contentPadding: EdgeInsets.zero, value: _learn, onChanged: edit ? (v) => setState(() => _learn = v) : null, title: const Text('Learn the chances from past leads'), subtitle: const Text('Uses a priority\'s real booking rate once it has 30 or more dated leads')),
        SwitchListTile(key: const Key('intel_set_trials'), contentPadding: EdgeInsets.zero, value: _trials, onChanged: edit ? (v) => setState(() => _trials = v) : null, title: const Text('Trials take a slot'), subtitle: const Text('A trial with an artist counts as a booked slot')),
        SwitchListTile(
          key: const Key('intel_set_alerts'),
          contentPadding: EdgeInsets.zero,
          value: _alerts,
          onChanged: edit ? (v) => setState(() => _alerts = v) : null,
          title: const Text('Send alerts'),
          subtitle: const Text('Slots freed late → sales, CRM, Artist Head · quiet days → marketing, sales and CRM managers. Clients are never messaged.'),
        ),
        if (edit)
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(key: const Key('intel_set_save'), onPressed: _saving ? null : _save, child: Text(_saving ? 'Saving…' : 'Save rules')),
          ),
      ]),
    );
  }
}

class _AuspiciousCard extends ConsumerWidget {
  const _AuspiciousCard({required this.canEdit});
  final bool canEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final async = ref.watch(auspiciousDaysProvider);
    Future<void> add() async {
      final picked = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(DateTime.now().year - 1), lastDate: DateTime(DateTime.now().year + 3));
      if (picked == null || !context.mounted) return;
      final name = await showDialog<String>(context: context, builder: (_) => const _NameDialog());
      if (name == null) return;
      try {
        await ref.read(bookingIntelServiceProvider).saveAuspicious(_iso(picked), name);
        ref.invalidate(auspiciousDaysProvider);
        refreshBookingIntel(ref);
      } catch (e) {
        if (context.mounted) showErrorSnackBar(context, e);
      }
    }

    return _Card(
      title: 'Auspicious days',
      subtitle: 'Wedding muhurtham dates. Demand bunches on them, so they are marked ★ on the calendar.',
      child: async.when(
        loading: () => const LinearProgressIndicator(),
        error: (e, _) => AppErrorView(error: e, compact: true, onRetry: () => ref.invalidate(auspiciousDaysProvider)),
        data: (days) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (days.isEmpty) Text('None added yet.', style: TextStyle(color: crm.textSecondary)),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final d in days)
              InputChip(
                key: Key('aus_${d.day}'),
                label: Text('${fmtIntelDay(d.day)}${d.name.isEmpty ? '' : ' · ${d.name}'}'),
                onDeleted: canEdit
                    ? () async {
                        try {
                          await ref.read(bookingIntelServiceProvider).removeAuspicious(d.day);
                          ref.invalidate(auspiciousDaysProvider);
                          refreshBookingIntel(ref);
                        } catch (e) {
                          if (context.mounted) showErrorSnackBar(context, e);
                        }
                      }
                    : null,
              ),
          ]),
          if (canEdit) Padding(padding: const EdgeInsets.only(top: 8), child: OutlinedButton.icon(key: const Key('aus_add'), onPressed: add, icon: const Icon(Icons.add_rounded, size: 18), label: const Text('Add a day'))),
        ]),
      ),
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog();
  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _ctrl = TextEditingController(text: 'Muhurtham');
  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Name the day'),
        content: SizedBox(width: 360, child: TextField(key: const Key('aus_name'), controller: _ctrl, autofocus: true, decoration: const InputDecoration(border: OutlineInputBorder()))),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          FilledButton(key: const Key('aus_save'), onPressed: () => Navigator.of(context).pop(_ctrl.text.trim()), child: const Text('Add')),
        ],
      );
}

/// Today's studio-wide count (one per booking on its first date, against 3 + 3) next to the team count, for the next 30 days.
class _ShadowCard extends ConsumerStatefulWidget {
  const _ShadowCard({this.today});
  final DateTime? today;
  @override
  ConsumerState<_ShadowCard> createState() => _ShadowCardState();
}

class _ShadowCardState extends ConsumerState<_ShadowCard> {
  Future<List<ShadowRow>>? _rows;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final now = widget.today ?? DateTime.now();
    return _Card(
      title: 'Old count against the team count',
      subtitle: 'The website and the booking check still use the studio-wide count. Before they move to team slots, check where the two disagree.',
      child: _rows == null
          ? OutlinedButton.icon(
              key: const Key('shadow_run'),
              onPressed: () => setState(() => _rows = ref.read(bookingIntelServiceProvider).shadow(from: _iso(now), to: _iso(now.add(const Duration(days: 29))))),
              icon: const Icon(Icons.compare_arrows_rounded, size: 18),
              label: const Text('Compare the next 30 days'),
            )
          : FutureBuilder<List<ShadowRow>>(
              future: _rows,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) return const LinearProgressIndicator();
                if (snap.hasError) return AppErrorView(error: snap.error!, compact: true, onRetry: () => setState(() => _rows = null));
                final diff = (snap.data ?? const []).where((r) => r.differs).toList();
                if (diff.isEmpty) return Text('The two counts agree on every day.', style: TextStyle(color: crm.textPrimary));
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${diff.length} of ${snap.data!.length} days differ:', style: TextStyle(fontWeight: FontWeight.w700, color: crm.textPrimary)),
                  const SizedBox(height: 6),
                  for (final r in diff.take(30))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        '${fmtIntelDay(r.day)}: old ${r.oldFree} free (${r.oldBooked} of ${r.oldPlanned}) · teams ${r.newFree} free (${r.newBooked} of ${r.newPlanned})',
                        key: Key('shadow_${r.day}'),
                        style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
                      ),
                    ),
                ]);
              },
            ),
    );
  }
}
