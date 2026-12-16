// "CLIENT OK TO POST" in the app (lib/features/portfolio/data/post_consent.dart): her answer as a badge on the video, the question before
// a video leaves the app without a yes ("She hasn't agreed to posting. Open anyway?"), and the button on Manage Booking where staff
// record what she said. Nothing is blocked (the user, 2026-12-10).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/portfolio/data/post_consent.dart';
import 'package:nizan_crm/features/portfolio/presentation/reel_style.dart';
import 'package:nizan_crm/features/portfolio/presentation/work_detail_sheet.dart' show portfolioLinkOpenerProvider;
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';

/// The colours and icon of an answer: green yes, red no, amber never asked.
({Color wash, Color ink, Color dot, IconData icon}) consentLook(PostConsent c) => c.isYes
    ? (wash: Reel.greenWash, ink: Reel.green, dot: Reel.green, icon: Icons.verified_outlined)
    : c.isNo
    ? (wash: Reel.redWash, ink: Reel.redInk, dot: Reel.red, icon: Icons.no_photography_outlined)
    : (wash: Reel.amberWash, ink: Reel.amberInk, dot: Reel.amber, icon: Icons.help_outline_rounded);

/// The tag on a small tile — only when she has NOT said yes (null = no tag).
({String text, Color color})? consentTileBadge(PostConsent? c) =>
    c == null || c.isYes ? null : (text: c.shortLabel, color: consentLook(c).dot);

/// "Client: not OK to post" — a pill.
class ConsentChip extends StatelessWidget {
  const ConsentChip({super.key, required this.consent});
  final PostConsent consent;

  @override
  Widget build(BuildContext context) {
    final l = consentLook(consent);
    return Container(
      key: Key('consent_chip_${consent.state}'),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: l.wash, borderRadius: BorderRadius.circular(99)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(l.icon, size: 14, color: l.ink),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              consent.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: l.ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// The pill and, below it, where the answer came from ("In her review form · 6 Dec 2026").
class ConsentLine extends StatelessWidget {
  const ConsentLine({super.key, required this.consent});
  final PostConsent consent;

  @override
  Widget build(BuildContext context) => Column(
    key: const Key('consent_line'),
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      ConsentChip(consent: consent),
      const SizedBox(height: 3),
      Text(consent.detail, style: TextStyle(fontSize: 11.5, color: context.crmColors.textSecondary)),
    ],
  );
}

/// Before a video leaves the app: true at once with her yes (or when the viewer was sent no answer — an Instagram post, a raw clip);
/// otherwise "She hasn't agreed to posting. Open anyway?".
Future<bool> confirmOpenOutside(BuildContext context, PostConsent? consent) async {
  if (consent == null || consent.isYes) return true;
  final l = consentLook(consent);
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      key: const Key('consent_warning'),
      icon: Icon(l.icon, color: l.ink),
      title: const Text("She hasn't agreed to posting. Open anyway?"),
      content: Text(
        consent.isNo
            ? 'She said no. ${consent.detail}.'
            : 'Nobody has asked her yet. Record her answer on the booking (Client OK to post).',
        key: const Key('consent_warning_why'),
      ),
      actions: [
        TextButton(key: const Key('consent_cancel'), onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(key: const Key('consent_open_anyway'), onPressed: () => Navigator.pop(c, true), child: const Text('Open anyway')),
      ],
    ),
  );
  return ok == true;
}

/// Opens a work's [link] outside the app (Dropbox / Instagram) — asking first without her yes. False when not opened.
Future<bool> openWorkOutside(BuildContext context, WidgetRef ref, String link, {PostConsent? consent}) async {
  // no link: this login is not sent one (an artist, the Artist Head, HR, the panel — the work stays inside the app). Say so, never a
  // button that does nothing (audit 2026-12-15)
  if (link.isEmpty) {
    showErrorSnackBar(context, null, fallback: 'This work opens only inside the app.');
    return false;
  }
  if (!await confirmOpenOutside(context, consent)) return false;
  final ok = await ref.read(portfolioLinkOpenerProvider)(Uri.parse(link));
  if (!ok && context.mounted) showErrorSnackBar(context, null, fallback: 'Could not open the link.');
  return ok;
}

// ── Manage Booking ──────────────────────────────────────────────────────────

/// Manage Booking: "OK to post: Yes / No / ?" — opens what she said, and (the booking team) records her answer. Hidden for a login the
/// server does not show it to.
class PostConsentButton extends ConsumerWidget {
  const PostConsentButton({super.key, required this.bookingId});
  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(postConsentProvider(bookingId));
    if (c.hasError && !c.hasValue) return const SizedBox.shrink();
    final v = c.value;
    final l = v == null ? null : consentLook(v);
    return Tooltip(
      message: 'May we post her photos and videos?',
      child: OutlinedButton.icon(
        key: const Key('post_consent_button'),
        onPressed: v == null ? null : () => showPostConsentDialog(context, bookingId: bookingId, current: v),
        icon: Icon(l?.icon ?? Icons.photo_camera_front_outlined, size: 18, color: l?.ink),
        label: Text(
          v == null
              ? 'OK to post…'
              : v.isYes
              ? 'OK to post: Yes'
              : v.isNo
              ? 'OK to post: No'
              : 'OK to post?',
        ),
        style: OutlinedButton.styleFrom(foregroundColor: l?.ink),
      ),
    );
  }
}

/// What she said about posting, every answer, and (the booking team) a new one.
Future<void> showPostConsentDialog(BuildContext context, {required String bookingId, required PostConsent current}) => showDialog<void>(
  context: context,
  builder: (_) => _PostConsentDialog(bookingId: bookingId, current: current),
);

class _PostConsentDialog extends ConsumerStatefulWidget {
  const _PostConsentDialog({required this.bookingId, required this.current});
  final String bookingId;
  final PostConsent current;
  @override
  ConsumerState<_PostConsentDialog> createState() => _PostConsentDialogState();
}

class _PostConsentDialogState extends ConsumerState<_PostConsentDialog> {
  final _note = TextEditingController();
  bool? _yes;
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final yes = _yes;
    if (yes == null) return;
    setState(() => _busy = true);
    try {
      await ref.read(portfolioServiceProvider).setPostConsent(widget.bookingId, yes: yes, note: _note.text);
      ref.invalidate(postConsentProvider(widget.bookingId));
      refreshPortfolioScreens(ref);
      if (!mounted) return;
      Navigator.pop(context);
      showSuccessSnackBar(context, yes ? 'Saved — the client is OK with posting' : 'Saved — the client said no to posting');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _choice(bool yes) {
    final on = _yes == yes;
    final l = consentLook(PostConsent(state: yes ? 'yes' : 'no'));
    return ChoiceChip(
      key: Key(yes ? 'post_consent_yes' : 'post_consent_no'),
      selected: on,
      onSelected: _busy ? null : (_) => setState(() => _yes = yes),
      avatar: Icon(l.icon, size: 16, color: on ? l.ink : null),
      showCheckmark: false,
      selectedColor: l.wash,
      label: Text(yes ? 'Yes, OK to post' : 'No'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final c = widget.current;
    return AlertDialog(
      key: const Key('post_consent_dialog'),
      title: const Text('May we post her photos and videos?'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConsentLine(consent: c),
              const SizedBox(height: 10),
              Text(
                'Her own tick in the review form counts too. The latest answer counts. Nothing is blocked: the team is warned before opening a video she has not agreed to.',
                style: TextStyle(fontSize: 12, color: crm.textSecondary),
              ),
              if (c.mayRecord) ...[
                const SizedBox(height: 14),
                Text(
                  'What did she say?',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: crm.textPrimary),
                ),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 6, children: [_choice(true), _choice(false)]),
                const SizedBox(height: 8),
                TextField(
                  key: const Key('post_consent_note'),
                  controller: _note,
                  enabled: !_busy,
                  maxLength: kMaxConsentNote,
                  maxLines: 2,
                  minLines: 1,
                  decoration: const InputDecoration(
                    labelText: 'How she said it (optional)',
                    hintText: 'At booking, on WhatsApp, on the phone…',
                    isDense: true,
                  ),
                ),
              ],
              if (c.history.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Answers (${c.history.length})',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: crm.textSecondary),
                ),
                for (final (n, h) in c.history.indexed)
                  ListTile(
                    key: Key('post_consent_history_$n'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      h.yes ? Icons.verified_outlined : Icons.no_photography_outlined,
                      size: 18,
                      color: h.yes ? Reel.green : Reel.red,
                    ),
                    title: Text(
                      '${h.yes ? 'Yes' : 'No'} · ${h.from}${h.day.isEmpty ? '' : ' · ${h.day}'}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: h.note.isEmpty ? null : Text(h.note),
                  ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: Text(c.mayRecord ? 'Cancel' : 'Close')),
        if (c.mayRecord)
          FilledButton(key: const Key('post_consent_save'), onPressed: _busy || _yes == null ? null : _save, child: const Text('Save')),
      ],
    );
  }
}
