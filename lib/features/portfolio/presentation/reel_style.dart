import 'package:flutter/material.dart';

import 'package:nizan_crm/core/theme/crm_theme.dart';

// THE INSTAGRAM LOOK of the Artist Gallery and the artists' portfolios, in the app's own light colours: a white screen, an
// edge-to-edge grid of tall tiles three across (feed_tile.dart), soft grey pills with the selected one in the brand maroon, and
// Reels-style full-screen playback (video_player_view.dart — the one dark place, as on Instagram).

/// The colours of the look.
abstract final class Reel {
  static const ground = Color(0xFFFFFFFF);
  static const tile = Color(0xFFEFEBEC);
  static const pill = Color(0xFFF3EFF0);
  static const pillHover = Color(0xFFE9E3E5);
  static const muted = Color(0xFF857E80);
  static const soft = Color(0xFF2A2326);
  static const ink = Color(0xFF1A1517);
  static const amber = Color(0xFFF59E0B);
  static const amberInk = Color(0xFF92400E);
  static const amberWash = Color(0xFFFEF3C7);
  // a note pinned on a video (its mark on the bar, its caption) — bright on the dark video; [pinInk] on white
  static const pin = Color(0xFFFACC15);
  static const pinInk = Color(0xFFA16207);
  static const green = Color(0xFF047857);
  static const greenWash = Color(0xFFD1FAE5);
  static const red = Color(0xFFDC2626);
  static const redInk = Color(0xFF991B1B);
  static const redWash = Color(0xFFFEE2E2);
  static const line = Color(0x14000000);

  /// The player's accent (on black).
  static const rose = Color(0xFFFDA4AF);

  /// The ring round an avatar (Instagram's story ring).
  static const ring = LinearGradient(begin: Alignment.bottomLeft, end: Alignment.topRight, colors: [Color(0xFFFBBF24), Color(0xFFF43F5E), Color(0xFF9333EA)]);
}

/// A rounded pill: the brand colour with white text when [selected], soft grey otherwise ([tone] colours its text and [fill] its
/// ground — amber for "to do").
class ReelPill extends StatelessWidget {
  const ReelPill({super.key, required this.label, this.icon, this.trailing, this.selected = false, this.tone, this.fill, this.dot, this.onTap, this.tooltip});
  final String label;
  final IconData? icon, trailing;
  final bool selected;
  final Color? tone, fill;

  /// A small dot before the label ("to do").
  final Color? dot;
  final VoidCallback? onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : tone ?? Reel.soft;
    final pill = Material(
      color: selected ? context.crmColors.primary : fill ?? Reel.pill,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        hoverColor: selected ? Colors.white12 : const Color(0x0A000000),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(icon == null ? 14 : 11, 8, trailing == null ? 14 : 10, 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 16, color: fg), const SizedBox(width: 6)],
              if (dot != null) ...[
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg),
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 4), Icon(trailing, size: 17, color: fg)],
            ],
          ),
        ),
      ),
    );
    return tooltip == null ? pill : Tooltip(message: tooltip, child: pill);
  }
}

/// A round avatar with the ring round it: a picture, or initials.
class ReelAvatar extends StatelessWidget {
  const ReelAvatar({super.key, this.photo = '', required this.name, this.size = 34});
  final String photo, name;
  final double size;

  /// "Nihala, Amina K" → "NA"; nothing → "TN" (Team N).
  static String initials(String name) {
    final words = name.split(RegExp(r'[\s,]+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return 'TN';
    return words.take(2).map((w) => w[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(size * 0.045 + 0.5),
    decoration: const BoxDecoration(shape: BoxShape.circle, gradient: Reel.ring),
    child: Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF7F1D2E),
        border: Border.all(color: Colors.white, width: size * 0.03 + 0.5),
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: photo.isNotEmpty ? Image.network(photo, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, _, _) => _letters()) : _letters(),
    ),
  );

  Widget _letters() => Text(
    initials(name),
    style: TextStyle(color: Colors.white, fontSize: size * 0.32, fontWeight: FontWeight.w800),
  );
}
