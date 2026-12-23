// Phones (< 600 px) only: the artist's Portfolio as an Instagram-style profile (docs/MOBILE_PORTFOLIO_PLAN.md).
//
// A part of portfolio_screen.dart, so it reuses that screen's own pieces exactly as they are: the grid (_Feed), Still to add
// (_StillToAdd), the rejected and sent-back sheets, the Instagram handle dialog and the reviews. Today's layout (tablets and
// desktop) is not edited; on a phone the search icon opens it as "Explore" (search, All · My Works · Other Artists, filters).
//
// One scroll: the profile header and Highlights scroll away, the tab strip stays (NestedScrollView); the tab bodies sit under the
// strip (SliverOverlapInjector, see _list). Colours, text sizes and radii come from tokens.dart (PT).
part of '../portfolio_screen.dart';

/// What shows under the tab strip.
enum _PhoneTab { grid, videos, toAdd, reviews }

class _PhonePortfolio extends ConsumerStatefulWidget {
  const _PhonePortfolio({required this.initialTab});

  /// As [ArtistPortfolioScreen.initialTab]: 2 opens Reviews; 1 (Other Artists) opens Explore over the profile.
  final int initialTab;

  @override
  ConsumerState<_PhonePortfolio> createState() => _PhonePortfolioState();
}

class _PhonePortfolioState extends ConsumerState<_PhonePortfolio> {
  late var _tab = widget.initialTab == 2 ? _PhoneTab.reviews : _PhoneTab.grid;

  /// Only the works she saved (the bookmark, in the menu).
  var _savedOnly = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialTab == 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openExplore(initialTab: 1);
      });
    }
  }

  void _select(_PhoneTab t) {
    if (t == _tab) return;
    HapticFeedback.selectionClick();
    setState(() => _tab = t);
  }

  /// Today's view, unchanged: the search, All · My Works · Other Artists, the filters, Reviews.
  Future<void> _openExplore({int initialTab = 0}) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        key: const Key('portfolio_explore_page'),
        appBar: AppBar(title: const Text('Explore')),
        body: SecureScreen(child: _Portfolio(initialTab: initialTab)),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(portfolioMeProvider);
    final me = async.value;
    return Scaffold(
      key: const Key('portfolio_screen'),
      backgroundColor: PT.ground,
      appBar: _topBar(me),
      body: async.hasError && me == null && !async.isLoading
          ? Padding(
              padding: const EdgeInsets.all(PT.gutter),
              child: AppErrorView(
                error: async.error!,
                onRetry: () => ref.invalidate(portfolioMeProvider),
              ),
            )
          : NestedScrollView(
              headerSliverBuilder: (c, _) => [
                SliverToBoxAdapter(
                  child: me == null
                      ? const _PhoneHeaderSkeleton()
                      : _PhoneHeader(me: me),
                ),
                // her Highlights: stories she keeps on her Portfolio after the 24 hours (the "New" circle is in it)
                if (me != null)
                  SliverToBoxAdapter(
                    child: HighlightsRow(employeeId: me.employeeId, mine: true),
                  ),
                SliverOverlapAbsorber(
                  handle: NestedScrollView.sliverOverlapAbsorberHandleFor(c),
                  sliver: SliverPersistentHeader(
                    pinned: true,
                    delegate: _TabStrip(
                      tab: _tab,
                      toAdd: _toAddCount(me),
                      onSelect: _select,
                    ),
                  ),
                ),
              ],
              body: KeyedSubtree(key: ValueKey(_tab), child: _body(me)),
            ),
    );
  }

  Widget _body(PortfolioMe? me) => switch (_tab) {
    _PhoneTab.grid || _PhoneTab.videos when me == null => const _GridSkeleton(),
    _PhoneTab.grid => _Feed(
      view: PortfolioView.mine,
      search: '',
      savedOnly: _savedOnly,
      onMoreOthers: _noOthers,
      nested: true,
    ),
    _PhoneTab.videos => _Feed(
      view: PortfolioView.mine,
      search: '',
      savedOnly: _savedOnly,
      onMoreOthers: _noOthers,
      nested: true,
      videosOnly: true,
    ),
    _PhoneTab.toAdd => const _ToAddTab(),
    _PhoneTab.reviews => const _PhoneReviews(),
  };

  /// Her profile shows only her works: colleagues' are in Explore.
  static void _noOthers() {}

  /// The top bar: her name; search (Explore), ＋ (Add raw + edited, once Dropbox is connected), the bell, and the menu.
  PreferredSizeWidget _topBar(PortfolioMe? me) => AppBar(
    backgroundColor: PT.ground,
    foregroundColor: PT.ink,
    surfaceTintColor: Colors.transparent,
    scrolledUnderElevation: 0,
    elevation: 0,
    automaticallyImplyLeading: false,
    titleSpacing: PT.gutter,
    title: Text(
      me?.name ?? '',
      key: const Key('portfolio_top_name'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: PT.ink,
        fontSize: PT.title,
        fontWeight: FontWeight.w700,
      ),
    ),
    actions: [
      const WorkspaceSwitchAction(),
      IconButton(
        key: const Key('portfolio_explore'),
        tooltip: 'Search, and your colleagues\' work',
        onPressed: () => _openExplore(),
        icon: const Icon(Icons.search_rounded),
      ),
      if (me != null && me.dropbox)
        IconButton(
          key: const Key('portfolio_submit'),
          tooltip: 'Submit a video to the Creative Director',
          onPressed: () => pickWorkAndSubmit(context, me),
          icon: const Icon(Icons.add_box_outlined),
        ),
      const ShellBellButton(color: PT.ink),
      IconButton(
        key: const Key('portfolio_more'),
        tooltip: 'More',
        onPressed: () => _more(me),
        icon: const Icon(Icons.menu_rounded),
      ),
      const SizedBox(width: 4),
    ],
  );

  /// The menu: saved works, the filter, Autoplay, her Instagram handle, and the app's full menu.
  Future<void> _more(PortfolioMe? me) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          key: const Key('portfolio_more_sheet'),
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('portfolio_saved'),
              leading: Icon(
                _savedOnly
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
              ),
              title: Text(_savedOnly ? 'Show all your works' : 'Saved works'),
              onTap: () {
                Navigator.pop(c);
                setState(() => _savedOnly = !_savedOnly);
              },
            ),
            ListTile(
              key: const Key('portfolio_filter'),
              leading: const Icon(Icons.tune_rounded),
              title: const Text('Filter your works'),
              onTap: () {
                Navigator.pop(c);
                showPortfolioFilters(context, tab: 0);
              },
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: PT.gutter, vertical: 8),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: PortfolioAutoplayToggle(),
              ),
            ),
            if (me != null)
              ListTile(
                key: const Key('portfolio_more_instagram'),
                leading: const Icon(Icons.alternate_email_rounded),
                title: Text(
                  me.instagram.isEmpty
                      ? 'Add your Instagram handle'
                      : 'Instagram: @${me.instagram}',
                ),
                onTap: () {
                  Navigator.pop(c);
                  _Header(me: me)._editHandle(context, ref);
                },
              ),
            ListTile(
              key: const Key('portfolio_full_menu'),
              leading: const Icon(Icons.apps_rounded),
              title: const Text('Full menu'),
              onTap: () {
                Navigator.pop(c);
                openShellDrawer(context);
              },
            ),
          ],
        ),
      ),
    ),
  );
}

/// What the To add tab counts: works still to add, rejected ones to redo, videos sent back.
int _toAddCount(PortfolioMe? me) =>
    stillToAdd(me).length +
    rejectedWorks(me).where((w) => w.rejection!.rejected).length +
    sentBackVideos(me).length;

/// A tab's list under the profile header and the pinned tab strip ([nested]: inside the NestedScrollView, starting under the
/// strip), else a plain ListView exactly as before.
Widget _list({
  Key? key,
  bool nested = false,
  required EdgeInsetsGeometry padding,
  required List<Widget> children,
}) => nested
    ? Builder(
        key: key,
        builder: (c) => CustomScrollView(
          slivers: [
            SliverOverlapInjector(
              handle: NestedScrollView.sliverOverlapAbsorberHandleFor(c),
            ),
            SliverPadding(
              padding: padding,
              sliver: SliverList.list(children: children),
            ),
          ],
        ),
      )
    : ListView(key: key, padding: padding, children: children);

// ── The profile header ──────────────────────────────────────────────────────

class _PhoneHeader extends ConsumerWidget {
  const _PhoneHeader({required this.me});
  final PortfolioMe me;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rating = me.avgClientScore;
    final role = [
      me.artistRole == 'assistant' ? 'Assistant' : 'Artist',
      if (me.skills.isNotEmpty) me.skills.map(partLabel).join(', '),
    ].join(' · ');
    return Padding(
      key: const Key('portfolio_phone_header'),
      padding: const EdgeInsets.fromLTRB(PT.gutter, 8, PT.gutter, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // her photo with her story ring: a tap offers her story, a new story, a new photo
              MyStoryAvatar(
                employeeId: me.employeeId,
                name: me.name,
                photo: me.photo,
                size: PT.avatar,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: _Stat(value: '${me.totalWorks}', label: 'Works'),
                    ),
                    Expanded(
                      child: _Stat(value: '${me.totalPosts}', label: 'Posts'),
                    ),
                    Expanded(
                      child: _Stat(
                        value: rating == null
                            ? '—'
                            : '${rating.toStringAsFixed(1)}★',
                        label: 'Rating',
                        hint: rating == null
                            ? 'No client rating yet'
                            : '${rating.toStringAsFixed(1)} stars from ${me.clientReviews} client review${me.clientReviews == 1 ? '' : 's'}',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            me.name,
            key: const Key('portfolio_name'),
            style: const TextStyle(
              color: PT.ink,
              fontSize: PT.name,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            role,
            key: const Key('portfolio_role'),
            style: const TextStyle(color: PT.muted, fontSize: PT.body),
          ),
          // her Instagram handle: a tap changes it (Team N posts that tag her join her portfolio by themselves)
          InkWell(
            key: const Key('portfolio_instagram'),
            onTap: () => _Header(me: me)._editHandle(context, ref),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: PT.tapTarget),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  me.instagram.isEmpty
                      ? 'Add your Instagram handle'
                      : '@${me.instagram}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: PT.ink,
                    fontSize: PT.body,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              if (me.dropbox) ...[
                Expanded(
                  child: _HeaderButton(
                    key: const Key('portfolio_add_raw_edited'),
                    label: 'Add work',
                    tooltip:
                        'Send your edited video and its raw clips to the Creative Director',
                    primary: true,
                    onTap: () => pickWorkAndSubmit(context, me),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: _HeaderButton(
                  key: const Key('portfolio_edit_profile'),
                  label: 'Edit profile',
                  onTap: () => _editProfile(context, ref, me),
                ),
              ),
              // her Instagram profile, through the phone's share sheet; none without a handle
              if (me.instagram.isNotEmpty) ...[
                const SizedBox(width: 6),
                Expanded(
                  child: _HeaderButton(
                    key: const Key('portfolio_share'),
                    label: 'Share',
                    tooltip: 'Share your Instagram profile',
                    onTap: () =>
                        Share.share('https://instagram.com/${me.instagram}'),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Edit profile: the two things she changes herself, her photo and her Instagram handle.
Future<void> _editProfile(
  BuildContext context,
  WidgetRef ref,
  PortfolioMe me,
) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  useSafeArea: true,
  builder: (c) => SafeArea(
    child: Column(
      key: const Key('portfolio_edit_profile_sheet'),
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          key: const Key('portfolio_edit_photo'),
          leading: const Icon(Icons.photo_camera_outlined),
          title: const Text('Change profile photo'),
          onTap: () {
            final nav = Navigator.of(c, rootNavigator: true).context;
            Navigator.pop(c);
            changeProfilePhoto(nav);
          },
        ),
        ListTile(
          key: const Key('portfolio_edit_instagram'),
          leading: const Icon(Icons.alternate_email_rounded),
          title: const Text('Instagram handle'),
          subtitle: Text(
            me.instagram.isEmpty ? 'Not added yet' : '@${me.instagram}',
          ),
          onTap: () {
            Navigator.pop(c);
            _Header(me: me)._editHandle(context, ref);
          },
        ),
        const SizedBox(height: 8),
      ],
    ),
  ),
);

/// One of the three numbers: the value over its label.
class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, this.hint});
  final String value, label;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final body = Semantics(
      label: hint ?? '$value $label',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                color: PT.ink,
                fontSize: PT.stat,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: const TextStyle(color: PT.ink, fontSize: PT.statLabel),
            ),
          ),
        ],
      ),
    );
    return hint == null ? body : Tooltip(message: hint!, child: body);
  }
}

/// A header button: maroon for the main one, light grey for the rest; the label shrinks to fit at large text.
class _HeaderButton extends StatelessWidget {
  const _HeaderButton({
    super.key,
    required this.label,
    required this.onTap,
    this.tooltip,
    this.primary = false,
  });
  final String label;
  final String? tooltip;
  final bool primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: primary ? PT.maroon : PT.buttonFill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PT.buttonRadius),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: PT.buttonHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    color: primary ? PT.ground : PT.ink,
                    fontSize: PT.buttonText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Semantics(
      button: true,
      child: tooltip == null
          ? button
          : Tooltip(message: tooltip!, child: button),
    );
  }
}

// ── The tab strip ───────────────────────────────────────────────────────────

class _TabStrip extends SliverPersistentHeaderDelegate {
  _TabStrip({required this.tab, required this.toAdd, required this.onSelect});
  final _PhoneTab tab;
  final int toAdd;
  final ValueChanged<_PhoneTab> onSelect;

  static const _tabs = [
    (
      _PhoneTab.grid,
      'portfolio_tab_works',
      Icons.grid_on_rounded,
      'Your works',
    ),
    (
      _PhoneTab.videos,
      'portfolio_tab_videos',
      Icons.smart_display_outlined,
      'Your videos',
    ),
    (
      _PhoneTab.toAdd,
      'portfolio_tab_to_add',
      Icons.add_photo_alternate_outlined,
      'To add',
    ),
    (
      _PhoneTab.reviews,
      'portfolio_tab_reviews',
      Icons.star_border_rounded,
      'Reviews',
    ),
  ];

  @override
  double get minExtent => PT.tabHeight;
  @override
  double get maxExtent => PT.tabHeight;

  @override
  bool shouldRebuild(_TabStrip old) =>
      old.tab != tab || old.toAdd != toAdd || old.onSelect != onSelect;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => Material(
    color: PT.ground,
    child: DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: PT.hairline)),
      ),
      child: Row(
        children: [
          for (final (t, key, icon, label) in _tabs)
            Expanded(
              child: _TabButton(
                key: Key(key),
                icon: icon,
                label: t == _PhoneTab.toAdd && toAdd > 0
                    ? '$label ($toAdd)'
                    : label,
                count: t == _PhoneTab.toAdd ? toAdd : 0,
                selected: t == tab,
                onTap: () => onSelect(t),
              ),
            ),
        ],
      ),
    ),
  );
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    super.key,
    required this.icon,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    excludeSemantics: true,
    child: Tooltip(
      message: label,
      child: InkWell(
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? PT.maroon : Colors.transparent,
                width: 1.5,
              ),
            ),
          ),
          child: Center(
            child: Badge(
              isLabelVisible: count > 0,
              backgroundColor: PT.alert,
              textColor: PT.onAlert,
              label: Text('$count'),
              child: Icon(
                icon,
                size: 26,
                color: selected ? PT.maroon : PT.muted,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

// ── The tabs ────────────────────────────────────────────────────────────────

/// To add: what she owes — videos sent back, works rejected, works with no finished photo or video yet. Each opens what it did
/// before (the sent-back video, the rejected list, the work).
class _ToAddTab extends ConsumerWidget {
  const _ToAddTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(portfolioMeProvider).value;
    final toAdd = stillToAdd(me);
    final rejected = rejectedWorks(me);
    final toRedo = rejected.where((w) => w.rejection!.rejected).length;
    final sentBack = sentBackVideos(me);
    return _list(
      key: const Key('portfolio_to_add_tab'),
      nested: true,
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        if (sentBack.isNotEmpty)
          _ToAddRow(
            key: const Key('portfolio_sent_back_pill'),
            icon: Icons.lock_rounded,
            color: PT.alert,
            title: 'Sent back to you (${sentBack.length})',
            subtitle:
                'Videos the Creative Director sent back — upload a new version',
            onTap: () => sentBack.length == 1
                ? showMySubmission(
                    context,
                    post: sentBack.first.post,
                    client: sentBack.first.work.client,
                  )
                : _showSentBack(context),
          ),
        if (rejected.isNotEmpty)
          _ToAddRow(
            key: const Key('portfolio_rejected_pill'),
            icon: Icons.report_gmailerrorred_rounded,
            color: toRedo > 0 ? PT.alert : PT.muted,
            title: toRedo > 0
                ? 'Rejected ($toRedo)'
                : 'Sent again (${rejected.length})',
            subtitle:
                'Works the Artist Head rejected — out of the portfolio until they are accepted',
            onTap: () => _showRejected(context),
          ),
        if (toAdd.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(PT.gutter, 14, PT.gutter, 0),
            child: _StillToAdd(works: toAdd),
          ),
        if (sentBack.isEmpty && rejected.isEmpty && toAdd.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 48, 32, 32),
            child: Text(
              'Nothing to add — every work of the last $kStillToAddDays days has its photos.',
              key: const Key('portfolio_nothing_to_add'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: PT.muted, fontSize: PT.body),
            ),
          ),
      ],
    );
  }
}

class _ToAddRow extends StatelessWidget {
  const _ToAddRow({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final Color color;
  final String title, subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: PT.hairline)),
    ),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: PT.gutter,
        vertical: 4,
      ),
      leading: Icon(icon, color: color),
      title: Text(
        title,
        style: const TextStyle(
          color: PT.ink,
          fontSize: PT.name,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: PT.muted, fontSize: PT.small),
      ),
      trailing: const Icon(Icons.chevron_right_rounded, color: PT.muted),
      onTap: onTap,
    ),
  );
}

/// Reviews: the clients' and the Artist Head's, as on the wide screen.
class _PhoneReviews extends ConsumerWidget {
  const _PhoneReviews();

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(myReviewsProvider)
      .when(
        loading: () => _list(
          nested: true,
          padding: const EdgeInsets.all(32),
          children: const [Center(child: CircularProgressIndicator())],
        ),
        error: (e, _) => _list(
          nested: true,
          padding: const EdgeInsets.all(PT.gutter),
          children: [
            AppErrorView(
              error: e,
              onRetry: () => ref.invalidate(myReviewsProvider),
            ),
          ],
        ),
        data: (r) => ReviewsList(reviews: r, own: true, nested: true),
      );
}

// ── Loading ─────────────────────────────────────────────────────────────────

class _PhoneHeaderSkeleton extends StatelessWidget {
  const _PhoneHeaderSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget bar(double width) => Container(
      width: width,
      height: 12,
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        color: PT.skeleton,
        borderRadius: BorderRadius.circular(PT.buttonRadius),
      ),
    );
    return Padding(
      key: const Key('portfolio_header_loading'),
      padding: const EdgeInsets.fromLTRB(PT.gutter, 8, PT.gutter, 12),
      child: Row(
        children: [
          Container(
            width: PT.avatar,
            height: PT.avatar,
            decoration: const BoxDecoration(
              color: PT.skeleton,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [bar(160), bar(110), bar(140)],
            ),
          ),
        ],
      ),
    );
  }
}

/// Grey tiles in the grid's shape while her works load.
class _GridSkeleton extends StatelessWidget {
  const _GridSkeleton();

  @override
  Widget build(BuildContext context) => _list(
    key: const Key('portfolio_grid_loading'),
    nested: true,
    padding: EdgeInsets.zero,
    children: [
      FeedGrid(
        children: [
          for (var i = 0; i < 9; i++)
            const AspectRatio(
              aspectRatio: FeedTile.aspect,
              child: ColoredBox(color: PT.skeleton),
            ),
        ],
      ),
    ],
  );
}
