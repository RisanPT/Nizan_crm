import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/features/portfolio/data/submission_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/reel_style.dart';

// A video the Creative Director SENT BACK to its artist (the user, 2026-12-10: "blur or lock the video for artist to resubmit or request
// to reedit"): only she sees it — first in her Reels, blurred under a lock, with what to change — till a new version is approved.
// Nobody else sees it at all (the server never sends it to them).

/// "5 Dec" (the year when it is not this one).
String sentBackDay(DateTime? at) {
  if (at == null) return '';
  return DateFormat(at.year == DateTime.now().year ? 'd MMM' : 'd MMM y').format(at);
}

/// A pinned note's moment and words, as one row — the moment in a pill; a tap ([onTap]) plays it from there.
class PinRow extends StatelessWidget {
  const PinRow({super.key, required this.pin, this.onTap, this.dark = false, this.trailing});
  final PinNote pin;
  final VoidCallback? onTap;

  /// Over the blurred video (white text) — else on a light card.
  final bool dark;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(5, 2, 8, 2),
            decoration: BoxDecoration(color: dark ? Reel.pin : Reel.amberWash, borderRadius: BorderRadius.circular(20)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(onTap != null ? Icons.play_arrow_rounded : Icons.push_pin_rounded, size: 14, color: dark ? Reel.ink : Reel.pinInk),
                const SizedBox(width: 2),
                Text(
                  pin.label,
                  style: TextStyle(
                    color: dark ? Reel.ink : Reel.pinInk,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Text(pin.note, style: TextStyle(color: dark ? Colors.white : Reel.soft, fontSize: 13, height: 1.35)),
            ),
          ),
          ?trailing,
        ],
      ),
    );
    if (onTap == null) return row;
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(8), child: row);
  }
}

/// A sent-back video as its artist sees it in Reels: its picture blurred under a lock, who sent it back and when, what to do (re-edit it
/// / send a new one), the reasons, the note and the notes pinned on the video (a tap on one plays it from there — [onWatchAt]) — with
/// Upload new version and Watch it. [topInset] leaves room for the player's top bar.
class LockedCover extends StatelessWidget {
  const LockedCover({
    super.key,
    required this.picture,
    this.sentBack,
    this.version = 1,
    this.title = '',
    this.onNewVersion,
    this.onWatch,
    this.onWatchAt,
    this.topInset = 0,
  });
  final String picture, title;
  final SendBack? sentBack;
  final int version;
  final VoidCallback? onNewVersion, onWatch;
  final void Function(Duration at)? onWatchAt;
  final double topInset;

  @override
  Widget build(BuildContext context) {
    final sb = sentBack;
    final by = [if ((sb?.byName ?? '').isNotEmpty) sb!.byName, sentBackDay(sb?.at)].where((t) => t.isNotEmpty).join(' · ');
    const glass = Color(0x24FFFFFF);
    const edge = Color(0x33FFFFFF);
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Colors.black),
        if (picture.isNotEmpty)
          ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 24, sigmaY: 24, tileMode: TileMode.decal),
            child: Image.network(
              picture,
              key: const Key('locked_picture'),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        const ColoredBox(color: Color(0xA6000000)),
        // NOT a scroll view: it sits on a page of the Reels player (a vertical PageView) — an inner scroll would take her swipe up and she
        // could not move on to the next reel on a phone. It fits instead: a long note / many pins are cut short here ("See all" opens
        // them in full), and on a very small screen the whole card is drawn a little smaller.
        SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(22, topInset + 8, 22, 24),
            child: LayoutBuilder(
              builder: (context, box) => Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: box.maxWidth.isFinite ? (box.maxWidth < 400 ? box.maxWidth : 400) : 400,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: glass,
                            shape: BoxShape.circle,
                            border: Border.all(color: edge),
                          ),
                          child: const Icon(Icons.lock_rounded, color: Colors.white, size: 30),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Sent back to you',
                          key: Key('locked_title'),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800),
                        ),
                        if (title.isNotEmpty || version > 1)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              [if (title.isNotEmpty) title, 'version $version'].join(' · '),
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                          ),
                        const SizedBox(height: 6),
                        const Text(
                          'Only you see it. It stays out of Reels till the Creative Director approves your new version.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.35),
                        ),
                        if (sb != null) ...[
                          const SizedBox(height: 14),
                          Container(
                            key: const Key('locked_kind'),
                            padding: const EdgeInsets.fromLTRB(10, 5, 12, 5),
                            decoration: BoxDecoration(color: Reel.red, borderRadius: BorderRadius.circular(20)),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(sb.newVideo ? Icons.video_call_rounded : Icons.content_cut_rounded, size: 16, color: Colors.white),
                                const SizedBox(width: 6),
                                Text(
                                  sb.kindLabel,
                                  style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                          if (sb.reasons.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final r in sb.reasons)
                                  Container(
                                    key: Key('locked_reason_${r.key}'),
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: glass,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(color: edge),
                                    ),
                                    child: Text(
                                      r.label,
                                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                          if (sb.marks.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Container(
                              key: const Key('locked_pins'),
                              width: double.infinity,
                              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                              decoration: BoxDecoration(
                                color: glass,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: edge),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    onWatchAt != null ? 'On the video — tap one to watch from there' : 'On the video',
                                    style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 2),
                                  for (final (n, m) in sb.marks.take(kLockedPinsShown).indexed)
                                    PinRow(
                                      key: Key('locked_pin_$n'),
                                      pin: m,
                                      dark: true,
                                      onTap: onWatchAt == null ? null : () => onWatchAt!(m.time),
                                    ),
                                  // no note: who sent it back closes this list (no box of its own)
                                  if (sb.note.isEmpty && by.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        '— $by',
                                        key: const Key('locked_by'),
                                        style: const TextStyle(color: Colors.white60, fontSize: 11.5, fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                          if (sb.note.isNotEmpty || (by.isNotEmpty && sb.marks.isEmpty)) ...[
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                              decoration: BoxDecoration(
                                color: glass,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: edge),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (sb.note.isNotEmpty)
                                    Text(
                                      sb.note,
                                      key: const Key('locked_note'),
                                      maxLines: kLockedNoteLines,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4),
                                    ),
                                  if (by.isNotEmpty)
                                    Padding(
                                      padding: EdgeInsets.only(top: sb.note.isEmpty ? 0 : 6),
                                      child: Text(
                                        '— $by',
                                        key: const Key('locked_by'),
                                        style: const TextStyle(color: Colors.white60, fontSize: 11.5, fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ],
                        if (sb != null && (sb.marks.length > kLockedPinsShown || sb.note.length > 160))
                          TextButton(
                            key: const Key('locked_all'),
                            onPressed: () => _showAll(context, sb),
                            style: TextButton.styleFrom(foregroundColor: Colors.white),
                            child: Text(
                              sb.marks.length > kLockedPinsShown ? 'See all ${sb.marks.length} notes on the video' : 'Read the whole note',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                decoration: TextDecoration.underline,
                                decorationColor: Colors.white,
                              ),
                            ),
                          ),
                        const SizedBox(height: 18),
                        if (onNewVersion != null)
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              key: const Key('locked_new_version'),
                              onPressed: onNewVersion,
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: Reel.ink,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: const StadiumBorder(),
                              ),
                              icon: const Icon(Icons.upload_rounded, size: 20),
                              label: const Text('Upload new version', style: TextStyle(fontWeight: FontWeight.w800)),
                            ),
                          ),
                        if (onWatch != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: TextButton.icon(
                              key: const Key('locked_watch'),
                              onPressed: onWatch,
                              style: TextButton.styleFrom(foregroundColor: Colors.white),
                              icon: const Icon(Icons.play_arrow_rounded, size: 20),
                              label: const Text('Watch it'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Everything the Creative Director said (the whole note, every pin) on a sheet of its own — it scrolls there, not on the reel.
  void _showAll(BuildContext context, SendBack sb) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheet) => SingleChildScrollView(
      key: const Key('locked_all_sheet'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: SendBackCard(
        sentBack: sb,
        onWatchAt: onWatchAt == null
            ? null
            : (at) {
                Navigator.pop(sheet);
                onWatchAt!(at);
              },
      ),
    ),
  );
}

/// Pins shown on the locked reel itself; the rest are under "See all".
const kLockedPinsShown = 3;

/// The note's lines on the locked reel itself; all of it is under "See all".
const kLockedNoteLines = 5;

/// Why a video was sent back, on a light card (her video's sheet, the Creative Director's list): who and when, what to do, the reasons,
/// the note, the notes pinned on the video (a tap plays it from there — [onWatchAt]).
class SendBackCard extends StatelessWidget {
  const SendBackCard({super.key, required this.sentBack, this.heading, this.onWatchAt});
  final SendBack sentBack;

  /// "Sent back by Fida · 5 Dec" when null.
  final String? heading;
  final void Function(Duration at)? onWatchAt;

  @override
  Widget build(BuildContext context) {
    final sb = sentBack;
    final by = [if (sb.byName.isNotEmpty) 'by ${sb.byName}', sentBackDay(sb.at)].where((t) => t.isNotEmpty).join(' · ');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: Reel.redWash,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x33DC2626)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.lock_rounded, size: 16, color: Reel.redInk),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  heading ?? ['Sent back', by].where((t) => t.isNotEmpty).join(' '),
                  style: const TextStyle(color: Reel.redInk, fontSize: 12.5, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            sb.kindLabel,
            key: const Key('send_back_kind'),
            style: const TextStyle(color: Reel.ink, fontSize: 13, fontWeight: FontWeight.w700),
          ),
          if (sb.reasons.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: [
                for (final r in sb.reasons)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0x33DC2626)),
                    ),
                    child: Text(
                      r.label,
                      style: const TextStyle(color: Reel.redInk, fontSize: 11.5, fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
            ),
          ],
          if (sb.note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              sb.note,
              key: const Key('send_back_note'),
              style: const TextStyle(color: Reel.soft, fontSize: 13, height: 1.35),
            ),
          ],
          if (sb.marks.isNotEmpty) ...[
            const SizedBox(height: 6),
            for (final (n, m) in sb.marks.indexed)
              PinRow(key: Key('send_back_pin_$n'), pin: m, onTap: onWatchAt == null ? null : () => onWatchAt!(m.time)),
          ],
        ],
      ),
    );
  }
}
