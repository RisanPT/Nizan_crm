import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';

// WHO DID WHICH PART of a finished photo / video (backend utils/workParts.js): one row per person on the work — her name, and the parts
// she did (Makeup / Hair / Saree draping). Each artist's and assistant's portfolio is then her own part: the saree drapist's draping,
// the hair stylist's hair. The rows start as the server's guess (the role typed on the work, her skills, the lead → Makeup); the Creative
// Director changes them, takes someone off this video, or adds someone who was not on the booking ("+ Someone else").

/// One person in the editor: on this video or not, and the parts she did (none = "part not set": still credited).
class CreditPerson {
  CreditPerson({required this.id, required this.name, this.role = '', Set<String>? parts, this.on = true}) : parts = parts ?? <String>{};
  final String id, name, role;
  final Set<String> parts;
  bool on;

  /// The people of a work day, each with her likely part(s).
  static List<CreditPerson> ofWork(GalleryWork w) => [
    for (final a in w.artists)
      if (a.id.isNotEmpty) CreditPerson(id: a.id, name: a.name, role: a.role, parts: {...a.parts}),
  ];

  /// The people of [credits] (one person on two parts is one row).
  static List<CreditPerson> ofCredits(List<Credit> credits) {
    final out = <String, CreditPerson>{};
    for (final c in credits) {
      final p = out.putIfAbsent(c.id, () => CreditPerson(id: c.id, name: c.name));
      if (c.part.isNotEmpty) p.parts.add(c.part);
    }
    return out.values.toList();
  }
}

/// What [people] credit: each part of each one who is on it ('' when none is set), in the parts' order.
List<Credit> creditsOf(List<CreditPerson> people) => [
  for (final p in people)
    if (p.on) ...[
      for (final (key, _) in kParts)
        if (p.parts.contains(key)) (id: p.id, name: p.name, part: key),
      if (p.parts.isEmpty) (id: p.id, name: p.name, part: ''),
    ],
];

class CreditsEditor extends ConsumerStatefulWidget {
  const CreditsEditor({super.key, required this.people, required this.onChanged, this.enabled = true});

  /// Edited in place: the caller keeps the list and reads [creditsOf] it.
  final List<CreditPerson> people;
  final VoidCallback onChanged;
  final bool enabled;
  @override
  ConsumerState<CreditsEditor> createState() => _CreditsEditorState();
}

class _CreditsEditorState extends ConsumerState<CreditsEditor> {
  void _changed(VoidCallback f) {
    setState(f);
    widget.onChanged();
  }

  Future<void> _addSomeone() async {
    final have = {for (final p in widget.people) p.id};
    final picked = await showDialog<PortfolioArtist>(
      context: context,
      builder: (_) => _PersonPicker(exclude: have),
    );
    if (picked == null || !mounted) return;
    // her one skill is her part; several → she picks
    _changed(
      () => widget.people.add(
        CreditPerson(
          id: picked.id,
          name: picked.name,
          role: picked.artistRole == 'assistant' ? 'Assistant' : 'Artist',
          parts: {if (picked.skills.length == 1) picked.skills.first},
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final on = widget.people.where((p) => p.on).length;
    return Column(
      key: const Key('credits_editor'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Who did what',
          style: TextStyle(fontWeight: FontWeight.w800, color: crm.textPrimary),
        ),
        Text('Each one gets it in her own portfolio for the part she did.', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
        const SizedBox(height: 6),
        for (final p in widget.people)
          Padding(
            key: Key('credit_row_${p.id}'),
            padding: const EdgeInsets.only(bottom: 6),
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 190,
                  child: Row(
                    children: [
                      Checkbox(
                        key: Key('credit_on_${p.id}'),
                        value: p.on,
                        visualDensity: VisualDensity.compact,
                        onChanged: widget.enabled ? (v) => _changed(() => p.on = v ?? false) : null,
                      ),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: p.name,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: p.on ? crm.textPrimary : crm.textSecondary,
                                  decoration: p.on ? null : TextDecoration.lineThrough,
                                ),
                              ),
                              if (p.role.isNotEmpty)
                                TextSpan(
                                  text: '  ${p.role}',
                                  style: TextStyle(fontSize: 11.5, color: crm.textSecondary),
                                ),
                            ],
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                for (final (key, label) in kParts)
                  FilterChip(
                    key: Key('credit_${p.id}_$key'),
                    label: Text(label, style: const TextStyle(fontSize: 12)),
                    visualDensity: VisualDensity.compact,
                    selected: p.on && p.parts.contains(key),
                    onSelected: !widget.enabled || !p.on ? null : (v) => _changed(() => v ? p.parts.add(key) : p.parts.remove(key)),
                  ),
                if (p.on && p.parts.isEmpty)
                  Text(
                    'Part not set',
                    key: Key('credit_unset_${p.id}'),
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: crm.warning),
                  ),
              ],
            ),
          ),
        // wraps on a phone: the warning goes under the button
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton.icon(
              key: const Key('credit_add_someone'),
              onPressed: widget.enabled ? _addSomeone : null,
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
              label: const Text('Someone else'),
            ),
            if (on == 0)
              Text(
                'Credit at least one person.',
                key: const Key('credit_none'),
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: crm.destructive),
              ),
          ],
        ),
      ],
    );
  }
}

/// Pick an artist / assistant not on the list (the gallery's artists list: active ones, with their skills).
class _PersonPicker extends ConsumerStatefulWidget {
  const _PersonPicker({required this.exclude});
  final Set<String> exclude;
  @override
  ConsumerState<_PersonPicker> createState() => _PersonPickerState();
}

class _PersonPickerState extends ConsumerState<_PersonPicker> {
  String _q = '';
  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final all = ref.watch(portfolioArtistsProvider);
    return AlertDialog(
      key: const Key('credit_person_picker'),
      title: const Text('Who else did a part?'),
      content: SizedBox(
        width: 360,
        height: 380,
        child: Column(
          children: [
            TextField(
              key: const Key('credit_person_search'),
              autofocus: true,
              decoration: const InputDecoration(
                isDense: true,
                prefixIcon: Icon(Icons.search),
                hintText: 'Name',
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: all.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(
                  child: Text('Could not load the artists.', style: TextStyle(color: crm.destructive)),
                ),
                data: (list) {
                  final rows = [
                    for (final a in list)
                      if (!widget.exclude.contains(a.id) && (_q.isEmpty || a.name.toLowerCase().contains(_q))) a,
                  ];
                  if (rows.isEmpty) {
                    return Center(
                      child: Text('Nobody else found.', style: TextStyle(color: crm.textSecondary)),
                    );
                  }
                  return ListView(
                    children: [
                      for (final a in rows)
                        ListTile(
                          key: Key('credit_person_${a.id}'),
                          dense: true,
                          title: Text(a.name),
                          subtitle: Text(
                            [
                              a.artistRole == 'assistant' ? 'Assistant' : 'Artist',
                              if (a.skills.isNotEmpty) a.skills.map(partLabel).join(', '),
                            ].join(' · '),
                          ),
                          onTap: () => Navigator.pop(context, a),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel'))],
    );
  }
}

/// The credits of one photo / video in a dialog ([initial] = as they stand) → the new credits, or null when cancelled.
Future<List<Credit>?> showCreditsDialog(
  BuildContext context, {
  required String title,
  required List<CreditPerson> initial,
  String saveLabel = 'Save',
}) => showDialog<List<Credit>>(
  context: context,
  builder: (_) => _CreditsDialog(title: title, initial: initial, saveLabel: saveLabel),
);

class _CreditsDialog extends StatefulWidget {
  const _CreditsDialog({required this.title, required this.initial, required this.saveLabel});
  final String title, saveLabel;
  final List<CreditPerson> initial;
  @override
  State<_CreditsDialog> createState() => _CreditsDialogState();
}

class _CreditsDialogState extends State<_CreditsDialog> {
  late final List<CreditPerson> _people = widget.initial;
  @override
  Widget build(BuildContext context) {
    final credits = creditsOf(_people);
    return AlertDialog(
      key: const Key('credits_dialog'),
      title: Text(widget.title),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: CreditsEditor(people: _people, onChanged: () => setState(() {})),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          key: const Key('credits_save'),
          onPressed: credits.isEmpty ? null : () => Navigator.pop(context, credits),
          child: Text(widget.saveLabel),
        ),
      ],
    );
  }
}
