import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/utils/rupees.dart';
import 'package:nizan_crm/features/marketing/data/contacts_models.dart';
import 'package:nizan_crm/features/marketing/data/portfolio_models.dart' show shootStatusLabel;
import 'package:nizan_crm/features/marketing/data/team_models.dart' show TeamRefusal;
import 'package:nizan_crm/features/marketing/presentation/kit/mkt_kit.dart';
import 'package:nizan_crm/features/marketing/presentation/portfolio/celebrities_tab.dart' show contactShootLine;
import 'package:nizan_crm/features/marketing/presentation/portfolio/contact_editors.dart';
import 'package:nizan_crm/features/marketing/presentation/portfolio/contacts_widgets.dart';
import 'package:nizan_crm/features/marketing/presentation/portfolio/portfolio_widgets.dart';
import 'package:nizan_crm/features/marketing/services/contacts_service.dart';

IconData vendorTypeIcon(String type) => switch (type) {
      'photographer' => Icons.photo_camera_outlined,
      'videographer' => Icons.videocam_outlined,
      'jewellery' => Icons.diamond_outlined,
      'costume' => Icons.checkroom_outlined,
      'stylist' => Icons.style_outlined,
      'makeup' => Icons.brush_outlined,
      'hair' => Icons.face_retouching_natural_outlined,
      'location' => Icons.place_outlined,
      'decor' => Icons.local_florist_outlined,
      'props' => Icons.category_outlined,
      'equipment' => Icons.lightbulb_outline_rounded,
      _ => Icons.storefront_outlined,
    };

const _photoTypes = {'photographer', 'videographer'};
const _lookTypes = {'jewellery', 'costume', 'stylist', 'makeup', 'hair'};

/// Portfolio Management → Vendors: the photographers, videographers, jewellery, costume, stylists and others the team hires for
/// shoots — contact, rate, the team's rating — and every shoot each worked on with the amount agreed there.
class VendorsTab extends ConsumerWidget {
  const VendorsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(vendorsProvider);
    return RefreshIndicator(
      onRefresh: () async => refreshContacts(ref),
      child: async.when(
        loading: () => ListView(children: const [SizedBox(height: 200), Center(child: CircularProgressIndicator())]),
        error: (e, _) => ListView(children: [AppErrorView(error: e, onRetry: () => refreshContacts(ref))]),
        data: (d) {
          final selected = ref.watch(selectedVendorProvider);
          final openId = d.items.any((v) => v.id == selected) ? selected : (d.items.isEmpty ? null : d.items.first.id);
          final agreed = d.items.fold<int>(0, (t, v) => t + v.agreedTotal);
          return ListView(
            key: const Key('pf_vendors_list'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              MktKpiRow(minWidth: 170, children: [
                MktKpiCard(key: const Key('ven_kpi_all'), icon: Icons.storefront_outlined, value: '${d.count('all')}', label: 'Vendors', tint: Mkt.teal),
                MktKpiCard(key: const Key('ven_kpi_photo'), icon: Icons.photo_camera_outlined, value: '${_photoTypes.fold<int>(0, (t, k) => t + d.count(k))}', label: 'Photo & video', tint: Mkt.blue),
                MktKpiCard(key: const Key('ven_kpi_looks'), icon: Icons.checkroom_outlined, value: '${_lookTypes.fold<int>(0, (t, k) => t + d.count(k))}', label: 'Styling & looks', tint: Mkt.pink),
                MktKpiCard(key: const Key('ven_kpi_agreed'), icon: Icons.currency_rupee_rounded, value: rupees(agreed.toDouble()), label: 'Agreed on shoots', note: 'the vendors listed below', tint: Mkt.primary),
              ]),
              const SizedBox(height: 12),
              MktGrid(breakpoint: 980, rows: [
                [
                  (4, _VendorList(data: d, openId: openId)),
                  (8, openId == null ? const MktCard(title: 'Vendor', icon: Icons.storefront_outlined, child: MktEmpty('Add a vendor to keep their contact, rate and every shoot they worked on here.', icon: Icons.storefront_outlined, height: 200)) : VendorDetailCard(key: ValueKey('vendor_$openId'), id: openId)),
                ],
              ]),
            ],
          );
        },
      ),
    );
  }
}

class _VendorList extends ConsumerStatefulWidget {
  const _VendorList({required this.data, required this.openId});
  final ContactList<VendorRow> data;
  final String? openId;
  @override
  ConsumerState<_VendorList> createState() => _VendorListState();
}

class _VendorListState extends ConsumerState<_VendorList> {
  late final _search = TextEditingController(text: ref.read(vendorQueryProvider).q);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _set(ContactsQuery q) => ref.read(vendorQueryProvider.notifier).state = q;

  Future<void> _add() async {
    final saved = await showVendorEditor(context);
    if (saved != null) ref.read(selectedVendorProvider.notifier).state = saved.id;
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final q = ref.watch(vendorQueryProvider);
    // the types in use (and the one picked), so the chips stay few
    final types = [for (final t in kVendorTypes) if (d.count(t.$1) > 0 || q.filter == t.$1) t];
    return MktCard(
      title: q.archived ? 'Archived vendors' : 'Vendors',
      icon: Icons.storefront_outlined,
      trailing: TextButton(key: const Key('ven_add'), onPressed: _add, child: Text('+ Add', style: mktText(11.5, weight: FontWeight.w700, color: Mkt.primary))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TextField(
          key: const Key('ven_search'),
          controller: _search,
          onChanged: (v) => _set(q.copyWith(q: v)),
          style: mktText(13),
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search_rounded, size: 18), hintText: 'Search name, contact, city…', isDense: true, contentPadding: const EdgeInsets.symmetric(vertical: 10), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: const BorderSide(color: Mkt.border)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: const BorderSide(color: Mkt.primary))),
        ),
        const SizedBox(height: 8),
        // the chips wrap onto a second line rather than scroll out of sight
        Wrap(spacing: 6, runSpacing: 6, children: [
          MktFilterChip(key: const Key('ven_type_all'), label: 'All', count: d.count('all'), selected: q.filter == 'all', onTap: () => _set(q.copyWith(filter: 'all'))),
          for (final t in types) MktFilterChip(key: Key('ven_type_${t.$1}'), label: t.$2, count: d.count(t.$1), selected: q.filter == t.$1, onTap: () => _set(q.copyWith(filter: t.$1))),
          MktFilterChip(key: const Key('ven_archived'), label: 'Archived', selected: q.archived, onTap: () => _set(q.copyWith(archived: !q.archived, filter: 'all'))),
        ]),
        const SizedBox(height: 8),
        if (d.items.isEmpty)
          MktEmpty(q.archived ? 'No archived vendors.' : (q.q.trim().isNotEmpty || q.filter != 'all' ? 'No vendor matches.' : 'No vendors yet. Add the photographers, jewellery, costume and others you hire.'), icon: Icons.storefront_outlined, height: 130),
        for (final v in d.items)
          InkWell(
            key: Key('ven_row_${v.id}'),
            borderRadius: BorderRadius.circular(12),
            onTap: () => ref.read(selectedVendorProvider.notifier).state = v.id,
            child: Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: v.id == widget.openId ? Mkt.primarySoft : Mkt.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: v.id == widget.openId ? Mkt.primary : Mkt.border)),
              child: Row(children: [
                Container(width: 40, height: 40, decoration: BoxDecoration(color: Mkt.tint(Mkt.teal), shape: BoxShape.circle), child: Icon(vendorTypeIcon(v.type), size: 19, color: Mkt.teal)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(v.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: mktText(12.5, weight: FontWeight.w800)),
                    Text([v.typeLabel, if (v.city.isNotEmpty) v.city].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: mktText(10.5, color: Mkt.inkSoft)),
                    Text([if (v.rateText.isNotEmpty) v.rateText, v.shoots == 0 ? 'No shoots yet' : '${v.shoots} shoot${v.shoots == 1 ? '' : 's'}'].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: mktText(10.5, color: Mkt.inkSoft)),
                  ]),
                ),
                if (v.rating > 0) ...[const SizedBox(width: 6), RatingStars(rating: v.rating, size: 12)],
              ]),
            ),
          ),
      ]),
    );
  }
}

/// One vendor's page: contact, rate, rating, notes, and every shoot they worked on with the amount agreed.
class VendorDetailCard extends ConsumerStatefulWidget {
  const VendorDetailCard({super.key, required this.id});
  final String id;
  @override
  ConsumerState<VendorDetailCard> createState() => _VendorDetailCardState();
}

class _VendorDetailCardState extends ConsumerState<VendorDetailCard> {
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

  Future<void> _archive(VendorRow v) => _run(() async {
        await ref.read(marketingContactsServiceProvider).saveVendor({'archived': !v.archived}, id: v.id);
        ref.read(selectedVendorProvider.notifier).state = null;
        refreshContacts(ref);
      }, done: v.archived ? '${v.name} is back in the list.' : '${v.name} is archived — their shoots keep them; new shoots cannot pick them.');

  Future<void> _delete(VendorRow v) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (x) => AlertDialog(
        title: Text('Delete ${v.name}?'),
        content: const Text('They are removed from the list. This cannot be undone.'),
        actions: [TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('Cancel')), FilledButton(key: const Key('ven_delete_confirm'), style: FilledButton.styleFrom(backgroundColor: Mkt.bad), onPressed: () => Navigator.pop(x, true), child: const Text('Delete'))],
      ),
    );
    if (yes != true) return;
    await _run(() async {
      await ref.read(marketingContactsServiceProvider).deleteVendor(v.id);
      ref.read(selectedVendorProvider.notifier).state = null;
      refreshContacts(ref);
    });
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(vendorDetailProvider(widget.id));
    return async.when(
      loading: () => const MktCard(title: 'Vendor', icon: Icons.storefront_outlined, child: SizedBox(height: 240, child: Center(child: CircularProgressIndicator()))),
      error: (e, _) => MktCard(title: 'Vendor', icon: Icons.storefront_outlined, child: AppErrorView(error: e, onRetry: () => ref.invalidate(vendorDetailProvider(widget.id)))),
      data: (d) {
        final v = d.row;
        final live = d.jobs.where((j) => j.shoot.status != 'cancelled');
        return MktCard(
          key: const Key('ven_detail'),
          title: v.name,
          subtitle: [v.typeLabel, if (v.city.isNotEmpty) v.city].join(' · '),
          icon: vendorTypeIcon(v.type),
          iconColor: Mkt.teal,
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            TextButton.icon(key: const Key('ven_edit'), onPressed: () => showVendorEditor(context, vendor: v), icon: const Icon(Icons.edit_outlined, size: 16), label: const Text('Edit')),
            PopupMenuButton<String>(
              key: const Key('ven_menu'),
              onSelected: (x) => x == 'delete' ? _delete(v) : _archive(v),
              itemBuilder: (_) => [
                PopupMenuItem(value: 'archive', child: Text(v.archived ? 'Bring back' : 'Archive')),
                if (d.canDelete) const PopupMenuItem(value: 'delete', child: Text('Delete', style: TextStyle(color: Mkt.bad))),
              ],
            ),
          ]),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              MktChip(v.typeLabel, color: Mkt.teal),
              if (v.archived) const MktChip('Archived', color: Mkt.grey),
              if (v.rating > 0) KeyedSubtree(key: const Key('ven_rating'), child: RatingStars(rating: v.rating, size: 16)),
              _Pill(label: 'Shoots', value: '${v.shoots}'),
              _Pill(key: const Key('ven_agreed'), label: 'Agreed', value: rupees(v.agreedTotal.toDouble())),
              _Pill(label: 'Last shoot', value: v.lastShoot == null ? '—' : shootDay(v.lastShoot!, pattern: 'd MMM yyyy')),
            ]),
            const SizedBox(height: 10),
            if (v.rateText.isNotEmpty || v.rateNote.isNotEmpty) ContactFact(key: const Key('ven_rate'), icon: Icons.currency_rupee_rounded, label: 'Rate', value: [if (v.rateText.isNotEmpty) v.rateText, if (v.rateNote.isNotEmpty) v.rateNote].join(' — ')),
            if (v.contactName.isNotEmpty) ContactFact(icon: Icons.person_outline_rounded, label: 'Contact', value: v.contactName),
            if (v.phone.isNotEmpty) ContactFact(key: const Key('ven_phone'), icon: Icons.call_outlined, label: 'Phone', value: v.phone, onTap: () => openContactUri(phoneUri(v.phone))),
            if (v.email.isNotEmpty) ContactFact(icon: Icons.mail_outline_rounded, label: 'Email', value: v.email, onTap: () => openContactUri(emailUri(v.email))),
            if (v.instagram.isNotEmpty) ContactFact(icon: Icons.camera_alt_outlined, label: 'Instagram', value: v.instagram, onTap: () => openContactUri(instagramUri(v.instagram))),
            if (v.portfolioUrl.isNotEmpty) ContactFact(icon: Icons.link_rounded, label: 'Portfolio', value: v.portfolioUrl, onTap: () => openContactUri(Uri.tryParse(v.portfolioUrl))),
            if (v.notes.isNotEmpty) ContactFact(icon: Icons.sticky_note_2_outlined, label: 'Notes', value: v.notes),
            ContactSection(title: 'Shoots (${d.jobs.length})', trailing: live.isEmpty ? null : Text('Agreed ${rupees(live.fold<int>(0, (t, j) => t + (j.amount ?? 0)).toDouble())}', key: const Key('ven_jobs_total'), style: mktText(12, weight: FontWeight.w800, color: Mkt.primary))),
            if (d.jobs.isEmpty) Text('Not on a shoot yet — pick them in a shoot plan (Edit plan → Vendors).', style: mktText(11.5, color: Mkt.inkSoft)),
            for (final (i, j) in d.jobs.indexed)
              contactShootLine(
                j.shoot,
                key: Key('ven_job_$i'),
                trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(j.amount == null ? '—' : rupees(j.amount!.toDouble()), style: mktText(12, weight: FontWeight.w800, color: j.shoot.status == 'cancelled' ? Mkt.inkSoft : Mkt.ink)),
                  Text(j.shoot.status == 'cancelled' ? 'Cancelled' : (j.service.isEmpty ? shootStatusLabel(j.shoot.status) : j.service), style: mktText(10.5, color: Mkt.inkSoft)),
                ]),
              ),
          ]),
        );
      },
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({super.key, required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: Mkt.bg, borderRadius: BorderRadius.circular(8)),
        child: Text.rich(TextSpan(children: [TextSpan(text: '$label  ', style: mktText(10.5, color: Mkt.inkSoft)), TextSpan(text: value, style: mktText(11.5, weight: FontWeight.w800))])),
      );
}
