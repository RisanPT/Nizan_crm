import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import 'package:nizan_crm/core/security/secure_screen.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/core/utils/responsive_builder.dart';
import 'package:nizan_crm/core/widgets/shell_header_buttons.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/artist_gallery_screen.dart' show galleryPlayItem, playGalleryVideos, showGalleryWork;
import 'package:nizan_crm/features/portfolio/presentation/feed_tile.dart';
import 'package:nizan_crm/features/portfolio/presentation/post_consent_widgets.dart' show openWorkOutside;
import 'package:nizan_crm/features/portfolio/presentation/review_form_sheet.dart';
import 'package:nizan_crm/features/portfolio/presentation/reel_style.dart';
import 'package:nizan_crm/features/portfolio/presentation/rejection_widgets.dart';
import 'package:nizan_crm/features/portfolio/presentation/story_widgets.dart' show ArtistStoryStrip, HighlightsRow, MyStoryAvatar, StoriesBar, changeProfilePhoto;
import 'package:nizan_crm/features/portfolio/presentation/submit_work_sheet.dart';
import 'package:nizan_crm/features/portfolio/presentation/tile_preview.dart' show PortfolioAutoplayToggle, portfolioAutoplayProvider, savedWorksProvider;
import 'package:nizan_crm/features/portfolio/presentation/video_player_view.dart';
import 'package:nizan_crm/features/portfolio/presentation/work_detail_sheet.dart';
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';
import 'package:nizan_crm/presentation/common_widgets/workspace_switcher.dart' show WorkspaceSwitchAction;

import 'mobile/tokens.dart';

// phones (< 600 px): the Instagram-style profile
part 'mobile/phone_portfolio.dart';

/// Which of her works My Works shows: 'all', 'due' (photos and videos owed) or 'unposted' (not on Instagram yet).
final myWorksShowProvider = StateProvider<String>((ref) => 'all');

String _shortDay(String day) {
  final d = DateTime.tryParse(day);
  return d == null ? day : DateFormat('MMM d').format(d);
}

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// How far back "Still to add" looks: her works of the last [kStillToAddDays] days with no finished photo or video yet (older ones
/// are history, not a to-do — the portfolio itself shows every work).
const kStillToAddDays = 60;

/// Her works still to add: no finished photo or video yet (one kept out as Rejected does not count), worked in the last
/// [kStillToAddDays] days (by the server's IST today).
List<PortfolioWork> stillToAdd(PortfolioMe? me) {
  if (me == null) return const [];
  final today = DateTime.tryParse(me.today) ?? DateTime.now();
  final d = today.subtract(const Duration(days: kStillToAddDays));
  final since = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  return [for (final w in me.works) if (!w.posts.any((p) => !p.rejected) && w.lastDay.compareTo(since) >= 0) w];
}

/// Her works rejected by the Artist Head and not yet accepted again (rejected — to do — first, then the ones she sent again).
List<PortfolioWork> rejectedWorks(PortfolioMe? me) {
  final open = [for (final w in me?.works ?? const <PortfolioWork>[]) if (w.rejection?.open ?? false) w];
  return [...open.where((w) => w.rejection!.rejected), ...open.where((w) => w.rejection!.resubmitted)];
}

/// Her videos the Creative Director sent back to her (locked till a new version is approved), each with its work — newest first.
List<({MyPost post, PortfolioWork work})> sentBackVideos(PortfolioMe? me) {
  final out = [
    for (final w in me?.works ?? const <PortfolioWork>[])
      for (final p in w.posts)
        if (p.sentBack) (post: p, work: w),
  ];
  out.sort((a, b) => (b.post.review?.sentBack?.at ?? DateTime(2000)).compareTo(a.post.review?.sentBack?.at ?? DateTime(2000)));
  return out;
}

/// What the portfolio shows: everything (all her works and her colleagues', newest first — no month to pick), only hers, only
/// theirs, or her reviews.
enum PortfolioView { all, mine, others, reviews }

/// The artist's portfolio (route /portfolio), laid out like Instagram's Explore: a search bar (a client, a place, an artist) with her
/// saved works and her profile beside it, a row of pills — All · My Works · Other Artists — and one full grid of tall tiles, newest
/// first, three across. Her own work shows its bride; a colleague's shows only the artists, never the client. Her works still missing their
/// photos sit behind the amber "Still to add" pill, her reviews behind Reviews, her name and figures behind her avatar.
class ArtistPortfolioScreen extends StatelessWidget {
  const ArtistPortfolioScreen({super.key, this.initialTab = 0});

  /// 0 = All, 1 = Other Artists, 2 = Reviews, 3 = My Works (the route's ?tab=others|reviews|works).
  final int initialTab;

  // its tiles play the videos too: protected as the player is (secure_screen.dart). Phones: the Instagram-style profile
  // (mobile/phone_portfolio.dart); tablets and desktop: as before.
  @override
  Widget build(BuildContext context) =>
      SecureScreen(child: context.isPhone ? _PhonePortfolio(initialTab: initialTab) : _Portfolio(initialTab: initialTab));
}

class _Portfolio extends ConsumerStatefulWidget {
  const _Portfolio({required this.initialTab});
  final int initialTab;
  @override
  ConsumerState<_Portfolio> createState() => _PortfolioState();
}

class _PortfolioState extends ConsumerState<_Portfolio> {
  late var _view = switch (widget.initialTab) {
    1 => PortfolioView.others,
    2 => PortfolioView.reviews,
    3 => PortfolioView.mine,
    _ => PortfolioView.all,
  };
  final _search = TextEditingController();

  /// Only the works she saved (the bookmark).
  var _savedOnly = false;

  @override
  void initState() {
    super.initState();
    _search.addListener(_searched);
  }

  void _searched() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _search.removeListener(_searched);
    _search.dispose();
    super.dispose();
  }

  void _go(PortfolioView v) => setState(() => _view = v);

  /// Room beside the search for a worded "Add raw + edited".
  static bool _wide(BuildContext context) => MediaQuery.sizeOf(context).width >= 600;

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(portfolioMeProvider).value;
    // All's count: her finished works and her colleagues' posts, all of them
    final theirs = ref.watch(othersProvider(const OthersQuery())).value;
    final all = me == null || theirs == null ? null : me.works.fold<int>(0, (n, w) => n + w.posts.length) + theirs.total;
    return Scaffold(
      key: const Key('portfolio_screen'),
      backgroundColor: Reel.ground,
      // Instagram's width on a wide screen
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 935),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 6, 10),
              child: Row(children: [
                Expanded(child: _searchBar()),
                const SizedBox(width: 2),
                // Instagram's ＋: her edited video (and its raw clips) to the Creative Director — once Dropbox is connected. With words on
                // it where there is room (the user, 2026-12-16: artists add the raw and edited files from this screen); a phone has the
                // worded pill first in the row below.
                if (me != null && me.dropbox && _wide(context))
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ReelPill(
                      key: const Key('portfolio_submit'),
                      icon: Icons.upload_rounded,
                      label: 'Add raw + edited',
                      tone: Reel.green,
                      fill: Reel.greenWash,
                      tooltip: 'Send your edited video and its raw clips to the Creative Director',
                      onTap: () => pickWorkAndSubmit(context, me),
                    ),
                  )
                else if (me != null && me.dropbox)
                  IconButton(
                    key: const Key('portfolio_submit'),
                    tooltip: 'Submit a video to the Creative Director',
                    color: Reel.soft,
                    onPressed: () => pickWorkAndSubmit(context, me),
                    icon: const Icon(Icons.add_box_outlined),
                  ),
                IconButton(
                  key: const Key('portfolio_saved'),
                  tooltip: _savedOnly ? 'Show everything' : 'Saved works',
                  isSelected: _savedOnly,
                  color: Reel.soft,
                  onPressed: () => setState(() => _savedOnly = !_savedOnly),
                  icon: const Icon(Icons.bookmark_border_rounded),
                  selectedIcon: const Icon(Icons.bookmark_rounded),
                ),
                Tooltip(
                  message: 'Your profile',
                  child: InkWell(
                    key: const Key('portfolio_profile'),
                    customBorder: const CircleBorder(),
                    onTap: () => _showProfile(context),
                    child: Padding(padding: const EdgeInsets.all(4), child: ReelAvatar(photo: me?.photo ?? '', name: me?.name ?? '', size: 34)),
                  ),
                ),
              ]),
            ),
            // the artists' stories (24 hours): "Your story" first
            const StoriesBar(),
            _pills(context, me, all),
            // Other Artists, one artist picked: her stories now and her Highlights
            if (_view == PortfolioView.others && ref.watch(othersQueryProvider).artist.isNotEmpty)
              Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 10), child: ArtistStoryStrip(employeeId: ref.watch(othersQueryProvider).artist)),
            Expanded(
              child: _view == PortfolioView.reviews
                  ? const _ReviewsTab()
                  : _Feed(view: _view, search: _search.text, savedOnly: _savedOnly, onMoreOthers: () => _go(PortfolioView.others)),
            ),
          ]),
        ),
      ),
    );
  }

  /// Instagram's search: her own works by client, place, service or team; her colleagues' by artist or look (never their client).
  Widget _searchBar() => Container(
        height: 40,
        padding: const EdgeInsets.only(left: 12),
        decoration: BoxDecoration(color: Reel.pill, borderRadius: BorderRadius.circular(10)),
        child: Row(children: [
          const Icon(Icons.search_rounded, size: 20, color: Reel.muted),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              key: const Key('portfolio_search'),
              controller: _search,
              style: const TextStyle(color: Reel.ink, fontSize: 14),
              cursorColor: context.crmColors.primary,
              textInputAction: TextInputAction.search,
              // no box of its own: the pill is the field (the theme's borders would draw one inside it)
              decoration: const InputDecoration(
                isCollapsed: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                hintText: 'Search client, location, or artist…',
                hintStyle: TextStyle(color: Reel.muted, fontSize: 14),
              ),
            ),
          ),
          if (_search.text.isNotEmpty)
            IconButton(
              key: const Key('portfolio_search_clear'),
              tooltip: 'Clear',
              visualDensity: VisualDensity.compact,
              iconSize: 18,
              color: Reel.soft,
              onPressed: _search.clear,
              icon: const Icon(Icons.close_rounded),
            )
          else
            const SizedBox(width: 12),
        ]),
      );

  /// The pills under the search: what shows (All · My Works · Other Artists · Reviews) and, for it, the works still to add, the
  /// filters on and Autoplay. One row — it scrolls sideways on a phone.
  Widget _pills(BuildContext context, PortfolioMe? me, int? all) {
    final show = ref.watch(myWorksShowProvider);
    final q = ref.watch(othersQueryProvider);
    void setQ(OthersQuery next) => ref.read(othersQueryProvider.notifier).state = next;
    final artistName = _view != PortfolioView.others || q.artist.isEmpty
        ? ''
        : (ref.watch(portfolioArtistsProvider).value ?? const <PortfolioArtist>[]).where((a) => a.id == q.artist).map((a) => a.name).firstOrNull ?? 'One artist';
    final toAdd = stillToAdd(me).length;
    final rejected = rejectedWorks(me);
    final toRedo = rejected.where((w) => w.rejection!.rejected).length;
    final sentBack = sentBackVideos(me);
    final hers = _view == PortfolioView.all || _view == PortfolioView.mine;
    Widget view(PortfolioView v, String key, String label) => Semantics(
          selected: _view == v,
          child: ReelPill(key: Key(key), label: label, selected: _view == v, onTap: () => _go(v)),
        );
    final pills = [
      // a phone: the ＋ at the top with words on it — first, so it shows without scrolling the row (on a wide screen the button at the
      // top has the words, and the row keeps its room for the filters: a mouse cannot drag it sideways)
      if (me != null && me.dropbox && !_wide(context))
        ReelPill(
          key: const Key('portfolio_add_raw_edited'),
          icon: Icons.upload_rounded,
          label: 'Add raw + edited',
          tone: Reel.green,
          fill: Reel.greenWash,
          tooltip: 'Send your edited video and its raw clips to the Creative Director',
          onTap: () => pickWorkAndSubmit(context, me),
        ),
      view(PortfolioView.all, 'portfolio_tab_all', all == null ? 'All' : 'All ($all)'),
      view(PortfolioView.mine, 'portfolio_tab_works', 'My Works'),
      view(PortfolioView.others, 'portfolio_tab_others', 'Other Artists'),
      if (hers && toAdd > 0)
        ReelPill(
          key: const Key('portfolio_still_to_add_pill'),
          label: 'Still to add ($toAdd)',
          tone: Reel.amberInk,
          fill: Reel.amberWash,
          dot: Reel.amber,
          tooltip: 'Your works of the last $kStillToAddDays days with no finished photo or video yet',
          onTap: () => _showStillToAdd(context),
        ),
      // rejected by the Artist Head: to redo (red) — or, once she sent them all again, waiting for the check
      if (hers && rejected.isNotEmpty)
        ReelPill(
          key: const Key('portfolio_rejected_pill'),
          label: toRedo > 0 ? 'Rejected ($toRedo)' : 'Sent again (${rejected.length})',
          tone: toRedo > 0 ? Reel.redInk : Reel.amberInk,
          fill: toRedo > 0 ? Reel.redWash : Reel.amberWash,
          dot: toRedo > 0 ? Reel.red : Reel.amber,
          tooltip: 'Works the Artist Head rejected — out of the portfolio until they are accepted',
          onTap: () => _showRejected(context),
        ),
      // her videos the Creative Director sent back: locked till she sends a new version
      if (hers && sentBack.isNotEmpty)
        ReelPill(
          key: const Key('portfolio_sent_back_pill'),
          icon: Icons.lock_rounded,
          label: 'Sent back (${sentBack.length})',
          tone: Reel.redInk,
          fill: Reel.redWash,
          tooltip: 'Videos the Creative Director sent back to you — upload a new version',
          onTap: () => sentBack.length == 1 ? showMySubmission(context, post: sentBack.first.post, client: sentBack.first.work.client) : _showSentBack(context),
        ),
      if (_view == PortfolioView.mine) ...[
        ReelPill(key: const Key('portfolio_filter'), icon: Icons.tune_rounded, label: 'Filter', onTap: () => showPortfolioFilters(context, tab: 0)),
        if (show != 'all')
          ReelPill(
            key: const Key('works_show_clear'),
            label: show == 'due' ? 'Photos due' : 'Not on Instagram yet',
            trailing: Icons.close_rounded,
            onTap: () => ref.read(myWorksShowProvider.notifier).state = 'all',
          ),
      ],
      if (_view == PortfolioView.others) ...[
        ReelPill(key: const Key('others_filter'), icon: Icons.tune_rounded, label: q.filtered ? 'Filter' : 'All artists · every look', onTap: () => showPortfolioFilters(context, tab: 1)),
        if (q.artist.isNotEmpty) ReelPill(key: const Key('others_artist_clear'), label: artistName, trailing: Icons.close_rounded, onTap: () => setQ(q.copyWith(artist: ''))),
        if (q.look.isNotEmpty) ReelPill(key: const Key('others_look_clear'), label: _cap(q.look), trailing: Icons.close_rounded, onTap: () => setQ(q.copyWith(look: ''))),
        if (q.district.isNotEmpty) ReelPill(key: const Key('others_district_clear'), label: _cap(q.district), trailing: Icons.close_rounded, onTap: () => setQ(q.copyWith(district: ''))),
        if (q.part.isNotEmpty) ReelPill(key: const Key('others_skill_clear'), label: partLabel(q.part), trailing: Icons.close_rounded, onTap: () => setQ(q.copyWith(part: ''))),
      ],
      view(PortfolioView.reviews, 'portfolio_tab_reviews', 'Reviews'),
      if (_view != PortfolioView.reviews) const PortfolioAutoplayToggle(),
    ];
    return SingleChildScrollView(
      key: const Key('portfolio_pills'),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: Row(children: [
        for (final (i, p) in pills.indexed) ...[if (i > 0) const SizedBox(width: 6), p],
      ]),
    );
  }

  /// Her profile, from her avatar: name, Instagram handle (she can change it), her figures, and the way to her works and reviews.
  Future<void> _showProfile(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        useSafeArea: true,
        isScrollControlled: true,
        builder: (c) => Consumer(
          builder: (c, ref, _) => ref.watch(portfolioMeProvider).when(
                loading: () => const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
                error: (e, _) => Padding(padding: const EdgeInsets.all(16), child: AppErrorView(error: e, onRetry: () => ref.invalidate(portfolioMeProvider))),
                data: (m) => SingleChildScrollView(
                  key: const Key('portfolio_profile_sheet'),
                  padding: const EdgeInsets.only(bottom: 20),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _Header(me: m),
                    // her Highlights: stories she keeps on her Portfolio after the 24 hours
                    HighlightsRow(employeeId: m.employeeId, mine: true),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Wrap(spacing: 8, runSpacing: 8, children: [
                        ReelPill(
                          key: const Key('portfolio_profile_works'),
                          icon: Icons.grid_on_rounded,
                          label: 'My works',
                          onTap: () {
                            Navigator.pop(c);
                            _go(PortfolioView.mine);
                          },
                        ),
                        ReelPill(
                          key: const Key('portfolio_profile_reviews'),
                          icon: Icons.star_outline_rounded,
                          label: 'My reviews',
                          onTap: () {
                            Navigator.pop(c);
                            _go(PortfolioView.reviews);
                          },
                        ),
                      ]),
                    ),
                  ]),
                ),
              ),
        ),
      );
}

/// The filters of the tab on show: My Works (all / photos due / not on Instagram yet), Other Artists (the artist, the look).
Future<void> showPortfolioFilters(BuildContext context, {required int tab}) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (c) => Consumer(builder: (c, ref, _) {
        final crm = c.crmColors;
        Widget title(String t) => Padding(padding: const EdgeInsets.only(top: 6, bottom: 8), child: Text(t, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)));
        if (tab == 0) {
          final show = ref.watch(myWorksShowProvider);
          return Padding(
            key: const Key('portfolio_filters'),
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              title('Show'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final (v, label) in const [('all', 'All works'), ('due', 'Photos due'), ('unposted', 'Not on Instagram yet')])
                  ChoiceChip(key: Key('works_show_$v'), label: Text(label), selected: show == v, onSelected: (_) => ref.read(myWorksShowProvider.notifier).state = v),
              ]),
            ]),
          );
        }
        final q = ref.watch(othersQueryProvider);
        final artists = ref.watch(portfolioArtistsProvider).value ?? const [];
        // what has posts (the server's GET /artist-portfolio/filters); until it answers, every look and no district — no month: the
        // portfolio shows every work, newest first
        final facets = ref.watch(portfolioFiltersProvider).value;
        final looks = facets == null || facets.looks.isEmpty ? [for (final l in kLooks) (value: l, posts: 0)] : facets.looks;
        void set(OthersQuery next) => ref.read(othersQueryProvider.notifier).state = next;
        String count(int n) => n > 0 ? ' · $n' : '';
        return SingleChildScrollView(
          key: const Key('portfolio_filters'),
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            title('Artist'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              ChoiceChip(key: const Key('others_artist_all'), label: const Text('Everyone'), selected: q.artist.isEmpty, onSelected: (_) => set(q.copyWith(artist: ''))),
              for (final a in artists.where((a) => a.posts > 0))
                ChoiceChip(key: Key('others_artist_${a.id}'), label: Text('${a.name} · ${a.posts}'), selected: q.artist == a.id, onSelected: (_) => set(q.copyWith(artist: a.id))),
            ]),
            // the part: the saree drapist's draping, the hair stylist's hair (with an artist picked: the works SHE did that part of)
            if (facets != null && (facets.skills.isNotEmpty || q.part.isNotEmpty)) ...[
              title('Skill'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                ChoiceChip(key: const Key('others_skill_all'), label: const Text('Every skill'), selected: q.part.isEmpty, onSelected: (_) => set(q.copyWith(part: ''))),
                for (final s in facets.skills)
                  ChoiceChip(key: Key('others_skill_${s.value}'), label: Text('${partLabel(s.value)}${count(s.posts)}'), selected: q.part == s.value, onSelected: (_) => set(q.copyWith(part: s.value))),
              ]),
            ],
            title('Look'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              ChoiceChip(key: const Key('others_look_all'), label: const Text('Every look'), selected: q.look.isEmpty, onSelected: (_) => set(q.copyWith(look: ''))),
              for (final l in looks) ChoiceChip(key: Key('others_look_${l.value}'), label: Text('${_cap(l.value)}${count(l.posts)}'), selected: q.look == l.value, onSelected: (_) => set(q.copyWith(look: l.value))),
            ]),
            if (facets != null && facets.districts.isNotEmpty) ...[
              title('District'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                ChoiceChip(key: const Key('others_district_all'), label: const Text('Everywhere'), selected: q.district.isEmpty, onSelected: (_) => set(q.copyWith(district: ''))),
                for (final d in facets.districts)
                  ChoiceChip(key: Key('others_district_${d.value}'), label: Text('${_cap(d.value)}${count(d.posts)}'), selected: q.district == d.value, onSelected: (_) => set(q.copyWith(district: d.value))),
              ]),
            ],
            const SizedBox(height: 8),
            Text('Colleagues\' work never shows who the client was.', style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
          ]),
        );
      }),
    );

class _Header extends ConsumerWidget {
  const _Header({required this.me});
  final PortfolioMe me;

  Future<void> _editHandle(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController(text: me.instagram.isEmpty ? '' : '@${me.instagram}');
    String? error;
    await showDialog<void>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Your Instagram handle'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Team N posts that tag you (@yourname) show in your portfolio by themselves.', style: TextStyle(fontSize: 12.5)),
            const SizedBox(height: 10),
            TextField(key: const Key('portfolio_instagram_field'), controller: ctrl, autofocus: true, decoration: InputDecoration(hintText: '@yourname', border: const OutlineInputBorder(), isDense: true, errorText: error)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
            FilledButton(
              key: const Key('portfolio_instagram_save'),
              onPressed: () async {
                try {
                  await ref.read(portfolioServiceProvider).setInstagram(ctrl.text.trim());
                  refreshPortfolioScreens(ref);
                  if (c.mounted) Navigator.pop(c);
                } catch (e) {
                  set(() => error = friendlyErrorMessage(e));
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final stats = [
      ('Works', '${me.totalWorks}'),
      ('Posts', '${me.totalPosts}'),
      ('Client rating', me.avgClientScore == null ? '—' : '${me.avgClientScore!.toStringAsFixed(1)}★'),
    ];
    final card = BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: crm.border));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Wrap(spacing: 28, runSpacing: 14, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              // her photo (she changes it here) with her story ring
              MyStoryAvatar(employeeId: me.employeeId, name: me.name, photo: me.photo, size: narrow ? 64 : 84),
              const SizedBox(width: 16),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: narrow ? MediaQuery.sizeOf(context).width - 170 : 320),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(me.name, key: const Key('portfolio_name'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: narrow ? 19 : 22, fontWeight: FontWeight.w700)),
                  InkWell(
                    key: const Key('portfolio_instagram'),
                    onTap: () => _editHandle(context, ref),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Flexible(child: Text(me.instagram.isEmpty ? 'Add your Instagram handle' : '@${me.instagram}', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: crm.primary, fontWeight: FontWeight.w700))),
                      const SizedBox(width: 5),
                      Icon(Icons.edit_outlined, size: 15, color: crm.primary),
                    ]),
                  ),
                  Text(
                    [me.artistRole == 'assistant' ? 'Assistant' : 'Artist', if (me.skills.isNotEmpty) me.skills.map(partLabel).join(', ')].join(' · '),
                    key: const Key('portfolio_role'),
                    style: TextStyle(fontSize: 13, color: crm.textSecondary),
                  ),
                ]),
              ),
            ]),
            Wrap(spacing: 12, runSpacing: 10, children: [
              for (final (label, value) in stats)
                Container(
                  constraints: const BoxConstraints(minWidth: 84),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: card,
                  child: Column(children: [Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)), Text(label, style: TextStyle(fontSize: 12, color: crm.textSecondary))]),
                ),
            ]),
          ]),
        ),
      ]),
    );
  }
}

// ── The grid ────────────────────────────────────────────────────────────────

/// Her works still to add (the last [kStillToAddDays] days, no finished photo or video yet), in a sheet — it follows them: a work
/// that gets its photos leaves it.
Future<void> _showStillToAdd(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (c) => Consumer(builder: (c, ref, _) {
        final works = stillToAdd(ref.watch(portfolioMeProvider).value);
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: works.isEmpty ? Text('Every work of the last $kStillToAddDays days has its photos.', style: TextStyle(color: c.crmColors.textSecondary)) : _StillToAdd(works: works),
        );
      }),
    );

/// Her rejected works (and the ones she sent again), in a sheet: why, and a tap opens the work to add photos and send it again.
Future<void> _showRejected(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (c) => Consumer(builder: (c, ref, _) {
        final works = rejectedWorks(ref.watch(portfolioMeProvider).value);
        final crm = c.crmColors;
        return SingleChildScrollView(
          key: const Key('portfolio_rejected'),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: works.isEmpty
              ? Text('Nothing is rejected. 🎉', style: TextStyle(color: crm.textSecondary))
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Rejected works (${works.length})', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: crm.textPrimary)),
                  Text('Out of the portfolio until the Artist Head accepts them. Open one, add better photos and send it again.', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
                  const SizedBox(height: 6),
                  Material(
                    color: crm.surface,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: crm.border)),
                    child: Column(children: [
                      for (final (i, w) in works.indexed) ...[
                        if (i > 0) Divider(height: 1, color: crm.border),
                        ListTile(
                          key: Key('portfolio_rejected_${w.bookingId}'),
                          onTap: () => showWorkDetail(c, w),
                          leading: Icon(Icons.report_gmailerrorred_rounded, color: rejectionColor(c, w.rejection!)),
                          title: Text(
                            [if (w.client.isNotEmpty) w.client, w.services.isEmpty ? 'Work' : w.services.first].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(w.rejection!.reasons.map((r) => r.label).join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis),
                          trailing: Row(mainAxisSize: MainAxisSize.min, children: [RejectionChip(rejection: w.rejection!), Icon(Icons.chevron_right_rounded, color: crm.textSecondary)]),
                        ),
                      ],
                    ]),
                  ),
                ]),
        );
      }),
    );

/// Her sent-back videos, in a sheet: each opens its own (why, and Upload new version).
Future<void> _showSentBack(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (c) => Consumer(builder: (c, ref, _) {
        final list = sentBackVideos(ref.watch(portfolioMeProvider).value);
        final crm = c.crmColors;
        return SingleChildScrollView(
          key: const Key('portfolio_sent_back'),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Sent back to you (${list.length})', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: crm.textPrimary)),
            Text('Locked — only you see them — till the Creative Director approves your new version.', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
            const SizedBox(height: 6),
            if (list.isEmpty) Text('Nothing is sent back. 🎉', style: TextStyle(color: crm.textSecondary)),
            for (final e in list)
              ListTile(
                key: Key('portfolio_sent_back_${e.post.id}'),
                contentPadding: EdgeInsets.zero,
                leading: SizedBox(width: 40, child: ClipRRect(borderRadius: BorderRadius.circular(6), child: FeedTile(picture: e.post.picture, video: true, locked: true))),
                title: Text(
                  [if (e.work.client.isNotEmpty) e.work.client, e.post.title.isNotEmpty ? e.post.title : 'Video'].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(e.post.review?.sentBack?.note ?? '', maxLines: 2, overflow: TextOverflow.ellipsis),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.pop(c);
                  showMySubmission(context, post: e.post, client: e.work.client);
                },
              ),
          ]),
        );
      }),
    );

/// One tile of the grid before it is built: the day it sorts by, the words a search looks in, and (a Dropbox video) what the player
/// plays.
class _Entry {
  const _Entry({required this.id, required this.day, required this.words, required this.tile, this.play});
  final String id, day, words;
  final PlayItem? play;

  /// The tile; its `play` plays it among the grid's other videos (null: not a video the app can play).
  final Widget Function(VoidCallback? play) tile;
}

/// Save (the bookmark) in a tile's menu, or take it off the saved works.
({String label, IconData icon, VoidCallback onTap}) _saveItem(WidgetRef ref, Set<String> saved, String id) => (
      label: saved.contains(id) ? 'Remove from saved' : 'Save',
      icon: saved.contains(id) ? Icons.bookmark_remove_outlined : Icons.bookmark_add_outlined,
      onTap: () => ref.read(savedWorksProvider.notifier).toggle(id),
    );

/// The grid: all her works (a tile per finished photo or video, its bride on it) and/or her colleagues' (only the artists),
/// newest first, narrowed by the search and the bookmark. A video plays at once, then the grid's other videos; anything else opens
/// the work (hers) or its review (a colleague's).
class _Feed extends ConsumerWidget {
  const _Feed({required this.view, required this.search, required this.savedOnly, required this.onMoreOthers, this.nested = false, this.videosOnly = false});
  final PortfolioView view;
  final String search;
  final bool savedOnly;

  /// The phone profile's grid: under its header and tab strip (see _list in mobile/phone_portfolio.dart).
  final bool nested;

  /// The phone profile's Videos tab: her videos only.
  final bool videosOnly;

  /// All shows the newest page of her colleagues' posts; this goes to Other Artists for the rest.
  final VoidCallback onMoreOthers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    // All: her colleagues' newest posts (any time)
    final q = view == PortfolioView.all ? const OthersQuery() : ref.watch(othersQueryProvider);
    final me = view == PortfolioView.others ? null : ref.watch(portfolioMeProvider);
    final others = view == PortfolioView.mine ? null : ref.watch(othersProvider(q));
    final show = view == PortfolioView.mine ? ref.watch(myWorksShowProvider) : 'all';
    final saved = ref.watch(savedWorksProvider);
    final opener = ref.read(portfolioLinkOpenerProvider);

    Widget list(List<Widget> children) => nested
        ? _list(nested: true, padding: const EdgeInsets.only(bottom: 28), children: children)
        : RefreshIndicator(
          onRefresh: () async => refreshPortfolioScreens(ref),
          child: ListView(padding: const EdgeInsets.only(bottom: 28), children: children),
        );
    for (final (a, retry) in <(AsyncValue<Object>?, VoidCallback)>[(me, () => ref.invalidate(portfolioMeProvider)), (others, () => ref.invalidate(othersProvider))]) {
      if (a != null && a.hasError && !a.isLoading) return list([Padding(padding: const EdgeInsets.all(16), child: AppErrorView(error: a.error!, onRetry: retry))]);
    }
    // as `when` does: a new filter waits for its answer; a refresh keeps what is on show
    bool waiting(AsyncValue<Object>? a) => a != null && a.isLoading && (a.isReloading || !a.hasValue);
    if (waiting(me) || waiting(others)) return list([const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))]);

    final entries = <_Entry>[];
    final m = me?.value;
    final hers = <String>{};
    for (final w in m?.works ?? const <PortfolioWork>[]) {
      // "Not on Instagram yet": no Instagram post (a Dropbox photo or video is not a post)
      if ((show == 'due' && !w.photosDue) || (show == 'unposted' && w.posts.any((p) => !p.isDropbox))) continue;
      final team = w.team.isEmpty ? m!.name : w.team.map((t) => t.name).where((n) => n.isNotEmpty).join(', ');
      for (final (i, p) in w.posts.indexed) {
        if (videosOnly && !p.isVideo) continue;
        hers.add(p.id);
        final link = p.permalink.isEmpty ? null : () => opener(Uri.parse(p.permalink));
        entries.add(_Entry(
          id: p.id,
          // its latest day: newest first, as the server sends her works
          day: w.lastDay.isNotEmpty ? w.lastDay : p.publishedDay,
          words: [w.client, w.place, ...w.services, p.title, team, ...p.tags].join(' ').toLowerCase(),
          // one kept out as Rejected (training) opens the work, where it says why — it is not played as finished work
          // one waiting for the Creative Director, or sent back to her, opens its own sheet (where it stands, what to do)
          play: p.isDropbox && p.isVideo && !p.rejected && p.review == null
              ? PlayItem(
                  id: p.id,
                  title: p.title.isNotEmpty ? p.title : (w.services.isEmpty ? 'Video' : w.services.first),
                  byline: w.client,
                  who: team,
                  // her own work, on her own Portfolio: her photo (it showed the team's initials only)
                  avatarName: m!.name,
                  avatarPhoto: m.photo,
                  tag: p.title.isNotEmpty && w.services.isNotEmpty ? w.services.first : '',
                  place: w.place,
                  day: _shortDay(w.firstDay),
                  picture: p.picture,
                  onOpenOutside: link == null ? null : () async => link(),
                  outsideLabel: p.isDropbox ? 'Dropbox' : 'Instagram',
                  onDetails: () => showWorkDetail(context, w),
                  detailsLabel: 'Open the work',
                )
              : null,
          tile: (play) => FeedTile(
            key: Key('portfolio_post_${p.id}'),
            picture: p.picture,
            video: p.isVideo,
            // views are Instagram's: none for a photo or video from Dropbox
            views: p.isDropbox ? 0 : p.views,
            byline: w.client, // her own work: whose bride it was
            locked: p.sentBack,
            // waiting for the Creative Director: at 90% till she approves it — it plays then (the overlay says so: no badge)
            pending: p.review != null && !p.sentBack,
            badge: p.review != null
                ? (p.sentBack ? 'Sent back' : null)
                : p.rejected
                ? 'Rejected'
                // the work's own state on its first tile, else the part she did on it (her hair, her draping)
                : (i != 0
                        ? null
                        : (w.rejection?.rejected ?? false)
                            ? 'Rejected'
                            : (w.rejection?.resubmitted ?? false)
                                ? 'Sent again'
                                : w.photosDue
                                    ? 'Photos due'
                                    : null) ??
                    (p.myParts.isEmpty ? null : p.myParts.map(partLabel).join(' + ')),
            badgeColor: p.sentBack || (p.review == null && (p.rejected || (i == 0 && (w.rejection?.rejected ?? false)))) ? Reel.red : null,
            previewId: p.rejected || p.review != null ? '' : p.previewId,
            onTap: p.review != null ? () => showMySubmission(context, post: p, client: w.client) : play ?? () => showWorkDetail(context, w),
            menu: [
              (label: 'Open the work', icon: Icons.open_in_full_rounded, onTap: () => showWorkDetail(context, w)),
              if (link != null) (label: p.isDropbox ? 'Open in Dropbox' : 'Open on Instagram', icon: Icons.open_in_new_rounded, onTap: link),
              _saveItem(ref, saved, p.id),
            ],
          ),
        ));
      }
    }
    final o = others?.value;
    for (final post in o?.posts ?? const <OthersPost>[]) {
      if (hers.contains(post.id)) continue; // hers, already in
      final link = post.permalink.isEmpty ? null : () => opener(Uri.parse(post.permalink));
      entries.add(_Entry(
        id: post.id,
        day: post.publishedDay,
        // a colleague's work is found by its artists and its look — never by its client
        words: [...post.artists.map((a) => a.name), ...post.tags, post.title, for (final c in post.credits) if (c.part.isNotEmpty) partLabel(c.part)].join(' ').toLowerCase(),
        // one kept out as Rejected — for training (only a head who is an artist too is sent those) is not played in the feed
        play: post.isDropbox && post.isVideo && !post.rejected ? galleryPlayItem(post, opener: opener, details: () => _reviewPost(context, ref, post), detailsLabel: 'Review') : null,
        tile: (play) => FeedTile(
          key: Key('others_post_${post.id}'),
          picture: post.picture,
          video: post.isVideo,
          views: post.isDropbox ? 0 : post.views,
          // a colleague's work: her artists, never the bride
          caption: post.credits.isNotEmpty ? creditLine(post.credits) : post.artists.isEmpty ? 'A colleague' : post.artists.map((a) => a.name).join(', '),
          badge: post.rejected ? 'Rejected' : null,
          badgeColor: post.rejected ? Reel.red : null,
          previewId: post.rejected ? '' : post.previewId,
          onTap: play ?? () => _reviewPost(context, ref, post),
          menu: [
            (label: 'Review this work', icon: Icons.rate_review_outlined, onTap: () => _reviewPost(context, ref, post)),
            if (play != null)
              (label: 'Play', icon: Icons.play_circle_outline_rounded, onTap: play)
            else if (post.isDropbox)
              (label: 'View', icon: post.isVideo ? Icons.play_circle_outline_rounded : Icons.photo_outlined, onTap: () => showGalleryWork(context, post: post)),
            if (link != null) (label: post.isDropbox ? 'Open in Dropbox' : 'Open on Instagram', icon: Icons.open_in_new_rounded, onTap: link),
            _saveItem(ref, saved, post.id),
          ],
        ),
      ));
    }
    if (view != PortfolioView.others) {
      // newest first (last to first), hers and her colleagues' together; the same day keeps the order they came in
      final order = {for (final (i, e) in entries.indexed) e: i};
      entries.sort((a, b) {
        final byDay = b.day.compareTo(a.day);
        return byDay != 0 ? byDay : order[a]!.compareTo(order[b]!);
      });
    }

    final terms = search.toLowerCase().split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    final shown = [
      for (final e in entries)
        if ((!savedOnly || saved.contains(e.id)) && terms.every(e.words.contains)) e,
    ];
    final videos = [for (final e in shown) if (e.play != null) e.play!];
    final label = switch (view) { PortfolioView.mine => 'My Works', PortfolioView.others => 'Other Artists', _ => 'Portfolio' };
    void playFrom(String id) => showVideoPlayer(context, label: label, advance: ref.read(portfolioAutoplayProvider), saving: true, index: videos.indexWhere((v) => v.id == id), items: videos);

    String? empty;
    var emptyKey = 'portfolio_no_works';
    if (shown.isEmpty) {
      if (videosOnly && !savedOnly) {
        (empty, emptyKey) = ('No videos yet.', 'portfolio_no_videos');
      } else if (terms.isNotEmpty) {
        (empty, emptyKey) = ('Nothing here matches “${search.trim()}”.', 'portfolio_no_match');
      } else if (savedOnly) {
        (empty, emptyKey) = ('Nothing saved here yet — long-press a work (or right-click it) and choose Save.', 'portfolio_no_saved');
      } else if (view == PortfolioView.others) {
        (empty, emptyKey) = ('No posts here yet.', 'others_empty');
      } else if (show != 'all') {
        empty = 'Nothing to show with this filter.';
      } else if (view == PortfolioView.mine && (m?.works.isEmpty ?? true)) {
        empty = 'No works yet.';
      } else {
        empty = view == PortfolioView.mine ? 'No finished photo or video yet — see Still to add.' : 'Nothing here yet.';
      }
    }
    void page(int to) => ref.read(othersQueryProvider.notifier).state = q.copyWith(page: to);
    return list([
      if (empty != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 48, 32, 32),
          child: Text(empty, key: Key(emptyKey), textAlign: TextAlign.center, style: TextStyle(color: crm.textSecondary)),
        )
      else
        FeedGrid(children: [for (final e in shown) e.tile(e.play == null ? null : () => playFrom(e.id))]),
      if (o != null && view == PortfolioView.all && o.hasMore && !savedOnly)
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Center(
            child: ReelPill(key: const Key('portfolio_more_others'), label: 'More from other artists', trailing: Icons.chevron_right_rounded, onTap: onMoreOthers),
          ),
        ),
      if (o != null && view == PortfolioView.others && !savedOnly)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 0),
          child: Row(children: [
            if (o.page > 1) TextButton(key: const Key('others_prev'), onPressed: () => page(o.page - 1), child: const Text('‹ Newer')),
            const Spacer(),
            Text('${o.total} post${o.total == 1 ? '' : 's'}', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
            const Spacer(),
            if (o.hasMore) TextButton(key: const Key('others_next'), onPressed: () => page(o.page + 1), child: const Text('Older ›')),
          ]),
        ),
    ]);
  }
}

/// Her works with no finished photo or video yet (the "Photos due" ones among them): one row each — tap to open the work and
/// add her photos.
class _StillToAdd extends StatelessWidget {
  const _StillToAdd({required this.works});
  final List<PortfolioWork> works;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Padding(
      padding: EdgeInsets.zero,
      child: Column(key: const Key('portfolio_still_to_add'), crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Still to add (${works.length})', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: crm.textPrimary)),
        Text('No finished photo or video yet — once Marketing posts it or adds it from Dropbox, it joins your grid.', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
        const SizedBox(height: 6),
        Material(
          color: crm.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: crm.border)),
          child: Column(children: [
            for (final (i, w) in works.indexed) ...[
              if (i > 0) Divider(height: 1, color: crm.border),
              ListTile(
                key: Key('portfolio_work_${w.bookingId}'),
                onTap: () => showWorkDetail(context, w),
                leading: Icon(Icons.photo_camera_outlined, color: w.photosDue ? crm.warning : crm.textSecondary),
                title: Text(w.services.isEmpty ? 'Work' : w.services.first, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text([if (w.client.isNotEmpty) w.client, if (w.place.isNotEmpty) w.place, _shortDay(w.firstDay)].join('  •  '), maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (w.rejection?.open ?? false) Padding(padding: const EdgeInsets.only(right: 6), child: RejectionChip(rejection: w.rejection!)),
                  if (w.photosDue)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: crm.warning, borderRadius: BorderRadius.circular(20)),
                      child: const Text('Photos due', style: TextStyle(color: Colors.black, fontSize: 11, fontWeight: FontWeight.w800)),
                    ),
                  Icon(Icons.chevron_right_rounded, color: crm.textSecondary),
                ]),
              ),
            ],
          ]),
        ),
      ]),
    );
  }
}

/// A colleague's post, to review: a review per artist of it (only the Artist Head and the Creative Director see them).
Future<void> _reviewPost(BuildContext context, WidgetRef ref, OthersPost post) => showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        key: const Key('others_post_dialog'),
        contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        content: SizedBox(
          width: 360,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Center(
                child: SizedBox(
                  width: 220,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: FeedTile(picture: post.picture, video: post.isVideo, views: post.isDropbox ? 0 : post.views, caption: post.artists.map((a) => a.name).join(', '), previewId: post.previewId),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text([if (post.tags.isNotEmpty) post.tags.map(_cap).join(' · '), _shortDay(post.publishedDay)].join('  •  '), style: TextStyle(fontSize: 12.5, color: c.crmColors.textSecondary)),
              for (final a in post.artists)
                ListTile(
                  key: Key('others_review_${a.id}'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(a.name),
                  subtitle: Text(post.myReviews.containsKey(a.id) ? 'You gave ${post.myReviews[a.id]}★ — only the Artist Head sees it' : 'Only the Artist Head sees your review'),
                  trailing: TextButton(
                    onPressed: () async {
                      final saved = await showReviewForm(
                        c,
                        title: 'Review ${a.name}\'s work',
                        note: '${a.name} will not see this — only the Artist Head and the Creative Director do.',
                        onSave: (b) => ref.read(portfolioServiceProvider).savePeerReview(post.id, a.id, b),
                      );
                      if (saved) {
                        refreshPortfolioScreens(ref);
                        if (c.mounted) Navigator.pop(c);
                      }
                    },
                    child: Text(post.myReviews.containsKey(a.id) ? 'Change' : 'Review this work'),
                  ),
                ),
            ]),
          ),
        ),
        actions: [
          if (post.isDropbox)
            TextButton(key: const Key('others_view'), onPressed: () => post.isVideo ? playGalleryVideos(c, ref, post: post, posts: [post], label: 'Other Artists') : showGalleryWork(c, post: post), child: Text(post.isVideo ? 'Play' : 'View')),
          if (post.permalink.isNotEmpty)
            TextButton(onPressed: () => openWorkOutside(c, ref, post.permalink, consent: post.consent), child: Text(post.isDropbox ? 'Open in Dropbox' : 'Open on Instagram')),
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Close')),
        ],
      ),
    );

// ── Reviews ─────────────────────────────────────────────────────────────────

class _ReviewsTab extends ConsumerWidget {
  const _ReviewsTab();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(myReviewsProvider).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Padding(padding: const EdgeInsets.all(16), child: AppErrorView(error: e, onRetry: () => ref.invalidate(myReviewsProvider))),
          data: (r) => ReviewsList(reviews: r, own: true),
        );
  }
}

/// One review of her reel by the review panel: who (full name, department), her stars, her parts', the comment and the reel.
class PanelReviewCard extends StatelessWidget {
  const PanelReviewCard({super.key, required this.review});
  final PanelReviewEntry review;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final r = review;
    final stars = (r.stars ?? r.overall.toDouble()).round().clamp(0, 5);
    return Container(
      key: Key('panel_review_${r.id}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: crm.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text.rich(TextSpan(children: [
              TextSpan(text: r.reviewerName.isEmpty ? 'A reviewer' : r.reviewerName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              if (r.reviewerDept.isNotEmpty) TextSpan(text: '  ${r.reviewerDept}', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
            ])),
          ),
          Text('${'★' * stars}${'☆' * (5 - stars)}', style: TextStyle(color: Colors.amber.shade800, fontSize: 15)),
        ]),
        Text(
          [if (r.title.isNotEmpty) r.title, if (r.day.isNotEmpty) dayLabel(r.day), 'overall ${r.overall}★'].join(' · '),
          style: TextStyle(fontSize: 11.5, color: crm.textSecondary),
        ),
        if (r.parts.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 4), child: Text(r.parts.map((p) => '${partLabel(p.part)} ${p.stars}★').join(' · '), style: const TextStyle(fontSize: 12.5))),
        if (r.comment.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('"${r.comment}"', style: const TextStyle(fontSize: 12.5, fontStyle: FontStyle.italic))),
      ]),
    );
  }
}

/// The reviews of one artist: her averages, then the clients' and the Artist Head's (and, for the head, her colleagues').
class ReviewsList extends StatelessWidget {
  const ReviewsList({super.key, required this.reviews, this.own = false, this.nested = false});
  final ArtistReviews reviews;

  /// The phone profile's Reviews tab: under its header and tab strip (see _list in mobile/phone_portfolio.dart).
  final bool nested;

  /// her own tab: never what colleagues wrote of her
  final bool own;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final r = reviews;
    String avg(double? v) => v == null ? '—' : '${v.toStringAsFixed(1)}★';
    final areaRows = [
      for (final (k, label) in kRatingAreas)
        if (r.headAverages[k] != null || (!own && r.peerAverages[k] != null)) (label, r.headAverages[k], r.peerAverages[k]),
    ];
    Widget heading(String t) => Padding(padding: const EdgeInsets.only(top: 16, bottom: 6), child: Text(t, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)));
    return _list(key: const Key('reviews_list'), nested: nested, padding: const EdgeInsets.fromLTRB(16, 10, 16, 24), children: [
      Wrap(spacing: 10, runSpacing: 8, children: [
        _stat(context, 'Clients', avg(r.clientAverage), '${r.client.length}'),
        _stat(context, 'Artist Head', avg(r.headAverages['overall']), '${r.head.length}'),
        if (!own) _stat(context, 'Colleagues', avg(r.peerAverages['overall']), '${r.peer.length}'),
        if (r.panel.isNotEmpty) _stat(context, 'Review panel', avg(r.panelAverage), '${r.panel.length}'),
      ]),
      if (areaRows.isNotEmpty) ...[
        heading('By area'),
        Table(
          columnWidths: const {0: FlexColumnWidth(2)},
          children: [
            TableRow(children: [const SizedBox(), _th('Head'), if (!own) _th('Peers')]),
            for (final (label, h, p) in areaRows) TableRow(children: [Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(label, style: const TextStyle(fontSize: 12.5))), _td(avg(h)), if (!own) _td(avg(p))]),
          ],
        ),
      ],
      heading('From the clients'),
      if (r.client.isEmpty) Text('No client review yet.', style: TextStyle(color: crm.textSecondary, fontSize: 12.5)),
      for (final c in r.client)
        if (c.review != null) ClientReviewCard(review: c.review!, client: [c.client, if (c.day.isNotEmpty) dayLabel(c.day)].join(' · ')),
      heading('From the Artist Head'),
      if (r.head.isEmpty) Text('No review from the Artist Head yet.', style: TextStyle(color: crm.textSecondary, fontSize: 12.5)),
      for (final h in r.head) ReviewCard(title: h.workClient.isEmpty ? 'A work' : h.workClient, review: h),
      // the review panel: people of every department rating her reels (they did not know whose) — with their names
      if (r.panel.isNotEmpty) ...[
        heading('From the review panel'),
        for (final p in r.panel) PanelReviewCard(review: p),
      ],
      if (!own) ...[
        heading('From colleagues (she does not see these)'),
        if (r.peer.isEmpty) Text('None yet.', style: TextStyle(color: crm.textSecondary, fontSize: 12.5)),
        for (final p in r.peer) ReviewCard(title: 'A post', review: p),
      ],
    ]);
  }

  Widget _stat(BuildContext context, String label, String value, String count) {
    final crm = context.crmColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: crm.border)),
      child: Column(children: [Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)), Text('$label · $count', style: TextStyle(fontSize: 11, color: crm.textSecondary))]),
    );
  }

  Widget _th(String t) => Text(t, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800));
  Widget _td(String t) => Text(t, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5));
}
