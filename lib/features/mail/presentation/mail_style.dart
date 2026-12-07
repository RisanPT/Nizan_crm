import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:nizan_crm/features/marketing/presentation/kit/mkt_kit.dart' show Mkt;

/// The Team N look for internal Mail (2026-12-01 redesign): the brand maroon
/// and gold of the letterhead, the warm cream page of the Marketing shell,
/// white rounded cards with hairline borders, serif headings.
class MailBrand {
  MailBrand._();

  static const maroon = Mkt.primary; // #601A29
  static const maroonLight = Mkt.primaryLight;
  static const maroonDeep = Mkt.sidebarTop;
  static const maroonSoft = Mkt.primarySoft; // selected rows / pills
  static const gold = Color(0xFFC9A66B); // the letterhead gold
  static const goldDark = Color(0xFFB0873F);
  static const goldSoft = Color(0xFFF7EFE1);
  static const page = Mkt.bg; // warm cream
  static const card = Colors.white;
  static const border = Mkt.border;
  static const ink = Mkt.ink;
  static const inkSoft = Mkt.inkSoft;
  static const star = Color(0xFFE0A526);

  static const radius = 16.0;

  static BoxDecoration cardBox({double radius = MailBrand.radius, Color color = card}) => BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border),
        boxShadow: const [BoxShadow(color: Color(0x0D3E111B), blurRadius: 18, offset: Offset(0, 6))],
      );

  /// The maroon header band (compose window, dialogs).
  static const headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [maroonDeep, maroon],
  );

  /// Serif headings: subjects, folder titles.
  static TextStyle serif(double size, {FontWeight weight = FontWeight.w700, Color color = ink}) =>
      GoogleFonts.cormorantGaramond(fontSize: size, fontWeight: weight, color: color, height: 1.15);

  static TextStyle text(double size, {FontWeight weight = FontWeight.w400, Color color = ink, double? height}) =>
      TextStyle(fontSize: size, fontWeight: weight, color: color, height: height);

  /// Small caps label in gold ("INTERNAL MAIL", section labels).
  static TextStyle eyebrow({Color color = goldDark}) =>
      TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.4, color: color);

  /// Avatar colours: warm brand tones instead of random bright ones.
  static const avatarColors = [
    maroon,
    maroonLight,
    goldDark,
    Color(0xFF7A4E2D),
    Color(0xFF3E5C76),
    Color(0xFF5B6B3A),
    Color(0xFF8A5A83),
    Color(0xFF2F6F6A),
  ];

  static ButtonStyle filled({EdgeInsets padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 14)}) =>
      FilledButton.styleFrom(
        backgroundColor: maroon,
        foregroundColor: Colors.white,
        padding: padding,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      );

  static ButtonStyle outlined() => OutlinedButton.styleFrom(
        foregroundColor: maroon,
        side: const BorderSide(color: Color(0xFFD9C3C8)),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      );
}

/// The frame of every Mail pop-up: maroon gradient header (gold eyebrow,
/// white serif title, close), white body, cream action bar.
class MailDialog extends StatelessWidget {
  const MailDialog({
    super.key,
    required this.title,
    required this.child,
    this.eyebrow = 'TEAM N MAIL',
    this.icon,
    this.actions = const [],
    this.width = 560,
    this.headerAction,
    this.bodyPadding = const EdgeInsets.fromLTRB(24, 20, 24, 20),
  });

  final String title;
  final String eyebrow;
  final IconData? icon;
  final Widget child;
  final List<Widget> actions;
  final double width;

  /// An extra control in the header (e.g. "New").
  final Widget? headerAction;
  final EdgeInsets bodyPadding;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: MailBrand.card,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              decoration: const BoxDecoration(gradient: MailBrand.headerGradient),
              padding: const EdgeInsets.fromLTRB(22, 16, 10, 16),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.08),
                        border: Border.all(color: MailBrand.gold.withValues(alpha: 0.6)),
                      ),
                      child: Icon(icon, size: 20, color: MailBrand.gold),
                    ),
                    const SizedBox(width: 14),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(eyebrow, style: MailBrand.eyebrow(color: MailBrand.gold)),
                        const SizedBox(height: 2),
                        Text(title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: MailBrand.serif(24, color: Colors.white)),
                      ],
                    ),
                  ),
                  ?headerAction,
                  IconButton(
                    tooltip: 'Close',
                    color: Colors.white,
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Flexible(child: Padding(padding: bodyPadding, child: child)),
            if (actions.isNotEmpty)
              Container(
                decoration: const BoxDecoration(
                  color: MailBrand.page,
                  border: Border(top: BorderSide(color: MailBrand.border)),
                ),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 10,
                  runSpacing: 8,
                  children: actions,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Quiet "Cancel"-type button for the action bar.
Widget mailQuietButton(String label, VoidCallback? onPressed) => TextButton(
      style: TextButton.styleFrom(
        foregroundColor: MailBrand.inkSoft,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      ),
      onPressed: onPressed,
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
    );

/// A branded yes / no question. [danger] colours the confirm button red-maroon
/// for things that can't be undone. Returns true on confirm.
Future<bool> showMailConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
  IconData icon = Icons.help_outline_rounded,
  bool danger = false,
}) async {
  final yes = await showDialog<bool>(
    context: context,
    builder: (c) => MailDialog(
      title: title,
      icon: icon,
      width: 460,
      actions: [
        mailQuietButton(cancelLabel, () => Navigator.pop(c, false)),
        FilledButton(
          style: MailBrand.filled().copyWith(
            backgroundColor: WidgetStatePropertyAll(danger ? const Color(0xFFB42318) : MailBrand.maroon),
          ),
          onPressed: () => Navigator.pop(c, true),
          child: Text(confirmLabel),
        ),
      ],
      child: Text(message, style: MailBrand.text(14.5, color: MailBrand.ink, height: 1.5)),
    ),
  );
  return yes == true;
}

/// A gold hairline under a heading (letterhead touch).
class MailGoldRule extends StatelessWidget {
  const MailGoldRule({super.key, this.width = 36});
  final double width;
  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: 2,
        decoration: BoxDecoration(color: MailBrand.gold, borderRadius: BorderRadius.circular(2)),
      );
}

/// A soft round icon badge used for empty states.
class MailEmptyState extends StatelessWidget {
  const MailEmptyState({super.key, required this.icon, required this.title, this.subtitle});
  final IconData icon;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: MailBrand.goldSoft,
                  border: Border.all(color: MailBrand.gold.withValues(alpha: 0.5)),
                ),
                child: Icon(icon, size: 34, color: MailBrand.goldDark),
              ),
              const SizedBox(height: 16),
              Text(title, textAlign: TextAlign.center, style: MailBrand.serif(22, color: MailBrand.maroon)),
              if (subtitle != null) ...[
                const SizedBox(height: 6),
                Text(subtitle!, textAlign: TextAlign.center, style: MailBrand.text(13, color: MailBrand.inkSoft)),
              ],
            ],
          ),
        ),
      );
}
