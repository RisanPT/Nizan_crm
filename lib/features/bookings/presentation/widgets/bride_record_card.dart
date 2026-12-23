import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/core/utils/responsive_builder.dart';
import 'package:nizan_crm/features/bookings/data/bride_calendar.dart';

// THE BRIDE RECORD on her booking (the CRM report's "Other points" 1, 2026-12-14): her team — trial artist, makeup artist, hair stylist,
// saree drapist, each marked team or outsource — the review she gave, whether her photos came, her Instagram ID and the outfit and
// ornaments links. The team comes from the allocation (it changes when the allocation does); the CRM may say who did a part when the
// guess is wrong. Backend: GET / PUT /api/bride-record/:bookingId (services/brideRecord.js).

class BrideRecordCard extends ConsumerWidget {
  const BrideRecordCard({super.key, required this.bookingId});

  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final async = ref.watch(brideRecordProvider(bookingId));
    final record = async.value;
    return Container(
      key: const Key('bride_record_card'),
      padding: EdgeInsets.all(ResponsiveBuilder.isMobile(context) ? 16 : 24),
      decoration: BoxDecoration(
        color: crm.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: crm.border),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'BRIDE RECORD',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: crm.primary, letterSpacing: 1.2),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'HER TEAM, REVIEW, PHOTOS AND LINKS',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: crm.textSecondary, letterSpacing: 1.1),
                    ),
                  ],
                ),
              ),
              if (record != null && record.canEdit)
                OutlinedButton.icon(
                  key: const Key('bride_record_edit'),
                  onPressed: () => _edit(context, ref, record),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Edit'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: crm.primary,
                    side: BorderSide(color: crm.primary.withValues(alpha: 0.35)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (record == null && async.isLoading)
            const LinearProgressIndicator()
          else if (record == null)
            Row(
              children: [
                Expanded(
                  child: Text(
                    friendlyErrorMessage(async.error ?? 'Could not load the bride record.'),
                    style: TextStyle(color: crm.textSecondary, fontSize: 13),
                  ),
                ),
                TextButton(onPressed: () => ref.invalidate(brideRecordProvider(bookingId)), child: const Text('Try again')),
              ],
            )
          else
            _Body(record: record),
        ],
      ),
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, BrideRecord record) async {
    final saved = await showDialog<BrideRecord>(
      context: context,
      builder: (_) => _EditDialog(record: record),
    );
    if (saved == null) return;
    ref.invalidate(brideRecordProvider(bookingId));
    if (context.mounted) showSuccessSnackBar(context, 'Bride record saved');
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.record});

  final BrideRecord record;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final others = record.team.of('others');
    return LayoutBuilder(
      builder: (context, c) {
        final wide = c.maxWidth >= 720;
        final team = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final part in kBrideParts) _PartRow(part: part, people: record.team.of(part), byHand: record.team.set.contains(part)),
            if (others.isNotEmpty) _PartRow(part: 'others', people: others, byHand: false),
          ],
        );
        final side = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _StatusRow(
              key: const Key('bride_review'),
              icon: Icons.star_outline_rounded,
              label: 'Review',
              status: record.review,
              color: switch (record.review.state) {
                'given' => (record.review.stars ?? 5) <= 3 ? crm.destructive : crm.success,
                'waiting' => crm.warning,
                _ => crm.textSecondary,
              },
            ),
            _StatusRow(
              key: const Key('bride_photos'),
              icon: Icons.photo_library_outlined,
              label: 'Photos',
              status: record.photos,
              color: switch (record.photos.state) {
                'received' => crm.success,
                'pending' => crm.warning,
                _ => crm.textSecondary,
              },
            ),
            const SizedBox(height: 4),
            _LinkRow(
              key: const Key('bride_instagram'),
              icon: Icons.alternate_email,
              label: 'Instagram',
              text: record.instagramId.isEmpty ? '' : '@${record.instagramId}',
              url: record.instagramId.isEmpty ? '' : 'https://www.instagram.com/${record.instagramId}/',
            ),
            _LinkRow(
              key: const Key('bride_outfit'),
              icon: Icons.checkroom_outlined,
              label: 'Outfit',
              text: record.outfitLink,
              url: record.outfitLink,
            ),
            _LinkRow(
              key: const Key('bride_ornaments'),
              icon: Icons.diamond_outlined,
              label: 'Ornaments',
              text: record.ornamentsLink,
              url: record.ornamentsLink,
            ),
          ],
        );
        if (!wide) return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [team, const SizedBox(height: 12), side]);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 3, child: team),
            const SizedBox(width: 24),
            Expanded(flex: 2, child: side),
          ],
        );
      },
    );
  }
}

class _PartRow extends StatelessWidget {
  const _PartRow({required this.part, required this.people, required this.byHand});

  final String part;
  final List<TeamPerson> people;
  final bool byHand;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Padding(
      key: Key('bride_part_$part'),
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                kBridePartLabels[part] ?? 'Also on the work',
                style: TextStyle(fontSize: 12.5, color: crm.textSecondary, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          Expanded(
            child: people.isEmpty
                ? Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(
                      part == 'trial' ? 'No trial yet' : 'Not known yet',
                      style: TextStyle(fontSize: 12.5, color: crm.textSecondary.withValues(alpha: 0.8), fontStyle: FontStyle.italic),
                    ),
                  )
                : Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final p in people) _PersonChip(person: p),
                      if (byHand)
                        Tooltip(
                          message: 'The CRM said who did this part',
                          child: Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Icon(Icons.edit_note, size: 16, color: crm.textSecondary),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _PersonChip extends StatelessWidget {
  const _PersonChip({required this.person});

  final TeamPerson person;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final tagColor = person.outsource ? crm.warning : crm.success;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 4, 4, 4),
      decoration: BoxDecoration(
        color: crm.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: crm.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              person.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: crm.textPrimary),
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(color: tagColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999)),
            child: Text(
              person.outsource ? 'Outsource' : 'Team',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: tagColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({super.key, required this.icon, required this.label, required this.status, required this.color});

  final IconData icon;
  final String label;
  final BrideStatus status;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          SizedBox(
            width: _labelWidth(context),
            child: Text(label, style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
          ),
          Expanded(
            child: Text(
              status.label,
              style: TextStyle(fontSize: 13, color: color, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// The label column of the record's rows: 72 px; on phones it grows with the text size (at 1.3× "Ornaments" broke in two).
double _labelWidth(BuildContext context) => context.isPhone ? MediaQuery.textScalerOf(context).scale(72) : 72;

class _LinkRow extends StatelessWidget {
  const _LinkRow({super.key, required this.icon, required this.label, required this.text, required this.url});

  final IconData icon;
  final String label;
  final String text;
  final String url;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: crm.textSecondary),
          const SizedBox(width: 6),
          SizedBox(
            width: _labelWidth(context),
            child: Text(label, style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
          ),
          Expanded(
            child: text.isEmpty
                ? Text(
                    'Not added',
                    style: TextStyle(fontSize: 12.5, color: crm.textSecondary.withValues(alpha: 0.8), fontStyle: FontStyle.italic),
                  )
                : InkWell(
                    onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
                    child: Text(
                      text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: crm.primary, fontWeight: FontWeight.w600, decoration: TextDecoration.underline),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

// ── editing ──────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────

class _EditDialog extends ConsumerStatefulWidget {
  const _EditDialog({required this.record});

  final BrideRecord record;

  @override
  ConsumerState<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends ConsumerState<_EditDialog> {
  late final _insta = TextEditingController(text: widget.record.instagramId);
  late final _outfit = TextEditingController(text: widget.record.outfitLink);
  late final _ornaments = TextEditingController(text: widget.record.ornamentsLink);

  /// part → the people the CRM named; a part not in here follows the allocation.
  late final Map<String, Set<String>> _parts = {
    for (final p in widget.record.team.set) p: {for (final t in widget.record.team.of(p)) t.id},
  };
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _insta.dispose();
    _outfit.dispose();
    _ornaments.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await ref.read(brideCalendarServiceProvider).saveBrideRecord(widget.record.bookingId, {
        'instagramId': _insta.text.trim(),
        'outfitLink': _outfit.text.trim(),
        'ornamentsLink': _ornaments.text.trim(),
        'parts': {
          for (final p in const ['makeup', 'hair', 'draping']) p: _parts.containsKey(p) ? _parts[p]!.toList() : null,
        },
      });
      if (mounted) Navigator.of(context).pop(saved);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = friendlyErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final choices = widget.record.choices;
    InputDecoration deco(String label, String hint, IconData icon) => InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, size: 18),
      border: const OutlineInputBorder(),
      isDense: true,
    );
    return AlertDialog(
      key: const Key('bride_record_dialog'),
      title: Text('Bride record${widget.record.bride.isEmpty ? '' : ' · ${widget.record.bride}'}'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                key: const Key('bride_edit_instagram'),
                controller: _insta,
                decoration: deco('Instagram ID', '@bride.name', Icons.alternate_email),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('bride_edit_outfit'),
                controller: _outfit,
                decoration: deco('Outfit link', 'https://…', Icons.checkroom_outlined),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('bride_edit_ornaments'),
                controller: _ornaments,
                decoration: deco('Ornaments link', 'https://…', Icons.diamond_outlined),
              ),
              const SizedBox(height: 18),
              Text(
                'Who did each part',
                style: TextStyle(fontWeight: FontWeight.w700, color: crm.textPrimary),
              ),
              const SizedBox(height: 4),
              Text(
                choices.isEmpty
                    ? 'Nobody is allocated to this booking yet. Allocate the team first.'
                    : 'Left on "From the allocation", the part follows the people on the booking and their skills. The trial artist comes from the trial.',
                style: TextStyle(fontSize: 12, color: crm.textSecondary),
              ),
              if (choices.isNotEmpty)
                for (final part in const ['makeup', 'hair', 'draping']) ...[
                  const SizedBox(height: 12),
                  Text(
                    kBridePartLabels[part]!,
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: crm.textSecondary),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        key: Key('bride_edit_${part}_auto'),
                        label: const Text('From the allocation'),
                        selected: !_parts.containsKey(part),
                        onSelected: (_) => setState(() => _parts.remove(part)),
                      ),
                      for (final p in choices)
                        FilterChip(
                          key: Key('bride_edit_${part}_${p.id}'),
                          label: Text(p.label),
                          selected: _parts[part]?.contains(p.id) ?? false,
                          onSelected: (v) => setState(() {
                            final set = _parts.putIfAbsent(part, () => <String>{});
                            v ? set.add(p.id) : set.remove(p.id);
                          }),
                        ),
                    ],
                  ),
                ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  key: const Key('bride_edit_error'),
                  style: TextStyle(color: crm.destructive, fontSize: 12.5),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(
          key: const Key('bride_edit_save'),
          onPressed: _saving ? null : _save,
          child: _saving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Save'),
        ),
      ],
    );
  }
}
