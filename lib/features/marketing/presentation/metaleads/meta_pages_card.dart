import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/marketing/presentation/kit/mkt_kit.dart';
import 'package:nizan_crm/features/marketing/services/meta_pages_service.dart';

/// Lead Ads → "Facebook Pages": whether each Page's new leads reach the CRM. Meta sends a Page's leads to the webhook only after the
/// app is connected to (subscribed to the leads of) that Page — this card shows it and, for the Marketing Manager / admin, does it with
/// one press, using the server's own key (no Graph API Explorer).
class MetaPagesCard extends ConsumerStatefulWidget {
  const MetaPagesCard({super.key, required this.ready, required this.canManage});

  /// the Meta keys are on the server
  final bool ready;
  final bool canManage;

  @override
  ConsumerState<MetaPagesCard> createState() => _MetaPagesCardState();
}

class _MetaPagesCardState extends ConsumerState<MetaPagesCard> {
  bool _busy = false;

  Future<void> _connect() async {
    setState(() => _busy = true);
    try {
      final r = await ref.read(metaPagesServiceProvider).connect();
      if (!mounted) return;
      ref.read(metaPagesAfterConnectProvider.notifier).state = r; // what the last "Connect" answered, until a refresh
      final now = r.pages.where((p) => p.connectedNow).length;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(r.allConnected ? (now > 0 ? 'Connected — new leads from ${now == 1 ? 'the Page' : 'these Pages'} now reach the CRM.' : 'Every Page is already connected.') : 'Some Pages could not be connected — see the reason under each.'),
      ));
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _row(MetaPageLink p) => Container(
        key: Key('meta_page_${p.id}'),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Mkt.border))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.flag_outlined, size: 18, color: Mkt.inkSoft),
            const SizedBox(width: 8),
            Expanded(child: Text(p.name.isEmpty ? 'Page ${p.id}' : p.name, style: mktText(13.5, weight: FontWeight.w700))),
            MktChip(p.connected ? 'Leads connected' : 'Not connected', key: Key('meta_page_state_${p.id}'), color: p.connected ? Mkt.good : Mkt.warn),
          ]),
          if (p.problem.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4, left: 26), child: Text(p.problem, style: mktText(11.5, color: Mkt.bad))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final intro = Text('Meta sends a Page\'s new leads to the CRM only once the app is connected to that Page.', style: mktText(12, color: Mkt.inkSoft, height: 1.35));
    if (!widget.ready) {
      return MktCard(
        key: const Key('meta_pages_card'),
        title: 'Facebook Pages',
        icon: Icons.flag_outlined,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [intro, const SizedBox(height: 6), Text('Once the Meta keys are on the server, your Pages show here.', style: mktText(12.5))]),
      );
    }
    final async = ref.watch(metaPagesProvider);
    final state = ref.watch(metaPagesAfterConnectProvider) ?? async.value;
    return MktCard(
      key: const Key('meta_pages_card'),
      title: 'Facebook Pages',
      icon: Icons.flag_outlined,
      trailing: state == null ? null : MktChip(state.allConnected ? 'All connected' : 'Action needed', color: state.allConnected ? Mkt.good : Mkt.warn),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        intro,
        const SizedBox(height: 6),
        if (state == null && async.isLoading) const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator(minHeight: 2)),
        if (state == null && async.hasError && !async.isLoading) ...[
          MktEmpty(friendlyErrorMessage(async.error), icon: Icons.error_outline, key: const Key('meta_pages_error')),
          TextButton(key: const Key('meta_pages_retry'), onPressed: () => ref.invalidate(metaPagesProvider), child: const Text('Try again')),
        ],
        if (state != null && state.pages.isEmpty)
          Text('No Page is known yet. Put your Page ID on the server as META_PAGE_IDS (Meta Business Settings → Accounts → Pages).', key: const Key('meta_pages_none'), style: mktText(12.5)),
        if (state != null) for (final p in state.pages) _row(p),
        if (state != null && state.pages.isNotEmpty && !state.allConnected) ...[
          const SizedBox(height: 10),
          if (widget.canManage)
            MktPrimaryButton(key: const Key('meta_pages_connect'), icon: Icons.link_rounded, label: _busy ? 'Connecting…' : 'Connect leads', onPressed: _busy ? null : _connect)
          else
            Text('The Marketing Manager or an admin can connect them.', style: mktText(12, color: Mkt.inkSoft)),
        ],
      ]),
    );
  }
}
