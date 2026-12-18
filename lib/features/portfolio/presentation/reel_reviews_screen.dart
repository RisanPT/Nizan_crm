import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/security/secure_screen.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart' show partLabel;
import 'package:nizan_crm/features/portfolio/data/reel_review_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/video_player_view.dart';
import 'package:nizan_crm/features/portfolio/services/reel_review_service.dart';

/// "Reels to review" — anyone of any department the Creative Director put on the review panel: the reels given to them, BLIND (the
/// look, the month and the parts on it — never who did it, the bride, the day or the place), to watch and rate; and the ones they
/// have rated (changed until each one's due time).
class ReelReviewsScreen extends ConsumerWidget {
  const ReelReviewsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final open = ref.watch(myReelTasksProvider('open')).asData?.value;
    return SecureScreen(
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          key: const Key('reel_reviews_screen'),
          backgroundColor: crm.background,
          body: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Reels to review', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        Text(
                          'Watch each finished video and rate it — about a minute. You are not told who did it: rate what you see.',
                          style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    tabs: [
                      Tab(
                        key: const Key('reel_reviews_tab_open'),
                        text: open == null || open.open == 0 ? 'To review' : 'To review (${open.open})',
                      ),
                      const Tab(key: Key('reel_reviews_tab_done'), text: 'Rated'),
                    ],
                  ),
                  const Expanded(
                    child: TabBarView(
                      children: [
                        _TaskList(status: 'open'),
                        _TaskList(status: 'done'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TaskList extends ConsumerWidget {
  const _TaskList({required this.status});
  final String status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final async = ref.watch(myReelTasksProvider(status));
    return RefreshIndicator(
      onRefresh: () async => refreshReelTasks(ref),
      child: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [AppErrorView(error: e, onRetry: () => ref.invalidate(myReelTasksProvider(status)))],
        ),
        data: (data) {
          final tasks = [
            for (final t in data.tasks)
              if (t.reel != null) t,
          ];
          if (tasks.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(32),
              children: [
                Icon(status == 'open' ? Icons.movie_filter_outlined : Icons.star_border_rounded, size: 40, color: crm.textSecondary),
                const SizedBox(height: 8),
                Text(
                  status == 'open' ? 'Nothing to review now. When a reel is given to you, it shows here.' : 'No reel rated yet.',
                  key: Key('reel_reviews_empty_$status'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: crm.textSecondary),
                ),
              ],
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              if (status == 'open')
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    key: const Key('reel_reviews_play_all'),
                    onPressed: () => playReelsToRate(context, ref, tasks: tasks),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text('Play all ${tasks.length}'),
                  ),
                ),
              const SizedBox(height: 10),
              for (final t in tasks) _TaskCard(task: t, all: tasks),
            ],
          );
        },
      ),
    );
  }
}

/// "Bridal", else "Reel".
String _look(ReelToReview r) => r.tags.isEmpty ? 'Reel' : '${r.tags.first[0].toUpperCase()}${r.tags.first.substring(1)}';
String _partsText(ReelToReview r) => r.parts.isEmpty ? '' : r.parts.map(partLabel).join(' · ');

/// "Bridal · Dec 2026" — the month at most, never the day.
String _heading(ReelToReview r) => [_look(r), if (monthLabel(r.month).isNotEmpty) monthLabel(r.month)].join(' · ');

/// "Due today", "Due tomorrow", "Due Fri 12 Dec".
String dueText(DateTime? due, {DateTime? now}) {
  if (due == null) return '';
  final today = DateUtils.dateOnly(now ?? DateTime.now());
  final days = DateUtils.dateOnly(due).difference(today).inDays;
  if (days < 0) return 'Overdue';
  if (days == 0) return 'Due today';
  if (days == 1) return 'Due tomorrow';
  return 'Due ${DateFormat('EEE d MMM').format(due)}';
}

class _TaskCard extends ConsumerWidget {
  const _TaskCard({required this.task, required this.all});
  final ReelTask task;
  final List<ReelTask> all;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final r = task.reel!;
    final rating = task.review;
    final due = dueText(task.dueAt);
    // a done one: changed until its due time, for the reel's current round, while she is on the panel (the server says)
    final canChange = !task.open && task.editable;
    return Container(
      key: Key('reel_task_${task.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: crm.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: crm.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: task.open
            ? () => playReelsToRate(context, ref, tasks: all, from: task)
            : canChange
            ? () => rateReelTask(context, ref, task)
            : null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 92,
              height: 120,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (r.picture.isNotEmpty)
                    Image.network(
                      r.picture,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => ColoredBox(color: crm.border),
                    )
                  else
                    ColoredBox(color: crm.border),
                  const Center(
                    child: Icon(
                      Icons.play_circle_fill_rounded,
                      color: Colors.white,
                      size: 34,
                      shadows: [Shadow(blurRadius: 8, color: Colors.black54)],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _heading(r),
                      key: Key('reel_task_heading_${task.id}'),
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    if (r.parts.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final p in r.parts)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: crm.primary.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                partLabel(p),
                                style: TextStyle(fontSize: 11.5, color: crm.primary, fontWeight: FontWeight.w600),
                              ),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 6),
                    if (task.open)
                      Text(
                        due,
                        key: Key('reel_task_due_${task.id}'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: due == 'Due today' || due == 'Overdue' ? crm.destructive : crm.textSecondary,
                        ),
                      )
                    else if (rating != null) ...[
                      Text(
                        '${'★' * rating.overall}${'☆' * (5 - rating.overall)}',
                        style: TextStyle(color: Colors.amber.shade800, fontSize: 15),
                      ),
                      if (rating.parts.isNotEmpty)
                        Text(
                          rating.parts.entries.map((e) => '${partLabel(e.key)} ${e.value}★').join(' · '),
                          style: TextStyle(fontSize: 12, color: crm.textSecondary),
                        ),
                      if (rating.comment.isNotEmpty)
                        Text('"${rating.comment}"', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
                    ],
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: task.open
                          ? FilledButton.tonalIcon(
                              key: Key('reel_task_watch_${task.id}'),
                              onPressed: () => playReelsToRate(context, ref, tasks: all, from: task),
                              icon: const Icon(Icons.play_arrow_rounded, size: 18),
                              label: const Text('Watch & rate'),
                            )
                          : canChange
                          ? TextButton.icon(
                              key: Key('reel_task_edit_${task.id}'),
                              onPressed: () => rateReelTask(context, ref, task),
                              icon: const Icon(Icons.edit_outlined, size: 16),
                              label: const Text('Change'),
                            )
                          : Text(
                              'Can no longer be changed',
                              key: Key('reel_task_locked_${task.id}'),
                              style: TextStyle(fontSize: 12, color: crm.textSecondary),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Plays the reels of [tasks] (from [from]) full screen, each with ★ Rate — the rating opens over the video and the next one follows.
/// Each plays through its TASK (GET /reel-reviews/tasks/:id/media) — blind: never the gallery's own player, which knows the reel.
Future<void> playReelsToRate(BuildContext context, WidgetRef ref, {required List<ReelTask> tasks, ReelTask? from}) async {
  final list = [
    for (final t in tasks)
      if (t.reel != null && t.reel!.isVideo) t,
  ];
  if (list.isEmpty) return;
  final svc = ref.read(reelReviewServiceProvider);
  final items = [
    for (final t in list)
      PlayItem(
        sources: () => svc.taskSources(t.id),
        title: _look(t.reel!),
        tag: _partsText(t.reel!),
        day: monthLabel(t.reel!.month),
        picture: t.reel!.picture,
        rated: !t.open,
        rateLabel: 'Rate',
        onRate: (c) => rateReelTask(c, ref, t, refresh: false),
      ),
  ];
  await showVideoPlayer(
    context,
    items: items,
    index: from == null ? 0 : list.indexWhere((t) => t.id == from.id).clamp(0, list.length - 1),
    label: 'Reels to review',
  );
  refreshReelTasks(ref);
}

/// The rating of one reel (again: changed) → true when saved.
Future<bool> rateReelTask(BuildContext context, WidgetRef ref, ReelTask task, {bool refresh = true}) async {
  final svc = ref.read(reelReviewServiceProvider);
  final saved = await showReelRatingForm(
    context,
    parts: task.reel?.parts ?? const [],
    subtitle: task.reel == null ? '' : _heading(task.reel!),
    initial: task.review,
    onSave: (r) => svc.rate(task.id, r),
  );
  if (saved && refresh) refreshReelTasks(ref);
  if (saved && !refresh) ref.invalidate(reelReviewCountProvider);
  return saved;
}

/// The panel's rating form: the overall (needed), each part on the reel, one comment. [onSave] throws to refuse (shown in the form).
Future<bool> showReelRatingForm(
  BuildContext context, {
  required List<String> parts,
  String subtitle = '',
  PanelRating? initial,
  required Future<void> Function(PanelRating rating) onSave,
}) async {
  final form = _RatingForm(parts: parts, subtitle: subtitle, initial: initial, onSave: onSave);
  final saved = MediaQuery.sizeOf(context).width >= 700
      ? await showDialog<bool>(
          context: context,
          builder: (_) => Dialog(
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480), child: form),
          ),
        )
      : await showModalBottomSheet<bool>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          showDragHandle: true,
          builder: (c) => Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
            child: form,
          ),
        );
  return saved == true;
}

class _RatingForm extends StatefulWidget {
  const _RatingForm({required this.parts, required this.subtitle, this.initial, required this.onSave});
  final List<String> parts;
  final String subtitle;
  final PanelRating? initial;
  final Future<void> Function(PanelRating rating) onSave;

  @override
  State<_RatingForm> createState() => _RatingFormState();
}

class _RatingFormState extends State<_RatingForm> {
  late int _overall = widget.initial?.overall ?? 0;
  late final Map<String, int> _parts = {for (final p in widget.parts) p: widget.initial?.parts[p] ?? 0};
  late final _comment = TextEditingController(text: widget.initial?.comment ?? '');
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_overall == 0) {
      setState(() => _error = 'Give the reel an overall rating.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(
        PanelRating(
          overall: _overall,
          parts: {
            for (final e in _parts.entries)
              if (e.value > 0) e.key: e.value,
          },
          comment: _comment.text.trim(),
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = friendlyErrorMessage(e);
        });
      }
    }
  }

  Widget _stars(String key, String label, int value, void Function(int) set, {bool main = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: TextStyle(fontSize: 13.5, fontWeight: main ? FontWeight.w800 : FontWeight.w600)),
        ),
        for (var i = 1; i <= 5; i++)
          IconButton(
            key: Key('rate_${key}_$i'),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            tooltip: '$i star${i == 1 ? '' : 's'}',
            // a part's stars come off when tapped again; the overall is needed
            onPressed: () => setState(() {
              set(value == i && !main ? 0 : i);
              if (main) _error = null; // the "give an overall rating" warning goes once there is one
            }),
            icon: Icon(
              i <= value ? Icons.star_rounded : Icons.star_outline_rounded,
              color: i <= value ? Colors.amber.shade700 : Colors.grey,
              size: 26,
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return SingleChildScrollView(
      key: const Key('reel_rating_form'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Rate this reel', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          if (widget.subtitle.isNotEmpty) Text(widget.subtitle, style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
          const SizedBox(height: 10),
          _stars('overall', 'Overall', _overall, (v) => _overall = v, main: true),
          if (widget.parts.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 2),
              child: Text('Each part (if you can tell)', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
            ),
            for (final p in widget.parts) _stars(p, partLabel(p), _parts[p] ?? 0, (v) => _parts[p] = v),
          ],
          const SizedBox(height: 8),
          TextField(
            key: const Key('rate_comment'),
            controller: _comment,
            minLines: 2,
            maxLines: 4,
            maxLength: 1000,
            decoration: const InputDecoration(labelText: 'A comment (optional)', border: OutlineInputBorder(), isDense: true),
          ),
          if (_error != null)
            Text(
              _error!,
              key: const Key('rate_error'),
              style: TextStyle(color: crm.destructive, fontWeight: FontWeight.w600, fontSize: 12.5),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Spacer(),
              TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
              const SizedBox(width: 8),
              FilledButton(
                key: const Key('rate_save'),
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Save'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
