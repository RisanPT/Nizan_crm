import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/mail/controllers/mail_api_service.dart';
import 'package:nizan_crm/features/mail/data/mail_models.dart';
import 'package:nizan_crm/features/mail/presentation/mail_compose.dart';
import 'package:nizan_crm/features/mail/presentation/mail_extras.dart';
import 'package:nizan_crm/features/mail/presentation/mail_style.dart';
import 'package:nizan_crm/features/mail/presentation/mail_thread_view.dart';
import 'package:nizan_crm/features/mail/presentation/mail_widgets.dart';

const _pageSize = 30;

IconData _folderIcon(MailFolder f, {bool active = false}) => switch (f) {
      MailFolder.inbox => active ? Icons.inbox_rounded : Icons.inbox_outlined,
      MailFolder.starred => active ? Icons.star_rounded : Icons.star_border_rounded,
      MailFolder.sent => active ? Icons.send_rounded : Icons.send_outlined,
      MailFolder.drafts => active ? Icons.drafts_rounded : Icons.drafts_outlined,
      MailFolder.trash => active ? Icons.delete_rounded : Icons.delete_outline_rounded,
    };

String _folderBlurb(MailFolder f) => switch (f) {
      MailFolder.inbox => 'Mail sent to you',
      MailFolder.starred => 'Conversations you starred',
      MailFolder.sent => 'Mail you sent',
      MailFolder.drafts => 'Unsent mail, saved as you type',
      MailFolder.trash => 'Removed from your mailbox after 30 days',
    };

/// Internal mail (`/mail?folder=inbox`), in the Team N look. Wide screens:
/// folders | list | reading pane. Narrower: folders | list, and a
/// conversation opens on its own page. Phones: the list with folder chips.
class MailHomePage extends ConsumerStatefulWidget {
  const MailHomePage({super.key, this.initialFolder});
  final String? initialFolder;

  @override
  ConsumerState<MailHomePage> createState() => _MailHomePageState();
}

class _MailHomePageState extends ConsumerState<MailHomePage> {
  late MailFolder _folder = MailFolder.fromKey(widget.initialFolder);
  final _search = TextEditingController();
  Timer? _debounce;
  String _q = '';
  int _limit = _pageSize;
  String? _openThread;

  @override
  void didUpdateWidget(MailHomePage old) {
    super.didUpdateWidget(old);
    if (old.initialFolder != widget.initialFolder) {
      _folder = MailFolder.fromKey(widget.initialFolder);
      _openThread = null;
      _limit = _pageSize;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _pickFolder(MailFolder f) {
    setState(() {
      _folder = f;
      _openThread = null;
      _limit = _pageSize;
    });
    context.go('/mail?folder=${f.key}');
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      setState(() {
        _q = v.trim();
        _limit = _pageSize;
        _openThread = null;
      });
    });
  }

  Future<void> _open(MailListItem item, {required bool inPane}) async {
    if (_folder == MailFolder.drafts) {
      // A draft opens straight in the compose window.
      try {
        final thread = await ref.read(mailApiServiceProvider).getThread(item.threadId);
        final draft = thread.messages.where((m) => m.id == item.messageId && m.isDraft).firstOrNull;
        if (!mounted) return;
        if (draft == null) {
          ref.read(mailRefreshProvider.notifier).bump();
          return;
        }
        await showMailCompose(context, seed: MailComposeSeed.fromDraft(draft));
      } catch (e) {
        if (mounted) showErrorSnackBar(context, e);
      }
      return;
    }
    if (inPane) {
      setState(() => _openThread = item.threadId);
    } else {
      context.push('/mail/thread/${item.threadId}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    // The shell's sidebar takes ~260px on desktop; these are screen widths.
    final threePane = width >= 1280;
    final showRail = width >= 760;
    final gap = showRail ? 16.0 : 0.0;

    final list = _MailList(
      query: (folder: _folder, q: _q, limit: _limit),
      selectedThread: threePane ? _openThread : null,
      onOpen: (item) => _open(item, inPane: threePane),
      onMore: () => setState(() => _limit += _pageSize),
      card: showRail,
      header: _ListHeader(
        folder: _folder,
        search: _search,
        onSearch: _onSearch,
        showFolderChips: !showRail,
        onFolder: _pickFolder,
        onRefresh: () => ref.read(mailRefreshProvider.notifier).bump(),
      ),
    );

    final body = !showRail
        ? list
        : Padding(
            padding: EdgeInsets.all(gap),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _FolderRail(folder: _folder, onFolder: _pickFolder, onCompose: () => showMailCompose(context)),
                SizedBox(width: gap),
                if (threePane) ...[
                  SizedBox(width: 430, child: list),
                  SizedBox(width: gap),
                  Expanded(
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: MailBrand.cardBox(),
                      child: _openThread == null
                          ? const MailEmptyState(
                              icon: Icons.mark_email_read_outlined,
                              title: 'Select a mail to read it',
                              subtitle: 'Your conversations open here.',
                            )
                          : MailThreadView(
                              key: ValueKey(_openThread),
                              threadId: _openThread!,
                              onClose: () => setState(() => _openThread = null),
                            ),
                    ),
                  ),
                ] else
                  Expanded(child: list),
              ],
            ),
          );

    return Scaffold(
      backgroundColor: MailBrand.page,
      body: body,
      floatingActionButton: showRail
          ? null
          : FloatingActionButton.extended(
              backgroundColor: MailBrand.maroon,
              foregroundColor: Colors.white,
              onPressed: () => showMailCompose(context),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Compose'),
            ),
    );
  }
}

class _FolderRail extends ConsumerWidget {
  const _FolderRail({required this.folder, required this.onFolder, required this.onCompose});
  final MailFolder folder;
  final ValueChanged<MailFolder> onFolder;
  final VoidCallback onCompose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(mailUnreadProvider).asData?.value ?? 0;
    return Container(
      width: 224,
      decoration: MailBrand.cardBox(),
      padding: const EdgeInsets.fromLTRB(14, 20, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('TEAM N', style: MailBrand.eyebrow()),
                const SizedBox(height: 2),
                Text('N Mail', style: MailBrand.serif(30, color: MailBrand.maroon)),
                const SizedBox(height: 6),
                const MailGoldRule(),
              ],
            ),
          ),
          const SizedBox(height: 18),
          // Compose: the maroon brand pill
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: MailBrand.headerGradient,
              borderRadius: BorderRadius.circular(30),
              boxShadow: const [BoxShadow(color: Color(0x33601A29), blurRadius: 14, offset: Offset(0, 6))],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(30),
                onTap: onCompose,
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 15),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.edit_outlined, color: MailBrand.gold, size: 20),
                      SizedBox(width: 10),
                      Text('Compose', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15)),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          for (final f in MailFolder.values) _FolderTile(folder: f, active: f == folder, unread: f == MailFolder.inbox ? unread : 0, onTap: () => onFolder(f)),
          const Spacer(),
          const Divider(color: MailBrand.border, height: 20),
          _QuietLink(icon: Icons.draw_outlined, label: 'Signature', onTap: () => showMailSignatureDialog(context)),
          _QuietLink(icon: Icons.article_outlined, label: 'Templates', onTap: () => showMailTemplatesManager(context)),
        ],
      ),
    );
  }
}

class _FolderTile extends StatelessWidget {
  const _FolderTile({required this.folder, required this.active, required this.unread, required this.onTap});
  final MailFolder folder;
  final bool active;
  final int unread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? MailBrand.maroon : MailBrand.ink;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: active ? MailBrand.maroonSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Row(
            children: [
              // active marker: a short maroon bar on the left
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 3,
                height: 22,
                margin: const EdgeInsets.only(right: 11),
                decoration: BoxDecoration(
                  color: active ? MailBrand.maroon : Colors.transparent,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              Icon(_folderIcon(folder, active: active), size: 20, color: active ? MailBrand.maroon : MailBrand.inkSoft),
              const SizedBox(width: 14),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(folder.label,
                      style: MailBrand.text(14.5,
                          weight: active || unread > 0 ? FontWeight.w600 : FontWeight.w500, color: color)),
                ),
              ),
              if (unread > 0)
                Container(
                  margin: const EdgeInsets.only(right: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: MailBrand.maroon, borderRadius: BorderRadius.circular(20)),
                  child: Text(unread > 999 ? '999+' : '$unread',
                      style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuietLink extends StatelessWidget {
  const _QuietLink({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Icon(icon, size: 18, color: MailBrand.goldDark),
              const SizedBox(width: 12),
              Text(label, style: MailBrand.text(13.5, weight: FontWeight.w500, color: MailBrand.inkSoft)),
            ],
          ),
        ),
      );
}

class _ListHeader extends StatelessWidget {
  const _ListHeader({
    required this.folder,
    required this.search,
    required this.onSearch,
    required this.showFolderChips,
    required this.onFolder,
    required this.onRefresh,
  });
  final MailFolder folder;
  final TextEditingController search;
  final ValueChanged<String> onSearch;
  final bool showFolderChips;
  final ValueChanged<MailFolder> onFolder;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 8, 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(folder.label, style: MailBrand.serif(26, color: MailBrand.maroon)),
                    const SizedBox(height: 2),
                    Text(_folderBlurb(folder), style: MailBrand.text(12, color: MailBrand.inkSoft)),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh',
                color: MailBrand.inkSoft,
                onPressed: onRefresh,
                icon: const Icon(Icons.refresh_rounded),
              ),
              if (showFolderChips)
                PopupMenuButton<String>(
                  tooltip: 'More',
                  iconColor: MailBrand.inkSoft,
                  onSelected: (v) => v == 'signature' ? showMailSignatureDialog(context) : showMailTemplatesManager(context),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'signature', child: Text('Signature')),
                    PopupMenuItem(value: 'templates', child: Text('Templates')),
                  ],
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: TextField(
            controller: search,
            onChanged: onSearch,
            textInputAction: TextInputAction.search,
            style: MailBrand.text(14),
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search_rounded, size: 20, color: MailBrand.inkSoft),
              hintText: 'Search ${folder.label.toLowerCase()}',
              hintStyle: MailBrand.text(14, color: MailBrand.inkSoft),
              filled: true,
              fillColor: MailBrand.page,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: MailBrand.border)),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: MailBrand.border)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: MailBrand.maroon)),
            ),
          ),
        ),
        if (showFolderChips)
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final f in MailFolder.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8, bottom: 8),
                    child: ChoiceChip(
                      avatar: Icon(_folderIcon(f, active: f == folder),
                          size: 16, color: f == folder ? Colors.white : MailBrand.maroon),
                      label: Text(f.label),
                      selected: f == folder,
                      showCheckmark: false,
                      selectedColor: MailBrand.maroon,
                      backgroundColor: MailBrand.card,
                      side: BorderSide(color: f == folder ? MailBrand.maroon : MailBrand.border),
                      labelStyle: TextStyle(
                          color: f == folder ? Colors.white : MailBrand.ink, fontWeight: FontWeight.w600, fontSize: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      onSelected: (_) => onFolder(f),
                    ),
                  ),
              ],
            ),
          ),
        const Divider(height: 1, color: MailBrand.border),
      ],
    );
  }
}

class _MailList extends ConsumerWidget {
  const _MailList({
    required this.query,
    required this.selectedThread,
    required this.onOpen,
    required this.onMore,
    required this.header,
    required this.card,
  });
  final MailFolderQuery query;
  final String? selectedThread;
  final ValueChanged<MailListItem> onOpen;
  final VoidCallback onMore;
  final Widget header;

  /// Draw as a rounded card (desktop) or edge to edge (phone).
  final bool card;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(mailFolderProvider(query));
    // Keep showing the previous rows while a refresh loads.
    final page = async.asData?.value ?? async.unwrapPrevious().asData?.value;

    Widget content;
    if (page == null && async.isLoading) {
      content = const Center(child: CircularProgressIndicator(color: MailBrand.maroon));
    } else if (page == null && async.hasError) {
      content = Center(
        child: AppErrorView(error: async.error, onRetry: () => ref.invalidate(mailFolderProvider(query))),
      );
    } else if (page == null || page.items.isEmpty) {
      content = MailEmptyState(
        icon: _folderIcon(query.folder),
        title: query.q.isNotEmpty ? 'No mail matches "${query.q}".' : 'Nothing in ${query.folder.label}.',
        subtitle: query.q.isNotEmpty ? 'Try another word or a name.' : null,
      );
    } else {
      content = RefreshIndicator(
        color: MailBrand.maroon,
        onRefresh: () async => ref.read(mailRefreshProvider.notifier).bump(),
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 88),
          itemCount: page.items.length + (page.hasMore ? 1 : 0),
          itemBuilder: (context, i) {
            if (i == page.items.length) {
              return Padding(
                padding: const EdgeInsets.all(12),
                child: Center(
                  child: OutlinedButton(
                    style: MailBrand.outlined(),
                    onPressed: onMore,
                    child: Text('Show more (${page.total - page.items.length} left)'),
                  ),
                ),
              );
            }
            final item = page.items[i];
            return _MailRow(
              item: item,
              folder: query.folder,
              selected: item.threadId == selectedThread,
              onTap: () => onOpen(item),
            );
          },
        ),
      );
    }

    return Container(
      clipBehavior: card ? Clip.antiAlias : Clip.none,
      decoration: card ? MailBrand.cardBox() : const BoxDecoration(color: MailBrand.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          if (async.isLoading && page != null)
            const LinearProgressIndicator(minHeight: 2, color: MailBrand.maroon, backgroundColor: MailBrand.maroonSoft),
          Expanded(child: content),
        ],
      ),
    );
  }
}

class _MailRow extends ConsumerWidget {
  const _MailRow({required this.item, required this.folder, required this.selected, required this.onTap});
  final MailListItem item;
  final MailFolder folder;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bold = item.isUnread;
    final showTo = folder == MailFolder.sent || folder == MailFolder.drafts;
    final who = showTo
        ? (item.toNames.isEmpty ? '(no recipients)' : 'To: ${item.toNames}')
        : (item.senders.length > 1 ? item.senders.join(', ') : item.fromName);
    final weight = bold ? FontWeight.w700 : FontWeight.w500;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: selected ? MailBrand.maroonSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          hoverColor: MailBrand.page,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 4, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // unread marker
                Container(
                  width: 7,
                  height: 7,
                  margin: const EdgeInsets.only(top: 16, right: 7),
                  decoration: BoxDecoration(shape: BoxShape.circle, color: bold ? MailBrand.maroon : Colors.transparent),
                ),
                MailAvatar(name: showTo ? item.toNames.split(',').first : item.fromName, size: 38),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              who,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: MailBrand.text(14, weight: weight, color: MailBrand.ink),
                            ),
                          ),
                          if (item.count > 1)
                            Container(
                              margin: const EdgeInsets.only(left: 6),
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(color: MailBrand.goldSoft, borderRadius: BorderRadius.circular(10)),
                              child: Text('${item.count}',
                                  style: MailBrand.text(11, weight: FontWeight.w700, color: MailBrand.goldDark)),
                            ),
                          const SizedBox(width: 8),
                          Text(mailListTime(item.at),
                              style: MailBrand.text(12,
                                  weight: bold ? FontWeight.w700 : FontWeight.w400,
                                  color: bold ? MailBrand.maroon : MailBrand.inkSoft)),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          if (folder == MailFolder.drafts)
                            Container(
                              margin: const EdgeInsets.only(right: 6),
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(color: MailBrand.goldSoft, borderRadius: BorderRadius.circular(6)),
                              child: Text('Draft', style: MailBrand.text(11, weight: FontWeight.w700, color: MailBrand.goldDark)),
                            ),
                          Expanded(
                            child: Text(
                              item.subject.isEmpty ? '(no subject)' : item.subject,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: MailBrand.text(13.5, weight: weight, color: bold ? MailBrand.maroon : MailBrand.ink),
                            ),
                          ),
                          if (item.hasAttachments)
                            const Padding(
                              padding: EdgeInsets.only(left: 6),
                              child: Icon(Icons.attach_file_rounded, size: 15, color: MailBrand.goldDark),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.preview,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: MailBrand.text(13, color: MailBrand.inkSoft),
                      ),
                    ],
                  ),
                ),
                if (folder != MailFolder.drafts && folder != MailFolder.trash)
                  IconButton(
                    tooltip: item.starred ? 'Remove star' : 'Star',
                    visualDensity: VisualDensity.compact,
                    onPressed: () async {
                      try {
                        await ref.read(mailApiServiceProvider).updateThread(item.threadId, starred: !item.starred);
                        ref.read(mailRefreshProvider.notifier).bump();
                      } catch (e) {
                        if (context.mounted) showErrorSnackBar(context, e);
                      }
                    },
                    icon: Icon(item.starred ? Icons.star_rounded : Icons.star_border_rounded,
                        size: 20, color: item.starred ? MailBrand.star : MailBrand.border),
                  )
                else
                  const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
