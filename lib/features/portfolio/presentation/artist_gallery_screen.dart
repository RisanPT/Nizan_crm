import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/security/secure_screen.dart';
import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/marketing/presentation/media/media_stream.dart' show mediaStreamAddress;
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/credits_editor.dart';
import 'package:nizan_crm/features/portfolio/presentation/feed_tile.dart';
import 'package:nizan_crm/features/portfolio/presentation/gallery_work_picker.dart';
import 'package:nizan_crm/features/portfolio/presentation/item_rejection_widgets.dart';
import 'package:nizan_crm/features/portfolio/presentation/post_consent_widgets.dart';
import 'package:nizan_crm/features/portfolio/presentation/protected_photo.dart';
import 'package:nizan_crm/features/portfolio/presentation/reel_style.dart';
import 'package:nizan_crm/features/portfolio/presentation/story_library.dart' show StoryLibraryPill, StoryLibraryView, storyLibraryOpenProvider;
import 'package:nizan_crm/features/portfolio/presentation/story_widgets.dart' show ArtistStoryStrip, StoriesBar;
import 'package:nizan_crm/features/portfolio/presentation/review_panel_screen.dart' show sendForReviewDialog;
import 'package:nizan_crm/features/portfolio/presentation/submissions_screen.dart' show isOwnWork, showSendBackDialog;
import 'package:nizan_crm/features/portfolio/presentation/tile_preview.dart' show PortfolioAutoplayToggle, portfolioAutoplayProvider;
import 'package:nizan_crm/features/portfolio/presentation/video_player_view.dart';
import 'package:nizan_crm/features/portfolio/presentation/training_screen.dart' show openTrainingList;
import 'package:nizan_crm/features/portfolio/presentation/work_detail_sheet.dart' show portfolioLinkOpenerProvider;
import 'package:nizan_crm/features/portfolio/services/media_upload.dart';
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';

// THE ARTIST GALLERY (route /artist-gallery) — every artist's finished work, for Marketing, the Creative Director, the Artist Head and
// management. Two ways in, for the Creative Director and admin / management ONLY (Marketing and the Artist Head only see the gallery):
//   1. From Instagram (Meta) — pick a Team N post the Instagram sync brought in, and the work it shows: its artists are credited.
//   2. Dropbox link — paste the links of a work's photos or videos (each with its own name: a bride's "Full film" and "Reel"); each
//      becomes a finished work in its artists' galleries.
// Both pick the work with the work finder (gallery_work_picker.dart): one row per event DAY, so a bride with two events is two works,
// each credited to that day's artists — each with the part she did (Makeup / Hair / Saree draping: credits_editor.dart), so the saree
// drapist's and the hair stylist's portfolios are their own parts.
// The works show here and in each artist's own portfolio (My Works, Other Artists). The server decides who may do what.

String _day(String day) {
  final d = DateTime.tryParse(day);
  return d == null ? day : DateFormat('d MMM yyyy').format(d);
}

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// [post] in the video player: its name (or look), the bride (only the gallery's own view has her), its artists, look and day.
/// [details] opens it in the work dialog / review instead (null = none: the player was opened from there); Dropbox opens its link.
/// [onNewVersion]: a video sent back to her ([OthersPost.locked]) — it shows locked, with Upload new version.
PlayItem galleryPlayItem(OthersPost post, {required Future<bool> Function(Uri) opener, VoidCallback? details, String detailsLabel = 'Details', VoidCallback? onNewVersion}) => PlayItem(
      id: post.id,
      // never the file's name here: on a colleague's work it may carry the bride's
      title: post.title.isNotEmpty ? post.title : post.tags.isNotEmpty ? _cap(post.tags.first) : 'Video',
      byline: post.client,
      who: post.credits.isNotEmpty ? creditLine(post.credits) : post.artists.map((a) => a.name).join(', '),
      avatarName: leadCredit(post.credits),
      avatarPhoto: post.avatarPhoto,
      tag: post.tags.isEmpty ? '' : _cap(post.tags.first),
      day: _day(post.workDay.isNotEmpty ? post.workDay : post.publishedDay),
      picture: post.picture,
      onOpenOutside: post.permalink.isEmpty ? null : () async => opener(Uri.parse(post.permalink)),
      outsideLabel: post.isDropbox ? 'Dropbox' : 'Instagram',
      onDetails: details,
      detailsLabel: detailsLabel,
      locked: post.locked,
      sentBack: post.sentBack,
      version: post.version,
      onNewVersion: onNewVersion,
      consent: post.consent,
      instagram: post.instagram,
    );

/// Plays the Dropbox videos of [posts] (a page of the gallery, Other Artists, one work), from [post]; each one's Details = [details];
/// [label] = where it was opened from. With Autoplay on, the next one follows when one ends.
Future<void> playGalleryVideos(BuildContext context, WidgetRef ref,
    {required OthersPost post, required List<OthersPost> posts, void Function(OthersPost)? details, String detailsLabel = 'Details', String label = 'Artist Gallery'}) {
  // a video kept out as Rejected — for training never follows on by itself (it still plays when opened on its own: [post])
  final videos = [for (final x in posts) if (x.isDropbox && x.isVideo && !x.rejected) x];
  final list = videos.any((x) => x.id == post.id) ? videos : [post];
  final opener = ref.read(portfolioLinkOpenerProvider);
  return showVideoPlayer(
    context,
    label: label,
    advance: ref.read(portfolioAutoplayProvider),
    index: list.indexWhere((x) => x.id == post.id),
    items: [for (final x in list) galleryPlayItem(x, opener: opener, details: details == null ? null : () => details(x), detailsLabel: detailsLabel)],
  );
}

class ArtistGalleryScreen extends StatelessWidget {
  const ArtistGalleryScreen({super.key});

  // its tiles play the videos too: protected as the player is (secure_screen.dart)
  @override
  Widget build(BuildContext context) => const SecureScreen(child: _Gallery());
}

class _Gallery extends ConsumerWidget {
  const _Gallery();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(effectiveAccessProvider);
    final canManage = access.canManageArtistGallery;
    // the photos / videos kept out as Rejected, for training: the Artist Head, the Creative Director, management
    final canTrain = canManage || access.canReviewArtists;
    // the approved videos to post on Instagram: Marketing, the Creative Director, admin / management
    final canPost = access.canPostArtistWork;
    // the Stories tab (every story the artists posted, kept for good): the Creative Director and admin only (story_library.dart)
    final stories = canManage && ref.watch(storyLibraryOpenProvider);
    final q = ref.watch(galleryQueryProvider);
    final page = ref.watch(othersProvider(q));
    final artists = ref.watch(portfolioArtistsProvider).value ?? const [];
    final facets = ref.watch(portfolioFiltersProvider).value;
    final phone = MediaQuery.sizeOf(context).width < 600;
    void set(OthersQuery next) => ref.read(galleryQueryProvider.notifier).state = next;

    // a filter as a pill
    Widget dropdown<T>({required Key key, required String hint, required T value, required List<DropdownMenuItem<T>> items, required ValueChanged<T?> onChanged}) => Container(
          padding: const EdgeInsets.fromLTRB(14, 3, 8, 3),
          decoration: const ShapeDecoration(color: Reel.pill, shape: StadiumBorder()),
          child: DropdownButton<T>(
            key: key,
            value: value,
            isDense: true,
            underline: const SizedBox.shrink(),
            dropdownColor: Colors.white,
            borderRadius: BorderRadius.circular(12),
            iconEnabledColor: Reel.soft,
            style: const TextStyle(color: Reel.soft, fontSize: 13, fontWeight: FontWeight.w600),
            hint: Text(hint),
            items: items,
            onChanged: onChanged,
          ),
        );

    Widget padded(Widget child) => Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 935), child: child)));

    return Scaffold(
      key: const Key('artist_gallery_screen'),
      backgroundColor: Reel.ground,
      body: RefreshIndicator(
        onRefresh: () async => refreshPortfolioScreens(ref),
        child: ListView(padding: const EdgeInsets.only(top: 14, bottom: 32), children: [
          padded(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (!phone) const Text('Artist Gallery', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Reel.ink)),
                const Text(
                  'Every artist\'s finished work — Team N\'s Instagram posts and the photos and videos added from Dropbox. Each one also shows in its artists\' own portfolios.',
                  style: TextStyle(fontSize: 12.5, color: Reel.muted),
                ),
              ]),
            ),
            // the heads' buttons — they wrap onto a second line beside the text when they don't fit (desktop: up to 4 of them)
            if (canTrain || canPost || canManage) ...[
              const SizedBox(width: 12),
              ConstrainedBox(
                // a phone: room for four round buttons a line, the rest on the next (never past the screen's edge)
                constraints: BoxConstraints(maxWidth: phone ? 220 : 520),
                child: Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.end, children: [
                  if (canTrain)
                    // on a phone just the icon: the header also carries "Add work"
                    if (phone)
                      IconButton.outlined(
                        key: const Key('gallery_training'),
                        tooltip: 'Training — rejected work',
                        onPressed: () => openTrainingList(context),
                        icon: const Icon(Icons.school_outlined, size: 20),
                      )
                    else
                      OutlinedButton.icon(
                        key: const Key('gallery_training'),
                        onPressed: () => openTrainingList(context),
                        icon: const Icon(Icons.school_outlined, size: 18),
                        label: const Text('Training (rejected)'),
                        style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
                      ),
                  // the approved videos to post on Instagram (Marketing, the CD, admin)
                  if (canPost) _ReadyButton(phone: phone),
                  // the photos / videos brides sent through their upload link
                  if (canPost) _ClientPhotosButton(phone: phone),
                  if (canManage) ...[
                    // the videos artists sent, waiting for the Creative Director
                    _SubmissionsButton(phone: phone),
                    FilledButton.icon(
                      key: const Key('gallery_add'),
                      onPressed: () => showAddWorkChooser(context),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add work'),
                      style: FilledButton.styleFrom(shape: const StadiumBorder()),
                    ),
                  ],
                ]),
              ),
            ],
          ])),
          // the artists' stories (24 hours) — "Your story" first for an artist
          const SizedBox(height: 8),
          padded(const StoriesBar(padding: EdgeInsets.zero)),
          const SizedBox(height: 12),
          padded(Wrap(spacing: 6, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            for (final (v, label, icon) in const [('', 'All', Icons.apps_rounded), ('instagram', 'Instagram', Icons.camera_alt_outlined), ('dropbox', 'Dropbox', Icons.cloud_outlined)])
              ReelPill(key: Key('gallery_source_${v.isEmpty ? 'all' : v}'), icon: icon, label: label, selected: !stories && q.source == v, onTap: () {
                ref.read(storyLibraryOpenProvider.notifier).set(false);
                set(q.copyWith(source: v));
              }),
            if (canManage) const StoryLibraryPill(),
            if (!stories) dropdown<String>(
              key: const Key('gallery_artist'),
              hint: 'Every artist',
              value: q.artist,
              items: [
                const DropdownMenuItem(value: '', child: Text('Every artist')),
                for (final a in artists.where((a) => a.posts > 0)) DropdownMenuItem(value: a.id, child: Text('${a.name} · ${a.posts}')),
              ],
              onChanged: (v) => set(q.copyWith(artist: v ?? '')),
            ),
            // the part: with an artist picked, the works SHE did that part of (her hair portfolio)
            if (!stories && ((facets?.skills ?? const []).isNotEmpty || q.part.isNotEmpty))
              dropdown<String>(
                key: const Key('gallery_skill'),
                hint: 'Every skill',
                value: q.part,
                items: [
                  const DropdownMenuItem(value: '', child: Text('Every skill')),
                  for (final s in facets?.skills ?? const <({String value, int posts})>[]) DropdownMenuItem(value: s.value, child: Text('${partLabel(s.value)} · ${s.posts}')),
                  if (q.part.isNotEmpty && !(facets?.skills ?? const []).any((s) => s.value == q.part)) DropdownMenuItem(value: q.part, child: Text(partLabel(q.part))),
                ],
                onChanged: (v) => set(q.copyWith(part: v ?? '')),
              ),
            if (!stories) dropdown<String>(
              key: const Key('gallery_look'),
              hint: 'Every look',
              value: q.look,
              items: [
                const DropdownMenuItem(value: '', child: Text('Every look')),
                for (final l in facets?.looks ?? const <({String value, int posts})>[]) DropdownMenuItem(value: l.value, child: Text('${_cap(l.value)} · ${l.posts}')),
              ],
              onChanged: (v) => set(q.copyWith(look: v ?? '')),
            ),
            if (!stories) dropdown<String>(
              key: const Key('gallery_month'),
              hint: 'Any month',
              value: q.month,
              items: [
                const DropdownMenuItem(value: '', child: Text('Any month')),
                for (final m in facets?.months ?? const <({String value, int posts})>[])
                  DropdownMenuItem(value: m.value, child: Text('${DateFormat('MMM yyyy').format(DateTime.parse('${m.value}-01'))} · ${m.posts}')),
              ],
              onChanged: (v) => set(q.copyWith(month: v ?? '')),
            ),
            if (!stories) const PortfolioAutoplayToggle(),
          ])),
          if (stories) ...[const SizedBox(height: 10), const StoryLibraryView()],
          // one artist picked: her stories now and her Highlights
          if (!stories && q.artist.isNotEmpty) ...[const SizedBox(height: 10), padded(ArtistStoryStrip(employeeId: q.artist))],
          if (!stories) const SizedBox(height: 12),
          if (!stories) page.when(
            loading: () => const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
            error: (e, _) => padded(AppErrorView(error: e, onRetry: () => ref.invalidate(othersProvider))),
            data: (p) => p.posts.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      q.source == 'dropbox'
                          ? (canManage ? 'No works from Dropbox yet. Add some with "Add work".' : 'No works from Dropbox yet.')
                          : 'Nothing here with these filters.',
                      key: const Key('gallery_empty'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Reel.muted),
                    ),
                  )
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    padded(Text('${p.total} work${p.total == 1 ? '' : 's'}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Reel.muted))),
                    const SizedBox(height: 8),
                    // Instagram's Explore grid: three across, edge to edge
                    FeedGrid(children: [for (final post in p.posts) _GalleryTile(post: post, page: p.posts, canManage: canManage)]),
                    const SizedBox(height: 12),
                    if (p.page > 1 || p.hasMore)
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        TextButton.icon(key: const Key('gallery_prev'), onPressed: p.page > 1 ? () => set(q.copyWith(page: q.page - 1)) : null, icon: const Icon(Icons.chevron_left), label: const Text('Newer')),
                        Text('Page ${p.page}', style: const TextStyle(color: Reel.muted)),
                        TextButton.icon(key: const Key('gallery_next'), onPressed: p.hasMore ? () => set(q.copyWith(page: q.page + 1)) : null, icon: const Icon(Icons.chevron_right), label: const Text('Older')),
                      ]),
                  ]),
          ),
        ]),
      ),
    );
  }
}

class _GalleryTile extends ConsumerWidget {
  const _GalleryTile({required this.post, required this.page, required this.canManage});
  final OthersPost post;

  /// The page it is on: its Dropbox videos play one after another (‹ ›).
  final List<OthersPost> page;
  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void details() => showGalleryWork(context, post: post, canManage: canManage);
    final consent = consentTileBadge(post.consent); // not her yes to posting
    return FeedTile(
      key: Key('gallery_post_${post.id}'),
      picture: post.picture,
      video: post.isVideo,
      views: post.isDropbox ? 0 : post.views,
      byline: post.client, // the bride
      caption: post.artists.map((a) => a.name).join(', '),
      // rejected by the Artist Head: only the reviewers above the artists are sent it, marked (out of everyone else's gallery)
      badge: post.rejected ? 'Rejected' : consent?.text,
      badgeColor: post.rejected ? Reel.red : consent?.color,
      // a rejected one (heads only) is not played on the grid: no preview, and a tap opens the work with why it was kept out
      previewId: post.rejected ? '' : post.previewId,
      // a Dropbox video plays at once (Details in the player opens the work); anything else opens the work
      onTap: post.isDropbox && post.isVideo && !post.rejected ? () => playGalleryVideos(context, ref, post: post, posts: page, details: (x) => showGalleryWork(context, post: x, canManage: canManage)) : details,
      menu: [
        (label: 'Details', icon: Icons.info_outline_rounded, onTap: details),
        if (canManage && (post.isDropbox || post.bookingId.isNotEmpty)) (label: 'Edit credits', icon: Icons.groups_2_outlined, onTap: () => editGalleryCredits(context, ref, post)),
        // the review panel: to reviewers at random or chosen (the Creative Director, management, the Artist Head)
        // …never her own video: someone else asks for reviews of it (2026-12-17)
        if (post.isDropbox && post.isVideo && !post.rejected && ref.read(effectiveAccessProvider).canSendReelReviews && !isOwnWork(ref, post))
          (label: 'Send for review…', icon: Icons.reviews_outlined, onTap: () => sendForReviewDialog(context, ref, itemIds: [post.id])),
        if (maySendBack(ref, post)) (label: 'Send back to artist…', icon: Icons.lock_outline_rounded, onTap: () => sendGalleryVideoBack(context, ref, post)),
        if (post.permalink.isNotEmpty)
          (label: post.isDropbox ? 'Open in Dropbox' : 'Open on Instagram', icon: Icons.open_in_new_rounded, onTap: () => openWorkOutside(context, ref, post.permalink, consent: post.consent)),
      ],
    );
  }
}

/// "Videos from artists (n)": the ones waiting for the Creative Director (a red count when any wait).
class _SubmissionsButton extends ConsumerWidget {
  const _SubmissionsButton({required this.phone});
  final bool phone;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.watch(submissionsWaitingProvider).value ?? 0;
    void open() => context.go('/portfolio-submissions');
    final icon = Badge(isLabelVisible: n > 0, label: Text('$n'), child: const Icon(Icons.video_library_outlined, size: 20));
    if (phone) return IconButton.outlined(key: const Key('gallery_submissions'), tooltip: 'Videos from artists${n > 0 ? ' ($n waiting)' : ''}', onPressed: open, icon: icon);
    return OutlinedButton.icon(
      key: const Key('gallery_submissions'),
      onPressed: open,
      icon: icon,
      label: Text(n > 0 ? 'From artists ($n)' : 'From artists'),
      style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
    );
  }
}

/// "Ready to post (n)": the approved videos the bride said yes to, still to post on Instagram (Marketing's list).
class _ReadyButton extends ConsumerWidget {
  const _ReadyButton({required this.phone});
  final bool phone;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.watch(readyToPostCountProvider).value ?? 0;
    void open() => context.go('/ready-to-post');
    final icon = Badge(isLabelVisible: n > 0, backgroundColor: Reel.green, label: Text('$n'), child: const Icon(Icons.campaign_outlined, size: 20));
    if (phone) return IconButton.outlined(key: const Key('gallery_ready'), tooltip: 'Ready to post${n > 0 ? ' ($n)' : ''}', onPressed: open, icon: icon);
    return OutlinedButton.icon(
      key: const Key('gallery_ready'),
      onPressed: open,
      icon: icon,
      label: Text(n > 0 ? 'Ready to post ($n)' : 'Ready to post'),
      style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
    );
  }
}

/// "Client photos": what brides sent through their upload link (lib/features/client_media).
class _ClientPhotosButton extends StatelessWidget {
  const _ClientPhotosButton({required this.phone});
  final bool phone;
  @override
  Widget build(BuildContext context) {
    void open() => context.go('/client-media');
    const icon = Icon(Icons.add_photo_alternate_outlined, size: 20);
    if (phone) return IconButton.outlined(key: const Key('gallery_client_photos'), tooltip: 'Client photos', onPressed: open, icon: icon);
    return OutlinedButton.icon(
      key: const Key('gallery_client_photos'),
      onPressed: open,
      icon: icon,
      label: const Text('Client photos'),
      style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
    );
  }
}

/// Send a published Dropbox video back to its artists (locked for them till a new version is approved) — not one's own work.
bool maySendBack(WidgetRef ref, OthersPost post) =>
    post.isDropbox && post.isVideo && !post.rejected && ref.read(effectiveAccessProvider).canManageArtistGallery && !isOwnWork(ref, post);

Future<bool> sendGalleryVideoBack(BuildContext context, WidgetRef ref, OthersPost post) async {
  final sent = await showSendBackDialog(
    context,
    itemId: post.id,
    version: post.version,
    who: post.artists.map((a) => a.name).join(', '),
    published: true,
    play: post.isDropbox && post.isVideo ? galleryPlayItem(post, opener: ref.read(portfolioLinkOpenerProvider)) : null,
  );
  if (sent && context.mounted) showSuccessSnackBar(context, 'Sent back — out of Reels; its artists see it locked, with your note.');
  return sent;
}

/// Who did which part of [post] — the Creative Director / admin changes it; true when saved.
Future<bool> editGalleryCredits(BuildContext context, WidgetRef ref, OthersPost post) async {
  final initial = post.credits.isNotEmpty ? CreditPerson.ofCredits(post.credits) : [for (final a in post.artists) CreditPerson(id: a.id, name: a.name)];
  final credits = await showCreditsDialog(context, title: post.isVideo ? 'Who did what in this video' : 'Who did what in this photo', initial: initial);
  if (credits == null || !context.mounted) return false;
  try {
    await ref.read(portfolioServiceProvider).setItemCredits(post.id, credits);
    refreshPortfolioScreens(ref);
    if (context.mounted) showSuccessSnackBar(context, 'Credits saved — ${creditLine(credits)}');
    return true;
  } catch (e) {
    if (context.mounted) showErrorSnackBar(context, e);
    return false;
  }
}

// ── one work ────────────────────────────────────────────────────────────────

/// One work of the gallery: the picture, its artists, look and day, where it came from — played or shown inside the app when it is a
/// Dropbox work, opened on Instagram otherwise; [canManage] may take a Dropbox work out.
Future<void> showGalleryWork(BuildContext context, {required OthersPost post, bool canManage = false}) =>
    showDialog<void>(context: context, builder: (_) => _WorkDialog(post: post, canManage: canManage));

class _WorkDialog extends ConsumerStatefulWidget {
  const _WorkDialog({required this.post, required this.canManage});
  final OthersPost post;
  final bool canManage;
  @override
  ConsumerState<_WorkDialog> createState() => _WorkDialogState();
}

class _WorkDialogState extends ConsumerState<_WorkDialog> {
  bool _busy = false;

  Future<void> _openOutside() => openWorkOutside(context, ref, widget.post.permalink, consent: widget.post.consent);

  /// A Dropbox work, inside the app: a video in the player (then the work's other videos), a photo full size (Dropbox itself first, then
  /// our relay).
  Future<void> _show() async {
    final p = widget.post;
    if (p.isVideo) {
      final work = p.bookingId.isEmpty ? null : ref.read(othersProvider(OthersQuery(gallery: true, work: p.bookingId))).value?.posts;
      return playGalleryVideos(context, ref, post: p, posts: work ?? [p]);
    }
    setState(() => _busy = true);
    try {
      final svc = ref.read(portfolioServiceProvider);
      final m = await svc.itemMedia(widget.post.id);
      final relay = m.stream.isEmpty ? '' : mediaStreamAddress(svc.apiBase, m.stream);
      final url = m.directUrl.isNotEmpty ? m.directUrl : relay;
      if (!mounted) return;
      if (url.isEmpty) {
        // nothing to show it from here: those who may take it out open it in Dropbox; anyone else is told
        if (p.permalink.isNotEmpty) return await _openOutside();
        return showErrorSnackBar(context, null, fallback: 'The photo could not be shown. Try again in a moment.');
      }
      await showDialog<void>(
        context: context,
        builder: (c) => Dialog(
          key: const Key('gallery_photo_view'),
          insetPadding: const EdgeInsets.all(12),
          child: Stack(children: [
            // the viewer's name over it, covered while the screen is recorded — as on the videos (protected_photo.dart)
            ProtectedPhoto(
              child: InteractiveViewer(
                child: Image.network(
                  url,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Text('The photo could not be shown here.'),
                      // only for those who may take it out of the app (an artist is never sent the Dropbox link)
                      if (widget.post.permalink.isNotEmpty) TextButton(onPressed: _openOutside, child: const Text('Open in Dropbox')),
                    ]),
                  ),
                ),
              ),
            ),
            Positioned(top: 4, right: 4, child: IconButton.filledTonal(onPressed: () => Navigator.pop(c), icon: const Icon(Icons.close))),
          ]),
        ),
      );
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Take this work out of the gallery?'),
        content: const Text('It leaves the gallery and the artists\' portfolios. The file stays in Dropbox.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep it')),
          FilledButton(key: const Key('gallery_remove_yes'), onPressed: () => Navigator.pop(c, true), child: const Text('Take it out')),
        ],
      ),
    );
    if (yes != true) return;
    setState(() => _busy = true);
    try {
      await ref.read(portfolioServiceProvider).removeDropboxWork(widget.post.id);
      refreshPortfolioScreens(ref);
      if (mounted) {
        showSuccessSnackBar(context, 'Taken out of the gallery');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Keep it out of the gallery as Rejected (for training) — or change why.
  Future<void> _reject() async {
    final p = widget.post;
    final it = await showRejectItemDialog(context, id: p.id, what: p.isVideo ? 'this video' : 'this photo', current: p.rejection);
    if (it == null || !mounted) return;
    refreshPortfolioScreens(ref);
    showSuccessSnackBar(context, p.rejection == null ? 'Kept out as Rejected — for training. HR is told to assign a training.' : 'Saved why it was rejected');
    Navigator.pop(context);
  }

  /// Back into the gallery.
  Future<void> _putBack() async {
    setState(() => _busy = true);
    try {
      final back = await ref.read(portfolioServiceProvider).setItemOutcome(widget.post.id, ItemOutcome.approved);
      refreshPortfolioScreens(ref);
      if (mounted) {
        // an artist's video the Creative Director had not approved goes back to where it was — not into the gallery
        showSuccessSnackBar(
          context,
          switch (back.status) {
            'submitted' => 'Back with the Creative Director — waiting for her OK',
            'returned' => 'Back with the artist — waiting for her new version',
            _ => 'Back in the gallery',
          },
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final p = widget.post;
    final access = ref.watch(effectiveAccessProvider);
    // the Artist Head, the Creative Director, management judge a Dropbox photo / video (never an Instagram post: it is public already)
    final canJudge = p.isDropbox && (access.canManageArtistGallery || access.canReviewArtists);
    return AlertDialog(
      key: const Key('gallery_work_dialog'),
      contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(
              child: SizedBox(
                width: 230,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: FeedTile(
                    picture: p.picture,
                    video: p.isVideo,
                    views: p.isDropbox ? 0 : p.views,
                    byline: p.client,
                    caption: p.artists.map((a) => a.name).join(', '),
                    showName: true, // the work's own dialog, not the grid: its bride stays written
                    previewId: p.previewId,
                    onTap: p.isDropbox ? _show : null,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              [p.credits.isNotEmpty ? creditLine(p.credits) : p.artists.map((a) => a.name).join(', '), _day(p.workDay.isNotEmpty ? p.workDay : p.publishedDay)].where((t) => t.isNotEmpty).join('  •  '),
              key: const Key('gallery_work_who'),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: crm.textPrimary),
            ),
            const SizedBox(height: 4),
            Row(children: [
              Icon(p.isDropbox ? Icons.cloud_outlined : Icons.camera_alt_outlined, size: 16, color: crm.textSecondary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  p.isDropbox ? 'From Dropbox${p.fileName.isEmpty ? '' : ' · ${p.fileName}'}' : 'From Instagram',
                  key: const Key('gallery_work_source'),
                  style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
                ),
              ),
            ]),
            // may we post it — the bride's answer (backend utils/postConsent.js)
            if (p.consent != null) Padding(padding: const EdgeInsets.only(top: 8, bottom: 4), child: ConsentLine(consent: p.consent!)),
            // Marketing posted it on Team N's Instagram (Ready to post)
            if (p.instagram.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const Key('gallery_work_instagram'),
                  onPressed: () => ref.read(portfolioLinkOpenerProvider)(Uri.parse(p.instagram)),
                  icon: const Icon(Icons.campaign_outlined, size: 18),
                  label: const Text('On Instagram'),
                ),
              ),
            if (p.title.isNotEmpty) Text(p.title, key: const Key('gallery_work_title'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: crm.textPrimary)),
            // kept out of the gallery as Rejected — why (her own, or the heads' Training list)
            if (p.rejection != null) Padding(padding: const EdgeInsets.only(top: 8), child: ItemRejectionNote(key: const Key('gallery_item_rejection'), rejection: p.rejection!)),
            if (p.tags.isNotEmpty) Text(p.tags.map(_cap).join(' · '), style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
            if (p.bookingId.isNotEmpty) _MoreFromWork(post: p, canManage: widget.canManage),
          ]),
        ),
      ),
      actions: [
        if (widget.canManage && (p.isDropbox || p.bookingId.isNotEmpty))
          TextButton(
            key: const Key('gallery_edit_credits'),
            onPressed: _busy
                ? null
                : () async {
                    if (await editGalleryCredits(context, ref, p) && context.mounted) Navigator.pop(context);
                  },
            child: const Text('Edit credits'),
          ),
        if (widget.canManage && p.isDropbox)
          TextButton(key: const Key('gallery_remove'), onPressed: _busy ? null : _remove, style: TextButton.styleFrom(foregroundColor: crm.destructive), child: const Text('Take out')),
        if (maySendBack(ref, p))
          TextButton(
            key: const Key('gallery_send_back'),
            onPressed: _busy
                ? null
                : () async {
                    if (await sendGalleryVideoBack(context, ref, p) && context.mounted) Navigator.pop(context);
                  },
            style: TextButton.styleFrom(foregroundColor: crm.destructive),
            child: const Text('Send back to artist…'),
          ),
        if (canJudge && p.rejection == null)
          TextButton(key: const Key('gallery_reject_item'), onPressed: _busy ? null : _reject, style: TextButton.styleFrom(foregroundColor: crm.destructive), child: const Text('Reject (training)')),
        if (canJudge && p.rejection != null) ...[
          TextButton(key: const Key('gallery_change_why'), onPressed: _busy ? null : _reject, child: const Text('Change why')),
          TextButton(key: const Key('gallery_put_back'), onPressed: _busy ? null : _putBack, child: const Text('Put back in gallery')),
        ],
        if (p.isDropbox)
          TextButton(key: const Key('gallery_show'), onPressed: _busy ? null : _show, child: Text(p.isVideo ? 'Play' : 'View full size')),
        if (p.permalink.isNotEmpty) TextButton(onPressed: _openOutside, child: Text(p.isDropbox ? 'Open in Dropbox' : 'Open on Instagram')),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
      ],
    );
  }
}

/// The other finished works of the same work (booking) — a bride's second video, the photos, the Instagram post — each with its name and
/// day; tap one to open it instead.
class _MoreFromWork extends ConsumerWidget {
  const _MoreFromWork({required this.post, required this.canManage});
  final OthersPost post;
  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final others = ref.watch(othersProvider(OthersQuery(gallery: true, work: post.bookingId)));
    final rest = (others.value?.posts ?? const <OthersPost>[]).where((x) => x.id != post.id).toList();
    if (rest.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(key: const Key('gallery_more_from_work'), crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('More from this work (${rest.length})', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: crm.textSecondary)),
        const SizedBox(height: 4),
        for (final x in rest)
          ListTile(
            key: Key('gallery_more_${x.id}'),
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(x.isVideo ? Icons.movie_outlined : x.isDropbox ? Icons.photo_outlined : Icons.camera_alt_outlined, color: crm.primary),
            title: Text(x.title.isNotEmpty ? x.title : x.isDropbox ? x.fileName : 'Instagram post', maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text([x.isDropbox ? 'Dropbox' : 'Instagram', _day(x.workDay.isNotEmpty ? x.workDay : x.publishedDay), x.artists.map((a) => a.name).join(', ')].where((t) => t.isNotEmpty).join(' · '),
                maxLines: 1, overflow: TextOverflow.ellipsis),
            onTap: () {
              Navigator.pop(context);
              showGalleryWork(context, post: x, canManage: canManage);
            },
          ),
      ]),
    );
  }
}

// ── adding work ─────────────────────────────────────────────────────────────

/// "Add work": the two ways in — From Instagram (Meta), or Dropbox links.
Future<void> showAddWorkChooser(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (c) {
        final crm = c.crmColors;
        Widget option({required Key key, required IconData icon, required String title, required String body, required VoidCallback onTap}) => Card(
              key: key,
              elevation: 0,
              color: crm.surface,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: crm.border)),
              child: ListTile(
                contentPadding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
                leading: CircleAvatar(backgroundColor: crm.primary.withValues(alpha: 0.12), child: Icon(icon, color: crm.primary)),
                title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text(body),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: onTap,
              ),
            );
        return SingleChildScrollView(
          key: const Key('gallery_add_chooser'),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Add a finished work', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            option(
              key: const Key('gallery_add_instagram'),
              icon: Icons.camera_alt_outlined,
              title: 'From Instagram (Meta)',
              body: 'Pick a Team N post the Instagram sync brought in, and the work it shows. Its artists get it.',
              onTap: () {
                Navigator.pop(c);
                showDialog<void>(context: context, builder: (_) => const _InstagramPicker());
              },
            ),
            const SizedBox(height: 8),
            option(
              key: const Key('gallery_add_dropbox'),
              icon: Icons.link_rounded,
              title: 'Dropbox link',
              body: 'Paste the links of a work\'s photos or videos — two videos of one bride are fine, each with its own name.',
              onTap: () {
                Navigator.pop(c);
                showDialog<void>(context: context, builder: (_) => const _DropboxAdd());
              },
            ),
            const SizedBox(height: 8),
            option(
              key: const Key('gallery_add_upload'),
              icon: Icons.cloud_upload_outlined,
              title: 'Upload edited photos & videos',
              body: 'Send the edited files from this device straight into the work\'s Dropbox — into the gallery, or kept out as Rejected (training).',
              onTap: () {
                Navigator.pop(c);
                showDialog<void>(context: context, builder: (_) => const _DropboxAdd(upload: true));
              },
            ),
          ]),
        );
      },
    );

/// 1. Meta: Team N's Instagram posts (newest first), each with whose work it is credited to; pick one and the work it shows.
class _InstagramPicker extends ConsumerStatefulWidget {
  const _InstagramPicker();
  @override
  ConsumerState<_InstagramPicker> createState() => _InstagramPickerState();
}

class _InstagramPickerState extends ConsumerState<_InstagramPicker> {
  final _search = TextEditingController();
  Timer? _typing;
  bool _uncredited = true;
  final List<IgPickPost> _posts = [];
  int _page = 1;
  bool _more = false, _loading = false;
  Object? _error;
  String? _busy;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _typing?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _posts.clear();
        _page = 1;
      }
    });
    try {
      final r = await ref.read(portfolioServiceProvider).instagramPosts(q: _search.text, uncredited: _uncredited, page: _page);
      if (!mounted) return;
      setState(() {
        _posts.addAll(r.posts);
        _more = r.hasMore;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _credit(IgPickPost post) async {
    final work = await pickGalleryWork(context);
    if (work == null || !mounted) return;
    // who did which part (each one's likely part to start with)
    final credits = await showCreditsDialog(context, title: 'Who did what in this post', initial: CreditPerson.ofWork(work), saveLabel: 'Credit');
    if (credits == null || !mounted) return;
    setState(() => _busy = post.id);
    try {
      await ref.read(portfolioServiceProvider).creditInstagram(post.id, work.bookingId, day: work.day, credits: credits);
      refreshPortfolioScreens(ref);
      if (!mounted) return;
      showSuccessSnackBar(context, 'Credited to ${work.label} · ${galleryDay(work.day, short: true)} (${creditLine(credits)})');
      await _load(reset: true);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        key: const Key('ig_search'),
        controller: _search,
        decoration: const InputDecoration(isDense: true, prefixIcon: Icon(Icons.search), hintText: 'Words in the caption', border: OutlineInputBorder()),
        onChanged: (_) {
          _typing?.cancel();
          _typing = Timer(const Duration(milliseconds: 350), () => _load(reset: true));
        },
      ),
      SwitchListTile(
        key: const Key('ig_uncredited'),
        dense: true,
        contentPadding: EdgeInsets.zero,
        value: _uncredited,
        onChanged: (v) {
          setState(() => _uncredited = v);
          _load(reset: true);
        },
        title: const Text('Only posts not credited to anyone yet'),
      ),
      Flexible(
        child: _error != null
            ? AppErrorView(error: _error, onRetry: () => _load(reset: true))
            : _posts.isEmpty && !_loading
                ? Padding(padding: const EdgeInsets.all(24), child: Text(_uncredited ? 'Every synced post is credited.' : 'No Instagram posts found.', textAlign: TextAlign.center, style: TextStyle(color: crm.textSecondary)))
                : ListView(shrinkWrap: true, children: [
                    for (final p in _posts)
                      ListTile(
                        key: Key('ig_post_${p.id}'),
                        contentPadding: const EdgeInsets.symmetric(vertical: 4),
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            width: 56,
                            height: 56,
                            child: p.picture.isEmpty
                                ? ColoredBox(color: crm.primary.withValues(alpha: 0.12), child: Icon(p.isVideo ? Icons.play_arrow_rounded : Icons.image_outlined, color: crm.primary))
                                : Image.network(p.picture, fit: BoxFit.cover, errorBuilder: (_, _, _) => ColoredBox(color: crm.primary.withValues(alpha: 0.12))),
                          ),
                        ),
                        title: Text(p.caption.isEmpty ? '(no caption)' : p.caption, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                        subtitle: Text(
                          [_day(p.publishedDay), p.credited ? 'Credited: ${p.artists.map((a) => a.name).join(', ')}${p.work.isEmpty ? '' : ' (${p.work})'}' : 'Not credited yet'].join(' · '),
                          style: TextStyle(fontSize: 12, color: p.credited ? crm.textSecondary : crm.warning),
                        ),
                        trailing: TextButton(
                          key: Key('ig_credit_${p.id}'),
                          onPressed: _busy == null ? () => _credit(p) : null,
                          child: Text(_busy == p.id ? '…' : p.credited ? 'Change work' : 'Credit to a work'),
                        ),
                      ),
                    if (_loading) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
                    if (_more && !_loading)
                      Center(
                        child: TextButton(
                          key: const Key('ig_more'),
                          onPressed: () {
                            _page += 1;
                            _load();
                          },
                          child: const Text('Show more'),
                        ),
                      ),
                  ]),
      ),
    ]);
    return GalleryFrame(key: const Key('ig_picker'), title: 'From Instagram (Meta)', subtitle: 'Credit a Team N post to the work it shows — its artists get it in their galleries.', body: body);
  }
}

/// 2. Dropbox: the work (one event day of it, with the finder), who gets it and what is there already; then ONE ROW PER VIDEO / PHOTO —
/// its link and its own name ("Full film", "Reel") — with "Add another video" (several links pasted into one row become rows); then what
/// was added and what was left out (and why).
class _DropboxAdd extends ConsumerStatefulWidget {
  const _DropboxAdd({this.upload = false});

  /// Files from this device (sent in pieces into the work's Dropbox), instead of pasted links.
  final bool upload;
  @override
  ConsumerState<_DropboxAdd> createState() => _DropboxAddState();
}

/// The most links one add takes (backend utils/portfolioLinks.js MAX_LINKS_PER_ADD).
const _maxLinks = 20;

/// One video / photo row: its link, its name, and where the cursor goes when a row is added.
class _DbxRow {
  _DbxRow([String text = '']) : id = _next++ {
    link.text = text;
  }
  static int _next = 0;
  final int id;
  final link = TextEditingController();
  final name = TextEditingController();
  final focus = FocusNode();
  String get value => link.text.trim();
  void dispose() {
    link.dispose();
    name.dispose();
    focus.dispose();
  }
}

/// The links in pasted text — one per line, or run together, or comma-separated.
final _linkRe = RegExp(r'https?://.+?(?=https?://|[\s,]|$)');
List<String> _linksIn(String text) => [for (final m in _linkRe.allMatches(text)) m.group(0)!];

class _DropboxAddState extends ConsumerState<_DropboxAdd> {
  final List<_DbxRow> _rows = [_DbxRow()];
  GalleryWork? _work;
  bool _busy = false;
  DropboxAddResult? _result;

  /// Who did which part of what is added here (the work's people, each with her likely part — changed in the editor).
  List<CreditPerson> _people = [];
  List<Credit> get _credits => creditsOf(_people);

  /// Approved (into the gallery) or Rejected — kept out, for training — for everything added here.
  ItemOutcome _outcome = ItemOutcome.approved;
  String? _outcomeError;

  /// The edited files on their way (upload mode).
  final List<UploadRow> _uploads = [];

  /// What was added here since the work was picked (the finder's list of what is there is from before).
  final List<({String fileName, String title, String mediaType})> _addedHere = [];

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  /// The links to send, each once, with its name (a link in two rows goes once, with the first row's name).
  List<({String link, String title})> get _entries {
    final seen = <String>{};
    return [
      for (final r in _rows)
        if (r.value.isNotEmpty && seen.add(r.value)) (link: r.value, title: r.name.text),
    ];
  }

  void _focus(_DbxRow r) => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) r.focus.requestFocus();
      });

  void _addRow() {
    if (_rows.length >= _maxLinks) return;
    final r = _DbxRow();
    setState(() => _rows.add(r));
    _focus(r);
  }

  void _removeRow(_DbxRow r) {
    setState(() {
      _rows.remove(r);
      if (_rows.isEmpty) _rows.add(_DbxRow());
    });
    r.dispose();
  }

  /// Several links pasted into one row → one row each; Enter after a link → a new row below it.
  void _onLink(_DbxRow row, String text) {
    final found = _linksIn(text);
    final i = _rows.indexOf(row);
    if (i >= 0 && (found.length > 1 || (found.length == 1 && text.contains('\n')))) {
      row.link.value = TextEditingValue(text: found.first, selection: TextSelection.collapsed(offset: found.first.length));
      final extra = [for (final l in found.skip(1).take(_maxLinks - _rows.length)) _DbxRow(l)];
      _rows.insertAll(i + 1, extra);
      final last = i + extra.length;
      if (last == _rows.length - 1 && _rows.length < _maxLinks) {
        final next = _DbxRow();
        _rows.add(next);
        _focus(next);
      }
    }
    setState(() {});
  }

  Future<void> _pickWork() async {
    final w = await pickGalleryWork(context, selected: _work);
    if (w == null || !mounted) return;
    setState(() {
      _work = w;
      _people = CreditPerson.ofWork(w);
      _addedHere.clear();
    });
  }

  /// The decision is complete (a rejection has its reasons) — else it says why and nothing is sent.
  bool _outcomeOk() {
    final problem = _outcome.problem;
    setState(() => _outcomeError = problem);
    return problem == null;
  }

  /// Upload mode: pick the edited files, then send each in pieces; each lands in the gallery (or kept out as Rejected).
  Future<void> _uploadFiles() async {
    final work = _work;
    if (work == null || !_outcomeOk()) return;
    final picked = await ref.read(portfolioMediaPickerProvider)();
    if (picked.isEmpty || !mounted) return;
    final api = ref.read(portfolioServiceProvider);
    final outcome = _outcome;
    final credits = _credits;
    final rows = [for (final f in picked) UploadRow(f.name, f.size)];
    setState(() {
      _uploads
        ..clear()
        ..addAll(rows);
      _busy = true;
    });
    final added = <({String id, String fileName, String mediaType, String title, bool rejected})>[];
    final skipped = <({String link, String reason})>[];
    for (final (i, f) in picked.indexed) {
      final row = rows[i];
      if (row.cancelled) continue;
      try {
        final res = await sendInPieces(
          api,
          file: f,
          start: () => api.startEditedUpload(work.bookingId, day: work.day, name: f.name, size: f.size, outcome: outcome, credits: credits),
          onProgress: (d) {
            if (mounted) setState(() => row.done = d);
          },
          cancelled: () => row.cancelled,
        );
        final r = DropboxAddResult.fromJson(res);
        added.addAll(r.added);
        skipped.addAll([for (final x in r.skipped) (link: f.name, reason: x.reason)]);
        if (mounted) setState(() => row.finished = true);
      } on UploadCancelled {
        if (mounted) setState(() {});
      } catch (e) {
        final why = uploadErrorText(e);
        skipped.add((link: f.name, reason: why));
        if (mounted) setState(() => row.error = why);
      }
    }
    if (added.isNotEmpty) refreshPortfolioScreens(ref);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _result = DropboxAddResult(work: work.label, day: work.day, artists: [...{for (final c in credits) c.name}], added: added, skipped: skipped);
      _addedHere.addAll([for (final a in added) (fileName: a.fileName, title: a.title, mediaType: a.mediaType)]);
    });
  }

  Future<void> _add() async {
    final work = _work;
    if (work == null || !_outcomeOk()) return;
    setState(() => _busy = true);
    try {
      final r = await ref.read(portfolioServiceProvider).addDropbox(work.bookingId, _entries, day: work.day, outcome: _outcome, credits: _credits);
      refreshPortfolioScreens(ref);
      if (mounted) {
        setState(() {
          _result = r;
          _addedHere.addAll([for (final a in r.added) (fileName: a.fileName, title: a.title, mediaType: a.mediaType)]);
        });
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _addMore() {
    for (final r in _rows) {
      r.dispose();
    }
    _rows
      ..clear()
      ..add(_DbxRow());
    _uploads.clear();
    setState(() => _result = null);
  }

  /// Approved / Rejected (training) — for everything added here.
  Widget _decision() {
    final crm = context.crmColors;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Decision', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        ItemOutcomePicker(
          key: const Key('dbx_outcome'),
          value: _outcome,
          enabled: !_busy,
          onChanged: (v) => setState(() {
            _outcome = v;
            _outcomeError = null;
          }),
        ),
        if (_outcomeError != null) Text(_outcomeError!, key: const Key('dbx_outcome_error'), style: TextStyle(color: crm.destructive, fontSize: 12.5, fontWeight: FontWeight.w600)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final r = _result;
    final work = _work;
    if (r != null) {
      final whom = r.artists.isEmpty ? 'the work\'s artists' : r.artists.join(', ');
      final keptOut = r.added.isNotEmpty && r.added.every((a) => a.rejected);
      return GalleryFrame(
        key: const Key('dbx_result'),
        title: r.added.isEmpty
            ? 'Nothing was added'
            : '${keptOut ? 'Kept out as Rejected' : 'Added'} ${r.added.length} ${keptOut ? 'of' : 'to'} ${work?.label ?? r.work}${r.day.isEmpty ? '' : ' · ${galleryDay(r.day, short: true)}'}',
        subtitle: r.added.isEmpty
            ? 'See why below.'
            : keptOut
                ? 'Not in the gallery. For training: $whom see${r.artists.length == 1 ? 's' : ''} it in the portfolio, marked Rejected, with why; the heads see it in Training.'
                : 'In the gallery and in the portfolios of $whom.',
        body: ListView(shrinkWrap: true, children: [
          for (final a in r.added)
            ListTile(
              dense: true,
              leading: Icon(a.rejected ? Icons.school_outlined : a.mediaType == 'video' ? Icons.movie_outlined : Icons.photo_outlined, color: a.rejected ? crm.destructive : crm.success),
              title: Text(a.title.isNotEmpty ? a.title : a.fileName),
              subtitle: a.title.isNotEmpty ? Text(a.fileName) : null,
            ),
          for (final x in r.skipped)
            ListTile(dense: true, leading: Icon(Icons.block_rounded, color: crm.destructive), title: Text(x.link, maxLines: 1, overflow: TextOverflow.ellipsis), subtitle: Text(x.reason)),
        ]),
        actions: [
          TextButton(key: const Key('dbx_more'), onPressed: _addMore, child: const Text('Add more to this work')),
          FilledButton(key: const Key('dbx_done'), onPressed: () => Navigator.pop(context), child: const Text('Done')),
        ],
      );
    }
    final entries = _entries;
    final kinds = [for (final e in entries) _kindOf(e.link)];
    final videos = kinds.where((k) => k.kind == 'video').length;
    final photos = kinds.where((k) => k.kind == 'photo').length;
    final bad = kinds.where((k) => !k.usable).length;
    // a link pasted in two rows: the row it first is in
    final sameAs = <int?>[];
    final firstRow = <String, int>{};
    for (final (i, row) in _rows.indexed) {
      sameAs.add(row.value.isEmpty ? null : firstRow[row.value]);
      if (row.value.isNotEmpty) firstRow.putIfAbsent(row.value, () => i);
    }
    final summary = [
      if (videos > 0) '$videos video${videos == 1 ? '' : 's'}',
      if (photos > 0) '$photos photo${photos == 1 ? '' : 's'}',
      if (bad > 0) '$bad can\'t be added',
    ].join(' · ');
    if (widget.upload) {
      return GalleryFrame(
        key: const Key('dbx_upload_dialog'),
        title: 'Upload edited photos & videos',
        subtitle: 'Straight from this device into the work\'s Dropbox ("Edited" folder) — a long film too. Pick the work and the decision first.',
        maxWidth: 760,
        body: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (work == null)
              OutlinedButton.icon(
                key: const Key('dbx_pick_work'),
                onPressed: _busy ? null : _pickWork,
                icon: const Icon(Icons.manage_search_rounded),
                label: const Text('Find the work — bride, phone, booking, artist or date'),
                style: OutlinedButton.styleFrom(alignment: Alignment.centerLeft, padding: const EdgeInsets.all(14)),
              )
            else ...[
              _PickedWork(work: work, addedHere: _addedHere, onChange: _busy ? null : _pickWork),
              const SizedBox(height: 12),
              CreditsEditor(people: _people, enabled: !_busy, onChanged: () => setState(() {})),
            ],
            _decision(),
            if (_uploads.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: UploadList(key: const Key('dbx_uploads'), rows: _uploads, onCancel: (row) => setState(() => row.cancelled = true))),
          ]),
        ),
        actions: [
          TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton.icon(
            key: const Key('dbx_choose_files'),
            onPressed: _busy || work == null || _credits.isEmpty ? null : _uploadFiles,
            icon: _busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.upload_file_rounded, size: 18),
            label: Text(_busy ? 'Sending…' : 'Choose files & upload'),
          ),
        ],
      );
    }
    return GalleryFrame(
      key: const Key('dbx_add_dialog'),
      title: 'Add from Dropbox',
      subtitle: 'One row per video or photo — share the file itself, not its folder. Paste several links at once and each gets its own row.',
      maxWidth: 760,
      body: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (work == null)
            OutlinedButton.icon(
              key: const Key('dbx_pick_work'),
              onPressed: _busy ? null : _pickWork,
              icon: const Icon(Icons.manage_search_rounded),
              label: const Text('Find the work — bride, phone, booking, artist or date'),
              style: OutlinedButton.styleFrom(alignment: Alignment.centerLeft, padding: const EdgeInsets.all(14)),
            )
          else ...[
            _PickedWork(work: work, addedHere: _addedHere, onChange: _busy ? null : _pickWork),
            const SizedBox(height: 12),
            CreditsEditor(people: _people, enabled: !_busy, onChanged: () => setState(() {})),
          ],
          const SizedBox(height: 14),
          for (final (i, row) in _rows.indexed)
            KeyedSubtree(
              key: ValueKey('dbx_row_${row.id}'),
              child: _LinkRow(
                index: i,
                row: row,
                sameAs: sameAs[i],
                canRemove: _rows.length > 1 || row.value.isNotEmpty,
                enabled: !_busy,
                onChanged: (t) => _onLink(row, t),
                onRemove: () => _removeRow(row),
              ),
            ),
          Wrap(spacing: 12, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (_rows.length < _maxLinks)
              OutlinedButton.icon(
                key: const Key('dbx_add_row'),
                onPressed: _busy ? null : _addRow,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add another video'),
              )
            else
              Text('$_maxLinks at a time — add the rest after these.', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
            if (summary.isNotEmpty) Text(summary, key: const Key('dbx_summary'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: bad > 0 ? crm.warning : crm.textSecondary)),
          ]),
          _decision(),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton.icon(
          key: const Key('dbx_add'),
          onPressed: _busy || work == null || entries.isEmpty || _credits.isEmpty ? null : _add,
          icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
          label: Text(_busy ? 'Adding…' : _outcome.rejected ? 'Keep out as Rejected' : entries.length > 1 ? 'Add ${entries.length} to the gallery' : 'Add to the gallery'),
        ),
      ],
    );
  }
}

/// The work picked: the bride, the day (and her other day, a separate work) and what is there already (who gets what is added: the
/// credits editor below it).
class _PickedWork extends StatelessWidget {
  const _PickedWork({required this.work, required this.addedHere, required this.onChange});
  final GalleryWork work;
  final List<({String fileName, String title, String mediaType})> addedHere;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final w = work;
    final there = [
      for (final f in w.files) (name: f.title.isNotEmpty ? f.title : f.fileName, video: f.mediaType == 'video'),
      for (final f in addedHere) (name: f.title.isNotEmpty ? f.title : f.fileName, video: f.mediaType == 'video'),
    ];
    final small = TextStyle(fontSize: 12.5, color: crm.textSecondary);
    return Container(
      key: const Key('dbx_work'),
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: crm.primary.withValues(alpha: 0.4)), color: crm.primary.withValues(alpha: 0.04)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(w.label, style: TextStyle(fontWeight: FontWeight.w800, color: crm.textPrimary)),
            Text([galleryDay(w.day), if (w.packages.isNotEmpty) w.packages.join(', '), if (w.district.isNotEmpty) w.district].join(' · '), style: small),
            if (w.dayCount > 1)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Day ${w.dayIndex} of ${w.dayCount}. Her other day (${w.otherDays.map((d) => galleryDay(d, short: true)).join(', ')}) is a separate work — pick it for that day\'s photos and videos.',
                  key: const Key('dbx_other_days'),
                  style: TextStyle(fontSize: 12, color: crm.primary),
                ),
              ),
            if (there.isNotEmpty || w.instagram > 0)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Already here: ${[for (final t in there) '${t.name} (${t.video ? 'video' : 'photo'})', if (w.instagram > 0) '${w.instagram} Instagram post${w.instagram == 1 ? '' : 's'}'].join(', ')}',
                  key: const Key('dbx_already'),
                  style: small,
                ),
              ),
          ]),
        ),
        TextButton(key: const Key('dbx_change_work'), onPressed: onChange, child: const Text('Change')),
      ]),
    );
  }
}

/// What a pasted link is: its file name, 'video' / 'photo' / 'folder' / 'other', and whether the gallery can take it.
({String file, String kind, bool usable}) _kindOf(String link) {
  const videos = {'mp4', 'mov', 'm4v', 'webm'};
  const photos = {'jpg', 'jpeg', 'png', 'webp', 'heic', 'heif'};
  final u = Uri.tryParse(link);
  final segs = u?.pathSegments.where((x) => x.isNotEmpty).toList() ?? const <String>[];
  final folder = segs.isNotEmpty && (segs.first == 'sh' || (segs.first == 'scl' && segs.length > 1 && segs[1] == 'fo'));
  var file = segs.isEmpty ? link : segs.last;
  try {
    file = Uri.decodeComponent(file);
  } catch (_) {}
  final ext = file.contains('.') ? file.split('.').last.toLowerCase() : '';
  final kind = folder ? 'folder' : videos.contains(ext) ? 'video' : photos.contains(ext) ? 'photo' : 'other';
  return (file: file, kind: kind, usable: (kind == 'video' || kind == 'photo') && (u?.host.contains('dropbox') ?? false));
}

/// One video / photo: its link (what it is shows under it), its own name, and ✕ to take the row away.
class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.index, required this.row, required this.sameAs, required this.canRemove, required this.enabled, required this.onChanged, required this.onRemove});
  final int index;
  final _DbxRow row;

  /// The row (0-based) this link already is in, when it is pasted twice.
  final int? sameAs;
  final bool canRemove, enabled;
  final ValueChanged<String> onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final link = row.value;
    final k = link.isEmpty ? null : _kindOf(link);
    final note = k == null
        ? null
        : sameAs != null
            ? (Icons.content_copy_rounded, '${k.file} — the same link as row ${sameAs! + 1}', false)
            : switch (k.kind) {
                'video' when k.usable => (Icons.movie_outlined, '${k.file} · video', true),
                'photo' when k.usable => (Icons.photo_outlined, '${k.file} · photo', true),
                'folder' => (Icons.folder_off_outlined, 'A folder — share each video or photo itself', false),
                _ => (Icons.help_outline_rounded, k.usable ? k.file : 'Not a Dropbox video or photo (mp4, mov, jpg, png…)', false),
              };
    final linkField = TextField(
      key: Key('dbx_link_$index'),
      controller: row.link,
      focusNode: row.focus,
      enabled: enabled,
      minLines: 1,
      maxLines: 3,
      keyboardType: TextInputType.multiline,
      onChanged: onChanged,
      style: const TextStyle(fontSize: 13),
      decoration: InputDecoration(
        isDense: true,
        border: const OutlineInputBorder(),
        labelText: 'Link ${index + 1}',
        hintText: 'https://www.dropbox.com/scl/fi/…/film.mp4?rlkey=…',
      ),
    );
    final nameField = TextField(
      key: Key('dbx_name_$index'),
      controller: row.name,
      enabled: enabled && (note?.$3 ?? true),
      maxLength: 120,
      decoration: const InputDecoration(isDense: true, counterText: '', border: OutlineInputBorder(), labelText: 'Name (optional)', hintText: 'e.g. Full film, Reel'),
    );
    final remove = IconButton(
      key: Key('dbx_remove_$index'),
      tooltip: 'Remove this one',
      onPressed: enabled && canRemove ? onRemove : null,
      icon: const Icon(Icons.close_rounded),
    );
    final hint = note == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 4, left: 2),
            child: Row(children: [
              Icon(note.$1, size: 16, color: note.$3 ? crm.primary : crm.warning),
              const SizedBox(width: 6),
              Expanded(child: Text(note.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: note.$3 ? crm.textSecondary : crm.warning))),
            ]),
          );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: LayoutBuilder(builder: (context, c) {
        if (c.maxWidth >= 560) {
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 3, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [linkField, hint])),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: nameField),
            remove,
          ]);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: linkField), remove]),
          hint,
          const SizedBox(height: 6),
          Padding(padding: const EdgeInsets.only(right: 48), child: nameField),
        ]);
      }),
    );
  }
}
