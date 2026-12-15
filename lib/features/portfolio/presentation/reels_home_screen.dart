import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:go_router/go_router.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/artist_gallery_screen.dart' show galleryPlayItem;
import 'package:nizan_crm/features/portfolio/presentation/submit_work_sheet.dart';
import 'package:nizan_crm/features/portfolio/presentation/tile_preview.dart' show portfolioAutoplayProvider;
import 'package:nizan_crm/features/portfolio/presentation/video_player_view.dart';
import 'package:nizan_crm/features/portfolio/presentation/work_detail_sheet.dart' show portfolioLinkOpenerProvider;
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';

// THE ARTIST LOGIN'S FIRST SCREEN (the user, 2026-12-09: "first start screen was portfolio screen and play video then menu button click
// then show complete app"): every artist's finished videos, full screen, one after another — the LAST UPLOADED first — her own and her
// colleagues' (as Other Artists shows them: never the bride). It starts muted; swipe up (the wheel, ↓) for the next. Top left ☰ opens the
// whole app's menu (the shell's drawer — main_layout.dart gives /reels no app bar and no bottom bar); while it is open the video waits.
// Nothing to show (no videos yet, or not hers to open) → Home, as before. Her videos the Creative Director SENT BACK to her come first,
// locked (blurred, with why) — never played by themselves — with Upload new version (2026-12-10).

/// The shell's menu is open over Reels: the video waits (main_layout.dart sets it from the drawer).
/// autoDispose: gone with the screen, so a menu left open when she went elsewhere never keeps the next visit waiting.
final reelsMenuOpenProvider = StateProvider.autoDispose<bool>((ref) => false);

class ReelsHomeScreen extends ConsumerStatefulWidget {
  const ReelsHomeScreen({super.key});

  @override
  ConsumerState<ReelsHomeScreen> createState() => _ReelsHomeScreenState();
}

class _ReelsHomeScreenState extends ConsumerState<ReelsHomeScreen> {
  final _posts = <OthersPost>[];
  int _page = 0;
  bool _hasMore = true, _loading = false;
  Object? _error;

  /// A new version went: the player starts again without that one (a new key — its own place in the list is gone).
  int _round = 0;

  @override
  void initState() {
    super.initState();
    _more();
  }

  /// The next page; the first one decides: nothing → Home.
  Future<void> _more() async {
    if (_loading || !_hasMore) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final next = await ref.read(portfolioServiceProvider).reels(page: _page + 1);
      if (!mounted) return;
      final seen = {for (final p in _posts) p.id};
      setState(() {
        _page = next.page < 1 ? _page + 1 : next.page;
        _hasMore = next.hasMore;
        _posts.addAll(next.posts.where((p) => p.isVideo && seen.add(p.id)));
        _loading = false;
      });
      if (_posts.isEmpty) _home();
    } catch (e) {
      if (!mounted) return;
      // not hers to open (a login without an artist profile): Home, as before
      if (_posts.isEmpty && errorKind(e) == 2) return _home();
      setState(() {
        _loading = false;
        _error = e;
      });
    }
  }

  void _home() => context.go('/');

  /// A new version of a video sent back to her: once it went, it waits for the Creative Director — out of her Reels.
  Future<void> _newVersion(OthersPost p) async {
    final sent = await showSubmitWorkSheet(
      context,
      SubmitTarget.newVersion(itemId: p.id, bookingId: p.bookingId, day: p.workDay, version: p.version, title: p.title, sentBack: p.sentBack),
    );
    if (!sent || !mounted) return;
    setState(() {
      _posts.removeWhere((x) => x.id == p.id);
      _round++;
    });
    if (_posts.isEmpty) _home();
  }

  void _openMenu() => Scaffold.maybeOf(context)?.openDrawer();

  @override
  Widget build(BuildContext context) {
    if (_posts.isEmpty) {
      return Material(
        key: const Key('reels_home'),
        color: Colors.black,
        child: Stack(
          children: [
            Center(
              child: _error != null
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      // the app's own error card, on a light card over the black
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Material(
                          color: Theme.of(context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(16),
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: AppErrorView(key: const Key('reels_error'), error: _error, onRetry: _more),
                          ),
                        ),
                      ),
                    )
                  : const CircularProgressIndicator(key: Key('reels_loading'), color: Colors.white, strokeWidth: 3),
            ),
            Positioned(
              top: 0,
              left: 0,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: IconButton(
                    key: const Key('player_menu'),
                    tooltip: 'Menu',
                    color: Colors.white,
                    onPressed: _openMenu,
                    icon: const Icon(Icons.menu_rounded),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    final opener = ref.read(portfolioLinkOpenerProvider);
    return KeyedSubtree(
      key: const Key('reels_home'),
      child: VideoPlayerView(
        key: ValueKey('reels_$_round'),
        items: [for (final p in _posts) galleryPlayItem(p, opener: opener, onNewVersion: p.locked ? () => _newVersion(p) : null)],
        onMenu: _openMenu,
        startMuted: true,
        advance: ref.watch(portfolioAutoplayProvider),
        saving: true,
        active: !ref.watch(reelsMenuOpenProvider),
        onNearEnd: _hasMore && _error == null ? _more : null,
      ),
    );
  }
}
