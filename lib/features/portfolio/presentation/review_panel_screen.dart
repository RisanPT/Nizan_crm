import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart' show kParts, partLabel;
import 'package:nizan_crm/features/portfolio/data/reel_review_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/work_detail_sheet.dart' show dayLabel;
import 'package:nizan_crm/features/portfolio/services/reel_review_service.dart';

/// The review panel — reels rated blind by people of every department:
///   Who reviews (the Creative Director, management): everyone or only those chosen — whole departments, single people —, left out,
///   paused; how many per reel, in how many days, new videos sent by themselves.
///   Send (and the Artist Head): the old videos never sent.
///   Results (and leadership, to read): every review with the reviewer's name, by person and by reel.
class ReviewPanelScreen extends ConsumerWidget {
  const ReviewPanelScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final access = ref.watch(effectiveAccessProvider);
    final tabs = <(String, Key, Widget)>[
      if (access.canManageReviewPanel) ('Who reviews', const Key('panel_tab_who'), const _WhoTab()),
      if (access.canSendReelReviews) ('Send', const Key('panel_tab_send'), const _SendTab()),
      if (access.canSeePanelResults) ('Results', const Key('panel_tab_results'), const _ResultsTab()),
    ];
    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        key: const Key('review_panel_screen'),
        backgroundColor: crm.background,
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Review panel', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(
                        'Finished videos rated by people of every department — they see the parts, never who did them. '
                        'Nobody reviews a reel they are credited on.',
                        style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
                      ),
                    ],
                  ),
                ),
                if (tabs.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('The review panel is for the Creative Director, the heads and management.'),
                  )
                else ...[
                  TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    tabs: [for (final t in tabs) Tab(key: t.$2, text: t.$1)],
                  ),
                  Expanded(child: TabBarView(children: [for (final t in tabs) t.$3])),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Runs a change of the panel, then loads it again; [done] in a snackbar.
Future<void> _act(BuildContext context, WidgetRef ref, Future<void> Function() run, String done) async {
  try {
    await run();
    refreshPanel(ref);
    if (context.mounted) showSuccessSnackBar(context, done);
  } catch (e) {
    if (context.mounted) showErrorSnackBar(context, e);
  }
}

Widget _card(BuildContext context, {required String title, String? note, required List<Widget> children, Key? key}) {
  final crm = context.crmColors;
  // a Material (not a coloured box): the switches' and menus' ink shows on it
  return Padding(
    key: key,
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: crm.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: crm.border),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            if (note != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(note, style: TextStyle(fontSize: 12, color: crm.textSecondary)),
              ),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    ),
  );
}

// ── who reviews ─────────────────────────────────────────────────────────────

class _WhoTab extends ConsumerStatefulWidget {
  const _WhoTab();
  @override
  ConsumerState<_WhoTab> createState() => _WhoTabState();
}

class _WhoTabState extends ConsumerState<_WhoTab> {
  String _q = '', _dept = '';
  Timer? _typing;

  @override
  void dispose() {
    _typing?.cancel();
    super.dispose();
  }

  Future<void> _save(Map<String, dynamic> body, String done) =>
      _act(context, ref, () => ref.read(reelReviewServiceProvider).saveSettings(body), done);

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return ref
        .watch(reviewPanelProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ListView(
            padding: const EdgeInsets.all(16),
            children: [AppErrorView(error: e, onRetry: () => ref.invalidate(reviewPanelProvider))],
          ),
          data: (p) {
            final s = p.settings;
            return RefreshIndicator(
              onRefresh: () async => refreshPanel(ref),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  // who can be picked now
                  Container(
                    key: Key(p.pickable == 0 ? 'panel_nobody' : 'panel_pickable'),
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: (p.pickable == 0 ? crm.destructive : crm.primary).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          p.pickable == 0 ? Icons.warning_amber_rounded : Icons.groups_rounded,
                          color: p.pickable == 0 ? crm.destructive : crm.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            p.pickable == 0
                                ? 'Nobody can review yet — choose who below. Until then no reel is sent.'
                                : '${p.pickable} ${p.pickable == 1 ? 'person' : 'people'} can be picked now, of ${p.staff} staff.',
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _card(
                    context,
                    title: 'Who can review',
                    children: [
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: 'everyone',
                            label: Text('Everyone in Team N', key: Key('panel_mode_everyone')),
                            icon: Icon(Icons.public_rounded),
                          ),
                          ButtonSegment(
                            value: 'chosen',
                            label: Text('Only the people I choose', key: Key('panel_mode_chosen')),
                            icon: Icon(Icons.how_to_reg_rounded),
                          ),
                        ],
                        selected: {s.mode},
                        showSelectedIcon: false,
                        onSelectionChanged: (v) => _save({
                          'mode': v.first,
                        }, v.first == 'everyone' ? 'Everyone can review now' : 'Only the people you choose review now'),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        s.everyone
                            ? 'Every active login of every department can be picked — except those left out or paused below.'
                            : 'Add whole departments, or single people below.',
                        style: TextStyle(fontSize: 12, color: crm.textSecondary),
                      ),
                    ],
                  ),
                  _card(
                    context,
                    title: 'Departments',
                    note: s.everyone ? null : 'Tick a department to add everyone in it.',
                    children: [
                      for (final d in p.departments)
                        Row(
                          key: Key('panel_dept_row_${d.key}'),
                          children: [
                            if (!s.everyone)
                              Checkbox(
                                key: Key('panel_dept_${d.key}'),
                                value: d.added,
                                onChanged: (v) => _save({
                                  'departments': [
                                    for (final k in s.departments)
                                      if (k != d.key) k,
                                    if (v == true) d.key,
                                  ],
                                }, v == true ? '${d.name}: everyone can review' : '${d.name} taken off'),
                              ),
                            Expanded(
                              child: Text(d.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                            ),
                            Text('${d.allowed} of ${d.staff}', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
                          ],
                        ),
                    ],
                  ),
                  _card(
                    context,
                    title: 'People',
                    note: 'Search anyone in the company. The menu beside a name adds, leaves out or pauses them.',
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SizedBox(
                            width: 260,
                            child: TextField(
                              key: const Key('panel_people_search'),
                              decoration: const InputDecoration(
                                prefixIcon: Icon(Icons.search_rounded),
                                hintText: 'Name, department or role',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                              onChanged: (v) {
                                _typing?.cancel();
                                _typing = Timer(const Duration(milliseconds: 300), () => mounted ? setState(() => _q = v) : null);
                              },
                            ),
                          ),
                          DropdownButton<String>(
                            key: const Key('panel_people_dept'),
                            value: _dept,
                            items: [
                              const DropdownMenuItem(value: '', child: Text('Every department')),
                              for (final d in p.departments) DropdownMenuItem(value: d.key, child: Text(d.name)),
                            ],
                            onChanged: (v) => setState(() => _dept = v ?? ''),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      _PeopleList(q: _q, dept: _dept, mode: s.mode),
                    ],
                  ),
                  _card(
                    context,
                    key: const Key('panel_settings'),
                    title: 'How reels are sent',
                    children: [
                      Wrap(
                        spacing: 16,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('Reviewers per reel  '),
                              DropdownButton<int>(
                                key: const Key('panel_per_reel'),
                                value: s.perReel.clamp(1, 7),
                                items: [for (var n = 1; n <= 7; n++) DropdownMenuItem(value: n, child: Text('$n'))],
                                onChanged: (v) => v == null ? null : _save({'perReel': v}, '$v reviewers per reel'),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('Days to review  '),
                              DropdownButton<int>(
                                key: const Key('panel_days'),
                                value: s.days.clamp(1, 14),
                                items: [for (var n = 1; n <= 14; n++) DropdownMenuItem(value: n, child: Text('$n'))],
                                onChanged: (v) => v == null ? null : _save({'days': v}, '$v days to review'),
                              ),
                            ],
                          ),
                        ],
                      ),
                      SwitchListTile(
                        key: const Key('panel_auto_send'),
                        contentPadding: EdgeInsets.zero,
                        value: s.autoSend,
                        title: const Text('Send each new video by itself'),
                        subtitle: const Text('When a video is added to the gallery, it goes to reviewers picked at random.'),
                        onChanged: (v) => _save({'autoSend': v}, v ? 'New videos go by themselves' : 'New videos are sent only by hand'),
                      ),
                      Text('Pick at random only from (none = every department):', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final d in p.departments)
                            if (d.allowed > 0 || s.pickFrom.contains(d.key))
                              FilterChip(
                                key: Key('panel_pick_${d.key}'),
                                label: Text(d.name),
                                selected: s.pickFrom.contains(d.key),
                                onSelected: (v) => _save({
                                  'pickFrom': [
                                    for (final k in s.pickFrom)
                                      if (k != d.key) k,
                                    if (v) d.key,
                                  ],
                                }, 'Saved'),
                              ),
                        ],
                      ),
                      if (s.updatedByName.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            'Last changed by ${s.updatedByName}${s.updatedAt == null ? '' : ', ${DateFormat('d MMM, h:mm a').format(s.updatedAt!)}'}',
                            style: TextStyle(fontSize: 11.5, color: crm.textSecondary),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
  }
}

class _PeopleList extends ConsumerWidget {
  const _PeopleList({required this.q, required this.dept, required this.mode});
  final String q, dept, mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    return ref
        .watch(panelPeopleProvider((q: q, dept: dept)))
        .when(
          loading: () => const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(panelPeopleProvider)),
          data: (people) => people.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text('Nobody found.', style: TextStyle(color: crm.textSecondary)),
                )
              : Column(
                  children: [for (final person in people.take(80)) _PersonRow(person: person, mode: mode)],
                ),
        );
  }
}

class _PersonRow extends ConsumerWidget {
  const _PersonRow({required this.person, required this.mode});
  final PanelPerson person;
  final String mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final p = person;
    final svc = ref.read(reelReviewServiceProvider);
    final never = p.never.isNotEmpty;
    final (String label, Color color) = never
        ? ('Never picked', crm.textSecondary)
        : p.excluded
        ? ('Left out', crm.destructive)
        : p.paused
        ? ('Paused to ${dayLabel(p.pausedUntil)}', Colors.orange.shade800)
        : p.allowed
        ? ('Reviewer', crm.primary)
        : ('Not on the panel', crm.textSecondary);
    final counts = [
      if (p.open > 0) '${p.open} open',
      if (p.done > 0) '${p.done} done',
      if (p.expired > 0) '${p.expired} missed',
    ].join(' · ');
    final actions = <(String, String, Future<void> Function())>[
      // the Creative Director, admin and management see who did each reel: never on the panel (2026-12-17)
      if (!never && !p.excluded && !p.added && !(mode == 'everyone')) ('add', 'Add as a reviewer', () => svc.addPeople([p.id])),
      if (p.added) ('remove', 'Take off the panel', () => svc.removePerson(p.id)),
      if (!p.excluded) ('exclude', 'Leave out (never picked)', () => svc.exclude(p.id)),
      if (p.excluded) ('include', 'Let them review again', () => svc.include(p.id)),
      if (p.allowed && !p.paused) ('pause', 'Pause until…', () async {}),
      if (p.paused) ('unpause', 'End the pause', () => svc.unpause(p.id)),
    ];
    return Padding(
      key: Key('panel_person_${p.id}'),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(
                  [p.deptName, if (never) p.never, if (counts.isNotEmpty) counts].join(' · '),
                  key: Key('panel_person_line_${p.id}'),
                  style: TextStyle(fontSize: 12, color: crm.textSecondary),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(20)),
            child: Text(
              label,
              key: Key('panel_person_state_${p.id}'),
              style: TextStyle(fontSize: 11.5, color: color, fontWeight: FontWeight.w700),
            ),
          ),
          PopupMenuButton<String>(
            key: Key('panel_person_menu_${p.id}'),
            tooltip: 'Change',
            itemBuilder: (_) => [
              for (final a in actions) PopupMenuItem(key: Key('panel_person_${a.$1}_${p.id}'), value: a.$1, child: Text(a.$2)),
            ],
            onSelected: (key) async {
              if (key == 'pause') {
                final now = DateTime.now();
                final until = await showDatePicker(
                  context: context,
                  initialDate: now.add(const Duration(days: 7)),
                  firstDate: now.add(const Duration(days: 1)),
                  lastDate: now.add(const Duration(days: 365)),
                  helpText: 'Pause ${p.name} until',
                );
                if (until == null || !context.mounted) return;
                final day = DateFormat('yyyy-MM-dd').format(until);
                await _act(context, ref, () => svc.pause(p.id, day), '${p.name} paused until ${dayLabel(day)}');
                return;
              }
              final a = actions.firstWhere((x) => x.$1 == key);
              await _act(context, ref, a.$3, switch (key) {
                'add' => '${p.name} can review now',
                'remove' => '${p.name} taken off — their open reels go to others',
                'exclude' => '${p.name} left out — their open reels go to others',
                'include' => '${p.name} can be picked again',
                _ => 'Saved',
              });
            },
          ),
        ],
      ),
    );
  }
}

// ── sending ─────────────────────────────────────────────────────────────────

class _SendTab extends ConsumerStatefulWidget {
  const _SendTab();
  @override
  ConsumerState<_SendTab> createState() => _SendTabState();
}

class _SendTabState extends ConsumerState<_SendTab> {
  int _n = 10;
  bool _sending = false;
  String? _result;

  Future<void> _send() async {
    setState(() {
      _sending = true;
      _result = null;
    });
    try {
      final r = await ref.read(reelReviewServiceProvider).send(next: _n);
      _result = r.asked == 0
          ? 'Every video in the gallery has been sent already.'
          : r.sent == 0
          ? 'None went: ${r.reasons.isEmpty ? 'nobody can review them' : r.reasons.join(' ')}'
          : '${r.sent} of ${r.asked} videos sent — ${r.reviews} review${r.reviews == 1 ? '' : 's'} asked for'
                '${r.short > 0 ? ' (${r.short} fewer reviewers found than asked)' : ''}.';
    } catch (e) {
      _result = friendlyErrorMessage(e);
    }
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        _card(
          context,
          title: 'Send old videos',
          note: 'Videos already in the gallery that never went to the panel, the newest first — to reviewers picked at random.',
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('The next  '),
                    DropdownButton<int>(
                      key: const Key('send_next_count'),
                      value: _n,
                      items: [
                        for (final n in const [5, 10, 20, 50]) DropdownMenuItem(value: n, child: Text('$n')),
                      ],
                      onChanged: (v) => setState(() => _n = v ?? 10),
                    ),
                    const Text('  videos'),
                  ],
                ),
                FilledButton.icon(
                  key: const Key('send_next'),
                  onPressed: _sending ? null : _send,
                  icon: _sending
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.send_rounded, size: 18),
                  label: const Text('Send'),
                ),
              ],
            ),
            if (_result != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _result!,
                  key: const Key('send_result'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
          ],
        ),
        _card(
          context,
          title: 'One video, or chosen reviewers',
          children: [
            Text(
              'In the Artist Gallery, open a video\'s menu (right-click, or press and hold) and choose "Send for review…" — to reviewers picked at random, or to the people you choose.',
              style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
            ),
          ],
        ),
      ],
    );
  }
}

/// "Send for review…" on a gallery video: to reviewers at random, or the people chosen (each checked by the server — never one credited
/// on it). [again] = a new round for one sent before.
Future<void> sendForReviewDialog(BuildContext context, WidgetRef ref, {required List<String> itemIds}) async {
  final result = await showDialog<SendResult>(
    context: context,
    builder: (_) => _SendDialog(itemIds: itemIds),
  );
  if (result == null || !context.mounted) return;
  final parts = [
    result.summary,
    ...result.reasons,
    if (result.refused.isNotEmpty) 'Not given to: ${result.refused.join('; ')}.',
  ];
  if (result.sent > 0) {
    showSuccessSnackBar(context, parts.join(' '));
  } else {
    showWarningSnackBar(context, parts.join(' '));
  }
}

class _SendDialog extends ConsumerStatefulWidget {
  const _SendDialog({required this.itemIds});
  final List<String> itemIds;
  @override
  ConsumerState<_SendDialog> createState() => _SendDialogState();
}

class _SendDialogState extends ConsumerState<_SendDialog> {
  bool _choose = false, _again = false, _sending = false;
  String _q = '';
  final Set<String> _picked = {};
  String? _error;

  Future<void> _send() async {
    if (_choose && _picked.isEmpty) {
      setState(() => _error = 'Choose at least one person.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final r = await ref
          .read(reelReviewServiceProvider)
          .send(itemIds: widget.itemIds, again: _again, reviewers: _choose ? _picked.toList() : const []);
      if (mounted) Navigator.pop(context, r);
    } catch (e) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = friendlyErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return AlertDialog(
      key: const Key('send_review_dialog'),
      title: const Text('Send for review'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RadioGroup<bool>(
                groupValue: _choose,
                onChanged: (v) => setState(() => _choose = v ?? false),
                child: const Column(
                  children: [
                    RadioListTile<bool>(
                      key: Key('send_random'),
                      contentPadding: EdgeInsets.zero,
                      value: false,
                      title: Text('Reviewers picked at random'),
                    ),
                    RadioListTile<bool>(
                      key: Key('send_choose'),
                      contentPadding: EdgeInsets.zero,
                      value: true,
                      title: Text('The people I choose'),
                    ),
                  ],
                ),
              ),
              if (_choose) ...[
                TextField(
                  key: const Key('send_people_search'),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search_rounded),
                    hintText: 'Search the reviewers',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) => setState(() => _q = v),
                ),
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 260),
                  child: ref
                      .watch(panelPeopleProvider((q: _q, dept: '')))
                      .when(
                        loading: () => const Center(child: CircularProgressIndicator()),
                        error: (e, _) => Text(friendlyErrorMessage(e), style: TextStyle(color: crm.destructive)),
                        data: (people) {
                          final list = [
                            for (final p in people)
                              if (p.allowed && !p.paused) p,
                          ];
                          if (list.isEmpty) return Text('Nobody on the panel matches.', style: TextStyle(color: crm.textSecondary));
                          return ListView(
                            shrinkWrap: true,
                            children: [
                              for (final p in list)
                                CheckboxListTile(
                                  key: Key('send_pick_${p.id}'),
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  value: _picked.contains(p.id),
                                  title: Text(p.name),
                                  subtitle: Text(p.deptName),
                                  onChanged: (v) => setState(() => v == true ? _picked.add(p.id) : _picked.remove(p.id)),
                                ),
                            ],
                          );
                        },
                      ),
                ),
              ],
              CheckboxListTile(
                key: const Key('send_again'),
                contentPadding: EdgeInsets.zero,
                value: _again,
                title: const Text('Send again if it was sent before'),
                onChanged: (v) => setState(() => _again = v ?? false),
              ),
              if (_error != null)
                Text(
                  _error!,
                  key: const Key('send_error'),
                  style: TextStyle(color: crm.destructive, fontWeight: FontWeight.w600),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _sending ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          key: const Key('send_confirm'),
          onPressed: _sending ? null : _send,
          child: Text(_choose && _picked.isNotEmpty ? 'Send to ${_picked.length}' : 'Send'),
        ),
      ],
    );
  }
}

// ── the results ─────────────────────────────────────────────────────────────

class _ResultsTab extends ConsumerStatefulWidget {
  const _ResultsTab();
  @override
  ConsumerState<_ResultsTab> createState() => _ResultsTabState();
}

class _ResultsTabState extends ConsumerState<_ResultsTab> {
  String _part = '';

  /// Pages of reels shown (50 a page — the server's); "More reels" adds one.
  int _pages = 1;

  String _avg(double? v) => v == null ? '—' : '${v.toStringAsFixed(1)}★';

  void _setPart(String part) => setState(() {
    _part = part;
    _pages = 1;
  });

  /// The reels of pages 2… (page 1's are in [first]), and the "More reels" button while there are more.
  List<Widget> _laterPages(PanelResults first) {
    final out = <Widget>[];
    var more = first.hasMore;
    for (var page = 2; page <= _pages && more; page++) {
      final async = ref.watch(panelResultsProvider((artist: '', part: _part, page: page)));
      final r = async.asData?.value;
      if (r == null) {
        out.add(
          async.hasError
              ? AppErrorView(error: async.error!, onRetry: () => ref.invalidate(panelResultsProvider((artist: '', part: _part, page: page))))
              : const Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(child: CircularProgressIndicator()),
                ),
        );
        return out;
      }
      out.addAll([for (final reel in r.reels) _ResultReel(reel: reel)]);
      more = r.hasMore;
    }
    if (more) {
      out.add(
        Center(
          child: OutlinedButton(
            key: const Key('results_more'),
            onPressed: () => setState(() => _pages += 1),
            child: const Text('More reels'),
          ),
        ),
      );
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final q = (artist: '', part: _part, page: 1);
    return RefreshIndicator(
      onRefresh: () async {
        setState(() => _pages = 1);
        ref.invalidate(panelResultsProvider);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              ChoiceChip(
                key: const Key('results_part_all'),
                label: const Text('Every part'),
                selected: _part.isEmpty,
                onSelected: (_) => _setPart(''),
              ),
              for (final (k, label) in kParts)
                ChoiceChip(
                  key: Key('results_part_$k'),
                  label: Text(label),
                  selected: _part == k,
                  onSelected: (_) => _setPart(k),
                ),
            ],
          ),
          const SizedBox(height: 10),
          ...ref
              .watch(panelResultsProvider(q))
              .when(
                loading: () => [
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ],
                error: (e, _) => [AppErrorView(error: e, onRetry: () => ref.invalidate(panelResultsProvider(q)))],
                data: (r) => r.total == 0
                    ? [
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'No review yet.',
                            key: const Key('results_empty'),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: crm.textSecondary),
                          ),
                        ),
                      ]
                    : [
                        _card(
                          context,
                          key: const Key('results_people'),
                          title: 'By person',
                          note:
                              'Each person\'s own part\'s stars (the overall where the part was not rated) — of each reel\'s latest round: '
                              'a video sent again is counted by its newest reviews.',
                          children: [
                            for (final p in r.people)
                              Padding(
                                key: Key('results_person_${p.id}'),
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                          if (p.byPart.isNotEmpty)
                                            Text(
                                              p.byPart.entries.map((e) => '${partLabel(e.key)} ${_avg(e.value)}').join(' · '),
                                              style: TextStyle(fontSize: 12, color: crm.textSecondary),
                                            ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      _avg(p.average),
                                      style: TextStyle(fontWeight: FontWeight.w800, color: Colors.amber.shade800),
                                    ),
                                    Text(
                                      '  ${p.reviews} review${p.reviews == 1 ? '' : 's'}',
                                      style: TextStyle(fontSize: 12, color: crm.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        _card(
                          context,
                          key: const Key('results_reels'),
                          title: 'By reel',
                          note: '${r.reelsTotal} reel${r.reelsTotal == 1 ? '' : 's'} · ${r.total} review${r.total == 1 ? '' : 's'}',
                          children: [for (final reel in r.reels) _ResultReel(reel: reel), ..._laterPages(r)],
                        ),
                      ],
              ),
        ],
      ),
    );
  }
}

class _ResultReel extends StatelessWidget {
  const _ResultReel({required this.reel});
  final PanelResultReel reel;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final credits = reel.credits.map((c) => c.part.isEmpty ? c.name : '${partLabel(c.part)} · ${c.name}').join('   ');
    return Container(
      key: Key('results_reel_${reel.itemId}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: crm.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 56,
              height: 72,
              child: reel.picture.isEmpty
                  ? ColoredBox(color: crm.border)
                  : Image.network(
                      reel.picture,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => ColoredBox(color: crm.border),
                    ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        [if (reel.title.isNotEmpty) reel.title, if (reel.day.isNotEmpty) dayLabel(reel.day)].join(' · '),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      reel.average == null ? '—' : '${reel.average!.toStringAsFixed(1)}★',
                      style: TextStyle(fontWeight: FontWeight.w800, color: Colors.amber.shade800),
                    ),
                  ],
                ),
                if (credits.isNotEmpty) Text(credits, style: TextStyle(fontSize: 12, color: crm.textSecondary)),
                if (reel.status != 'published' && reel.status.isNotEmpty)
                  Text('Now: ${reel.status}', style: TextStyle(fontSize: 11.5, color: crm.destructive)),
                const SizedBox(height: 4),
                if (reel.round > 1)
                  Text(
                    'Sent ${reel.round} times — the average is of round ${reel.round} (v${reel.version})',
                    key: Key('results_reel_round_${reel.itemId}'),
                    style: TextStyle(fontSize: 11.5, color: crm.textSecondary),
                  ),
                for (final rv in reel.reviews)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          if (reel.round > 1)
                            TextSpan(
                              text: 'Round ${rv.round}${rv.version == null ? '' : ' · v${rv.version}'}  ',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: rv.round == reel.round ? crm.primary : crm.textSecondary,
                              ),
                            ),
                          TextSpan(
                            text: '${'★' * rv.overall}${'☆' * (5 - rv.overall)} ',
                            style: TextStyle(color: Colors.amber.shade800),
                          ),
                          TextSpan(
                            text: rv.reviewerName,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          if (rv.reviewerDept.isNotEmpty)
                            TextSpan(
                              text: ' (${rv.reviewerDept})',
                              style: TextStyle(color: crm.textSecondary),
                            ),
                          if (rv.parts.isNotEmpty)
                            TextSpan(text: ' — ${rv.parts.map((p) => '${partLabel(p.part)} ${p.stars}★').toSet().join(', ')}'),
                          if (rv.comment.isNotEmpty)
                            TextSpan(
                              text: '  "${rv.comment}"',
                              style: const TextStyle(fontStyle: FontStyle.italic),
                            ),
                        ],
                      ),
                      style: const TextStyle(fontSize: 12.5),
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
