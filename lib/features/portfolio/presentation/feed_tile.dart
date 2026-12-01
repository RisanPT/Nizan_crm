import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/theme/crm_theme.dart';

/// One tile of the portfolio's Instagram-style feed: a tall picture (the Team N card when there is none yet), the reel mark, the views
/// and likes over the picture, a title and a line under it, and a ⋮ menu. [badge] marks something to do ("Photos due").
class FeedTile extends StatelessWidget {
  const FeedTile({
    super.key,
    required this.picture,
    required this.title,
    this.subtitle = '',
    this.video = false,
    this.views = 0,
    this.likes,
    this.badge,
    this.badgeColor,
    this.menu = const [],
    this.onTap,
  });
  final String picture, title, subtitle;
  final bool video;
  final int views;

  /// null = not on Instagram yet (no figures shown)
  final int? likes;
  final String? badge;
  final Color? badgeColor;
  final List<({String label, IconData icon, VoidCallback onTap})> menu;
  final VoidCallback? onTap;

  static final _n = NumberFormat.compact();

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    const white = TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700, shadows: [Shadow(blurRadius: 6, color: Colors.black45)]);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: AspectRatio(
            aspectRatio: 0.64,
            child: Stack(fit: StackFit.expand, children: [
              if (picture.isEmpty) const TeamNCard() else Image.network(picture, fit: BoxFit.cover, errorBuilder: (_, _, _) => const TeamNCard()),
              // the figures read on any picture
              if (likes != null)
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 70,
                  child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0x99000000)]))),
                ),
              if (video) const Positioned(right: 10, top: 10, child: Icon(Icons.smart_display_rounded, color: Colors.white, size: 24, shadows: [Shadow(blurRadius: 6, color: Colors.black45)])),
              if (badge != null)
                Positioned(
                  left: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: badgeColor ?? crm.warning, borderRadius: BorderRadius.circular(20)),
                    child: Text(badge!, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                  ),
                ),
              if (likes != null)
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 9,
                  child: Row(children: [
                    if (views > 0) ...[const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 20), const SizedBox(width: 2), Text(_n.format(views), style: white)],
                    const Spacer(),
                    const Icon(Icons.favorite_border_rounded, color: Colors.white, size: 18),
                    const SizedBox(width: 4),
                    Text(_n.format(likes), style: white),
                  ]),
                ),
            ]),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(6, 8, 0, 0),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              if (subtitle.isNotEmpty) Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: crm.textSecondary)),
            ]),
          ),
          if (menu.isNotEmpty)
            SizedBox(
              width: 28,
              height: 32,
              child: PopupMenuButton<int>(
                padding: EdgeInsets.zero,
                tooltip: 'More',
                icon: Icon(Icons.more_vert_rounded, size: 20, color: crm.textSecondary),
                onSelected: (i) => menu[i].onTap(),
                itemBuilder: (_) => [
                  for (final (i, m) in menu.indexed) PopupMenuItem(value: i, child: Row(children: [Icon(m.icon, size: 18), const SizedBox(width: 10), Text(m.label)])),
                ],
              ),
            ),
        ]),
      ),
    ]);
  }
}

/// The Team N card a work shows until it has a picture on Instagram.
class TeamNCard extends StatelessWidget {
  const TeamNCard({super.key});
  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF6E1424), Color(0xFF2B060D)])),
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Team N', style: TextStyle(color: Color(0xFFF3E6E0), fontSize: 26, fontFamily: 'serif', fontWeight: FontWeight.w500)),
            SizedBox(height: 6),
            Text('MAKEOVERS', style: TextStyle(color: Color(0xCCF3E6E0), fontSize: 9, letterSpacing: 3, fontWeight: FontWeight.w600)),
          ]),
        ),
      );
}

/// The feed: tiles in rows of 2 (phone) to 4 (wide screen), each the same width.
class FeedGrid extends StatelessWidget {
  const FeedGrid({super.key, required this.children, this.minTile = 240});
  final List<Widget> children;
  final double minTile;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        const gap = 14.0;
        final per = ((c.maxWidth + gap) / (minTile + gap)).floor().clamp(2, 4);
        final w = (c.maxWidth - gap * (per - 1)) / per;
        return Wrap(spacing: gap, runSpacing: 18, children: [for (final t in children) SizedBox(width: w, child: t)]);
      });
}
