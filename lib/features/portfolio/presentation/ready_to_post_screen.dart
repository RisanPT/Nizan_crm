import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/feed_tile.dart';
import 'package:nizan_crm/features/portfolio/presentation/post_consent_widgets.dart' show ConsentChip, consentLook, openWorkOutside;
import 'package:nizan_crm/features/portfolio/presentation/reel_style.dart';
import 'package:nizan_crm/features/portfolio/presentation/video_player_view.dart';
import 'package:nizan_crm/features/portfolio/presentation/work_detail_sheet.dart' show portfolioLinkOpenerProvider;
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';

// READY TO POST (the user, 2026-12-10): the videos the Creative Director approved, for Marketing to post on Instagram — each with who did
// which part (her Instagram handle), the bride and her "OK to post", and a draft caption to copy. Marketing gets the video, posts it,
// and marks it POSTED with its Instagram link (which attaches back to the video: the gallery and Reels show "On Instagram", its artists
// are told) — or NOT POSTING. Without the bride's yes nothing is blocked: the list keeps those apart, and marking one posted warns.

/// A day as the list shows it: 'Today', 'Yesterday', else 'Wed 9 Dec'.
String postedDayLabel(DateTime d, {DateTime? today}) {
  final t = today ?? DateTime.now();
  final a = DateTime(d.year, d.month, d.day), b = DateTime(t.year, t.month, t.day);
  if (a == b) return 'Today';
  if (a == b.subtract(const Duration(days: 1))) return 'Yesterday';
  return DateFormat('EEE d MMM').format(d);
}

class ReadyToPostScreen extends ConsumerStatefulWidget {
  const ReadyToPostScreen({super.key});
  @override
  ConsumerState<ReadyToPostScreen> createState() => _ReadyToPostScreenState();
}

class _ReadyToPostScreenState extends ConsumerState<ReadyToPostScreen> {
  String _state = 'ready';
  int _pages = 1;

  void _show(String state) => setState(() {
    _state = state;
    _pages = 1;
  });

  String _empty() => switch (_state) {
    'ready' => 'Nothing to post right now. 🎉',
    'waiting' => 'No approved video waits for the bride\'s OK.',
    'posted' => 'Nothing marked posted yet.',
    _ => 'No video is set aside.',
  };

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final phone = MediaQuery.sizeOf(context).width < 600;
    final pages = [for (var p = 1; p <= _pages; p++) ref.watch(readyToPostProvider((state: _state, page: p)))];
    final first = pages.first.value;
    final items = [for (final a in pages) ...?a.value?.items];
    final error = pages.where((a) => a.hasError && !a.isLoading).map((a) => a.error).firstOrNull;
    final loading = pages.any((a) => a.isLoading && !a.hasValue);
    final hasMore = pages.last.value?.hasMore ?? false;
    return Scaffold(
      key: const Key('ready_screen'),
      backgroundColor: Reel.ground,
      body: RefreshIndicator(
        onRefresh: () async => refreshPortfolioScreens(ref),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!phone)
                      const Text(
                        'Ready to post',
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Reel.ink),
                      ),
                    const Text(
                      'The videos the Creative Director approved. Copy the caption, get the video, post it — then mark it posted with its Instagram link: the video shows it, and its artists are told.',
                      style: TextStyle(fontSize: 12.5, color: Reel.muted),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 8,
                      children: [
                        for (final (key, label) in kReadyStates)
                          ReelPill(
                            key: Key('ready_pill_$key'),
                            icon: switch (key) {
                              'waiting' => Icons.help_outline_rounded,
                              'posted' => Icons.check_circle_outline_rounded,
                              'skipped' => Icons.block_rounded,
                              _ => null,
                            },
                            label: first == null ? label : '$label (${first.countOf(key)})',
                            selected: _state == key,
                            onTap: () => _show(key),
                          ),
                      ],
                    ),
                    if (_state == 'waiting' && items.isNotEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'The bride has not said yes to posting these (or said no). Ask the booking team to record her answer — you can still post one, after a warning.',
                          key: Key('ready_waiting_note'),
                          style: TextStyle(fontSize: 12, color: Reel.amberInk),
                        ),
                      ),
                    const SizedBox(height: 12),
                    if (error != null)
                      AppErrorView(error: error, onRetry: () => ref.invalidate(readyToPostProvider))
                    else if (loading && items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (items.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        child: Center(
                          child: Text(
                            _empty(),
                            key: const Key('ready_empty'),
                            style: TextStyle(color: crm.textSecondary),
                          ),
                        ),
                      )
                    else ...[
                      for (final v in items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: ReadyCard(key: Key('ready_${v.id}'), video: v),
                        ),
                      if (hasMore)
                        Center(
                          child: OutlinedButton(
                            key: const Key('ready_more'),
                            onPressed: loading ? null : () => setState(() => _pages++),
                            child: Text(loading ? 'Loading…' : 'More'),
                          ),
                        ),
                    ],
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

/// One approved video: play it, who did it and on which work, the bride's answer — and Caption / Get the video / Mark as posted / Not
/// posting; once answered, the answer (the Instagram link and its figures) and Undo.
class ReadyCard extends ConsumerStatefulWidget {
  const ReadyCard({super.key, required this.video});
  final ReadyVideo video;
  @override
  ConsumerState<ReadyCard> createState() => _ReadyCardState();
}

class _ReadyCardState extends ConsumerState<ReadyCard> {
  bool _busy = false;
  ReadyVideo get v => widget.video;

  PlayItem get _play => PlayItem(
    id: v.id,
    title: v.title.isNotEmpty ? v.title : 'Video',
    byline: v.client,
    who: v.people.map((p) => [if (p.partLabel.isNotEmpty) '${p.partLabel} ·', p.name].join(' ')).join('   '),
    day: readyDay(v.workDay),
    picture: v.picture,
    consent: v.consent,
  );

  Future<void> _run(Future<void> Function() job, String done) async {
    setState(() => _busy = true);
    try {
      await job();
      refreshPortfolioScreens(ref);
      if (mounted) showSuccessSnackBar(context, done);
    } catch (e) {
      if (!mounted) return;
      showErrorSnackBar(context, e);
      refreshPortfolioScreens(ref); // someone else answered it: show it as it is now
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _posted({String link = '', String day = ''}) async {
    final r = await showMarkPostedDialog(context, video: v, link: link.isNotEmpty ? link : v.post?.permalink ?? '', day: day);
    if (r == null || !mounted) return;
    await _run(
      () => ref.read(portfolioServiceProvider).markPosted(v.id, link: r.link, day: r.day),
      'Marked posted — its artists are told.',
    );
  }

  Future<void> _skip() async {
    final note = await showNotPostingDialog(context);
    if (note == null || !mounted) return;
    await _run(() => ref.read(portfolioServiceProvider).skipPosting(v.id, note: note), 'Set aside — not posting.');
  }

  Future<void> _undo() => _run(() => ref.read(portfolioServiceProvider).undoPosting(v.id), 'Back on the list.');

  Future<void> _openInstagram(String link) async {
    final opened = await ref.read(portfolioLinkOpenerProvider)(Uri.parse(link));
    if (!opened && mounted) showErrorSnackBar(context, null, fallback: 'Could not open the link.');
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final phone = MediaQuery.sizeOf(context).width < 600;
    final post = v.post;
    final tile = SizedBox(
      width: phone ? 96 : 132,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: FeedTile(
          key: Key('ready_play_${v.id}'),
          picture: v.picture,
          video: true,
          onTap: () => showVideoPlayer(context, label: 'Ready to post', items: [_play]),
        ),
      ),
    );
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          v.title.isNotEmpty ? v.title : 'Video',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Reel.ink),
        ),
        if (v.workLine.isNotEmpty)
          Text(
            v.workLine,
            style: const TextStyle(fontSize: 12.5, color: Reel.soft, fontWeight: FontWeight.w600),
          ),
        if (v.people.isNotEmpty)
          Text(
            v.peopleLine,
            key: Key('ready_people_${v.id}'),
            style: const TextStyle(fontSize: 12.5, color: Reel.muted),
          ),
        if (v.consent != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: ConsentChip(consent: v.consent!),
          ),
        if (v.approvedByName.isNotEmpty || v.liveDay.isNotEmpty)
          Text(
            [
              'Approved',
              if (v.approvedByName.isNotEmpty) 'by ${v.approvedByName}',
              if (v.liveDay.isNotEmpty) readyDay(v.liveDay),
            ].join(' '),
            style: const TextStyle(fontSize: 12, color: Reel.muted),
          ),
      ],
    );
    final found = post == null ? v.found : null;
    final actions = <Widget>[
      if (post == null) ...[
        FilledButton.icon(
          key: Key('ready_posted_${v.id}'),
          onPressed: _busy ? null : () => _posted(),
          icon: const Icon(Icons.check_rounded, size: 18),
          label: const Text('Mark as posted…'),
          style: FilledButton.styleFrom(shape: const StadiumBorder()),
        ),
        OutlinedButton.icon(
          key: Key('ready_caption_${v.id}'),
          onPressed: () => showCaptionDialog(context, caption: v.caption),
          icon: const Icon(Icons.notes_rounded, size: 18),
          label: const Text('Caption'),
          style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
        ),
        if (v.link.isNotEmpty)
          OutlinedButton.icon(
            key: Key('ready_get_${v.id}'),
            onPressed: () => openWorkOutside(context, ref, v.link, consent: v.consent),
            icon: const Icon(Icons.download_rounded, size: 18),
            label: const Text('Get the video'),
            style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
          ),
        TextButton(key: Key('ready_skip_${v.id}'), onPressed: _busy ? null : _skip, child: const Text('Not posting…')),
      ] else ...[
        if (post.posted && post.permalink.isNotEmpty)
          FilledButton.tonalIcon(
            key: Key('ready_open_ig_${v.id}'),
            onPressed: () => _openInstagram(post.permalink),
            icon: const Icon(Icons.open_in_new_rounded, size: 18),
            label: const Text('Open on Instagram'),
            style: FilledButton.styleFrom(shape: const StadiumBorder()),
          ),
        if (post.posted)
          OutlinedButton(
            key: Key('ready_change_${v.id}'),
            onPressed: _busy ? null : () => _posted(),
            style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
            child: const Text('Change link…'),
          )
        else
          OutlinedButton(
            key: Key('ready_post_after_${v.id}'),
            onPressed: _busy ? null : () => _posted(),
            style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
            child: const Text('Post it after all…'),
          ),
        TextButton(
          key: Key('ready_undo_${v.id}'),
          onPressed: _busy ? null : _undo,
          child: Text(post.posted ? 'Undo posted' : 'Back to the list'),
        ),
      ],
    ];
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: crm.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: crm.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              tile,
              const SizedBox(width: 12),
              Expanded(child: info),
            ],
          ),
          if (post != null) ...[const SizedBox(height: 10), _AnswerBox(video: v)],
          if (found != null) ...[
            const SizedBox(height: 10),
            Container(
              key: Key('ready_found_${v.id}'),
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
              decoration: BoxDecoration(color: Reel.pill, borderRadius: BorderRadius.circular(10)),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  // the icon stays with its words when the buttons go to the next line (a phone)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.travel_explore_rounded, size: 18, color: Reel.soft),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          [
                            'Found on Instagram',
                            if (found.day.isNotEmpty) readyDay(found.day),
                            if (found.views > 0) '${NumberFormat.decimalPattern('en_IN').format(found.views)} views',
                          ].join(' · '),
                          style: const TextStyle(fontSize: 12.5, color: Reel.ink, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                  TextButton(
                    key: Key('ready_found_open_${v.id}'),
                    onPressed: () => _openInstagram(found.permalink),
                    child: const Text('Look'),
                  ),
                  TextButton(
                    key: Key('ready_found_yes_${v.id}'),
                    onPressed: _busy ? null : () => _posted(link: found.permalink, day: found.day),
                    child: const Text('It\'s this one'),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: actions),
        ],
      ),
    );
  }
}

/// Marketing's answer on a card: posted (the link, the day, who, the Instagram figures) or not posting (why).
class _AnswerBox extends StatelessWidget {
  const _AnswerBox({required this.video});
  final ReadyVideo video;
  @override
  Widget build(BuildContext context) {
    final p = video.post!;
    final tone = p.posted ? Reel.green : Reel.soft;
    return Container(
      key: Key('ready_answer_${video.id}'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(color: p.posted ? Reel.greenWash : Reel.pill, borderRadius: BorderRadius.circular(10)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(p.posted ? Icons.check_circle_rounded : Icons.block_rounded, size: 18, color: tone),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.line,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: tone),
                ),
                if (p.posted && p.permalink.isNotEmpty)
                  Text(
                    p.permalink,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Reel.muted),
                  ),
                if (p.posted)
                  Text(
                    p.figures.isNotEmpty ? p.figures : 'Its views and likes show once the Instagram sync reads the post.',
                    key: Key('ready_figures_${video.id}'),
                    style: const TextStyle(fontSize: 12, color: Reel.soft),
                  ),
                if (p.skipped && p.note.isNotEmpty)
                  Text(
                    '“${p.note}”',
                    style: const TextStyle(fontSize: 12.5, color: Reel.ink, fontStyle: FontStyle.italic),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── dialogs ───────────────────────────────────────────────────────────────

/// The draft caption — edit it here and copy it (nothing is saved: it is a start for Instagram).
Future<void> showCaptionDialog(BuildContext context, {required String caption}) => showDialog<void>(
  context: context,
  builder: (_) => _CaptionDialog(caption: caption, snackContext: context),
);

class _CaptionDialog extends StatefulWidget {
  const _CaptionDialog({required this.caption, required this.snackContext});
  final String caption;

  /// Where "Caption copied." shows once the dialog is gone.
  final BuildContext snackContext;
  @override
  State<_CaptionDialog> createState() => _CaptionDialogState();
}

class _CaptionDialogState extends State<_CaptionDialog> {
  late final _text = TextEditingController(text: widget.caption);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _text.text));
    if (!mounted) return;
    Navigator.pop(context);
    if (widget.snackContext.mounted) showSuccessSnackBar(widget.snackContext, 'Caption copied.');
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    key: const Key('caption_dialog'),
    title: const Text('Caption'),
    content: SizedBox(
      width: 480,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'A start: the look, who did which part (their Instagram handles) and the hashtags we used most. The bride is not named — add her if she wants it.',
            style: TextStyle(fontSize: 12, color: Reel.muted),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('caption_text'),
            controller: _text,
            minLines: 6,
            maxLines: 12,
            decoration: const InputDecoration(border: OutlineInputBorder()),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
      FilledButton.icon(
        key: const Key('caption_copy'),
        onPressed: _copy,
        icon: const Icon(Icons.copy_rounded, size: 18),
        label: const Text('Copy'),
      ),
    ],
  );
}

/// "Mark as posted": its Instagram [link] and the day it went up (today unless changed). Warns — never blocks — without the bride's yes.
/// → the link and day ('YYYY-MM-DD'), or null when cancelled.
Future<({String link, String day})?> showMarkPostedDialog(
  BuildContext context, {
  required ReadyVideo video,
  String link = '',
  String day = '',
}) => showDialog<({String link, String day})>(
  context: context,
  builder: (_) => _MarkPostedDialog(video: video, link: link, day: day),
);

class _MarkPostedDialog extends StatefulWidget {
  const _MarkPostedDialog({required this.video, this.link = '', this.day = ''});
  final ReadyVideo video;
  final String link, day;
  @override
  State<_MarkPostedDialog> createState() => _MarkPostedDialogState();
}

class _MarkPostedDialogState extends State<_MarkPostedDialog> {
  late final _link = TextEditingController(text: widget.link);
  late DateTime _day = DateTime.tryParse(widget.day) ?? DateTime.now();
  bool _tried = false;

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  bool get _ok => isInstagramPostLink(_link.text);

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: _day, firstDate: now.subtract(const Duration(days: 365)), lastDate: now);
    if (d != null) setState(() => _day = d);
  }

  void _save() {
    setState(() => _tried = true);
    if (!_ok) return;
    Navigator.pop(context, (link: _link.text.trim(), day: DateFormat('yyyy-MM-dd').format(_day)));
  }

  @override
  Widget build(BuildContext context) {
    final consent = widget.video.consent;
    final warn = consent != null && !consent.isYes;
    final l = consent == null ? null : consentLook(consent);
    return AlertDialog(
      key: const Key('posted_dialog'),
      title: const Text('Mark as posted'),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (warn && l != null)
              Container(
                key: const Key('posted_warning'),
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: l.wash, borderRadius: BorderRadius.circular(10)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(l.icon, size: 18, color: l.ink),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        consent.isNo
                            ? 'She hasn\'t agreed to posting — she said no. ${consent.detail}.'
                            : 'She hasn\'t agreed to posting — nobody has asked her yet.',
                        style: TextStyle(fontSize: 12.5, color: l.ink, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            TextField(
              key: const Key('posted_link'),
              controller: _link,
              autofocus: widget.link.isEmpty,
              keyboardType: TextInputType.url,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _save(),
              decoration: InputDecoration(
                labelText: 'Instagram link of the post',
                hintText: 'instagram.com/reel/…',
                border: const OutlineInputBorder(),
                errorText: _tried && !_ok ? 'Paste the link of the post or reel (instagram.com/reel/… or /p/…).' : null,
              ),
            ),
            const SizedBox(height: 10),
            InkWell(
              key: const Key('posted_day'),
              onTap: _pickDay,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    const Icon(Icons.event_rounded, size: 18, color: Reel.soft),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Posted on: ${postedDayLabel(_day)}',
                        style: const TextStyle(fontSize: 13, color: Reel.ink, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Text(
                      'Change',
                      style: TextStyle(fontSize: 12.5, color: Reel.soft, decoration: TextDecoration.underline),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            const Text('Its artists are told, and the video shows "On Instagram".', style: TextStyle(fontSize: 12, color: Reel.muted)),
          ],
        ),
      ),
      actions: [
        TextButton(key: const Key('posted_cancel'), onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(key: const Key('posted_save'), onPressed: _save, child: Text(warn ? 'Mark posted anyway' : 'Mark posted')),
      ],
    );
  }
}

/// "Not posting": why (optional) → the note, or null when cancelled.
Future<String?> showNotPostingDialog(BuildContext context) =>
    showDialog<String>(context: context, builder: (_) => const _NotPostingDialog());

class _NotPostingDialog extends StatefulWidget {
  const _NotPostingDialog();
  @override
  State<_NotPostingDialog> createState() => _NotPostingDialogState();
}

class _NotPostingDialogState extends State<_NotPostingDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    key: const Key('skip_dialog'),
    title: const Text('Not posting this one'),
    content: SizedBox(
      width: 420,
      child: TextField(
        key: const Key('skip_note'),
        controller: _note,
        maxLength: kMaxPostNote,
        maxLines: 3,
        decoration: const InputDecoration(
          labelText: 'Why (optional)',
          hintText: 'Full film — too long for Instagram',
          border: OutlineInputBorder(),
        ),
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(key: const Key('skip_save'), onPressed: () => Navigator.pop(context, _note.text.trim()), child: const Text('Set aside')),
    ],
  );
}
