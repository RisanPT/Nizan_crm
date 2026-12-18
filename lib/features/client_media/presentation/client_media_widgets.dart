// THE BRIDE'S OWN PHOTOS AND VIDEOS in the app (lib/features/client_media/data/client_media.dart): the "Client photos" button on Manage
// Booking, and its window — her upload link (Dropbox's own page; ask her on WhatsApp, or copy it) and the files she sent, each opened
// with a short-lived link: a photo shown, a video played, anything else downloaded.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/client_media/data/client_media.dart';
import 'package:nizan_crm/features/client_media/services/client_media_service.dart';
import 'package:nizan_crm/features/portfolio/data/post_consent.dart';
import 'package:nizan_crm/features/portfolio/presentation/post_consent_widgets.dart' show ConsentChip;
import 'package:nizan_crm/features/portfolio/presentation/reel_style.dart';
import 'package:nizan_crm/features/portfolio/presentation/video_player_view.dart';

/// "2 photos · 1 video" on the button, or what to do next.
String clientPhotosLabel(ClientMedia? m) {
  if (m == null) return 'Client photos…';
  if (m.counts.total > 0) return 'Client photos (${m.counts.total})';
  return 'Client photos';
}

/// Manage Booking: the bride's photos and videos — hidden for a login the server does not show them to.
class ClientPhotosButton extends ConsumerWidget {
  const ClientPhotosButton({super.key, required this.bookingId, required this.customerName, this.phone = ''});
  final String bookingId, customerName, phone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = ref.watch(clientMediaProvider(bookingId));
    if (m.hasError && !m.hasValue) return const SizedBox.shrink();
    final v = m.value;
    final n = v?.counts.total ?? 0;
    return Tooltip(
      message: 'Her own photos and videos of the day — ask her for them, see what she sent',
      child: OutlinedButton.icon(
        key: const Key('client_photos_button'),
        onPressed: v == null ? null : () => showClientMediaDialog(context, bookingId: bookingId, customerName: customerName, phone: phone),
        icon: Icon(n > 0 ? Icons.photo_library_rounded : Icons.add_photo_alternate_outlined, size: 18, color: n > 0 ? Reel.green : null),
        label: Text(clientPhotosLabel(v)),
        style: OutlinedButton.styleFrom(foregroundColor: n > 0 ? Reel.green : null),
      ),
    );
  }
}

Future<void> showClientMediaDialog(
  BuildContext context, {
  required String bookingId,
  required String customerName,
  String phone = '',
  String subtitle = '',
}) => showDialog<void>(
  context: context,
  builder: (_) => _ClientMediaDialog(bookingId: bookingId, customerName: customerName, phone: phone, subtitle: subtitle),
);

String _when(DateTime d) => DateFormat('d MMM, h:mm a').format(d);

bool _hasPhone(String phone) => phone.replaceAll(RegExp(r'\D'), '').length >= 10;

class _ClientMediaDialog extends ConsumerStatefulWidget {
  const _ClientMediaDialog({required this.bookingId, required this.customerName, required this.phone, required this.subtitle});
  final String bookingId, customerName, phone, subtitle;

  @override
  ConsumerState<_ClientMediaDialog> createState() => _ClientMediaDialogState();
}

class _ClientMediaDialogState extends ConsumerState<_ClientMediaDialog> {
  bool _busy = false;
  bool _checking = false;
  String _opening = '';

  ClientMediaService get _svc => ref.read(clientMediaServiceProvider);

  Future<void> _ask(ClientMedia m) async {
    if (!_hasPhone(widget.phone)) {
      showErrorSnackBar(context, null, fallback: 'This booking has no phone number. Copy the link and send it another way.');
      return;
    }
    setState(() => _busy = true);
    try {
      final url = m.url.isNotEmpty ? m.url : (await _svc.link(widget.bookingId)).url;
      try {
        await ref.read(clientMediaWhatsAppProvider)(widget.phone, clientMediaMessage(widget.customerName, url));
      } catch (_) {
        if (mounted) showErrorSnackBar(context, null, fallback: 'WhatsApp could not be opened. Copy the link and send it another way.');
        ref.invalidate(clientMediaProvider(widget.bookingId));
        return;
      }
      await _svc.link(widget.bookingId, sent: true);
      ref.invalidate(clientMediaProvider(widget.bookingId));
      if (mounted) showSuccessSnackBar(context, 'WhatsApp opened with her upload link — press send there.');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy(ClientMedia m) async {
    setState(() => _busy = true);
    try {
      final url = m.url.isNotEmpty ? m.url : (await _svc.link(widget.bookingId)).url;
      await Clipboard.setData(ClipboardData(text: url));
      ref.invalidate(clientMediaProvider(widget.bookingId));
      if (mounted) showSuccessSnackBar(context, 'Upload link copied.');
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _checkAgain() async {
    setState(() => _checking = true);
    try {
      await _svc.get(widget.bookingId, fresh: true);
      ref.invalidate(clientMediaProvider(widget.bookingId));
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _open(ClientMediaFile f) async {
    setState(() => _opening = f.name);
    try {
      final url = await _svc.fileUrl(widget.bookingId, f.name);
      if (!mounted) return;
      if (url.isEmpty) throw StateError('no link');
      if (f.showable && f.isVideo) {
        await showVideoPlayer(
          context,
          items: [
            PlayItem(url: url, title: f.name, byline: widget.customerName, outsideLabel: 'Download', onOpenOutside: () => _download(url)),
          ],
        );
      } else if (f.showable && f.isPhoto) {
        await showDialog<void>(
          context: context,
          builder: (_) => _PhotoView(name: f.name, url: url, onDownload: () => _download(url)),
        );
      } else {
        await _download(url);
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e, fallback: 'That file could not be opened. Check again.');
    } finally {
      if (mounted) setState(() => _opening = '');
    }
  }

  Future<void> _download(String url) async {
    final ok = await ref.read(clientMediaOpenerProvider)(Uri.parse(url));
    if (!ok && mounted) showErrorSnackBar(context, null, fallback: 'Could not open the file.');
  }

  @override
  Widget build(BuildContext context) {
    final m = ref.watch(clientMediaProvider(widget.bookingId));
    final size = MediaQuery.sizeOf(context);
    return AlertDialog(
      key: const Key('client_media_dialog'),
      insetPadding: EdgeInsets.symmetric(horizontal: size.width < 500 ? 12 : 40, vertical: 24),
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 8, 0),
      contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      title: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Client photos & videos', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                Text(
                  [widget.customerName, widget.subtitle].where((s) => s.trim().isNotEmpty).join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: Reel.muted, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          IconButton(tooltip: 'Close', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close_rounded)),
        ],
      ),
      content: SizedBox(
        width: 560,
        child: m.when(
          loading: () => const SizedBox(height: 160, child: Center(child: CircularProgressIndicator())),
          error: (e, _) => AppErrorView(error: e, compact: true, onRetry: () => ref.invalidate(clientMediaProvider(widget.bookingId))),
          data: (v) => SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [_linkCard(v), const SizedBox(height: 14), _filesSection(v)],
            ),
          ),
        ),
      ),
    );
  }

  Widget _linkCard(ClientMedia v) {
    if (!v.dropbox) {
      return const _Note(
        key: Key('client_media_no_dropbox'),
        icon: Icons.cloud_off_rounded,
        color: Reel.amberInk,
        wash: Reel.amberWash,
        text: 'Dropbox is not connected on this server yet, so there is no upload link to send.',
      );
    }
    final sent = v.sentCount > 0 && v.lastSentAt != null
        ? 'Sent ${v.sentCount == 1 ? 'once' : '${v.sentCount} times'} · last ${_when(v.lastSentAt!)}${v.lastSentByName.isEmpty ? '' : ' by ${v.lastSentByName}'}'
        : v.url.isEmpty
        ? 'No link made yet.'
        : 'Not sent from here yet.';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Reel.pill, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Her upload link', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text(
            'A Dropbox page where she adds photos and videos — no app or sign-in. They land in the work\'s Dropbox folder, in "From the client". '
            'It also shows on her review page after she sends her review.',
            style: TextStyle(fontSize: 12.5, color: Reel.muted, height: 1.35),
          ),
          if (v.url.isNotEmpty) ...[
            const SizedBox(height: 8),
            SelectableText(
              v.url,
              key: const Key('client_media_url'),
              maxLines: 1,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            sent,
            key: const Key('client_media_sent'),
            style: const TextStyle(fontSize: 12, color: Reel.muted),
          ),
          if (v.maySend) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  key: const Key('client_media_ask'),
                  onPressed: _busy ? null : () => _ask(v),
                  icon: _busy
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.chat_outlined, size: 18),
                  label: Text(v.sentCount > 0 ? 'Ask again on WhatsApp' : 'Ask on WhatsApp'),
                ),
                OutlinedButton.icon(
                  key: const Key('client_media_copy'),
                  onPressed: _busy ? null : () => _copy(v),
                  icon: const Icon(Icons.link_rounded, size: 18),
                  label: const Text('Copy link'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _filesSection(ClientMedia v) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                v.files.isEmpty ? 'From her' : 'From her · ${v.counts.label}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            ConsentChip(consent: PostConsent(state: v.consent)),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                v.checkedAt == null ? 'Not checked yet.' : 'Checked ${_when(v.checkedAt!)}',
                style: const TextStyle(fontSize: 12, color: Reel.muted),
              ),
            ),
            if (v.url.isNotEmpty && v.dropbox)
              TextButton.icon(
                key: const Key('client_media_check'),
                onPressed: _checking ? null : _checkAgain,
                icon: _checking
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Check again'),
              ),
          ],
        ),
        if (v.problem.isNotEmpty) ...[
          const SizedBox(height: 6),
          _Note(icon: Icons.sync_problem_rounded, color: Reel.amberInk, wash: Reel.amberWash, text: v.problem),
        ],
        const SizedBox(height: 6),
        if (v.files.isEmpty)
          Padding(
            key: const Key('client_media_empty'),
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Text(
              v.url.isEmpty ? 'Nothing yet. Send her the link first.' : 'Nothing from her yet. Her files show here once she uses the link.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Reel.muted),
            ),
          )
        else
          for (final f in v.files) _fileRow(f),
      ],
    );
  }

  Widget _fileRow(ClientMediaFile f) {
    final icon = f.isVideo ? Icons.play_circle_outline_rounded : (f.isPhoto ? Icons.image_outlined : Icons.insert_drive_file_outlined);
    final action = f.showable ? (f.isVideo ? 'Play' : 'View') : 'Download';
    final meta = [
      if (f.sizeLabel.isNotEmpty) f.sizeLabel,
      if (f.at != null) _when(f.at!),
      if (!f.showable && f.isPhoto) 'opens outside the app',
    ].join(' · ');
    return ListTile(
      key: Key('client_file_${f.name}'),
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Icon(icon, color: f.isVideo ? Reel.red : Reel.soft),
      title: Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: meta.isEmpty ? null : Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: _opening == f.name
          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : Text(action, style: const TextStyle(fontWeight: FontWeight.w600)),
      onTap: _opening.isNotEmpty ? null : () => _open(f),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({super.key, required this.icon, required this.color, required this.wash, required this.text});
  final IconData icon;
  final Color color, wash;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: wash, borderRadius: BorderRadius.circular(12)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: TextStyle(color: color, fontSize: 13, height: 1.35)),
        ),
      ],
    ),
  );
}

class _PhotoView extends StatelessWidget {
  const _PhotoView({required this.name, required this.url, required this.onDownload});
  final String name, url;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) => Dialog(
    key: const Key('client_photo_view'),
    backgroundColor: Colors.black,
    insetPadding: const EdgeInsets.all(12),
    child: Stack(
      children: [
        Positioned.fill(
          child: InteractiveViewer(
            child: Image.network(
              url,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const Center(
                child: Text('The photo could not be shown. Try Download.', style: TextStyle(color: Colors.white70)),
              ),
            ),
          ),
        ),
        Positioned(
          top: 6,
          right: 6,
          child: Row(
            children: [
              IconButton(tooltip: 'Download', color: Colors.white, onPressed: onDownload, icon: const Icon(Icons.download_rounded)),
              IconButton(
                tooltip: 'Close',
                color: Colors.white,
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
        Positioned(
          left: 12,
          bottom: 10,
          right: 12,
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ),
      ],
    ),
  );
}
