import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/core/widgets/range_calendar.dart';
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
  const SubmitTarget.work({
    required this.bookingId,
    required this.days,
    this.client = '',
    this.myParts = const [],
    this.existing = const [],
  }) : itemId = '',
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
  }) : days = [day],
       myParts = const [],
       existing = const [];
  final String bookingId, itemId, title, client;

  /// Her part(s) on the work as the booking / her skills say — what "Just my part" starts on (a new video only).
  final List<String> myParts;

  /// Her videos of the work already (a new video only): one of the same kind still waiting / sent back is pointed out.
  final List<MyPost> existing;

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

  /// What the video shows (a new video only): [kLookFull] / [kLookPart] — and, one part, which ([kPartLabels] key). Null = not chosen.
  String? _look, _part;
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
    if (!t.isVersion && _look == null) return 'Choose what the video shows: the full look, or just your part.';
    if (!t.isVersion && _look == kLookPart && _part == null) return 'Choose the part the video shows.';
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
      // a new version goes by the video ([t.itemId]): her credit on it decides, not the booking's team today
      if (!await _up(edited, () => api.startSubmissionVideo(t.bookingId, _day, name: edited.file.name, size: edited.file.size, itemId: t.itemId))) {
        if (mounted) setState(() => _error = 'The edited video did not go. Choose it again (Change) and send.');
        return;
      }
      var allIn = true;
      for (final r in [..._raw]) {
        if (!mounted) return;
        if (!await _up(r, () => api.startRawVideo(t.bookingId, _day, name: r.file.name, size: r.file.size, itemId: t.itemId))) allIn = false;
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
          look: _look ?? kLookFull,
          part: _part ?? '',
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

  /// A video of this day of the same kind (the full look / this part) still waiting for the Creative Director or sent back — null when none.
  MyPost? get _already {
    if (t.isVersion || _look == null) return null;
    for (final p in t.existing) {
      final r = p.review;
      if (r == null || (p.workDay.isNotEmpty && p.workDay != _day)) continue;
      final same = _look == kLookFull ? !r.onePart : r.onePart && _part != null && p.myParts.contains(_part);
      if (same) return p;
    }
    return null;
  }

  /// One of the two kinds of video (the user, 2026-12-16: "the overall look needs the team; a single part — only the hair or saree or
  /// makeup — is an individual portfolio").
  Widget _lookOption(String look, IconData icon, String title, String body) {
    final crm = context.crmColors;
    final on = _look == look;
    return Material(
      color: on ? Reel.greenWash : crm.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: on ? Reel.green : crm.border, width: on ? 1.6 : 1),
      ),
      child: InkWell(
        key: Key('submit_look_$look'),
        borderRadius: BorderRadius.circular(12),
        onTap: _busy || _edited?.sent == true
            ? null
            : () => setState(() {
                _look = look;
                // one part: her own part on the work, when the booking says
                if (look == kLookPart) _part ??= t.myParts.where(kPartLabels.containsKey).firstOrNull;
                _error = null;
              }),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                on ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                size: 20,
                color: on ? Reel.green : crm.textSecondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(icon, size: 17, color: crm.textPrimary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(body, style: TextStyle(fontSize: 12, color: crm.textSecondary)),
                  ],
                ),
              ),
            ],
          ),
        ),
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
            if (!t.isVersion)
              _step(1, 'What does the video show?', 'This decides whose portfolio it goes into.', [
                _lookOption(
                  kLookFull,
                  Icons.groups_rounded,
                  'Full look · team',
                  'Makeup, hair and saree together. Everyone who worked this day gets it in their portfolio, each for her part.',
                ),
                const SizedBox(height: 8),
                _lookOption(
                  kLookPart,
                  Icons.person_rounded,
                  'Just my part',
                  'Only the makeup, the hair or the saree draping. Only you get it — in your own portfolio.',
                ),
                if (_look == kLookPart) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    key: const Key('submit_parts'),
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final MapEntry(key: k, value: label) in kPartLabels.entries)
                        ChoiceChip(
                          key: Key('submit_part_$k'),
                          label: Text(t.myParts.contains(k) ? '$label · yours' : label),
                          selected: _part == k,
                          onSelected: _busy || _edited?.sent == true ? null : (_) => setState(() => _part = k),
                        ),
                    ],
                  ),
                ],
                if (_already case final p?)
                  Container(
                    key: const Key('submit_already'),
                    margin: const EdgeInsets.only(top: 10),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Reel.amberWash,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Reel.amber.withValues(alpha: 0.5)),
                    ),
                    child: Text(
                      '${p.review!.onePart ? 'Your ${kPartLabels[_part] ?? 'part'}' : 'A full look'} video of this day '
                      '${p.review!.waiting ? 'is already waiting for the Creative Director' : 'was sent back'}'
                      '${p.title.isNotEmpty ? ' ("${p.title}")' : ''}'
                      '${p.review!.submittedByName.isNotEmpty && !p.review!.byMe ? ', sent by ${p.review!.submittedByName}' : ''}. '
                      'To change that one, open it on My Works and send a newer version. Send this only if it is a different video.',
                      style: const TextStyle(fontSize: 12, height: 1.3),
                    ),
                  ),
              ]),
            _step(
              t.isVersion ? 1 : 2,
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
              t.isVersion ? 2 : 3,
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
              t.isVersion ? 3 : 4,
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
                      // waiting: at 90%, not played till the Creative Director approves it (sent back: she watches it to re-edit)
                      child: FeedTile(picture: p.picture, video: true, locked: back, pending: !back, onTap: back ? _watch : null),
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
                        // whose portfolio it goes into (the user, 2026-12-16)
                        Text(
                          r.onePart
                              ? '${r.label.isNotEmpty ? r.label : 'One part'} · only your portfolio'
                              : 'Full look · everyone who worked the day',
                          key: const Key('my_submission_look'),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                        ),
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
                    'It plays once the Creative Director approves it — then it goes into Reels too. Till then only '
                    '${r.onePart ? 'you' : 'your team on this work'} and the Creative Director know it is here.',
                    style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
                  ),
                ),
              if (r.note.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    '${r.byMe || r.submittedByName.isEmpty ? 'Your note' : 'Note from ${r.submittedByName}'}: ${r.note}',
                    style: TextStyle(fontSize: 12.5, color: crm.textPrimary),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        // only the one who sent it takes it back (a team-mate's full look: she sees it, it is not hers to take back)
        if (!back && r.version == 1 && r.byMe)
          TextButton(
            key: const Key('my_submission_withdraw'),
            onPressed: _busy ? null : _withdraw,
            style: TextButton.styleFrom(foregroundColor: crm.destructive),
            child: const Text('Take it back'),
          ),
        if (back) TextButton(key: const Key('my_submission_watch'), onPressed: _watch, child: const Text('Watch it')),
        // while it waits, only the one who sent it sends a newer one (her team-mates cannot watch it yet — backend mayUploadVersion)
        if (back || r.byMe)
          FilledButton(
            key: const Key('my_submission_new_version'),
            onPressed: _busy || p.bookingId.isEmpty ? null : _newVersion,
            child: Text(back ? 'Upload new version' : 'Send a newer one'),
          )
        else
          TextButton(key: const Key('my_submission_close'), onPressed: () => Navigator.pop(context), child: const Text('Close')),
      ],
    );
  }
}

// ── which work ───────────────────────────────────────────────────────────────

/// The dates the work picker shows: the last [kPickDays] days (to begin with), this month, last month, every work, or her own.
enum WorkPickSpan {
  recent('Last 60 days'),
  thisMonth('This month'),
  lastMonth('Last month'),
  all('All dates'),
  custom('Custom dates');

  const WorkPickSpan(this.label);
  final String label;
}

/// How far back the picker looks to begin with.
const kPickDays = 60;

String _key(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// [span]'s first and last day ('yyyy-MM-dd', both inclusive; '' = no end) on [today] — [custom] for [WorkPickSpan.custom].
({String from, String to}) workPickBounds(WorkPickSpan span, DateTime today, {DateTimeRange? custom}) => switch (span) {
  WorkPickSpan.recent => (from: _key(today.subtract(const Duration(days: kPickDays))), to: _key(today)),
  WorkPickSpan.thisMonth => (from: _key(DateTime(today.year, today.month)), to: _key(today)),
  WorkPickSpan.lastMonth => (from: _key(DateTime(today.year, today.month - 1)), to: _key(DateTime(today.year, today.month, 0))),
  WorkPickSpan.all => (from: '', to: _key(today)),
  WorkPickSpan.custom => custom == null ? (from: '', to: _key(today)) : (from: _key(custom.start), to: _key(custom.end)),
};

/// Her works a video can be sent for: a day of hers that has come ([today]) inside [from]..[to] ('' = open), and every word of
/// [query] in the bride, the look, the place, the team or the day ("14 dec").
List<PortfolioWork> pickableWorks(List<PortfolioWork> works, {required String today, String from = '', String to = '', String query = ''}) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  bool inDates(String day) =>
      day.compareTo(today) <= 0 && (from.isEmpty || day.compareTo(from) >= 0) && (to.isEmpty || day.compareTo(to) <= 0);
  return [
    for (final w in works)
      if (w.days.any((d) => inDates(d.day)))
        if (words.isEmpty || _matches(w, words)) w,
  ];
}

bool _matches(PortfolioWork w, List<String> words) {
  final text = [
    w.client,
    ...w.services,
    w.place,
    for (final t in w.team) t.name,
    for (final d in w.days) dayLabel(d.day),
  ].join(' ').toLowerCase();
  return words.every(text.contains);
}

/// Her works — pick one, then send its video ("Add raw + edited" on her portfolio). Searchable, the last [kPickDays] days to begin
/// with, any dates on a tap (the user, 2026-12-16: "in this popup needed filter with custom range and search option").
Future<void> pickWorkAndSubmit(BuildContext context, PortfolioMe me) async {
  final today = DateTime.tryParse(me.today) ?? DateTime.now();
  final picked = await showModalBottomSheet<PortfolioWork>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (c) => SizedBox(
      height: MediaQuery.sizeOf(c).height * 0.85,
      child: WorkPicker(works: me.works, today: DateTime(today.year, today.month, today.day)),
    ),
  );
  if (picked == null || !context.mounted) return;
  final now = _key(today);
  await showSubmitWorkSheet(
    context,
    SubmitTarget.work(
      bookingId: picked.bookingId,
      client: picked.client,
      myParts: picked.myParts,
      existing: picked.posts,
      days: [
        for (final d in picked.days)
          if (d.day.compareTo(now) <= 0) d.day,
      ],
    ),
  );
}

/// The list [pickWorkAndSubmit] shows: a search, the dates, and her works in them — a tap closes it with that work.
class WorkPicker extends StatefulWidget {
  const WorkPicker({super.key, required this.works, required this.today});
  final List<PortfolioWork> works;
  final DateTime today;
  @override
  State<WorkPicker> createState() => _WorkPickerState();
}

class _WorkPickerState extends State<WorkPicker> {
  final _search = TextEditingController();
  var _span = WorkPickSpan.recent;
  DateTimeRange? _custom;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String get _today => _key(widget.today);

  List<PortfolioWork> _in(WorkPickSpan span) {
    final b = workPickBounds(span, widget.today, custom: _custom);
    return pickableWorks(widget.works, today: _today, from: b.from, to: b.to, query: _search.text);
  }

  Future<void> _pickDates() async {
    final r = await showRangeCalendar(
      context,
      title: 'Works between',
      initial:
          _custom ??
          DateTimeRange(
            start: widget.today.subtract(const Duration(days: kPickDays)),
            end: widget.today,
          ),
      lastDate: widget.today,
      now: widget.today,
    );
    if (r == null || !mounted) return;
    setState(() {
      _custom = r;
      _span = WorkPickSpan.custom;
    });
  }

  String get _datesLabel {
    if (_span != WorkPickSpan.custom || _custom == null) return _span.label.toLowerCase();
    final f = DateFormat(_custom!.start.year == _custom!.end.year ? 'd MMM' : 'd MMM y');
    return _custom!.start == _custom!.end
        ? DateFormat('d MMM y').format(_custom!.start)
        : '${f.format(_custom!.start)} – ${DateFormat('d MMM y').format(_custom!.end)}';
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final works = _in(_span);
    final query = _search.text.trim();
    // nothing in these dates: are there some in the others?
    final elsewhere = works.isEmpty && _span != WorkPickSpan.all ? _in(WorkPickSpan.all).length : 0;
    return Padding(
      // the keyboard takes the bottom of the sheet: the list gets shorter, the search stays in sight
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Which work is the video of?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('submit_pick_search'),
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Search bride, look, place or date',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            key: const Key('submit_pick_search_clear'),
                            tooltip: 'Clear',
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: _search.clear,
                          ),
                  ),
                ),
              ],
            ),
          ),
          // every date choice in sight: they wrap onto a second line rather than run off the side
          Padding(
            key: const Key('submit_pick_spans'),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in WorkPickSpan.values)
                  Semantics(
                    selected: _span == s,
                    child: ReelPill(
                      key: Key('submit_pick_span_${s.name}'),
                      icon: s == WorkPickSpan.custom ? Icons.date_range_rounded : null,
                      label: s == WorkPickSpan.custom && _custom != null ? _datesLabel : s.label,
                      selected: _span == s,
                      onTap: s == WorkPickSpan.custom ? _pickDates : () => setState(() => _span = s),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
            child: Text(
              '${works.length} work${works.length == 1 ? '' : 's'} · $_datesLabel${query.isEmpty ? '' : ' · “$query”'}',
              key: const Key('submit_pick_count'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: crm.textSecondary),
            ),
          ),
          Expanded(
            child: works.isEmpty
                ? ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                    children: [
                      Text(
                        query.isEmpty ? 'No work in these dates.' : 'No work matches “$query” in these dates.',
                        key: const Key('submit_pick_empty'),
                        style: TextStyle(color: crm.textSecondary),
                      ),
                      if (elsewhere > 0)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            key: const Key('submit_pick_all_dates'),
                            onPressed: () => setState(() => _span = WorkPickSpan.all),
                            child: Text('Look in all dates ($elsewhere)'),
                          ),
                        ),
                    ],
                  )
                : ListView.builder(
                    key: const Key('submit_pick_work'),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    itemCount: works.length,
                    itemBuilder: (c, i) {
                      final w = works[i];
                      return ListTile(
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
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.pop(context, w),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
