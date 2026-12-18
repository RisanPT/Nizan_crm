import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart' show authSessionProvider;
import 'package:nizan_crm/core/security/secure_screen.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/marketing/presentation/media/media_stream.dart' show mediaStreamAddress;
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/artist_gallery_screen.dart' show editGalleryCredits;
import 'package:nizan_crm/features/portfolio/presentation/compare_versions_view.dart' show showCompareVersions;
import 'package:nizan_crm/features/portfolio/presentation/feed_tile.dart';
import 'package:nizan_crm/features/portfolio/presentation/item_rejection_widgets.dart';
import 'package:nizan_crm/features/portfolio/presentation/locked_reel.dart';
import 'package:nizan_crm/features/portfolio/presentation/post_consent_widgets.dart' show ConsentChip;
import 'package:nizan_crm/features/portfolio/presentation/reel_style.dart';
import 'package:nizan_crm/features/portfolio/presentation/video_player_view.dart';
import 'package:nizan_crm/features/portfolio/presentation/work_detail_sheet.dart' show dayLabel;
import 'package:nizan_crm/features/portfolio/services/media_upload.dart' show sizeText;
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';

// THE CREATIVE DIRECTOR'S LIST of the videos artists sent (the user, 2026-12-10): each with its edited video, the raw clips it was made
// from and its earlier versions — APPROVE it (into Reels, at the top) or SEND IT BACK to its artists (locked for them, with why, till a
// new version comes and is approved); Reject (training) as before. The CD and admin only (the server decides — never on their own work).

class SubmissionsScreen extends ConsumerStatefulWidget {
  const SubmissionsScreen({super.key});
  @override
  ConsumerState<SubmissionsScreen> createState() => _SubmissionsScreenState();
}

class _SubmissionsScreenState extends ConsumerState<SubmissionsScreen> {
  /// 'submitted' (waiting for the CD) or 'returned' (with the artist).
  String _state = 'submitted';
  int _pages = 1;

  void _show(String state) => setState(() {
    _state = state;
    _pages = 1;
  });

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final phone = MediaQuery.sizeOf(context).width < 600;
    final pages = [for (var p = 1; p <= _pages; p++) ref.watch(submissionsProvider((state: _state, page: p)))];
    final first = pages.first.value;
    final items = [for (final a in pages) ...?a.value?.items];
    final error = pages.where((a) => a.hasError && !a.isLoading).map((a) => a.error).firstOrNull;
    final loading = pages.any((a) => a.isLoading && !a.hasValue);
    final hasMore = pages.last.value?.hasMore ?? false;
    final reasons = first?.reasons ?? [for (final (key, label) in kSendBackReasons) (key: key, label: label)];
    return SecureScreen(
      child: Scaffold(
        key: const Key('submissions_screen'),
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
                          'Videos from artists',
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Reel.ink),
                        ),
                      const Text(
                        'Each artist\'s edited video with the raw clips it was made from. Approve it into Reels, or send it back — only its artists see it then, locked, with your note, till you approve a new version.',
                        style: TextStyle(fontSize: 12.5, color: Reel.muted),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 6,
                        runSpacing: 8,
                        children: [
                          ReelPill(
                            key: const Key('submissions_waiting'),
                            label: 'Waiting${first == null ? '' : ' (${first.waiting})'}',
                            selected: _state == 'submitted',
                            onTap: () => _show('submitted'),
                          ),
                          ReelPill(
                            key: const Key('submissions_sent_back'),
                            icon: Icons.lock_outline_rounded,
                            label: 'Sent back${first == null ? '' : ' (${first.sentBack})'}',
                            selected: _state == 'returned',
                            onTap: () => _show('returned'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (error != null)
                        AppErrorView(error: error, onRetry: () => ref.invalidate(submissionsProvider))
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
                              _state == 'submitted' ? 'No video waits for you. 🎉' : 'No video is with the artists.',
                              key: const Key('submissions_empty'),
                              style: TextStyle(color: crm.textSecondary),
                            ),
                          ),
                        )
                      else ...[
                        for (final s in items)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: SubmissionCard(key: Key('submission_${s.id}'), submission: s, reasons: reasons),
                          ),
                        if (hasMore)
                          Center(
                            child: OutlinedButton(
                              key: const Key('submissions_more'),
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
      ),
    );
  }
}

/// One video sent in: the edited video (tap to play), who did it and on which work, what she wrote, the raw clips, the earlier versions —
/// and Approve / Send back / Edit credits / Reject (training).
class SubmissionCard extends ConsumerStatefulWidget {
  const SubmissionCard({super.key, required this.submission, required this.reasons});
  final Submission submission;
  final List<({String key, String label})> reasons;
  @override
  ConsumerState<SubmissionCard> createState() => _SubmissionCardState();
}

class _SubmissionCardState extends ConsumerState<SubmissionCard> {
  bool _busy = false;
  Submission get s => widget.submission;

  PlayItem _edited() => PlayItem(
    id: s.id,
    title: [if (s.title.isNotEmpty) s.title else 'Video', 'v${s.version}'].join(' · '),
    byline: s.client,
    who: creditLine(s.people),
    day: dayLabel(s.workDay),
    picture: s.picture,
    consent: s.consent,
  );

  void _play() => showVideoPlayer(context, label: 'Sent by ${s.submittedBy.isEmpty ? 'the artist' : s.submittedBy}', items: [_edited()]);

  /// The video now from [at], with [pins] on it — a note pinned on it (or on the one before: is it fixed?).
  void _playAt(Duration at, List<PinNote> pins, {String label = 'Your pinned notes'}) => showVideoPlayer(
    context,
    label: label,
    items: [_edited().copy(pins: pins, startAt: at)],
  );

  /// The raw clips one after another, from [n].
  void _playRaw(RawClip from) {
    final api = ref.read(portfolioServiceProvider);
    showVideoPlayer(
      context,
      label: 'Raw clips',
      index: s.raw.indexOf(from),
      items: [
        for (final r in s.raw)
          PlayItem(title: r.name, byline: s.client, day: dayLabel(s.workDay), sources: () async => [(await api.rawClip(s.id, r.n)).url]),
      ],
    );
  }

  /// An earlier version, then the one now (to compare).
  void _playVersion(ItemVersion v) {
    final api = ref.read(portfolioServiceProvider);
    showVideoPlayer(
      context,
      label: 'Earlier version',
      items: [
        PlayItem(
          title: 'v${v.version}${v.fileName.isEmpty ? '' : ' · ${v.fileName}'}',
          byline: s.client,
          picture: v.picture,
          sources: () async {
            final m = await api.versionMedia(s.id, v.n);
            return [if (m.directUrl.isNotEmpty) m.directUrl, if (m.stream.isNotEmpty) mediaStreamAddress(api.apiBase, m.stream)];
          },
        ),
        _edited(),
      ],
    );
  }

  Future<void> _approve() async {
    setState(() => _busy = true);
    try {
      await ref.read(portfolioServiceProvider).reviewItem(s.id, ReviewDecision.approve(version: s.version));
      refreshPortfolioScreens(ref);
      if (mounted) showSuccessSnackBar(context, 'Approved — it is at the top of Reels now.');
    } catch (e) {
      if (!mounted) return;
      showErrorSnackBar(context, e);
      refreshPortfolioScreens(ref); // a new version came in, or someone else decided: show it as it is now
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// A send-back by mistake (the video was in Reels): back in Reels as it was.
  Future<void> _putBack() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Put it back in Reels?'),
        content: const Text('It goes back into Reels as it was, in its old place. Its artists no longer see it locked.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(key: const Key('submission_put_back_confirm'), onPressed: () => Navigator.pop(c, true), child: const Text('Put back')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(portfolioServiceProvider).reviewItem(s.id, ReviewDecision.putBack(version: s.version));
      refreshPortfolioScreens(ref);
      if (mounted) showSuccessSnackBar(context, 'Back in Reels.');
    } catch (e) {
      if (!mounted) return;
      showErrorSnackBar(context, e);
      refreshPortfolioScreens(ref);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendBack() async {
    final sent = await showSendBackDialog(
      context,
      itemId: s.id,
      version: s.version,
      reasons: widget.reasons,
      who: s.people.map((p) => p.name).join(', '),
      play: _edited(),
    );
    if (sent && mounted) showSuccessSnackBar(context, 'Sent back — the artist sees it locked, with your note.');
  }

  Future<void> _reject() async {
    final it = await showRejectItemDialog(context, id: s.id, what: 'this video', version: s.version);
    if (it == null || !mounted) return;
    refreshPortfolioScreens(ref);
    showSuccessSnackBar(context, 'Kept out as Rejected — for training. HR is told to assign a training.');
  }

  Future<void> _credits() async {
    final post = OthersPost(
      id: s.id,
      mediaType: 'video',
      source: 'dropbox',
      credits: s.people,
      artists: [for (final p in s.people) (id: p.id, name: p.name)],
    );
    if (await editGalleryCredits(context, ref, post)) refreshPortfolioScreens(ref);
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final phone = MediaQuery.sizeOf(context).width < 600;
    final before = s.waiting && s.version > 1 ? s.lastSendBack : null;
    final tile = SizedBox(
      width: phone ? 96 : 132,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: FeedTile(key: Key('submission_play_${s.id}'), picture: s.picture, video: true, locked: s.returned, onTap: _play),
      ),
    );
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              s.title.isNotEmpty ? s.title : 'Video',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Reel.ink),
            ),
            Container(
              key: Key('submission_version_${s.id}'),
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(color: s.version > 1 ? Reel.amberWash : Reel.pill, borderRadius: BorderRadius.circular(20)),
              child: Text(
                'v${s.version}',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: s.version > 1 ? Reel.amberInk : Reel.soft),
              ),
            ),
          ],
        ),
        if (s.workLine.isNotEmpty)
          Text(
            s.workLine,
            style: const TextStyle(fontSize: 12.5, color: Reel.soft, fontWeight: FontWeight.w600),
          ),
        if (s.people.isNotEmpty) Text(creditLine(s.people), style: const TextStyle(fontSize: 12.5, color: Reel.muted)),
        // the full look (the day's team credited) or one part (only the one who sent it) — the user, 2026-12-16
        Text(
          s.look == kLookPart ? '${s.lookLabel.isNotEmpty ? s.lookLabel : 'One part'} only · her own portfolio' : 'Full look · the day\'s team',
          key: Key('submission_look_${s.id}'),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: s.look == kLookPart ? Reel.amberInk : Reel.soft),
        ),
        // may we post it — the bride's answer
        if (s.consent != null) Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: ConsentChip(consent: s.consent!)),
        Text(
          [if (s.submittedBy.isNotEmpty) 'Sent by ${s.submittedBy}', if (s.submittedAt != null) sentBackDay(s.submittedAt)].join(' · '),
          style: const TextStyle(fontSize: 12, color: Reel.muted),
        ),
        if (s.note.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '“${s.note}”',
              key: Key('submission_note_${s.id}'),
              style: const TextStyle(fontSize: 13, color: Reel.ink, fontStyle: FontStyle.italic),
            ),
          ),
      ],
    );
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
          if (s.returned && s.sentBack != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: SendBackCard(sentBack: s.sentBack!, onWatchAt: (at) => _playAt(at, s.sentBack!.marks)),
            ),
          if (before != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: SendBackCard(
                sentBack: before,
                heading: 'You sent v${s.version - 1} back${before.byName.isEmpty ? '' : ' (${before.byName})'}',
                // the new version at that moment, with the notes pinned on the one before: is it fixed?
                onWatchAt: (at) => _playAt(at, before.marks, label: 'v${s.version} — your notes on v${s.version - 1}'),
              ),
            ),
          if (s.raw.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Raw clips (${s.raw.length})',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Reel.soft),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final r in s.raw)
                  ActionChip(
                    key: Key('submission_raw_${s.id}_${r.n}'),
                    avatar: const Icon(Icons.movie_outlined, size: 16),
                    label: Text('${r.name}${r.size > 0 ? ' · ${sizeText(r.size)}' : ''}', overflow: TextOverflow.ellipsis),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _playRaw(r),
                  ),
              ],
            ),
          ],
          if (s.versions.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Earlier versions',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Reel.soft),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final v in s.versions)
                  ActionChip(
                    key: Key('submission_version_play_${s.id}_${v.n}'),
                    avatar: const Icon(Icons.history_rounded, size: 16),
                    label: Text('v${v.version}${v.at == null ? '' : ' · ${sentBackDay(v.at)}'}'),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _playVersion(v),
                  ),
                // the earlier one beside the one now: both play together, the notes pinned on it mark both
                ActionChip(
                  key: Key('submission_compare_${s.id}'),
                  avatar: const Icon(Icons.compare_rounded, size: 16, color: Reel.green),
                  label: Text('Compare v${s.versions.first.version} · v${s.version}'),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => showCompareVersions(context, s: s),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          if (s.mine)
            Text(
              'Your own work — admin or another Creative Director decides on it.',
              key: Key('submission_mine_${s.id}'),
              style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (s.waiting) ...[
                  FilledButton.icon(
                    key: Key('submission_approve_${s.id}'),
                    onPressed: _busy ? null : _approve,
                    style: FilledButton.styleFrom(backgroundColor: Reel.green, shape: const StadiumBorder()),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Approve'),
                  ),
                  OutlinedButton.icon(
                    key: Key('submission_send_back_${s.id}'),
                    onPressed: _busy ? null : _sendBack,
                    style: OutlinedButton.styleFrom(foregroundColor: Reel.redInk, shape: const StadiumBorder()),
                    icon: const Icon(Icons.lock_outline_rounded, size: 18),
                    label: const Text('Send back…'),
                  ),
                ],
                if (s.returned && s.canPutBack)
                  OutlinedButton.icon(
                    key: Key('submission_put_back_${s.id}'),
                    onPressed: _busy ? null : _putBack,
                    style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
                    icon: const Icon(Icons.undo_rounded, size: 18),
                    label: const Text('Put back in Reels'),
                  ),
                TextButton(key: Key('submission_credits_${s.id}'), onPressed: _busy ? null : _credits, child: const Text('Edit credits')),
                TextButton(
                  key: Key('submission_reject_${s.id}'),
                  onPressed: _busy ? null : _reject,
                  style: TextButton.styleFrom(foregroundColor: crm.destructive),
                  child: const Text('Reject (training)'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Is [post] the viewer's own work (her name is on it)? The Creative Director never decides on her own.
bool isOwnWork(WidgetRef ref, OthersPost post) {
  final me = ref.read(authSessionProvider)?.employeeId ?? '';
  return me.isNotEmpty && (post.artists.any((a) => a.id == me) || post.credits.any((c) => c.id == me));
}

/// Send a video back to its artists ([who]): re-edit it or send a new one, why, and a note she sees on it — and notes pinned to moments of
/// it, while it plays ([play]: Watch and pin). [published] = it is in Reels now (it leaves them). → true when sent.
Future<bool> showSendBackDialog(
  BuildContext context, {
  required String itemId,
  int? version,
  List<({String key, String label})>? reasons,
  String who = '',
  bool published = false,
  PlayItem? play,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => _SendBackDialog(
        itemId: itemId,
        version: version,
        reasons: reasons ?? [for (final (key, label) in kSendBackReasons) (key: key, label: label)],
        who: who,
        published: published,
        play: play,
      ),
    ) ??
    false;

class _SendBackDialog extends ConsumerStatefulWidget {
  const _SendBackDialog({
    required this.itemId,
    required this.version,
    required this.reasons,
    required this.who,
    required this.published,
    this.play,
  });
  final String itemId, who;
  final int? version;
  final List<({String key, String label})> reasons;
  final bool published;
  final PlayItem? play;
  @override
  ConsumerState<_SendBackDialog> createState() => _SendBackDialogState();
}

class _SendBackDialogState extends ConsumerState<_SendBackDialog> {
  String _kind = 'reedit';
  final _reasons = <String>{};
  final _note = TextEditingController();

  /// The notes pinned while it played (Watch and pin).
  final _pins = PinBoard(const []);
  bool _busy = false, _tried = false;

  @override
  void dispose() {
    _note.dispose();
    _pins.dispose();
    super.dispose();
  }

  ReviewDecision get _decision => ReviewDecision.sendBack(
    kind: _kind,
    reasons: [
      for (final r in widget.reasons)
        if (_reasons.contains(r.key)) r.key,
    ],
    note: _note.text,
    marks: _pins.value,
    version: widget.version,
  );

  /// Plays it with 📍 Pin: each note pinned comes back here, to send with it.
  Future<void> _watchAndPin({Duration? at}) async {
    final play = widget.play;
    if (play == null) return;
    await showVideoPlayer(
      context,
      label: 'Pin what to change',
      items: [play.copy(pinBoard: _pins, startAt: at)],
    );
    if (mounted) setState(() {});
  }

  Future<void> _send() async {
    setState(() => _tried = true);
    if (_decision.problem != null) return;
    setState(() => _busy = true);
    try {
      await ref.read(portfolioServiceProvider).reviewItem(widget.itemId, _decision);
      refreshPortfolioScreens(ref);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final problem = _tried ? _decision.problem : null;
    return AlertDialog(
      key: const Key('send_back_dialog'),
      title: Text(widget.who.isEmpty ? 'Send it back' : 'Send it back to ${widget.who}'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (k, label, icon) in const [
                    ('reedit', 'Re-edit this video', Icons.content_cut_rounded),
                    ('resubmit', 'Send a new video', Icons.video_call_rounded),
                  ])
                    ChoiceChip(
                      key: Key('send_back_kind_$k'),
                      avatar: Icon(icon, size: 16),
                      label: Text(label),
                      selected: _kind == k,
                      onSelected: _busy ? null : (_) => setState(() => _kind = k),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              const Text('What is wrong', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final r in widget.reasons)
                    FilterChip(
                      key: Key('send_back_reason_${r.key}'),
                      label: Text(r.label),
                      selected: _reasons.contains(r.key),
                      onSelected: _busy ? null : (on) => setState(() => on ? _reasons.add(r.key) : _reasons.remove(r.key)),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (widget.play != null || _pins.value.isNotEmpty) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _pins.value.isEmpty ? 'Pinned on the video' : 'Pinned on the video (${_pins.value.length})',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                      ),
                    ),
                    if (widget.play != null)
                      TextButton.icon(
                        key: const Key('send_back_watch'),
                        onPressed: _busy ? null : () => _watchAndPin(),
                        icon: const Icon(Icons.push_pin_outlined, size: 18),
                        label: Text(_pins.value.isEmpty ? 'Watch and pin' : 'Pin more'),
                      ),
                  ],
                ),
                if (_pins.value.isEmpty)
                  Text(
                    'Play it and tap 📍 Pin where something should change — she sees each note at its moment.',
                    style: TextStyle(fontSize: 12, color: crm.textSecondary),
                  )
                else
                  for (final (n, m) in _pins.value.indexed)
                    PinRow(
                      key: Key('send_back_pinned_$n'),
                      pin: m,
                      onTap: widget.play == null || _busy ? null : () => _watchAndPin(at: m.time),
                      trailing: IconButton(
                        key: Key('send_back_pinned_remove_$n'),
                        tooltip: 'Take it off',
                        visualDensity: VisualDensity.compact,
                        onPressed: _busy
                            ? null
                            : () => setState(
                                () => _pins.value = [
                                  for (final (i, x) in _pins.value.indexed)
                                    if (i != n) x,
                                ],
                              ),
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
                    ),
                const SizedBox(height: 12),
              ],
              TextField(
                key: const Key('send_back_note'),
                controller: _note,
                enabled: !_busy,
                maxLength: 500,
                minLines: 3,
                maxLines: 5,
                onChanged: (_) {
                  if (_tried) setState(() {});
                },
                decoration: InputDecoration(
                  labelText: _pins.value.isEmpty ? 'What to change (she sees this)' : 'Anything else to change (she sees this)',
                  hintText: 'Cut the first 10 seconds, warmer colour…',
                  border: const OutlineInputBorder(),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lock_outline_rounded, size: 16, color: crm.textSecondary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Only the artist sees it — locked, with this note — till you approve a new version.${widget.published ? ' It leaves Reels now.' : ''}',
                      key: const Key('send_back_info'),
                      style: TextStyle(fontSize: 12, color: crm.textSecondary),
                    ),
                  ),
                ],
              ),
              if (problem != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    problem,
                    key: const Key('send_back_problem'),
                    style: TextStyle(color: crm.destructive, fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(
          key: const Key('send_back_send'),
          onPressed: _busy ? null : _send,
          style: FilledButton.styleFrom(backgroundColor: Reel.red),
          child: Text(_busy ? 'Sending…' : 'Send back'),
        ),
      ],
    );
  }
}
