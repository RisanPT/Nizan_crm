import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/community/controllers/community_api_service.dart';
import 'package:nizan_crm/features/community/data/community_models.dart';
import 'package:nizan_crm/features/community/presentation/community_chat_view.dart';
import 'package:nizan_crm/features/community/presentation/community_dialogs.dart';
import 'package:nizan_crm/features/community/presentation/community_widgets.dart';
import 'package:nizan_crm/features/mail/presentation/mail_style.dart';
import 'package:nizan_crm/features/mail/presentation/mail_widgets.dart' show mailListTime;

/// Community (`/community`, `/community/:id`): the groups I am in and the open
/// one. Wide screens show both; narrower ones the list, then the chat.
class CommunityPage extends ConsumerWidget {
  const CommunityPage({super.key, this.groupId});
  final String? groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The shell's sidebar takes ~260px on desktop; this is the screen width.
    final wide = MediaQuery.sizeOf(context).width >= 1080;
    final id = groupId;

    void toList() => context.go('/community');
    Widget chat({required bool back}) => CommunityChatView(
          key: ValueKey(id),
          groupId: id!,
          onBack: back ? toList : null,
          onGone: () {
            ref.read(communityRefreshProvider.notifier).bump();
            showWarningSnackBar(context, 'You are no longer in this group.');
            toList();
          },
        );

    if (!wide) {
      return Scaffold(
        backgroundColor: MailBrand.card,
        body: id == null ? const _GroupList() : chat(back: true),
      );
    }
    Widget card(Widget child) => Container(clipBehavior: Clip.antiAlias, decoration: MailBrand.cardBox(), child: child);
    return Scaffold(
      backgroundColor: MailBrand.page,
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: 340, child: card(_GroupList(selected: id))),
            const SizedBox(width: 16),
            Expanded(
              child: card(id == null
                  ? const MailEmptyState(
                      icon: Icons.forum_outlined,
                      title: 'Choose a group',
                      subtitle: "Your team's updates open here.",
                    )
                  : chat(back: false)),
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupList extends ConsumerWidget {
  const _GroupList({this.selected});
  final String? selected;

  Future<void> _create(BuildContext context, CommunityMe me) async {
    final id = await showDialog<String>(context: context, builder: (_) => CommunityCreateDialog(me: me));
    if (id != null && context.mounted) context.go('/community/$id');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncMe = ref.watch(communityMeProvider);
    final me = asyncMe.asData?.value ?? asyncMe.unwrapPrevious().asData?.value;
    final async = ref.watch(communityGroupsProvider);
    final groups = async.asData?.value ?? async.unwrapPrevious().asData?.value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 14, 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('TEAM N', style: MailBrand.eyebrow()),
                    const SizedBox(height: 2),
                    Text('Community', style: MailBrand.serif(28, color: MailBrand.maroon)),
                    if (me != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        me.team.isEmpty ? 'Your team is not set. Ask HR to set your department.' : 'Your team: ${me.team}',
                        style: MailBrand.text(12.5, color: MailBrand.inkSoft),
                      ),
                    ],
                  ],
                ),
              ),
              if (me?.canCreate ?? false)
                IconButton.filled(
                  key: const Key('community_new'),
                  tooltip: 'New group',
                  style: IconButton.styleFrom(backgroundColor: MailBrand.maroon, foregroundColor: MailBrand.gold),
                  onPressed: () => _create(context, me!),
                  icon: const Icon(Icons.group_add_outlined),
                ),
            ],
          ),
        ),
        const Divider(height: 1, color: MailBrand.border),
        Expanded(
          child: groups == null
              ? async.hasError
                  ? AppErrorView(error: async.error, onRetry: () => ref.invalidate(communityGroupsProvider))
                  : const Center(child: CircularProgressIndicator(color: MailBrand.maroon))
              : groups.isEmpty
                  ? MailEmptyState(
                      icon: Icons.groups_outlined,
                      title: 'No groups yet',
                      subtitle: me?.canCreate ?? false
                          ? 'Make the first group for your team.'
                          : 'Your groups appear here when your team head, HR or admin makes one.',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(8),
                      itemCount: groups.length,
                      itemBuilder: (_, i) => _GroupRow(
                        group: groups[i],
                        selected: groups[i].id == selected,
                        onTap: () => context.go('/community/${groups[i].id}'),
                      ),
                    ),
        ),
      ],
    );
  }
}

class _GroupRow extends StatelessWidget {
  const _GroupRow({required this.group, required this.selected, required this.onTap});
  final CommunityGroupItem group;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final g = group;
    final unread = g.unread > 0;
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
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                CommunityAvatar(name: g.name, isTeam: g.isTeam),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(g.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: MailBrand.text(14.5, weight: unread ? FontWeight.w700 : FontWeight.w600)),
                          ),
                          if (g.isTeam) const Padding(padding: EdgeInsets.only(left: 6), child: CommunityTag('TEAM')),
                          if (g.muted)
                            const Padding(
                              padding: EdgeInsets.only(left: 6),
                              child: Icon(Icons.notifications_off_outlined, size: 14, color: MailBrand.inkSoft),
                            ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        g.lastSender.isEmpty ? g.lastText : '${g.lastSender}: ${g.lastText}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: MailBrand.text(13, color: MailBrand.inkSoft),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(mailListTime(g.lastAt),
                        style: MailBrand.text(11.5, color: unread ? MailBrand.maroon : MailBrand.inkSoft)),
                    const SizedBox(height: 5),
                    if (unread)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: g.muted ? MailBrand.inkSoft : MailBrand.maroon,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(g.unread > 99 ? '99+' : '${g.unread}',
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
