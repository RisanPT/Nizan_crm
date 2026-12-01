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
import 'package:nizan_crm/features/portfolio/presentation/feed_tile.dart';
import 'package:nizan_crm/features/portfolio/presentation/raw_video_viewer.dart';
import 'package:nizan_crm/features/portfolio/presentation/review_form_sheet.dart';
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

  PortfolioWork get w => widget.work;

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

  Widget _postGrid() {
    final crm = context.crmColors;
    if (w.posts.isEmpty) {
      return Text('Not on Instagram yet. Once Marketing posts this work, it shows here by itself.', key: const Key('work_no_posts'), style: TextStyle(fontSize: 12.5, color: crm.textSecondary));
    }
    return Wrap(spacing: 12, runSpacing: 14, children: [
      for (final p in w.posts)
        SizedBox(
          width: 150,
          child: FeedTile(
            key: Key('work_post_${p.id}'),
            picture: p.picture,
            video: p.isVideo,
            views: p.views,
            likes: p.likes,
            title: p.contentType.isEmpty ? 'Post' : p.contentType[0].toUpperCase() + p.contentType.substring(1),
            subtitle: dayLabel(p.publishedDay),
            onTap: p.permalink.isEmpty ? null : () => _open(p.permalink),
          ),
        ),
    ]);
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
          if (r.dropbox)
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.icon(
                key: const Key('work_add_photos'),
                onPressed: _uploading ? null : _addPhotos,
                icon: _uploading ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.add_a_photo_outlined, size: 18),
                label: Text(_uploading ? 'Adding…' : 'Add photos'),
              ),
            ])
          else
            Text('Dropbox is not connected yet: put the photos and videos in Dropbox yourself and add the link below.', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
          const SizedBox(height: 10),
          if (r.files.isEmpty && r.dropbox) Text('Nothing in the work\'s Dropbox folder yet.', key: const Key('work_no_raw'), style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
          if (r.files.isNotEmpty)
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final f in r.files)
                InkWell(
                  key: Key('raw_${f.name}'),
                  onTap: f.url.isEmpty
                      ? null
                      : () => f.kind == 'photo' && !f.name.toLowerCase().endsWith('.heic')
                          ? _viewPhoto(f)
                          : f.kind == 'video'
                              ? showRawVideo(context, url: f.url, name: f.name, onOpenOutside: () => _open(f.url))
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
            InteractiveViewer(child: Image.network(f.url, fit: BoxFit.contain)),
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
        _section('Finished — on Instagram', Icons.auto_awesome_outlined, [_postGrid()]),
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
