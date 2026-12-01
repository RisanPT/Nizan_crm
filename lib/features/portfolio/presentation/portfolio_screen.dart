import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/feed_tile.dart';
import 'package:nizan_crm/features/portfolio/presentation/review_form_sheet.dart';
import 'package:nizan_crm/features/portfolio/presentation/work_detail_sheet.dart';
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';

/// Which of her works My Works shows: 'all', 'due' (photos and videos owed) or 'unposted' (not on Instagram yet).
final myWorksShowProvider = StateProvider<String>((ref) => 'all');

String _shortDay(String day) {
  final d = DateTime.tryParse(day);
  return d == null ? day : DateFormat('MMM d').format(d);
}

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// 'YYYY-MM' → "Nov 2026".
String _monthLabel(String month) {
  final d = DateTime.tryParse('$month-01');
  return d == null ? month : DateFormat('MMM yyyy').format(d);
}

/// The artist's portfolio (route /portfolio), laid out like an Instagram profile: My Works (every work she did as a feed — finished on
/// Instagram, raw in Dropbox, the client's review), Other Artists (colleagues' finished work, never the client) and Reviews (the
/// clients' and the Artist Head's).
class ArtistPortfolioScreen extends ConsumerStatefulWidget {
  const ArtistPortfolioScreen({super.key, this.initialTab = 0});
  final int initialTab;
  @override
  ConsumerState<ArtistPortfolioScreen> createState() => _PortfolioScreenState();
}

class _PortfolioScreenState extends ConsumerState<ArtistPortfolioScreen> with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 3, vsync: this, initialIndex: widget.initialTab.clamp(0, 2))..addListener(_tabMoved);

  void _tabMoved() {
    if (!_tabs.indexIsChanging && mounted) setState(() {});
  }

  @override
  void dispose() {
    _tabs.removeListener(_tabMoved);
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final me = ref.watch(portfolioMeProvider);
    return Scaffold(
      key: const Key('portfolio_screen'),
      backgroundColor: crm.background,
      // a readable width on a wide screen
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: NestedScrollView(
            headerSliverBuilder: (context, _) => [
              SliverToBoxAdapter(
                child: me.when(
                  loading: () => const Padding(padding: EdgeInsets.all(24), child: LinearProgressIndicator(minHeight: 2)),
                  error: (e, _) => Padding(padding: const EdgeInsets.all(16), child: AppErrorView(error: e, onRetry: () => ref.invalidate(portfolioMeProvider))),
                  data: (m) => _Header(me: m, onFilter: _tabs.index == 2 ? null : () => showPortfolioFilters(context, tab: _tabs.index)),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TabBar(
                    controller: _tabs,
                    isScrollable: false,
                    // the three tabs fit a phone (375 px) without cutting "Other Artists"
                    labelPadding: EdgeInsets.symmetric(horizontal: MediaQuery.sizeOf(context).width < 420 ? 2 : 16),
                    labelStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: MediaQuery.sizeOf(context).width < 420 ? 14 : 15),
                    unselectedLabelStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: MediaQuery.sizeOf(context).width < 420 ? 14 : 15),
                    indicatorSize: TabBarIndicatorSize.label,
                    indicatorWeight: 3,
                    dividerColor: crm.border,
                    tabs: const [Tab(key: Key('portfolio_tab_works'), text: 'My Works'), Tab(key: Key('portfolio_tab_others'), text: 'Other Artists'), Tab(key: Key('portfolio_tab_reviews'), text: 'Reviews')],
                  ),
                ),
              ),
            ],
            body: TabBarView(controller: _tabs, children: const [_MyWorksTab(), _OthersTab(), _ReviewsTab()]),
          ),
        ),
      ),
    );
  }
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
        // what has posts (the server's GET /artist-portfolio/filters); until it answers, every look and no district or month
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
            if (facets != null && facets.months.isNotEmpty) ...[
              title('Month'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                ChoiceChip(key: const Key('others_month_all'), label: const Text('Any time'), selected: q.month.isEmpty, onSelected: (_) => set(q.copyWith(month: ''))),
                for (final m in facets.months)
                  ChoiceChip(key: Key('others_month_${m.value}'), label: Text('${_monthLabel(m.value)}${count(m.posts)}'), selected: q.month == m.value, onSelected: (_) => set(q.copyWith(month: m.value))),
              ]),
            ],
            const SizedBox(height: 8),
            Text('Colleagues\' work never shows who the client was.', style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
          ]),
        );
      }),
    );

class _Header extends ConsumerWidget {
  const _Header({required this.me, this.onFilter});
  final PortfolioMe me;
  final VoidCallback? onFilter;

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
    final card = BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 3))]);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Wrap(spacing: 28, runSpacing: 14, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 12, offset: const Offset(0, 3))]),
                child: CircleAvatar(
                  radius: narrow ? 30 : 40,
                  backgroundColor: crm.surface,
                  backgroundImage: me.photo.isEmpty ? null : NetworkImage(me.photo),
                  child: me.photo.isEmpty ? Text(me.name.isEmpty ? '?' : me.name[0].toUpperCase(), style: TextStyle(fontSize: narrow ? 24 : 30, fontWeight: FontWeight.w800, color: crm.primary)) : null,
                ),
              ),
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
                  Text(me.artistRole == 'assistant' ? 'Assistant' : 'Artist', style: TextStyle(fontSize: 13, color: crm.textSecondary)),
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
        if (onFilter != null)
          Container(
            decoration: BoxDecoration(color: crm.surface, shape: BoxShape.circle, boxShadow: card.boxShadow),
            child: IconButton(key: const Key('portfolio_filter'), tooltip: 'Filter', onPressed: onFilter, icon: Icon(Icons.tune_rounded, color: crm.textPrimary)),
          ),
      ]),
    );
  }
}

/// A rounded chip-button (the month picker; an active filter with ✕).
class _Pill extends StatelessWidget {
  const _Pill({super.key, required this.label, this.icon, this.trailing, this.onTap});
  final String label;
  final IconData? icon, trailing;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Material(
      color: crm.surface,
      shape: const StadiumBorder(),
      elevation: 0,
      shadowColor: Colors.black12,
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(icon == null ? 14 : 8, 6, 12, 6),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[
              CircleAvatar(radius: 17, backgroundColor: crm.background, child: Icon(icon, size: 18, color: crm.textPrimary)),
              const SizedBox(width: 10),
            ],
            Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
            if (trailing != null) ...[const SizedBox(width: 6), Icon(trailing, size: 20)],
          ]),
        ),
      ),
    );
  }
}

// ── My Works ────────────────────────────────────────────────────────────────

class _MyWorksTab extends ConsumerWidget {
  const _MyWorksTab();

  Future<void> _pickMonth(BuildContext context, WidgetRef ref) async {
    final now = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    final current = ref.read(portfolioMonthProvider);
    final months = [for (var i = 0; i < 24; i++) DateTime(now.year, now.month - i)];
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (c) => ListView(key: const Key('portfolio_months'), shrinkWrap: true, children: [
        for (final d in months)
          Builder(builder: (c) {
            final key = '${d.year}-${d.month.toString().padLeft(2, '0')}';
            return ListTile(
              key: Key('portfolio_month_$key'),
              title: Text(DateFormat('MMMM yyyy').format(d), style: TextStyle(fontWeight: key == current ? FontWeight.w800 : FontWeight.w500)),
              trailing: key == current ? Icon(Icons.check_rounded, color: c.crmColors.primary) : null,
              onTap: () => Navigator.pop(c, key),
            );
          }),
      ]),
    );
    if (picked != null) ref.read(portfolioMonthProvider.notifier).state = picked;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final month = ref.watch(portfolioMonthProvider);
    final show = ref.watch(myWorksShowProvider);
    final me = ref.watch(portfolioMeProvider);
    final opener = ref.read(portfolioLinkOpenerProvider);
    return RefreshIndicator(
      onRefresh: () async => refreshPortfolioScreens(ref),
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 28), children: [
        Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
          _Pill(key: const Key('portfolio_month'), icon: Icons.calendar_month_outlined, trailing: Icons.keyboard_arrow_down_rounded, label: DateFormat('MMMM yyyy').format(DateTime.parse('$month-01')), onTap: () => _pickMonth(context, ref)),
          if (show != 'all')
            _Pill(key: const Key('works_show_clear'), label: show == 'due' ? 'Photos due' : 'Not on Instagram yet', trailing: Icons.close_rounded, onTap: () => ref.read(myWorksShowProvider.notifier).state = 'all'),
        ]),
        const SizedBox(height: 16),
        ...me.when(
          loading: () => [const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))],
          error: (e, _) => [AppErrorView(error: e, onRetry: () => ref.invalidate(portfolioMeProvider))],
          data: (m) {
            final due = m.works.where((w) => w.photosDue).toList();
            final works = m.works.where((w) => show == 'due' ? w.photosDue : show == 'unposted' ? w.posts.isEmpty : true).toList();
            return [
              if (due.isNotEmpty && show == 'all')
                Container(
                  key: const Key('portfolio_due_banner'),
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: crm.warning.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14), border: Border.all(color: crm.warning.withValues(alpha: 0.5))),
                  child: Row(children: [
                    Icon(Icons.photo_camera_outlined, color: crm.warning),
                    const SizedBox(width: 10),
                    Expanded(child: Text('Photos and videos due for ${due.map((w) => w.client).take(3).join(', ')}${due.length > 3 ? ' and ${due.length - 3} more' : ''} — open the work and add them.', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))),
                  ]),
                ),
              if (works.isEmpty)
                Padding(padding: const EdgeInsets.all(32), child: Text(m.works.isEmpty ? 'No works this month.' : 'Nothing to show with this filter.', key: const Key('portfolio_no_works'), textAlign: TextAlign.center, style: TextStyle(color: crm.textSecondary)))
              else
                FeedGrid(children: [
                  for (final w in works)
                    FeedTile(
                      key: Key('portfolio_work_${w.bookingId}'),
                      picture: w.picture,
                      video: w.posts.any((p) => p.isVideo),
                      views: w.posts.fold(0, (t, p) => t + p.views),
                      likes: w.posts.isEmpty ? null : w.posts.fold<int>(0, (t, p) => t + p.likes),
                      title: w.services.isEmpty ? 'Work' : w.services.first,
                      subtitle: [if (w.place.isNotEmpty) w.place, _shortDay(w.firstDay)].join('  •  '),
                      badge: w.photosDue ? 'Photos due' : (w.posts.isEmpty ? 'Not posted yet' : null),
                      badgeColor: w.photosDue ? crm.warning : Colors.black54,
                      onTap: () => showWorkDetail(context, w),
                      menu: [
                        (label: 'Open the work', icon: Icons.open_in_full_rounded, onTap: () => showWorkDetail(context, w)),
                        if (w.posts.isNotEmpty && w.posts.first.permalink.isNotEmpty)
                          (label: 'Open on Instagram', icon: Icons.open_in_new_rounded, onTap: () => opener(Uri.parse(w.posts.first.permalink))),
                      ],
                    ),
                ]),
            ];
          },
        ),
      ]),
    );
  }
}

// ── Other Artists ───────────────────────────────────────────────────────────

class _OthersTab extends ConsumerWidget {
  const _OthersTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final q = ref.watch(othersQueryProvider);
    final page = ref.watch(othersProvider(q));
    final artists = ref.watch(portfolioArtistsProvider).value ?? const [];
    void set(OthersQuery next) => ref.read(othersQueryProvider.notifier).state = next;
    final artistName = artists.where((a) => a.id == q.artist).map((a) => a.name).firstOrNull ?? 'One artist';
    return ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 28), children: [
      Wrap(spacing: 10, runSpacing: 10, children: [
        _Pill(key: const Key('others_filter'), icon: Icons.tune_rounded, label: q.filtered ? 'Filter' : 'All artists · every look', onTap: () => showPortfolioFilters(context, tab: 1)),
        if (q.artist.isNotEmpty) _Pill(key: const Key('others_artist_clear'), label: artistName, trailing: Icons.close_rounded, onTap: () => set(q.copyWith(artist: ''))),
        if (q.look.isNotEmpty) _Pill(key: const Key('others_look_clear'), label: _cap(q.look), trailing: Icons.close_rounded, onTap: () => set(q.copyWith(look: ''))),
        if (q.district.isNotEmpty) _Pill(key: const Key('others_district_clear'), label: _cap(q.district), trailing: Icons.close_rounded, onTap: () => set(q.copyWith(district: ''))),
        if (q.month.isNotEmpty) _Pill(key: const Key('others_month_clear'), label: _monthLabel(q.month), trailing: Icons.close_rounded, onTap: () => set(q.copyWith(month: ''))),
      ]),
      const SizedBox(height: 16),
      page.when(
        loading: () => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
        error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(othersProvider)),
        data: (p) => p.posts.isEmpty
            ? Padding(padding: const EdgeInsets.all(32), child: Text('No posts here yet.', key: const Key('others_empty'), textAlign: TextAlign.center, style: TextStyle(color: crm.textSecondary)))
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FeedGrid(children: [for (final post in p.posts) _OthersTile(post: post)]),
                const SizedBox(height: 14),
                Row(children: [
                  if (p.page > 1) TextButton(key: const Key('others_prev'), onPressed: () => set(q.copyWith(page: p.page - 1)), child: const Text('‹ Newer')),
                  const Spacer(),
                  Text('${p.total} post${p.total == 1 ? '' : 's'}', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
                  const Spacer(),
                  if (p.hasMore) TextButton(key: const Key('others_next'), onPressed: () => set(q.copyWith(page: p.page + 1)), child: const Text('Older ›')),
                ]),
              ]),
      ),
    ]);
  }
}

class _OthersTile extends ConsumerWidget {
  const _OthersTile({required this.post});
  final OthersPost post;

  Future<void> _open(BuildContext context, WidgetRef ref) => showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          key: const Key('others_post_dialog'),
          contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          content: SizedBox(
            width: 360,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Center(child: SizedBox(width: 220, child: FeedTile(picture: post.picture, video: post.isVideo, views: post.views, likes: post.likes, title: post.artists.map((a) => a.name).join(', '), subtitle: [if (post.tags.isNotEmpty) post.tags.map(_cap).join(' · '), _shortDay(post.publishedDay)].join('  •  ')))),
                const SizedBox(height: 8),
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
            if (post.permalink.isNotEmpty) TextButton(onPressed: () => ref.read(portfolioLinkOpenerProvider)(Uri.parse(post.permalink)), child: const Text('Open on Instagram')),
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Close')),
          ],
        ),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) => FeedTile(
        key: Key('others_post_${post.id}'),
        picture: post.picture,
        video: post.isVideo,
        views: post.views,
        likes: post.likes,
        title: post.artists.isEmpty ? 'A colleague' : post.artists.map((a) => a.name).join(', '),
        subtitle: [if (post.tags.isNotEmpty) _cap(post.tags.first), _shortDay(post.publishedDay)].join('  •  '),
        onTap: () => _open(context, ref),
        menu: [
          (label: 'Review this work', icon: Icons.rate_review_outlined, onTap: () => _open(context, ref)),
          if (post.permalink.isNotEmpty) (label: 'Open on Instagram', icon: Icons.open_in_new_rounded, onTap: () => ref.read(portfolioLinkOpenerProvider)(Uri.parse(post.permalink))),
        ],
      );
}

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

/// The reviews of one artist: her averages, then the clients' and the Artist Head's (and, for the head, her colleagues').
class ReviewsList extends StatelessWidget {
  const ReviewsList({super.key, required this.reviews, this.own = false});
  final ArtistReviews reviews;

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
    return ListView(key: const Key('reviews_list'), padding: const EdgeInsets.fromLTRB(16, 10, 16, 24), children: [
      Wrap(spacing: 10, runSpacing: 8, children: [
        _stat(context, 'Clients', avg(r.clientAverage), '${r.client.length}'),
        _stat(context, 'Artist Head', avg(r.headAverages['overall']), '${r.head.length}'),
        if (!own) _stat(context, 'Colleagues', avg(r.peerAverages['overall']), '${r.peer.length}'),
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
