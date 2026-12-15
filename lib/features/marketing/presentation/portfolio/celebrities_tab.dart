import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/marketing/data/contacts_models.dart';
import 'package:nizan_crm/features/marketing/data/portfolio_models.dart';
import 'package:nizan_crm/features/marketing/data/team_models.dart' show TeamRefusal;
import 'package:nizan_crm/features/marketing/presentation/kit/mkt_kit.dart';
import 'package:nizan_crm/features/marketing/presentation/portfolio/contact_editors.dart';
import 'package:nizan_crm/features/marketing/presentation/portfolio/contacts_widgets.dart';
import 'package:nizan_crm/features/marketing/presentation/portfolio/portfolio_widgets.dart';
import 'package:nizan_crm/features/marketing/presentation/portfolio/shoot_editor.dart';
import 'package:nizan_crm/features/marketing/presentation/portfolio/shoot_planner_tab.dart' show ShootDetailCard;
import 'package:nizan_crm/features/marketing/services/contacts_service.dart';
import 'package:nizan_crm/features/marketing/services/team_service.dart' show TeamFilter;

/// Portfolio Management → Celebrities: the celebrities the team shoots with (or wants to) — who they are, their manager, their fee,
/// where the relationship stands; their shoots, their portfolio (the gallery items of those shoots) and every contact with them.
class CelebritiesTab extends ConsumerWidget {
  const CelebritiesTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(celebritiesProvider);
    return RefreshIndicator(
      onRefresh: () async => refreshContacts(ref),
      child: async.when(
        loading: () => ListView(children: const [SizedBox(height: 200), Center(child: CircularProgressIndicator())]),
        error: (e, _) => ListView(children: [AppErrorView(error: e, onRetry: () => refreshContacts(ref))]),
        data: (d) {
          final selected = ref.watch(selectedCelebrityProvider);
          final openId = d.items.any((c) => c.id == selected) ? selected : (d.items.isEmpty ? null : d.items.first.id);
          return ListView(
            key: const Key('pf_celebrities_list'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              MktKpiRow(minWidth: 170, children: [
                MktKpiCard(key: const Key('cel_kpi_all'), icon: Icons.star_outline_rounded, value: '${d.count('all')}', label: 'Celebrities', tint: Mkt.pink),
                MktKpiCard(key: const Key('cel_kpi_active'), icon: Icons.handshake_outlined, value: '${d.count('active')}', label: 'Working with us', tint: Mkt.good),
                MktKpiCard(key: const Key('cel_kpi_talks'), icon: Icons.forum_outlined, value: '${d.count('in_talks')}', label: 'In talks', tint: Mkt.warn),
                MktKpiCard(key: const Key('cel_kpi_prospect'), icon: Icons.person_search_outlined, value: '${d.count('prospect')}', label: 'Prospects', tint: Mkt.blue),
              ]),
              const SizedBox(height: 12),
              MktGrid(breakpoint: 980, rows: [
                [
                  (4, _CelebrityList(data: d, openId: openId)),
                  (8, openId == null ? const MktCard(title: 'Celebrity', icon: Icons.star_outline_rounded, child: MktEmpty('Add a celebrity to keep their details, shoots, portfolio and every contact with them here.', icon: Icons.star_outline_rounded, height: 200)) : CelebrityDetailCard(key: ValueKey('celeb_$openId'), id: openId)),
                ],
              ]),
            ],
          );
        },
      ),
    );
  }
}

class _CelebrityList extends ConsumerStatefulWidget {
  const _CelebrityList({required this.data, required this.openId});
  final ContactList<CelebrityRow> data;
  final String? openId;
  @override
  ConsumerState<_CelebrityList> createState() => _CelebrityListState();
}

class _CelebrityListState extends ConsumerState<_CelebrityList> {
  late final _search = TextEditingController(text: ref.read(celebrityQueryProvider).q);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _set(ContactsQuery q) => ref.read(celebrityQueryProvider.notifier).state = q;

  Future<void> _add() async {
    final saved = await showCelebrityEditor(context);
    if (saved != null) ref.read(selectedCelebrityProvider.notifier).state = saved.id;
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final q = ref.watch(celebrityQueryProvider);
    return MktCard(
      title: q.archived ? 'Archived celebrities' : 'Celebrities',
      icon: Icons.star_outline_rounded,
      trailing: TextButton(key: const Key('cel_add'), onPressed: _add, child: Text('+ Add', style: mktText(11.5, weight: FontWeight.w700, color: Mkt.primary))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TextField(
          key: const Key('cel_search'),
          controller: _search,
          onChanged: (v) => _set(q.copyWith(q: v)),
          style: mktText(13),
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search_rounded, size: 18), hintText: 'Search name, city, manager…', isDense: true, contentPadding: const EdgeInsets.symmetric(vertical: 10), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: const BorderSide(color: Mkt.border)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: const BorderSide(color: Mkt.primary))),
        ),
        const SizedBox(height: 8),
        // the chips wrap onto a second line rather than scroll out of sight
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final f in [('all', 'All'), ...kCelebrityStatuses]) MktFilterChip(key: Key('cel_status_${f.$1}'), label: f.$2, count: d.count(f.$1), selected: q.filter == f.$1, onTap: () => _set(q.copyWith(filter: f.$1))),
          MktFilterChip(key: const Key('cel_archived'), label: 'Archived', selected: q.archived, onTap: () => _set(q.copyWith(archived: !q.archived, filter: 'all'))),
        ]),
        const SizedBox(height: 8),
        if (d.items.isEmpty)
          MktEmpty(q.archived ? 'No archived celebrities.' : (q.q.trim().isNotEmpty || q.filter != 'all' ? 'No celebrity matches.' : 'No celebrities yet. Add the ones you shoot with, or want to.'), icon: Icons.star_outline_rounded, height: 130),
        for (final c in d.items)
          InkWell(
            key: Key('cel_row_${c.id}'),
            borderRadius: BorderRadius.circular(12),
            onTap: () => ref.read(selectedCelebrityProvider.notifier).state = c.id,
            child: Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: c.id == widget.openId ? Mkt.primarySoft : Mkt.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: c.id == widget.openId ? Mkt.primary : Mkt.border)),
              child: Row(children: [
                ContactAvatar(name: c.name, photoUrl: c.photoUrl, size: 40),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: mktText(12.5, weight: FontWeight.w800)),
                    Text([c.professionLabel, if (c.city.isNotEmpty) c.city].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: mktText(10.5, color: Mkt.inkSoft)),
                    Text(
                      [c.shoots == 0 ? 'No shoots yet' : '${c.shoots} shoot${c.shoots == 1 ? '' : 's'}', if (c.portfolio > 0) '${c.portfolio} in portfolio', if (c.lastContact != null) 'contact ${shootDay(c.lastContact!, pattern: 'd MMM')}'].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: mktText(10.5, color: Mkt.inkSoft),
                    ),
                  ]),
                ),
                const SizedBox(width: 6),
                MktChip(c.statusLabel, color: celebrityStatusColor(c.status)),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// A shoot opened over the page (from a celebrity's or a vendor's list of shoots) — the planner's own card.
Future<void> showShootQuickView(BuildContext context, String shootId) {
  final card = SingleChildScrollView(padding: const EdgeInsets.all(12), child: ShootDetailCard(id: shootId));
  if (MediaQuery.sizeOf(context).width >= 760) {
    return showDialog<void>(context: context, builder: (_) => Dialog(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 860, maxHeight: 760), child: card)));
  }
  return showModalBottomSheet<void>(context: context, isScrollControlled: true, useSafeArea: true, showDragHandle: true, builder: (_) => card);
}

/// One celebrity's page: profile, manager, fee, notes; their shoots; their portfolio; the contact log.
class CelebrityDetailCard extends ConsumerStatefulWidget {
  const CelebrityDetailCard({super.key, required this.id});
  final String id;
  @override
  ConsumerState<CelebrityDetailCard> createState() => _CelebrityDetailCardState();
}

class _CelebrityDetailCardState extends ConsumerState<CelebrityDetailCard> {
  Future<void> _run(Future<void> Function() call, {String? done}) async {
    try {
      await call();
      if (mounted && done != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
    } on TeamRefusal catch (r) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(r.message)));
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    }
  }

  Future<void> _archive(CelebrityRow c) => _run(() async {
        await ref.read(marketingContactsServiceProvider).saveCelebrity({'archived': !c.archived}, id: c.id);
        ref.read(selectedCelebrityProvider.notifier).state = null;
        refreshContacts(ref);
      }, done: c.archived ? '${c.name} is back in the list.' : '${c.name} is archived — their shoots keep them; new shoots cannot pick them.');

  Future<void> _delete(CelebrityRow c) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (x) => AlertDialog(
        title: Text('Delete ${c.name}?'),
        content: const Text('They are removed from the list, with their contact log. This cannot be undone.'),
        actions: [TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('Cancel')), FilledButton(key: const Key('cel_delete_confirm'), style: FilledButton.styleFrom(backgroundColor: Mkt.bad), onPressed: () => Navigator.pop(x, true), child: const Text('Delete'))],
      ),
    );
    if (yes != true) return;
    await _run(() async {
      await ref.read(marketingContactsServiceProvider).deleteCelebrity(c.id);
      ref.read(selectedCelebrityProvider.notifier).state = null;
      refreshContacts(ref);
    });
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(celebrityDetailProvider(widget.id));
    return async.when(
      loading: () => const MktCard(title: 'Celebrity', icon: Icons.star_outline_rounded, child: SizedBox(height: 240, child: Center(child: CircularProgressIndicator()))),
      error: (e, _) => MktCard(title: 'Celebrity', icon: Icons.star_outline_rounded, child: AppErrorView(error: e, onRetry: () => ref.invalidate(celebrityDetailProvider(widget.id)))),
      data: (d) {
        final c = d.row;
        return MktCard(
          key: const Key('cel_detail'),
          title: c.name,
          subtitle: [c.professionLabel, if (c.city.isNotEmpty) c.city].join(' · '),
          icon: Icons.star_rounded,
          iconColor: Mkt.pink,
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            TextButton.icon(key: const Key('cel_edit'), onPressed: () => showCelebrityEditor(context, celebrity: c), icon: const Icon(Icons.edit_outlined, size: 16), label: const Text('Edit')),
            PopupMenuButton<String>(
              key: const Key('cel_menu'),
              onSelected: (v) => v == 'delete' ? _delete(c) : _archive(c),
              itemBuilder: (_) => [
                PopupMenuItem(value: 'archive', child: Text(c.archived ? 'Bring back' : 'Archive')),
                if (d.canDelete) const PopupMenuItem(value: 'delete', child: Text('Delete', style: TextStyle(color: Mkt.bad))),
              ],
            ),
          ]),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ContactAvatar(name: c.name, photoUrl: c.photoUrl, size: 64),
              const SizedBox(width: 14),
              Expanded(
                child: Wrap(spacing: 6, runSpacing: 6, children: [
                  MktChip(c.statusLabel, color: celebrityStatusColor(c.status)),
                  if (c.archived) const MktChip('Archived', color: Mkt.grey),
                  if (c.followers != null) MktChip('${followersText(c.followers!)} followers', color: Mkt.blue),
                  if (c.feeText.isNotEmpty) MktChip('Fee ${c.feeText}', color: Mkt.primary),
                  _Stat(key: const Key('cel_stat_shoots'), label: 'Shoots', value: '${c.shoots}'),
                  _Stat(key: const Key('cel_stat_portfolio'), label: 'Portfolio', value: '${c.portfolio}'),
                  _Stat(label: 'Last contact', value: c.lastContact == null ? '—' : shootDay(c.lastContact!, pattern: 'd MMM yyyy')),
                ]),
              ),
            ]),
            const SizedBox(height: 10),
            if (c.instagram.isNotEmpty) ContactFact(key: const Key('cel_instagram'), icon: Icons.camera_alt_outlined, label: 'Instagram', value: c.instagram, onTap: () => openContactUri(instagramUri(c.instagram))),
            if (c.managerName.isNotEmpty) ContactFact(icon: Icons.person_outline_rounded, label: 'Manager', value: c.managerName),
            if (c.managerPhone.isNotEmpty) ContactFact(key: const Key('cel_phone'), icon: Icons.call_outlined, label: 'Phone', value: c.managerPhone, onTap: () => openContactUri(phoneUri(c.managerPhone))),
            if (c.managerEmail.isNotEmpty) ContactFact(icon: Icons.mail_outline_rounded, label: 'Email', value: c.managerEmail, onTap: () => openContactUri(emailUri(c.managerEmail))),
            if (c.notes.isNotEmpty) ContactFact(icon: Icons.sticky_note_2_outlined, label: 'Notes', value: c.notes),
            if (c.instagram.isEmpty && c.managerName.isEmpty && c.managerPhone.isEmpty && c.managerEmail.isEmpty)
              Text('No contact details yet — Edit to add their Instagram and manager.', style: mktText(11.5, color: Mkt.inkSoft)),
            ContactSection(
              title: 'Shoots (${d.shootList.length})',
              trailing: c.archived
                  ? null
                  : TextButton.icon(
                      key: const Key('cel_plan_shoot'),
                      onPressed: () => showShootEditor(context, ref, celebrity: CelebrityChip(id: c.id, name: c.name)),
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: const Text('Plan a shoot'),
                    ),
            ),
            if (d.shootList.isEmpty) Text('No shoot names them yet.', style: mktText(11.5, color: Mkt.inkSoft)),
            for (final s in d.shootList) _ShootLine(key: Key('cel_shoot_${s.id}'), shoot: s),
            ContactSection(title: 'Portfolio (${c.portfolio})'),
            _Portfolio(assets: d.assets, total: c.portfolio),
            ContactSection(title: 'Contact log (${d.interactions.length})'),
            _ContactComposer(key: ValueKey('composer_${c.id}'), celebrityId: c.id),
            const SizedBox(height: 6),
            if (d.interactions.isEmpty) Text('No contact written yet. Keep every call, meeting, message and gift here.', style: mktText(11.5, color: Mkt.inkSoft)),
            for (final i in d.interactions)
              Padding(
                key: Key('cel_contact_${i.key}'),
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  // The kind sits on the date line, so the note gets the full width (a phone has little to spare).
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Wrap(spacing: 6, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        MktChip(i.kindLabel, color: Mkt.teal),
                        Text([shootDay(i.date), if (i.byName.isNotEmpty) i.byName].join(' · '), style: mktText(10.5, color: Mkt.inkSoft)),
                      ]),
                      const SizedBox(height: 3),
                      Text(i.note, style: mktText(12.5, weight: FontWeight.w600)),
                    ]),
                  ),
                  if (i.mine || d.canManage)
                    IconButton(
                      key: Key('cel_contact_del_${i.key}'),
                      tooltip: 'Remove',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _run(() async {
                        await ref.read(marketingContactsServiceProvider).removeInteraction(c.id, i.key);
                        refreshContacts(ref);
                      }),
                      icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Mkt.inkSoft),
                    ),
                ]),
              ),
          ]),
        );
      },
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({super.key, required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: Mkt.bg, borderRadius: BorderRadius.circular(8)),
        child: Text.rich(TextSpan(children: [TextSpan(text: '$label  ', style: mktText(10.5, color: Mkt.inkSoft)), TextSpan(text: value, style: mktText(11.5, weight: FontWeight.w800))])),
      );
}

/// A shoot in a celebrity's or a vendor's list: cover, title, day · category, status — opens the shoot over the page.
class _ShootLine extends StatelessWidget {
  const _ShootLine({super.key, required this.shoot, this.trailing});
  final ContactShoot shoot;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => showShootQuickView(context, shoot.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            ShootCover(url: shoot.coverUrl, size: 36),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(shoot.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: mktText(12.5, weight: FontWeight.w700, color: shoot.status == 'cancelled' ? Mkt.inkSoft : Mkt.ink)),
                Text([shootDay(shoot.shootDate), if (shoot.category.isNotEmpty) shoot.category].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: mktText(10.5, color: Mkt.inkSoft)),
              ]),
            ),
            const SizedBox(width: 6),
            trailing ?? MktChip(shootStatusLabel(shoot.status), color: shootStatusColor(shoot.status)),
          ]),
        ),
      );
}

/// Exposed for the Vendors tab: the same shoot line with what the vendor did and the amount.
Widget contactShootLine(ContactShoot shoot, {Key? key, Widget? trailing}) => _ShootLine(key: key, shoot: shoot, trailing: trailing);

/// The gallery items of their shoots: finals first; a tap opens the item.
class _Portfolio extends StatelessWidget {
  const _Portfolio({required this.assets, required this.total});
  final List<ShootAsset> assets;
  final int total;
  @override
  Widget build(BuildContext context) {
    if (assets.isEmpty) return Text('The photos and videos of their shoots (in the Gallery) show here.', style: mktText(11.5, color: Mkt.inkSoft));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(key: const Key('cel_portfolio'), spacing: 8, runSpacing: 8, children: [
        for (final a in assets)
          InkWell(
            key: Key('cel_asset_${a.id}'),
            borderRadius: BorderRadius.circular(10),
            onTap: a.url.isEmpty ? null : () => launchUrl(Uri.parse(a.url), mode: LaunchMode.externalApplication),
            child: Stack(children: [
              ShootCover(url: a.thumbUrl.isNotEmpty ? a.thumbUrl : (a.media == 'image' ? a.url : ''), size: 84),
              if (a.media == 'video') const Positioned(right: 4, bottom: 4, child: Icon(Icons.play_circle_fill_rounded, size: 20, color: Colors.white)),
              if (a.isFinal) const Positioned(left: 4, top: 4, child: MktChip('Final', color: Mkt.warn, solid: true)),
            ]),
          ),
      ]),
      if (total > assets.length) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Showing ${assets.length} of $total — the Gallery\'s "Celebrity work only" shows them all.', style: mktText(11, color: Mkt.inkSoft))),
    ]);
  }
}

/// Write a contact with them: the day (today unless picked), what kind, what happened.
class _ContactComposer extends ConsumerStatefulWidget {
  const _ContactComposer({super.key, required this.celebrityId});
  final String celebrityId;
  @override
  ConsumerState<_ContactComposer> createState() => _ContactComposerState();
}

class _ContactComposerState extends ConsumerState<_ContactComposer> {
  final _note = TextEditingController();
  String _kind = 'call';
  DateTime _day = DateTime.now();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: _day, firstDate: DateTime(now.year - 5), lastDate: now);
    if (d != null) setState(() => _day = d);
  }

  Future<void> _add() async {
    if (_note.text.trim().isEmpty) {
      setState(() => _error = 'Write what happened.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(marketingContactsServiceProvider).addInteraction(widget.celebrityId, {'date': TeamFilter.day(_day), 'kind': _kind, 'note': _note.text.trim()});
      _note.clear();
      refreshContacts(ref);
      if (mounted) setState(() => _saving = false);
    } on TeamRefusal catch (r) {
      if (mounted) setState(() { _error = r.message; _saving = false; });
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showErrorSnackBar(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final kind = SizedBox(
      width: 150,
      child: DropdownButtonFormField<String>(key: const Key('cel_contact_kind'), isExpanded: true, initialValue: _kind, decoration: const InputDecoration(isDense: true, border: OutlineInputBorder(), labelText: 'Kind'), items: [for (final k in kInteractionKinds) DropdownMenuItem(value: k.$1, child: Text(k.$2))], onChanged: (v) => setState(() => _kind = v ?? _kind)),
    );
    final day = MktPill(key: const Key('cel_contact_day'), label: shootDay(TeamFilter.day(_day), pattern: 'd MMM yyyy'), icon: Icons.calendar_today_outlined, trailing: false, onTap: _pickDay);
    final note = TextField(key: const Key('cel_contact_note'), controller: _note, minLines: 1, maxLines: 3, decoration: const InputDecoration(isDense: true, border: OutlineInputBorder(), labelText: 'What happened', hintText: 'Called the manager about the bridal shoot…'));
    final add = FilledButton(key: const Key('cel_contact_add'), style: FilledButton.styleFrom(backgroundColor: Mkt.maroon), onPressed: _saving ? null : _add, child: const Text('Add'));
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Mkt.bg, borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [kind, day]),
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: note), const SizedBox(width: 8), add]),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_error!, key: const Key('cel_contact_error'), style: mktText(12, weight: FontWeight.w600, color: Mkt.bad))),
      ]),
    );
  }
}
