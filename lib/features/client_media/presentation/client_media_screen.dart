// CLIENT PHOTOS (the user, 2026-12-15): every bride who sent her own photos / videos through the upload link, newest first — with what
// came and her "OK to post". Marketing is told when files come in (the notification opens here); a row opens her files.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/client_media/data/client_media.dart';
import 'package:nizan_crm/features/client_media/presentation/client_media_widgets.dart';
import 'package:nizan_crm/features/client_media/services/client_media_service.dart';
import 'package:nizan_crm/features/portfolio/data/post_consent.dart';
import 'package:nizan_crm/features/portfolio/presentation/post_consent_widgets.dart' show ConsentChip;
import 'package:nizan_crm/features/portfolio/presentation/reel_style.dart';

String _day(String day) {
  final d = DateTime.tryParse(day);
  return d == null ? day : DateFormat('d MMM yyyy').format(d);
}

class ClientMediaScreen extends ConsumerStatefulWidget {
  const ClientMediaScreen({super.key});

  @override
  ConsumerState<ClientMediaScreen> createState() => _ClientMediaScreenState();
}

class _ClientMediaScreenState extends ConsumerState<ClientMediaScreen> {
  int _page = 1;

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(clientMediaListProvider(_page));
    // a phone: the top bar already says "Client photos"
    final phone = MediaQuery.sizeOf(context).width < 600;
    return Scaffold(
      backgroundColor: Reel.ground,
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(clientMediaListProvider(_page)),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!phone) const Text('Client photos', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    const Text(
                      'Photos and videos brides sent us through their upload link. The booking team sends the link from Manage Booking; '
                      'it is also on her review page.',
                      style: TextStyle(color: Reel.muted, height: 1.35),
                    ),
                    const SizedBox(height: 16),
                    list.when(
                      loading: () => const Padding(
                        padding: EdgeInsets.all(48),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                      error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(clientMediaListProvider(_page))),
                      data: (p) => p.items.isEmpty
                          ? const Padding(
                              key: Key('client_media_list_empty'),
                              padding: EdgeInsets.symmetric(vertical: 48),
                              child: Center(
                                child: Text('No client has sent photos yet.', style: TextStyle(color: Reel.muted)),
                              ),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final r in p.items) _Row(row: r),
                                if (p.page > 1 || p.hasMore)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 12),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        IconButton(
                                          tooltip: 'Newer',
                                          onPressed: p.page > 1 ? () => setState(() => _page -= 1) : null,
                                          icon: const Icon(Icons.chevron_left_rounded),
                                        ),
                                        Text('Page ${p.page} · ${p.total} brides'),
                                        IconButton(
                                          tooltip: 'Older',
                                          onPressed: p.hasMore ? () => setState(() => _page += 1) : null,
                                          icon: const Icon(Icons.chevron_right_rounded),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends ConsumerWidget {
  const _Row({required this.row});
  final ClientMediaRow row;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sub = [
      if (row.bookingNumber.isNotEmpty) '#${row.bookingNumber}',
      if (row.service.isNotEmpty) row.service,
      if (row.day.isNotEmpty) _day(row.day),
    ].join(' · ');
    return Card(
      key: Key('client_media_row_${row.bookingId}'),
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Reel.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          await showClientMediaDialog(context, bookingId: row.bookingId, customerName: row.client, subtitle: sub);
          ref.invalidate(clientMediaListProvider);
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const CircleAvatar(
                backgroundColor: Reel.pill,
                child: Icon(Icons.photo_library_outlined, color: Reel.soft),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.client.isEmpty ? 'Client' : row.client,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (sub.isNotEmpty)
                      Text(
                        sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, color: Reel.muted),
                      ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(row.counts.label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        if (row.lastFileAt != null)
                          Text(
                            'last ${DateFormat('d MMM, h:mm a').format(row.lastFileAt!)}',
                            style: const TextStyle(fontSize: 12, color: Reel.muted),
                          ),
                        ConsentChip(consent: PostConsent(state: row.consent)),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Reel.muted),
            ],
          ),
        ),
      ),
    );
  }
}
