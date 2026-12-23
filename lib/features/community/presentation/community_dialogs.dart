import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/features/community/controllers/community_api_service.dart';
import 'package:nizan_crm/features/community/data/community_models.dart';
import 'package:nizan_crm/features/community/presentation/community_widgets.dart';
import 'package:nizan_crm/features/mail/presentation/mail_style.dart';
import 'package:nizan_crm/features/mail/presentation/mail_widgets.dart' show MailAvatar;

Widget _label(String text) => Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Text(text.toUpperCase(), style: MailBrand.eyebrow()),
    );

/// Make a group: for a whole team (members follow the department), or for
/// chosen people. Pops with the new group's id.
class CommunityCreateDialog extends ConsumerStatefulWidget {
  const CommunityCreateDialog({super.key, required this.me});
  final CommunityMe me;

  @override
  ConsumerState<CommunityCreateDialog> createState() => _CommunityCreateDialogState();
}

class _CommunityCreateDialogState extends ConsumerState<CommunityCreateDialog> {
  final _name = TextEditingController();
  final _about = TextEditingController();
  late final List<CommunityTeam> _free = widget.me.teams.where((t) => !t.hasGroup).toList();
  late bool _forTeam = _free.isNotEmpty;
  late String? _teamId = _free.length == 1 ? _free.first.id : null;
  final Set<String> _picked = {};
  bool _onlyAdmins = false;
  bool _saving = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    if (_teamId != null) _name.text = '${_free.first.name} Team';
  }

  @override
  void dispose() {
    _name.dispose();
    _about.dispose();
    super.dispose();
  }

  void _pickTeam(CommunityTeam t) => setState(() {
        // Fill the name in, unless they typed their own.
        final old = _free.where((x) => x.id == _teamId).firstOrNull;
        if (_name.text.trim().isEmpty || _name.text == '${old?.name} Team') _name.text = '${t.name} Team';
        _teamId = t.id;
      });

  Future<void> _save() async {
    final problem = _name.text.trim().isEmpty
        ? 'Give the group a name.'
        : _forTeam && _teamId == null
            ? 'Choose a team.'
            : !_forTeam && _picked.isEmpty
                ? 'Choose at least one person.'
                : null;
    setState(() => _problem = problem);
    if (problem != null) return;
    setState(() => _saving = true);
    try {
      final id = await ref.read(communityApiServiceProvider).createGroup(
            name: _name.text.trim(),
            description: _about.text.trim(),
            departmentId: _forTeam ? _teamId : null,
            memberIds: _picked.toList(),
            onlyAdminsPost: _onlyAdmins,
          );
      ref.read(communityRefreshProvider.notifier).bump();
      if (mounted) Navigator.pop(context, id);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _problem = friendlyErrorMessage(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) => MailDialog(
        eyebrow: 'COMMUNITY',
        title: 'New group',
        icon: Icons.group_add_outlined,
        actions: [
          mailQuietButton('Cancel', _saving ? null : () => Navigator.pop(context)),
          FilledButton(style: MailBrand.filled(), onPressed: _saving ? null : _save, child: Text(_saving ? 'Making…' : 'Make group')),
        ],
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<bool>(
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: MailBrand.maroonSoft,
                  selectedForegroundColor: MailBrand.maroon,
                  side: const BorderSide(color: MailBrand.border),
                ),
                segments: const [
                  ButtonSegment(value: true, icon: Icon(Icons.groups_rounded), label: Text('A whole team')),
                  ButtonSegment(value: false, icon: Icon(Icons.person_add_alt_rounded), label: Text('Chosen people')),
                ],
                selected: {_forTeam},
                onSelectionChanged: (s) => setState(() => _forTeam = s.first),
              ),
              if (_forTeam) ...[
                _label('Team'),
                if (_free.isEmpty)
                  Text(
                    widget.me.teams.isEmpty
                        ? 'Your own team is not set yet. Ask HR to set your department.'
                        : 'Every team you can choose already has its group.',
                    style: MailBrand.text(13.5, color: MailBrand.inkSoft),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in _free)
                        ChoiceChip(
                          label: Text(t.name),
                          selected: t.id == _teamId,
                          selectedColor: MailBrand.maroonSoft,
                          onSelected: (_) => _pickTeam(t),
                        ),
                    ],
                  ),
                const SizedBox(height: 8),
                Text(
                  'Everyone in this department is added automatically. New staff join and people who change department '
                  'leave on their own.',
                  style: MailBrand.text(12.5, color: MailBrand.inkSoft, height: 1.4),
                ),
              ],
              _label('Group name'),
              TextField(
                key: const Key('community_name'),
                controller: _name,
                maxLength: 80,
                decoration: communityInput('Group name').copyWith(counterText: ''),
              ),
              _label('About (optional)'),
              TextField(controller: _about, maxLength: 500, minLines: 1, maxLines: 3, decoration: communityInput('What this group is for').copyWith(counterText: '')),
              const SizedBox(height: 10),
              _OnlyAdminsSwitch(value: _onlyAdmins, onChanged: (v) => setState(() => _onlyAdmins = v)),
              _label(_forTeam ? 'Also add (optional)' : 'People'),
              SizedBox(
                height: 260,
                child: _PeoplePicker(
                  picked: _picked,
                  hide: (p) => p.userId == ref.read(authSessionProvider)?.userId || (_forTeam && p.teamIds.contains(_teamId)),
                  onChanged: () => setState(() {}),
                ),
              ),
              if (_problem != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_problem!, style: MailBrand.text(13.5, weight: FontWeight.w600, color: const Color(0xFFB42318))),
                ),
            ],
          ),
        ),
      );
}

class _OnlyAdminsSwitch extends StatelessWidget {
  const _OnlyAdminsSwitch({required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        activeThumbColor: MailBrand.maroon,
        title: Text('Only group admins can write', style: MailBrand.text(14.5, weight: FontWeight.w600)),
        subtitle: Text('For announcements. Everyone else can read.', style: MailBrand.text(12.5, color: MailBrand.inkSoft)),
        value: value,
        onChanged: onChanged,
      );
}

/// Search the staff by name or team and tick people. Adds to [picked] in place.
class _PeoplePicker extends ConsumerStatefulWidget {
  const _PeoplePicker({required this.picked, required this.hide, required this.onChanged});
  final Set<String> picked;
  final bool Function(CommunityPerson) hide;
  final VoidCallback onChanged;

  @override
  ConsumerState<_PeoplePicker> createState() => _PeoplePickerState();
}

class _PeoplePickerState extends ConsumerState<_PeoplePicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(communityPeopleProvider);
    return Column(
      children: [
        TextField(
          key: const Key('community_people_search'),
          onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
          decoration: communityInput('Search by name or team', icon: Icons.search_rounded),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: async.when(
            loading: () => const Center(child: CircularProgressIndicator(color: MailBrand.maroon)),
            error: (e, _) => AppErrorView(error: e, compact: true, onRetry: () => ref.invalidate(communityPeopleProvider)),
            data: (all) {
              final people = all
                  .where((p) => !widget.hide(p) && (p.name.toLowerCase().contains(_q) || p.team.toLowerCase().contains(_q)))
                  .toList();
              if (people.isEmpty) return Center(child: Text('Nobody found.', style: MailBrand.text(13.5, color: MailBrand.inkSoft)));
              return Material(
                color: Colors.transparent,
                child: ListView.builder(
                  itemCount: people.length,
                  itemBuilder: (_, i) {
                    final p = people[i];
                    return CheckboxListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      activeColor: MailBrand.maroon,
                      secondary: MailAvatar(name: p.name, size: 34),
                      title: Text(p.name, style: MailBrand.text(14, weight: FontWeight.w600)),
                      subtitle: Text(p.team.isEmpty ? 'No team set' : p.team, style: MailBrand.text(12, color: MailBrand.inkSoft)),
                      value: widget.picked.contains(p.userId),
                      onChanged: (on) {
                        on == true ? widget.picked.add(p.userId) : widget.picked.remove(p.userId);
                        widget.onChanged();
                      },
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Group info: who is in it, and (for its admins) running it.
/// Pops with true when the person is no longer in the group.
class CommunityGroupDialog extends ConsumerStatefulWidget {
  const CommunityGroupDialog({super.key, required this.groupId});
  final String groupId;

  @override
  ConsumerState<CommunityGroupDialog> createState() => _CommunityGroupDialogState();
}

class _CommunityGroupDialogState extends ConsumerState<CommunityGroupDialog> {
  bool _busy = false;
  CommunityApiService get _api => ref.read(communityApiServiceProvider);

  Future<bool> _do(Future<void> Function() call) async {
    if (_busy) return false;
    setState(() => _busy = true);
    try {
      await call();
      ref.read(communityRefreshProvider.notifier).bump();
      return true;
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _end(CommunityGroup g, {required bool delete}) async {
    final yes = await showMailConfirm(
      context,
      title: delete ? 'Delete this group?' : 'Leave this group?',
      message: delete
          ? '"${g.name}" and its messages disappear for all ${g.members.length} members.'
          : 'You will no longer see "${g.name}" or its messages.',
      confirmLabel: delete ? 'Delete group' : 'Leave',
      icon: delete ? Icons.delete_outline_rounded : Icons.logout_rounded,
      danger: true,
    );
    if (!yes || !mounted) return;
    final ok = await _do(() => delete ? _api.deleteGroup(g.id) : _api.leave(g.id));
    if (ok && mounted) Navigator.pop(context, true);
  }

  Future<void> _edit(CommunityGroup g) async {
    final name = TextEditingController(text: g.name);
    final about = TextEditingController(text: g.description);
    final save = await showDialog<bool>(
      context: context,
      builder: (c) => MailDialog(
        eyebrow: 'COMMUNITY',
        title: 'Edit group',
        icon: Icons.edit_outlined,
        width: 460,
        actions: [
          mailQuietButton('Cancel', () => Navigator.pop(c, false)),
          FilledButton(style: MailBrand.filled(), onPressed: () => Navigator.pop(c, true), child: const Text('Save')),
        ],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(controller: name, maxLength: 80, decoration: communityInput('Group name')),
            const SizedBox(height: 8),
            TextField(controller: about, maxLength: 500, minLines: 2, maxLines: 4, decoration: communityInput('What this group is for')),
          ],
        ),
      ),
    );
    if (save == true) await _do(() => _api.updateGroup(g.id, name: name.text, description: about.text));
  }

  Future<void> _add(CommunityGroup g) async {
    final picked = <String>{};
    final inGroup = g.members.map((m) => m.userId).toSet();
    final add = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, redraw) => MailDialog(
          eyebrow: 'COMMUNITY',
          title: 'Add people',
          icon: Icons.person_add_alt_rounded,
          width: 480,
          actions: [
            mailQuietButton('Cancel', () => Navigator.pop(c, false)),
            FilledButton(
              style: MailBrand.filled(),
              onPressed: picked.isEmpty ? null : () => Navigator.pop(c, true),
              child: Text(picked.isEmpty ? 'Add' : 'Add ${picked.length}'),
            ),
          ],
          child: SizedBox(
            height: 360,
            child: _PeoplePicker(picked: picked, hide: (p) => inGroup.contains(p.userId), onChanged: () => redraw(() {})),
          ),
        ),
      ),
    );
    if (add == true) await _do(() => _api.addMembers(g.id, picked.toList()));
  }

  Future<void> _remove(CommunityGroup g, CommunityMember m) async {
    final yes = await showMailConfirm(
      context,
      title: 'Remove ${m.name}?',
      message: 'They will no longer see this group or its messages.',
      confirmLabel: 'Remove',
      icon: Icons.person_remove_outlined,
      danger: true,
    );
    if (yes) await _do(() => _api.removeMember(g.id, m.userId));
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(communityGroupProvider(widget.groupId));
    final g = async.asData?.value ?? async.unwrapPrevious().asData?.value;
    if (g == null) {
      return MailDialog(
        eyebrow: 'COMMUNITY',
        title: 'Group info',
        child: async.hasError
            ? AppErrorView(error: async.error, compact: true, onRetry: () => ref.invalidate(communityGroupProvider(widget.groupId)))
            : const SizedBox(height: 160, child: Center(child: CircularProgressIndicator(color: MailBrand.maroon))),
      );
    }
    final myId = ref.watch(authSessionProvider)?.userId;
    return MailDialog(
      eyebrow: g.team.isEmpty ? 'COMMUNITY' : '${g.team.toUpperCase()} TEAM GROUP',
      title: g.name,
      icon: g.team.isEmpty ? Icons.forum_rounded : Icons.groups_rounded,
      headerAction: g.isAdmin
          ? IconButton(tooltip: 'Edit group', color: Colors.white, onPressed: _busy ? null : () => _edit(g), icon: const Icon(Icons.edit_outlined))
          : null,
      actions: [
        if (g.canLeave)
          OutlinedButton(style: MailBrand.outlined(), onPressed: _busy ? null : () => _end(g, delete: false), child: const Text('Leave group')),
        if (g.isAdmin)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: const Color(0xFFB42318)),
            onPressed: _busy ? null : () => _end(g, delete: true),
            child: const Text('Delete group'),
          ),
      ],
      child: Material(
        color: Colors.transparent,
        child: ListView(
          shrinkWrap: true,
          children: [
            if (g.description.isNotEmpty)
              Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(g.description, style: MailBrand.text(14.5, height: 1.45))),
            Text('Only the people below can see this group.', style: MailBrand.text(12.5, color: MailBrand.inkSoft)),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: MailBrand.maroon,
              title: Text('Mute alerts', style: MailBrand.text(14.5, weight: FontWeight.w600)),
              value: g.muted,
              onChanged: _busy ? null : (v) => _do(() => _api.mute(g.id, v)),
            ),
            if (g.isAdmin)
              _OnlyAdminsSwitch(
                value: g.onlyAdminsPost,
                onChanged: (v) => _do(() => _api.updateGroup(g.id, onlyAdminsPost: v)),
              ),
            Row(
              children: [
                Expanded(child: _label('${g.members.length} members')),
                if (g.isAdmin)
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: MailBrand.maroon),
                    onPressed: _busy ? null : () => _add(g),
                    icon: const Icon(Icons.person_add_alt_rounded, size: 18),
                    label: const Text('Add people'),
                  ),
              ],
            ),
            for (final m in g.members)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: MailAvatar(name: m.name, size: 36),
                title: Text(m.userId == myId ? '${m.name} (you)' : m.name, style: MailBrand.text(14, weight: FontWeight.w600)),
                subtitle: m.team.isEmpty ? null : Text(m.team, style: MailBrand.text(12, color: MailBrand.inkSoft)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (m.admin) const CommunityTag('Admin'),
                    if (g.isAdmin && m.userId != myId)
                      PopupMenuButton<String>(
                        tooltip: 'Options for ${m.name}',
                        enabled: !_busy,
                        color: MailBrand.card,
                        icon: const Icon(Icons.more_vert_rounded, size: 18),
                        onSelected: (v) => v == 'remove' ? _remove(g, m) : _do(() => _api.setAdmin(g.id, m.userId, !m.admin)),
                        itemBuilder: (_) => [
                          PopupMenuItem(value: 'admin', child: Text(m.admin ? 'Remove as admin' : 'Make group admin')),
                          PopupMenuItem(
                            value: 'remove',
                            enabled: !m.auto,
                            child: Text(m.auto ? 'In the group through their team' : 'Remove from group'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Who has read one of my messages.
class CommunitySeenDialog extends ConsumerStatefulWidget {
  const CommunitySeenDialog({super.key, required this.groupId, required this.messageId});
  final String groupId;
  final String messageId;

  @override
  ConsumerState<CommunitySeenDialog> createState() => _CommunitySeenDialogState();
}

class _CommunitySeenDialogState extends ConsumerState<CommunitySeenDialog> {
  late final Future<CommunitySeen> _seen =
      ref.read(communityApiServiceProvider).getSeen(widget.groupId, widget.messageId);

  @override
  Widget build(BuildContext context) => MailDialog(
        eyebrow: 'COMMUNITY',
        title: 'Seen by',
        icon: Icons.done_all_rounded,
        width: 420,
        child: FutureBuilder<CommunitySeen>(
          future: _seen,
          builder: (_, s) {
            if (s.hasError) return AppErrorView(error: s.error, compact: true);
            final d = s.data;
            if (d == null) return const SizedBox(height: 120, child: Center(child: CircularProgressIndicator(color: MailBrand.maroon)));
            Widget person(String n) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(children: [
                    MailAvatar(name: n, size: 32),
                    const SizedBox(width: 12),
                    Expanded(child: Text(n, style: MailBrand.text(14))),
                  ]),
                );
            return ListView(
              shrinkWrap: true,
              children: [
                _label('Seen · ${d.seen.length}'),
                if (d.seen.isEmpty) Text('Nobody yet.', style: MailBrand.text(13.5, color: MailBrand.inkSoft)),
                ...d.seen.map(person),
                if (d.notYet.isNotEmpty) ...[_label('Not yet · ${d.notYet.length}'), ...d.notYet.map(person)],
              ],
            );
          },
        ),
      );
}
