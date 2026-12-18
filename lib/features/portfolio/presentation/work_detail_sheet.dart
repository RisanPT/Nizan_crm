import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/marketing/presentation/footage/work_footage_card.dart';
import 'package:nizan_crm/features/marketing/services/footage_service.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/protected_photo.dart';
import 'package:nizan_crm/features/portfolio/presentation/artist_gallery_screen.dart' show showGalleryWork;
import 'package:nizan_crm/features/portfolio/presentation/feed_tile.dart';
import 'package:nizan_crm/features/portfolio/presentation/item_rejection_widgets.dart';
import 'package:nizan_crm/features/portfolio/presentation/reel_style.dart';
import 'package:nizan_crm/features/portfolio/presentation/rejection_widgets.dart';
import 'package:nizan_crm/features/portfolio/presentation/review_form_sheet.dart';
import 'package:nizan_crm/features/portfolio/presentation/submit_work_sheet.dart';
import 'package:nizan_crm/features/portfolio/presentation/video_player_view.dart';
import 'package:nizan_crm/features/portfolio/services/media_upload.dart';
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';

/// How a link is opened (a test puts its own here).
final portfolioLinkOpenerProvider = Provider<Future<bool> Function(Uri)>((ref) => (uri) => launchUrl(uri, mode: LaunchMode.externalApplication));

/// How photos are picked from the phone (a test puts its own here). → name + bytes of each, [] when none.
final portfolioPhotoPickerProvider = Provider<Future<List<({String name, Uint8List bytes})>> Function()>((ref) => () async {
      final picked = await ImagePicker().pickMultiImage(imageQuality: 92, limit: 10);
      return [for (final x in picked) (name: x.name, bytes: await x.readAsBytes())];
    });

/// "Sat 22 Nov" for a day key.
String dayLabel(String day) {
  final d = DateTime.tryParse(day);
  return d == null ? day : DateFormat('EEE d MMM').format(d);
}

/// One of her works: the finished posts (Instagram), the raw files (Dropbox: her photos straight from the phone, the videos through the
/// work's upload page) and the reviews (the client's and the Artist Head's).
Future<void> showWorkDetail(BuildContext context, PortfolioWork work) {
  final body = WorkDetail(work: work);
  if (MediaQuery.sizeOf(context).width >= 760) {
    return showDialog<void>(context: context, builder: (_) => Dialog(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720, maxHeight: 820), child: body)));
  }
  return showModalBottomSheet<void>(context: context, isScrollControlled: true, useSafeArea: true, showDragHandle: true, builder: (_) => SizedBox(height: MediaQuery.sizeOf(context).height * 0.9, child: body));
}

class WorkDetail extends ConsumerStatefulWidget {
  const WorkDetail({super.key, required this.work});
  final PortfolioWork work;
  @override
  ConsumerState<WorkDetail> createState() => _WorkDetailState();
}

class _WorkDetailState extends ConsumerState<WorkDetail> {
  late String _day = widget.work.lastDay;
  bool _uploading = false;

  /// Her raw videos on their way (in pieces, straight into the work day's Dropbox folder).
  final List<UploadRow> _videos = [];
  bool _sendingVideos = false;

  /// The work as the server has it now, after she sent or added something here (null = as it was opened).
  PortfolioWork? _fresh;
  PortfolioWork get w => _fresh ?? widget.work;

  /// After she sent / added something from this sheet: the work again, so it shows straight away (a "Waiting for CD" tile, her new
  /// photos…) — otherwise the sheet still showed the work as it was opened, and she could send the same video twice.
  Future<void> _reload() async {
    try {
      final fresh = await ref.read(portfolioServiceProvider).work(w.bookingId);
      if (mounted) setState(() => _fresh = fresh);
    } catch (_) {
      // it keeps what it showed; the screens behind it refresh on their own (refreshPortfolioScreens)
    }
  }

  Future<void> _addVideos() async {
    final picked = await ref.read(portfolioMediaPickerProvider)(videosOnly: true);
    if (picked.isEmpty || !mounted) return;
    final api = ref.read(portfolioServiceProvider);
    final day = _day;
    final rows = [for (final f in picked) UploadRow(f.name, f.size)];
    setState(() {
      _videos
        ..clear()
        ..addAll(rows);
      _sendingVideos = true;
    });
    var sent = 0;
    for (final (i, f) in picked.indexed) {
      final row = rows[i];
      if (row.cancelled) continue;
      try {
        await sendInPieces(
          api,
          file: f,
          start: () => api.startRawVideo(w.bookingId, day, name: f.name, size: f.size),
          onProgress: (d) {
            if (mounted) setState(() => row.done = d);
          },
          cancelled: () => row.cancelled,
        );
        sent++;
        if (mounted) setState(() => row.finished = true);
      } on UploadCancelled {
        if (mounted) setState(() {});
      } catch (e) {
        if (mounted) setState(() => row.error = uploadErrorText(e));
      }
    }
    if (!mounted) return;
    setState(() => _sendingVideos = false);
    if (sent > 0) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$sent video${sent == 1 ? '' : 's'} added to the work\'s Dropbox.')));
      refreshPortfolioScreens(ref);
      refreshFootage(ref);
      _reload();
    }
  }

  Future<void> _addPhotos() async {
    final picked = await ref.read(portfolioPhotoPickerProvider)();
    if (picked.isEmpty || !mounted) return;
    setState(() => _uploading = true);
    try {
      final n = await ref.read(portfolioServiceProvider).uploadPhotos(w.bookingId, _day, picked);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$n photo${n == 1 ? '' : 's'} added to the work\'s Dropbox.')));
      refreshPortfolioScreens(ref);
      refreshFootage(ref);
      _reload();
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _open(String url) async {
    final u = Uri.tryParse(url);
    if (u == null) return;
    if (!await ref.read(portfolioLinkOpenerProvider)(u) && mounted) showErrorSnackBar(context, 'Could not open the link.');
  }

  Widget _section(String title, IconData icon, List<Widget> children, {Widget? action}) {
    final crm = context.crmColors;
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, size: 18, color: crm.primary),
          const SizedBox(width: 6),
          Expanded(child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800))),
          ?action,
        ]),
        const SizedBox(height: 8),
        ...children,
      ]),
    );
  }

  /// The work's finished posts in the gallery ([rejected] false), or the ones kept out as Rejected — for training ([rejected] true).
  Widget _postGrid({bool rejected = false}) {
    final crm = context.crmColors;
    // (a video waiting for the Creative Director or sent back to her is not finished work: it has its own section)
    final posts = [for (final p in w.posts) if (p.rejected == rejected && p.review == null) p];
    if (posts.isEmpty) {
      return Text('No finished work yet. Once Marketing posts it on Instagram or adds its photos and videos from Dropbox, it shows here by itself.', key: const Key('work_no_posts'), style: TextStyle(fontSize: 12.5, color: crm.textSecondary));
    }
    // its Dropbox videos play one after another in the player (‹ ›)
    final videos = [for (final p in posts) if (p.isDropbox && p.isVideo) p];
    final who = w.team.map((t) => t.name).where((n) => n.isNotEmpty).join(', ');
    void play(MyPost p) => showVideoPlayer(
          context,
          label: w.client.isNotEmpty ? w.client : 'The work',
          index: videos.indexOf(p),
          items: [
            for (final v in videos)
              PlayItem(
                id: v.id,
                title: v.title.isNotEmpty ? v.title : 'Video',
                byline: w.client,
                who: who,
                tag: w.services.isEmpty ? '' : w.services.first,
                place: w.place,
                day: dayLabel(v.publishedDay),
                picture: v.picture,
                onOpenOutside: v.permalink.isEmpty ? null : () => _open(v.permalink),
              ),
          ],
        );
    return Wrap(spacing: 6, runSpacing: 6, children: [
      for (final p in posts)
        SizedBox(
          width: 130,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: FeedTile(
                key: Key('work_post_${p.id}'),
                picture: p.picture,
                video: p.isVideo,
                views: p.isDropbox ? 0 : p.views, // Dropbox has no figures
                // a Dropbox video / photo by its name; an Instagram post by what it is
                caption: p.isDropbox ? (p.title.isNotEmpty ? p.title : p.isVideo ? 'Video' : 'Photo') : (p.contentType.isEmpty ? 'Post' : p.contentType[0].toUpperCase() + p.contentType.substring(1)),
                showName: true, // a work's own files: told apart by their names
                badge: p.rejected ? 'Rejected' : null,
                badgeColor: p.rejected ? Reel.red : null,
                previewId: p.previewId,
                // a Dropbox video plays at once, a Dropbox photo opens inside the app; an Instagram post on Instagram
                onTap: p.isDropbox && p.isVideo
                    ? () => play(p)
                    : p.isDropbox
                    ? () => showGalleryWork(
                          context,
                          post: OthersPost(id: p.id, contentType: p.contentType, mediaType: p.mediaType, picture: p.picture, permalink: p.permalink, publishedDay: p.publishedDay, tags: p.tags, source: p.source, fileName: p.fileName, title: p.title, rejected: p.rejected, rejection: p.rejection),
                        )
                    : p.permalink.isEmpty
                        ? null
                        : () => _open(p.permalink),
              ),
            ),
            // why it was kept out, under its tile
            if (p.rejected && p.rejection != null)
              Padding(padding: const EdgeInsets.only(top: 4), child: ItemRejectionNote(key: Key('work_rejected_why_${p.id}'), rejection: p.rejection!, compact: true)),
          ]),
        ),
    ]);
  }

  /// Her photos / videos of this work kept out of the gallery as Rejected: each with why — what to do better next time.
  List<Widget> _rejectedItems() {
    final crm = context.crmColors;
    final kept = [for (final p in w.posts) if (p.rejected) p];
    return [
      Text('Kept out of the gallery — only you and the heads see these. Each says why, so the next one is better.', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
      const SizedBox(height: 8),
      _postGrid(rejected: true),
      for (final p in kept)
        if (p.rejection != null && (p.rejection!.note.isNotEmpty || p.rejection!.byName.isNotEmpty))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.title.isNotEmpty ? p.title : p.fileName.isNotEmpty ? p.fileName : p.isVideo ? 'Video' : 'Photo', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              ItemRejectionNote(rejection: p.rejection!),
            ]),
          ),
    ];
  }

  /// Her videos of this work sent to the Creative Director (waiting, or sent back to her) — and Submit, for a new one.
  List<Widget> _forCd() {
    final crm = context.crmColors;
    final mine = [for (final p in w.posts) if (p.review != null) p];
    return [
      Text(
        'Send your edited video and the raw clips you made it from. It goes into Reels once the Creative Director approves it.',
        style: TextStyle(fontSize: 12, color: crm.textSecondary),
      ),
      if (mine.isNotEmpty) ...[
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final p in mine)
            SizedBox(
              width: 110,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: FeedTile(
                  key: Key('work_submission_${p.id}'),
                  picture: p.picture,
                  video: true,
                  locked: p.sentBack,
                  pending: !p.sentBack,
                  caption: p.title.isNotEmpty ? p.title : 'Video',
                  showName: true,
                  badge: p.sentBack ? 'Sent back' : null,
                  badgeColor: p.sentBack ? Reel.red : null,
                  onTap: () async {
                    await showMySubmission(context, post: p, client: w.client);
                    _reload(); // she may have taken it back, or sent a new version
                  },
                ),
              ),
            ),
        ]),
      ],
      const SizedBox(height: 10),
      // the files go into the work's Dropbox folder: nothing to send until it is connected
      if (ref.watch(rawFilesProvider((bookingId: w.bookingId, day: _day))).value?.dropbox == false)
        Text('Dropbox is not connected yet — videos can be sent once it is.', key: const Key('work_submit_off'), style: TextStyle(fontSize: 12, color: crm.textSecondary))
      else
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton.icon(
          key: const Key('work_submit'),
          onPressed: () async {
            if (await showSubmitWorkSheet(context, SubmitTarget.work(bookingId: w.bookingId, client: w.client, days: [for (final d in w.days) d.day], myParts: w.myParts, existing: w.posts))) _reload();
          },
          icon: const Icon(Icons.send_rounded, size: 18),
          label: const Text('Submit to Creative Director'),
        ),
      ),
    ];
  }

  Widget _raw() {
    final crm = context.crmColors;
    final async = ref.watch(rawFilesProvider((bookingId: w.bookingId, day: _day)));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (w.days.length > 1)
        Wrap(spacing: 6, children: [
          for (final d in w.days)
            ChoiceChip(key: Key('work_day_${d.day}'), label: Text(dayLabel(d.day)), selected: d.day == _day, onSelected: (_) => setState(() => _day = d.day)),
        ]),
      async.when(
        loading: () => const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator(minHeight: 2)),
        error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(rawFilesProvider)),
        data: (r) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (r.dropbox) ...[
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.icon(
                key: const Key('work_add_photos'),
                onPressed: _uploading || _sendingVideos ? null : _addPhotos,
                icon: _uploading ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.add_a_photo_outlined, size: 18),
                label: Text(_uploading ? 'Adding…' : 'Add photos'),
              ),
              // her raw videos, straight from the phone (in pieces — a long clip too)
              OutlinedButton.icon(
                key: const Key('work_add_videos'),
                onPressed: _uploading || _sendingVideos ? null : _addVideos,
                icon: _sendingVideos ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.video_call_outlined, size: 18),
                label: Text(_sendingVideos ? 'Sending videos…' : 'Add raw videos'),
              ),
            ]),
            if (_videos.isNotEmpty) UploadList(key: const Key('work_video_uploads'), rows: _videos, onCancel: (row) => setState(() => row.cancelled = true)),
          ] else
            Text('Dropbox is not connected yet: put the photos and videos in Dropbox yourself and add the link below.', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
          const SizedBox(height: 10),
          if (r.files.isEmpty && r.dropbox) Text('Nothing in the work\'s Dropbox folder yet.', key: const Key('work_no_raw'), style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
          if (r.files.isNotEmpty)
            Wrap(spacing: 6, runSpacing: 6, children: [
              // the folder's videos play one after another in the player (‹ ›)
              for (final f in r.files)
                InkWell(
                  key: Key('raw_${f.name}'),
                  onTap: f.url.isEmpty
                      ? null
                      : () => f.kind == 'photo' && !f.name.toLowerCase().endsWith('.heic')
                          ? _viewPhoto(f)
                          : f.kind == 'video'
                              ? _playRaw(r.files, f)
                              : _open(f.url),
                  child: f.kind == 'photo' && !f.name.toLowerCase().endsWith('.heic') && f.url.isNotEmpty
                      ? ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(f.url, width: 96, height: 96, fit: BoxFit.cover, errorBuilder: (_, _, _) => _fileTile(f)))
                      : _fileTile(f),
                ),
            ]),
          if (r.more > 0) Padding(padding: const EdgeInsets.only(top: 6), child: Text('and ${r.more} more in the folder', style: TextStyle(fontSize: 12, color: crm.textSecondary))),
          const SizedBox(height: 10),
          // the videos (and pasted Dropbox links): the footage card the work card already has
          WorkFootageCard(bookingId: w.bookingId),
        ]),
      ),
    ]);
  }

  /// [f] in the player, then the folder's other videos.
  Future<void> _playRaw(List<RawFile> files, RawFile f) {
    final videos = [for (final x in files) if (x.kind == 'video' && x.url.isNotEmpty) x];
    return showVideoPlayer(
      context,
      label: 'Raw footage',
      index: videos.indexOf(f),
      items: [for (final v in videos) PlayItem(url: v.url, title: v.name, byline: w.client, place: w.place, day: dayLabel(_day), onOpenOutside: () => _open(v.url))],
    );
  }

  Widget _fileTile(RawFile f) {
    final crm = context.crmColors;
    return Container(
      width: 96,
      height: 96,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(color: crm.input, borderRadius: BorderRadius.circular(8), border: Border.all(color: crm.border)),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(f.kind == 'video' ? Icons.play_circle_outline_rounded : f.kind == 'photo' ? Icons.photo_outlined : Icons.insert_drive_file_outlined, color: crm.primary),
        const SizedBox(height: 4),
        Text(f.name, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10)),
      ]),
    );
  }

  void _viewPhoto(RawFile f) => showDialog<void>(
        context: context,
        builder: (c) => Dialog(
          insetPadding: const EdgeInsets.all(12),
          child: Stack(children: [
            ProtectedPhoto(child: InteractiveViewer(child: Image.network(f.url, fit: BoxFit.contain))),
            Positioned(right: 4, top: 4, child: IconButton.filledTonal(onPressed: () => Navigator.pop(c), icon: const Icon(Icons.close_rounded))),
          ]),
        ),
      );

  List<Widget> _reviews() {
    final crm = context.crmColors;
    final c = w.clientReview;
    return [
      if (c == null)
        Text('The client\'s review form has not been sent yet.', style: TextStyle(fontSize: 12.5, color: crm.textSecondary))
      else if (!c.submitted)
        Text('The client has not answered the review yet.', style: TextStyle(fontSize: 12.5, color: crm.textSecondary))
      else
        ClientReviewCard(review: c),
      if (w.headReview != null) ReviewCard(key: const Key('work_head_review'), title: 'The Artist Head\'s review', review: w.headReview!),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return ListView(
      key: const Key('work_detail'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        Text(w.client.isEmpty ? 'A work' : w.client, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
        Text([w.services.join(', '), if (w.place.isNotEmpty) w.place, w.days.length == 1 ? dayLabel(w.firstDay) : '${dayLabel(w.firstDay)} – ${dayLabel(w.lastDay)}'].where((x) => x.isNotEmpty).join(' · '), style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
        if (w.team.length > 1) Padding(padding: const EdgeInsets.only(top: 4), child: Text('With ${w.team.map((t) => t.name).join(', ')}', style: TextStyle(fontSize: 12, color: crm.textSecondary))),
        // rejected by the Artist Head: why, and "Send again" (it closes the sheet: the work comes back as it stands now)
        RejectionBanner(work: w, onSent: () => Navigator.maybePop(context)),
        _section('Finished work', Icons.auto_awesome_outlined, [_postGrid()]),
        KeyedSubtree(key: const Key('work_for_cd'), child: _section('Video for the Creative Director', Icons.video_library_outlined, _forCd())),
        if (w.posts.any((p) => p.rejected))
          KeyedSubtree(
            key: const Key('work_rejected_items'),
            child: _section('Rejected — for training (${w.posts.where((p) => p.rejected).length})', Icons.school_outlined, _rejectedItems()),
          ),
        _section('Raw — in Dropbox', Icons.cloud_outlined, [_raw()]),
        _section('Reviews', Icons.star_outline_rounded, _reviews()),
      ],
    );
  }
}

/// A post's picture (a placeholder when it has none), with a ▶ on videos.
class PostPicture extends StatelessWidget {
  const PostPicture({super.key, required this.url, this.video = false, this.size = 120});
  final String url;
  final bool video;
  final double size;
  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final empty = Container(width: size, height: size, color: crm.input, child: Icon(Icons.image_outlined, color: crm.textSecondary));
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Stack(children: [
        if (url.isEmpty) empty else Image.network(url, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, _, _) => empty),
        if (video) const Positioned(right: 6, top: 6, child: Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 22, shadows: [Shadow(blurRadius: 4)])),
      ]),
    );
  }
}

/// The client's review of a work, as the artist sees it.
class ClientReviewCard extends StatelessWidget {
  const ClientReviewCard({super.key, required this.review, this.client = ''});
  final ClientReviewView review;
  final String client;
  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final lines = [
      if (review.testimonial.isNotEmpty) '“${review.testimonial}”',
      if (review.likedMost.isNotEmpty) 'Liked most: ${review.likedMost}',
      if (review.artistDidWell.isNotEmpty) 'You did well: ${review.artistDidWell}',
      if (review.artistImprove.isNotEmpty) 'Could improve: ${review.artistImprove}',
      if (review.couldBeBetter.isNotEmpty) 'Could be better: ${review.couldBeBetter}',
    ];
    return Container(
      key: const Key('client_review'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: crm.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(client.isEmpty ? 'The client\'s review' : 'The client\'s review · $client', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
          Text(starsText(review.score), style: TextStyle(color: Colors.amber.shade800, fontSize: 15)),
        ]),
        if (review.areas.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(review.areas.map((a) => '${a.label} ${a.value.toStringAsFixed(a.value % 1 == 0 ? 0 : 1)}★').join(' · '), style: TextStyle(fontSize: 12, color: crm.textSecondary))),
        for (final l in lines) Padding(padding: const EdgeInsets.only(top: 4), child: Text(l, style: const TextStyle(fontSize: 12.5))),
      ]),
    );
  }
}

/// On a My Works card: open this work in her portfolio (its posts, raw files, "Add photos", reviews) — "Photos due" when they are.
class PortfolioWorkButton extends ConsumerStatefulWidget {
  const PortfolioWorkButton({super.key, required this.bookingId});
  final String bookingId;
  @override
  ConsumerState<PortfolioWorkButton> createState() => _PortfolioWorkButtonState();
}

class _PortfolioWorkButtonState extends ConsumerState<PortfolioWorkButton> {
  bool _busy = false;
  Future<void> _open() async {
    setState(() => _busy = true);
    try {
      final w = await ref.read(portfolioServiceProvider).work(widget.bookingId);
      if (mounted) await showWorkDetail(context, w);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        key: Key('portfolio_work_button_${widget.bookingId}'),
        onPressed: _busy ? null : _open,
        icon: _busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.auto_awesome_mosaic_outlined, size: 18),
        label: const Text('Photos & portfolio'),
      );
}
