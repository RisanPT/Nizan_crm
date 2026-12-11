import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/feed_tile.dart';
import 'package:nizan_crm/features/portfolio/presentation/locked_reel.dart';
import 'package:nizan_crm/features/portfolio/presentation/reel_style.dart';
import 'package:nizan_crm/features/portfolio/presentation/video_player_view.dart';
import 'package:nizan_crm/features/portfolio/presentation/work_detail_sheet.dart' show dayLabel;
import 'package:nizan_crm/features/portfolio/services/media_upload.dart';
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';

// An ARTIST sends her finished video of a work to the Creative Director (the user, 2026-12-10: "the artist can upload the raw and edited
// video to submit the creative director"): the EDITED video and the RAW clips it was made from, straight into the work day's Dropbox
// folder, in pieces. It stays out of Reels till the CD approves it; a video sent back to her takes a NEW VERSION the same way (raw clips
// optional then). The rules are the server's (backend utils/portfolioSubmission.js).

/// The raw clips one send takes (the server's MAX_RAW_CLIPS).
const kMaxRawClips = 20;

/// Names the edited video is usually given.
const kEditedNames = ['Reel', 'Full film', 'Highlights', 'Teaser'];

/// What a submit sheet sends: a NEW video of one of her works ([bookingId], on one of [days]) — or a NEW VERSION of one she sent
/// ([itemId]).
class SubmitTarget {
  const SubmitTarget.work({required this.bookingId, required this.days, this.client = ''})
    : itemId = '',
      version = 0,
      title = '',
      sentBack = null;
  SubmitTarget.newVersion({
    required this.itemId,
    required this.bookingId,
    String day = '',
    this.version = 1,
    this.title = '',
    this.sentBack,
    this.client = '',
  }) : days = [day];
  final String bookingId, itemId, title, client;

  /// Her days on the work, the newest first (a new version: its own day — '' = her last day on it).
  final List<String> days;

  /// The version she is replacing (a new version only).
  final int version;
  final SendBack? sentBack;
  bool get isVersion => itemId.isNotEmpty;
}

/// Opens the sheet → true when it was sent.
Future<bool> showSubmitWorkSheet(BuildContext context, SubmitTarget target) async {
  final body = SubmitWorkSheet(target: target);
  final r = MediaQuery.sizeOf(context).width >= 760
      ? await showDialog<bool>(
          context: context,
          builder: (_) => Dialog(
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560, maxHeight: 780), child: body),
          ),
        )
      : await showModalBottomSheet<bool>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          showDragHandle: true,
          enableDrag: false,
          builder: (c) => SizedBox(height: MediaQuery.sizeOf(c).height * 0.92, child: body),
        );
  return r ?? false;
}

/// A file she picked, and once it went: its upload (the server's id for it).
class _Pick {
  _Pick(this.file);
  final PickedMedia file;
  UploadRow? row;
  String uploadId = '';
  bool get sent => uploadId.isNotEmpty;
}

class SubmitWorkSheet extends ConsumerStatefulWidget {
  const SubmitWorkSheet({super.key, required this.target});
  final SubmitTarget target;
  @override
  ConsumerState<SubmitWorkSheet> createState() => _SubmitWorkSheetState();
}

class _SubmitWorkSheetState extends ConsumerState<SubmitWorkSheet> {
  SubmitTarget get t => widget.target;
  late String _day = t.days.isEmpty ? '' : t.days.first;
  late final _title = TextEditingController(text: t.title);
  final _note = TextEditingController();
  _Pick? _edited;
  final _raw = <_Pick>[];
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  /// Why it cannot be sent yet (the server says the same) — null when it can.
  String? get _problem {
    if (_edited == null) return 'Choose the edited video.';
    if (!t.isVersion && _raw.isEmpty) return 'Add at least one raw clip with the edited video.';
    if (_raw.length > kMaxRawClips) return 'Up to $kMaxRawClips raw clips at a time.';
    return null;
  }

  Future<void> _pickEdited() async {
    final picked = await ref.read(portfolioMediaPickerProvider)(videosOnly: true);
    if (picked.isEmpty || !mounted) return;
    setState(() {
      _edited = _Pick(picked.first);
      _error = null;
    });
    if (picked.length > 1) {
      showSuccessSnackBar(context, 'One edited video at a time — "${picked.first.name}" is taken. Add the others as raw clips.');
    }
  }

  Future<void> _pickRaw() async {
    final picked = await ref.read(portfolioMediaPickerProvider)(videosOnly: true);
    if (picked.isEmpty || !mounted) return;
    final have = {for (final r in _raw) '${r.file.name}|${r.file.size}'};
    final fresh = [
      for (final f in picked)
        if (have.add('${f.name}|${f.size}')) _Pick(f),
    ];
    final room = kMaxRawClips - _raw.length;
    setState(() {
      _raw.addAll(fresh.take(room < 0 ? 0 : room));
      _error = null;
    });
    if (fresh.length > room) showSuccessSnackBar(context, 'Up to $kMaxRawClips raw clips at a time — the first $room were added.');
  }

  /// Sends [p] (unless it went already) → it went.
  Future<bool> _up(_Pick p, Future<UploadTicket> Function() start) async {
    if (p.sent) return true;
    final row = p.row = UploadRow(p.file.name, p.file.size);
    if (mounted) setState(() {});
    try {
      final res = await sendInPieces(
        ref.read(portfolioServiceProvider),
        file: p.file,
        start: start,
        onProgress: (d) {
          if (mounted) setState(() => row.done = d);
        },
        cancelled: () => row.cancelled,
      );
      p.uploadId = res['uploadId']?.toString() ?? '';
      if (mounted) setState(() => row.finished = true);
      return p.sent;
    } on UploadCancelled {
      if (mounted) setState(() {});
      return false;
    } catch (e) {
      if (mounted) setState(() => row.error = uploadErrorText(e));
      return false;
    }
  }

  /// The edited video first, then each raw clip (a file that went is not sent again), then the video itself to the Creative Director.
  Future<void> _send() async {
    final problem = _problem;
    if (problem != null) return setState(() => _error = problem);
    final api = ref.read(portfolioServiceProvider);
    final edited = _edited!;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!await _up(edited, () => api.startSubmissionVideo(t.bookingId, _day, name: edited.file.name, size: edited.file.size))) {
        if (mounted) setState(() => _error = 'The edited video did not go. Choose it again (Change) and send.');
        return;
      }
      var allIn = true;
      for (final r in [..._raw]) {
        if (!mounted) return;
        if (!await _up(r, () => api.startRawVideo(t.bookingId, _day, name: r.file.name, size: r.file.size))) allIn = false;
      }
      if (!allIn) {
        if (mounted) setState(() => _error = 'Some raw clips did not go. Take them out (✕) or add them again, then send.');
        return;
      }
      final rawIds = [for (final r in _raw) r.uploadId];
      if (t.isVersion) {
        await api.uploadVersion(t.itemId, editedUploadId: edited.uploadId, rawUploadIds: rawIds, title: _title.text, note: _note.text);
      } else {
        await api.submitWork(
          t.bookingId,
          day: _day,
          editedUploadId: edited.uploadId,
          rawUploadIds: rawIds,
          title: _title.text,
          note: _note.text,
        );
      }
      refreshPortfolioScreens(ref);
      if (!mounted) return;
      showSuccessSnackBar(
        context,
        t.isVersion
            ? 'New version sent — the Creative Director looks at it next.'
            : 'Sent to the Creative Director. It goes into Reels once approved.',
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _step(int n, String title, String hint, List<Widget> children) {
    final crm = context.crmColors;
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: Reel.ink, shape: BoxShape.circle),
                child: Text(
                  '$n',
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(30, 2, 0, 8),
            child: Text(hint, style: TextStyle(fontSize: 12, color: crm.textSecondary)),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 30),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
        ],
      ),
    );
  }

  /// A picked file: its name and size, and ✕ (until it went).
  Widget _fileRow(Key key, _Pick p, {VoidCallback? onRemove, Widget? trailing}) {
    final crm = context.crmColors;
    return Container(
      key: key,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
      decoration: BoxDecoration(
        color: crm.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: crm.border),
      ),
      child: Row(
        children: [
          Icon(p.sent ? Icons.check_circle_rounded : Icons.movie_outlined, size: 18, color: p.sent ? crm.success : crm.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${p.file.name} · ${sizeText(p.file.size)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
          ?trailing,
          if (onRemove != null)
            IconButton(
              tooltip: 'Take it out',
              visualDensity: VisualDensity.compact,
              onPressed: onRemove,
              icon: const Icon(Icons.close_rounded, size: 18),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final rows = [
      for (final p in [?_edited, ..._raw]) ?p.row,
    ];
    final problem = _problem;
    return PopScope(
      canPop: !_busy,
      // a form: every field built (a lazy list would drop what she typed once it scrolls off)
      child: SingleChildScrollView(
        key: const Key('submit_sheet'),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.isVersion ? 'Upload new version' : 'Submit to Creative Director',
                        key: const Key('submit_heading'),
                        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        [
                          if (t.client.isNotEmpty) t.client,
                          if (t.isVersion)
                            [if (t.title.isNotEmpty) t.title, 'now version ${t.version + 1}'].join(' · ')
                          else if (_day.isNotEmpty)
                            dayLabel(_day),
                        ].join(' · '),
                        style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: _busy ? null : () => Navigator.pop(context, false),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            if (t.isVersion && t.sentBack != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: SendBackCard(sentBack: t.sentBack!, heading: 'What to change'),
              ),
            if (!t.isVersion && t.days.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final d in t.days)
                      ChoiceChip(
                        key: Key('submit_day_$d'),
                        label: Text(dayLabel(d)),
                        selected: d == _day,
                        onSelected: _busy || _edited?.sent == true ? null : (_) => setState(() => _day = d),
                      ),
                  ],
                ),
              ),
            _step(
              1,
              'Edited video',
              'The finished video you made of this work. It goes to the Creative Director first — not into Reels yet.',
              [
                if (_edited == null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      key: const Key('submit_pick_edited'),
                      onPressed: _busy ? null : _pickEdited,
                      icon: const Icon(Icons.video_file_outlined, size: 18),
                      label: const Text('Choose the edited video'),
                    ),
                  )
                else
                  _fileRow(
                    const Key('submit_edited'),
                    _edited!,
                    trailing: TextButton(
                      key: const Key('submit_change_edited'),
                      onPressed: _busy ? null : _pickEdited,
                      child: const Text('Change'),
                    ),
                  ),
                const SizedBox(height: 6),
                TextField(
                  key: const Key('submit_title'),
                  controller: _title,
                  enabled: !_busy,
                  maxLength: 120,
                  decoration: const InputDecoration(labelText: 'Name it', hintText: 'Reel, Full film…', isDense: true, counterText: ''),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final n in kEditedNames)
                      ActionChip(
                        key: Key('submit_name_$n'),
                        label: Text(n),
                        visualDensity: VisualDensity.compact,
                        onPressed: _busy ? null : () => setState(() => _title.text = n),
                      ),
                  ],
                ),
              ],
            ),
            _step(
              2,
              t.isVersion ? 'Raw clips (optional)' : 'Raw clips',
              t.isVersion
                  ? 'Only if you used new clips — the ones you sent before stay with it.'
                  : 'The camera clips you made it from, so the Creative Director can check or re-cut it.',
              [
                for (final (i, r) in _raw.indexed)
                  _fileRow(Key('submit_raw_$i'), r, onRemove: _busy || r.sent ? null : () => setState(() => _raw.removeAt(i))),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    key: const Key('submit_add_raw'),
                    onPressed: _busy || _raw.length >= kMaxRawClips ? null : _pickRaw,
                    icon: const Icon(Icons.video_call_outlined, size: 18),
                    label: Text(_raw.isEmpty ? 'Add raw clips' : 'Add more (${_raw.length}/$kMaxRawClips)'),
                  ),
                ),
              ],
            ),
            _step(
              3,
              t.isVersion ? 'What you changed' : 'Note (optional)',
              t.isVersion ? 'Tell the Creative Director what is different now.' : 'Anything the Creative Director should know.',
              [
                TextField(
                  key: const Key('submit_note'),
                  controller: _note,
                  enabled: !_busy,
                  maxLength: 500,
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: t.isVersion ? 'Fixed the colour, cut the intro…' : 'Optional',
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
            if (rows.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: UploadList(key: const Key('submit_uploads'), rows: rows, onCancel: (row) => setState(() => row.cancelled = true)),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _error!,
                  key: const Key('submit_error'),
                  style: TextStyle(color: crm.destructive, fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('submit_send'),
              onPressed: _busy ? null : _send,
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14), shape: const StadiumBorder()),
              icon: _busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.send_rounded, size: 18),
              label: Text(
                _busy
                    ? 'Sending…'
                    : t.isVersion
                    ? 'Send new version'
                    : 'Send to Creative Director',
              ),
            ),
            if (problem != null && _error == null && !_busy)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  problem,
                  key: const Key('submit_hint'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: crm.textSecondary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── her own video, waiting or sent back ──────────────────────────────────────

/// One video she sent (waiting for the Creative Director, or SENT BACK to her): where it stands, why it came back, and what she can do —
/// upload a new version, watch it, or take it back (still waiting, first version). [client] = the work's bride.
Future<void> showMySubmission(BuildContext context, {required MyPost post, String client = ''}) => showDialog<void>(
  context: context,
  builder: (c) => _MySubmission(post: post, client: client, outer: context),
);

class _MySubmission extends ConsumerStatefulWidget {
  const _MySubmission({required this.post, required this.client, required this.outer});
  final MyPost post;
  final String client;

  /// The screen it was opened from (a new version opens there once this closes).
  final BuildContext outer;
  @override
  ConsumerState<_MySubmission> createState() => _MySubmissionState();
}

class _MySubmissionState extends ConsumerState<_MySubmission> {
  bool _busy = false;
  MyPost get p => widget.post;

  void _newVersion() {
    final r = p.review!;
    Navigator.pop(context);
    showSubmitWorkSheet(
      widget.outer,
      SubmitTarget.newVersion(
        itemId: p.id,
        bookingId: p.bookingId,
        day: p.workDay,
        version: r.version,
        title: r.title,
        sentBack: r.sentBack,
        client: widget.client,
      ),
    );
  }

  /// Plays it — from [at] (a pinned note's moment), with the notes pinned on it.
  void _watch({Duration? at}) => showVideoPlayer(
    context,
    label: p.sentBack ? 'Sent back — only you see it' : 'Waiting for the Creative Director',
    items: [
      PlayItem(
        id: p.id,
        title: p.title.isNotEmpty ? p.title : 'Video',
        byline: widget.client,
        picture: p.picture,
        pins: p.review?.sentBack?.marks ?? const [],
        startAt: at,
      ),
    ],
  );

  Future<void> _withdraw() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Take it back?'),
        content: const Text('The Creative Director will not see it. The files stay in the work\'s Dropbox folder.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep it')),
          FilledButton(
            key: const Key('my_submission_withdraw_yes'),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Take it back'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(portfolioServiceProvider).withdrawSubmission(p.id);
      refreshPortfolioScreens(ref);
      if (!mounted) return;
      showSuccessSnackBar(context, 'Taken back');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final r = p.review!;
    final back = r.returned;
    return AlertDialog(
      key: const Key('my_submission'),
      contentPadding: const EdgeInsets.fromLTRB(18, 18, 18, 4),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 96,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: FeedTile(picture: p.picture, video: true, locked: back, onTap: _watch),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          key: const Key('my_submission_state'),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: back ? Reel.redWash : Reel.amberWash, borderRadius: BorderRadius.circular(20)),
                          child: Text(
                            back ? 'Sent back to you' : 'Waiting for the Creative Director',
                            style: TextStyle(color: back ? Reel.redInk : Reel.amberInk, fontSize: 11.5, fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          [if (r.title.isNotEmpty) r.title else 'Video', 'version ${r.version}'].join(' · '),
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                        ),
                        if (widget.client.isNotEmpty) Text(widget.client, style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
                        Text(
                          [
                            if (r.submittedAt != null)
                              'Sent ${sentBackDay(r.submittedAt)}${r.submittedByName.isNotEmpty ? ' by ${r.submittedByName}' : ''}',
                            if (r.rawClips > 0) '${r.rawClips} raw clip${r.rawClips == 1 ? '' : 's'}',
                          ].join(' · '),
                          style: TextStyle(fontSize: 12, color: crm.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (back && r.sentBack != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: SendBackCard(
                    sentBack: r.sentBack!,
                    onWatchAt: (at) => _watch(at: at),
                  ),
                ),
              if (!back)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    'Only you and the Creative Director see it till it is approved — then it goes into Reels.',
                    style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
                  ),
                ),
              if (r.note.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text('Your note: ${r.note}', style: TextStyle(fontSize: 12.5, color: crm.textPrimary)),
                ),
            ],
          ),
        ),
      ),
      actions: [
        if (!back && r.version == 1)
          TextButton(
            key: const Key('my_submission_withdraw'),
            onPressed: _busy ? null : _withdraw,
            style: TextButton.styleFrom(foregroundColor: crm.destructive),
            child: const Text('Take it back'),
          ),
        TextButton(key: const Key('my_submission_watch'), onPressed: _watch, child: const Text('Watch it')),
        FilledButton(
          key: const Key('my_submission_new_version'),
          onPressed: _busy || p.bookingId.isEmpty ? null : _newVersion,
          child: Text(back ? 'Upload new version' : 'Send a newer one'),
        ),
      ],
    );
  }
}

// ── which work ───────────────────────────────────────────────────────────────

/// Her works of the last [days] days whose day has come — pick one, then send its video ("+ Submit" on her portfolio).
Future<void> pickWorkAndSubmit(BuildContext context, PortfolioMe me, {int days = 60}) async {
  final today = DateTime.tryParse(me.today) ?? DateTime.now();
  final from = today.subtract(Duration(days: days));
  String key(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  final since = key(from), now = key(today);
  final works = [
    for (final w in me.works)
      if (w.lastDay.compareTo(since) >= 0 && w.days.any((d) => d.day.compareTo(now) <= 0)) w,
  ];
  final picked = await showModalBottomSheet<PortfolioWork>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (c) {
      final crm = c.crmColors;
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * 0.8),
        child: ListView(
          key: const Key('submit_pick_work'),
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          children: [
            const Text('Which work is the video of?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            Text('Your works of the last $days days.', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
            const SizedBox(height: 8),
            if (works.isEmpty) Text('No work in the last $days days.', style: TextStyle(color: crm.textSecondary)),
            for (final w in works)
              ListTile(
                key: Key('submit_work_${w.bookingId}'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_note_outlined),
                title: Text(
                  [if (w.client.isNotEmpty) w.client, w.services.isEmpty ? 'Work' : w.services.first].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  [
                    if (w.place.isNotEmpty) w.place,
                    w.days.length == 1 ? dayLabel(w.firstDay) : '${dayLabel(w.firstDay)} – ${dayLabel(w.lastDay)}',
                  ].join(' · '),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.pop(c, w),
              ),
          ],
        ),
      );
    },
  );
  if (picked == null || !context.mounted) return;
  await showSubmitWorkSheet(
    context,
    SubmitTarget.work(
      bookingId: picked.bookingId,
      client: picked.client,
      days: [
        for (final d in picked.days)
          if (d.day.compareTo(now) <= 0) d.day,
      ],
    ),
  );
}
