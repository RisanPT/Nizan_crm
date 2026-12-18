import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/features/portfolio/presentation/reel_style.dart';
import 'package:nizan_crm/features/portfolio/presentation/tile_preview.dart';

/// One tile of the portfolio grid, drawn as Instagram draws a reel on a profile's Reels tab: a 9:16 picture (a video's own frame —
/// services/videoThumbs.js), square corners, and nothing over it but what Instagram puts there — at the bottom left its outline play
/// mark with the views (a video). Whose work it is — the bride ([byline], on the artist's own work and in the gallery) or the artists
/// ([caption], on a colleague's — never her bride) — is NOT written on the tile (2026-12-04: "remove the name keep only views like
/// instagram"); it is read out to a screen reader, and the player and the work show it. [showName] writes it after all, where the
/// tile is not in a grid (a work's own files, named by their title). A [badge] ("Photos due") sits top right where Instagram pins.
/// [previewId] = a Dropbox video's id: with Autoplay on, its muted preview plays over the picture ([TilePreview]). A long press (a
/// right click) opens [menu].
class FeedTile extends StatefulWidget {
  const FeedTile({
    super.key,
    required this.picture,
    this.video = false,
    this.views = 0,
    this.byline = '',
    this.caption = '',
    this.badge,
    this.badgeColor,
    this.menu = const [],
    this.onTap,
    this.previewId = '',
    this.showName = false,
    this.locked = false,
    this.pending = false,
  });
  final String picture, byline, caption, previewId;
  final bool video;

  /// Sent back to her by the Creative Director: the picture blurred under a lock (no preview plays).
  final bool locked;

  /// Hers, waiting for the Creative Director: dimmed under a ring at 90% ([WaitingOverlay]) — no preview, no play mark; it plays once
  /// approved.
  final bool pending;

  /// Write [byline] / [caption] on the tile (off in the grids, as on Instagram).
  final bool showName;

  /// Instagram's count (0 = none shown — a Dropbox file has none).
  final int views;
  final String? badge;
  final Color? badgeColor;
  final List<({String label, IconData icon, VoidCallback onTap})> menu;
  final VoidCallback? onTap;

  static final _n = NumberFormat.compact();

  /// Instagram's reel shape.
  static const aspect = 9 / 16;

  @override
  State<FeedTile> createState() => _FeedTileState();
}

class _FeedTileState extends State<FeedTile> {
  bool _down = false, _hover = false;

  Future<void> _showMenu(Offset at) async {
    final menu = widget.menu;
    if (menu.isEmpty) return;
    final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
    final i = await showMenu<int>(
      context: context,
      position: RelativeRect.fromRect(overlay.globalToLocal(at) & const Size(1, 1), Offset.zero & overlay.size),
      items: [
        for (final (i, m) in menu.indexed)
          PopupMenuItem(
            value: i,
            child: Row(children: [Icon(m.icon, size: 18), const SizedBox(width: 10), Text(m.label)]),
          ),
      ],
    );
    if (i != null && i < menu.length) menu[i].onTap();
  }

  void _pressed(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    // Instagram's white figures with a soft shadow, readable on any frame
    const shadow = [Shadow(blurRadius: 4, color: Color(0x99000000), offset: Offset(0, 0.5))];
    final who = w.byline.isNotEmpty ? w.byline : w.caption;
    // what is written on it: the views (Instagram's), and the name only where asked
    final shownWho = w.showName ? who : '';
    return Semantics(
      button: w.onTap != null,
      label: [
        w.video ? 'Video' : 'Photo',
        if (who.isNotEmpty) who,
        if (w.views > 0) '${FeedTile._n.format(w.views)} views',
        if (w.badge != null) w.badge!,
        if (w.locked) 'locked',
        if (w.pending) 'waiting for the Creative Director',
      ].join(', '),
      child: MouseRegion(
        cursor: w.onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: w.onTap,
          onTapDown: (_) => _pressed(true),
          onTapUp: (_) => _pressed(false),
          onTapCancel: () => _pressed(false),
          onLongPressStart: w.menu.isEmpty ? null : (d) => _showMenu(d.globalPosition),
          onSecondaryTapUp: w.menu.isEmpty ? null : (d) => _showMenu(d.globalPosition),
          child: AspectRatio(
            aspectRatio: FeedTile.aspect,
            child: ColoredBox(
              color: Reel.tile,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AnimatedScale(
                    scale: _down ? 0.97 : 1,
                    duration: const Duration(milliseconds: 350),
                    curve: const Cubic(0.22, 1, 0.36, 1),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (w.picture.isEmpty)
                          NoPicture(video: w.video)
                        else if (w.locked)
                          ClipRect(
                            child: ImageFiltered(
                              imageFilter: ImageFilter.blur(sigmaX: 9, sigmaY: 9, tileMode: TileMode.decal),
                              child: Image.network(w.picture, fit: BoxFit.cover, errorBuilder: (_, _, _) => NoPicture(video: w.video)),
                            ),
                          )
                        else
                          Image.network(
                            w.picture,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => NoPicture(video: w.video),
                          ),
                        if (w.locked)
                          const IgnorePointer(
                            child: ColoredBox(
                              color: Color(0x59000000),
                              child: Center(child: Icon(Icons.lock_rounded, key: Key('feed_locked'), color: Colors.white, size: 28)),
                            ),
                          )
                        else if (w.pending)
                          const IgnorePointer(child: WaitingOverlay())
                        else if (w.previewId.isNotEmpty)
                          Positioned.fill(
                            child: TilePreview(key: ValueKey('preview_${w.previewId}'), itemId: w.previewId),
                          ),
                      ],
                    ),
                  ),
                  // a faint shade along the bottom edge only, as on Instagram
                  if (w.video || w.views > 0 || shownWho.isNotEmpty)
                    const Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 52,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [Color(0x73000000), Color(0x00000000)],
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (_hover && w.onTap != null) const IgnorePointer(child: ColoredBox(color: Color(0x1A000000))),
                  // where Instagram puts its pin: a small dark tag, its dot in the badge colour ("Photos due")
                  if (w.badge != null)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Container(
                        key: const Key('feed_badge'),
                        padding: const EdgeInsets.fromLTRB(6, 3, 7, 3),
                        decoration: BoxDecoration(color: const Color(0x8C000000), borderRadius: BorderRadius.circular(6)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(color: w.badgeColor ?? Reel.amber, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            w.badge!,
                            style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w600, height: 1.2),
                          ),
                        ]),
                      ),
                    ),
                  // bottom left, as on Instagram's Reels tab: ▷ 12.3K (and the name, where asked)
                  if (w.video || w.views > 0 || shownWho.isNotEmpty)
                    Positioned(
                      left: 7,
                      right: 6,
                      bottom: 7,
                      child: Row(
                        children: [
                          if (w.video && !w.pending) ...[
                            const ReelPlayMark(key: Key('feed_play')),
                            const SizedBox(width: 4),
                          ],
                          if (w.views > 0)
                            Text(
                              FeedTile._n.format(w.views),
                              key: const Key('feed_views'),
                              style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600, height: 1.1, shadows: shadow),
                            ),
                          if (w.views > 0 && shownWho.isNotEmpty) const SizedBox(width: 6),
                          if (shownWho.isNotEmpty)
                            Flexible(
                              child: Text(
                                shownWho,
                                key: w.byline.isNotEmpty ? const Key('feed_byline') : const Key('feed_caption'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: w.views > 0 ? const Color(0xE6FFFFFF) : Colors.white,
                                  fontSize: 12,
                                  fontWeight: w.views > 0 ? FontWeight.w500 : FontWeight.w600,
                                  height: 1.1,
                                  shadows: shadow,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  // a mouse has no long press: ⋮ shows while it is over the tile
                  if (w.menu.isNotEmpty)
                    Positioned(
                      left: 2,
                      top: 2,
                      child: AnimatedOpacity(
                        opacity: _hover ? 1 : 0,
                        duration: const Duration(milliseconds: 150),
                        child: IgnorePointer(
                          ignoring: !_hover,
                          child: Builder(
                            builder: (b) => IconButton(
                              tooltip: 'More',
                              visualDensity: VisualDensity.compact,
                              color: Colors.white,
                              icon: const Icon(Icons.more_horiz_rounded, shadows: shadow),
                              onPressed: () {
                                final box = b.findRenderObject()! as RenderBox;
                                _showMenu(box.localToGlobal(box.size.bottomLeft(Offset.zero)));
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Instagram's play mark on a reel tile: a right-pointing triangle drawn as a rounded white outline (not a filled button), with a
/// soft shadow so it reads on a bright frame.
class ReelPlayMark extends StatelessWidget {
  const ReelPlayMark({super.key, this.size = 15});
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(size * 0.86, size), painter: _PlayMarkPainter());
}

class _PlayMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final stroke = s.height * 0.13;
    final h = stroke / 2;
    final path = Path()
      ..moveTo(h, h)
      ..lineTo(s.width - h, s.height / 2)
      ..lineTo(h, s.height - h)
      ..close();
    final shade = Paint()
      ..color = const Color(0x66000000)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke + 1
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5);
    canvas.drawPath(path.shift(const Offset(0, 0.5)), shade);
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _PlayMarkPainter old) => false;
}

/// A tile with no picture of its own yet (a video's is being made; a picture that did not load): the dark tile with what it is — no
/// stand-in card.
class NoPicture extends StatelessWidget {
  const NoPicture({super.key, this.video = false});
  final bool video;
  @override
  Widget build(BuildContext context) => ColoredBox(
    key: const Key('feed_no_picture'),
    color: Reel.tile,
    child: Center(child: Icon(video ? Icons.movie_outlined : Icons.image_outlined, size: 34, color: Color(0x42000000))),
  );
}

/// Instagram's Explore grid: three across, edge to edge with a hairline between, at most [maxWidth] wide (centred on a wide screen).
class FeedGrid extends StatelessWidget {
  const FeedGrid({super.key, required this.children, this.maxWidth = 935});
  final List<Widget> children;
  final double maxWidth;
  static const gap = 1.5;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final width = math.min(c.maxWidth, maxWidth);
      // a hair under a third, so rounding never pushes the third tile to the next row
      final w = ((width - gap * 2) / 3 * 100).floorToDouble() / 100;
      return Center(
        child: SizedBox(
          width: width,
          child: Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [for (final t in children) SizedBox(width: w, child: t)],
          ),
        ),
      );
    },
  );
}

/// A video of hers waiting for the Creative Director, as she sees it: the picture dimmed under a ring at 90% and the words — the upload
/// is done, the approval is the last bit; it plays once the Creative Director approves it (the user, 2026-12-16: "show the 90% like
/// uploading … only play when the creative director approved"). The server will not play it for her meanwhile (backend
/// utils/portfolioSubmission.js artistMayPlay).
class WaitingOverlay extends StatelessWidget {
  const WaitingOverlay({super.key, this.label = 'Waiting for CD'});
  final String label;

  /// Where the ring stands.
  static const progress = 0.9;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) {
          final ring = math.min(56.0, math.max(30.0, c.maxWidth * 0.38));
          final big = ring > 40;
          return ColoredBox(
            key: const Key('feed_waiting'),
            color: const Color(0x99000000),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox.square(
                    dimension: ring,
                    child: Stack(fit: StackFit.expand, children: [
                      CircularProgressIndicator(
                        value: progress,
                        strokeWidth: big ? 4 : 3,
                        strokeCap: StrokeCap.round,
                        color: Colors.white,
                        backgroundColor: Colors.white24,
                      ),
                      Center(
                        child: Text(
                          '${(progress * 100).round()}%',
                          key: const Key('feed_waiting_percent'),
                          style: TextStyle(color: Colors.white, fontSize: big ? 14 : 11, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ]),
                  ),
                  // the words where the tile has room for them
                  if (c.maxHeight > ring + 36) ...[
                    const SizedBox(height: 8),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700, height: 1.2),
                    ),
                  ],
                ]),
              ),
            ),
          );
        },
      );
}
