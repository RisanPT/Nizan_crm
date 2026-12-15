import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/marketing/data/marketing_clients_models.dart';
import 'package:nizan_crm/features/marketing/presentation/campaignhub/hub_forms.dart' show showHubForm;
import 'package:nizan_crm/features/marketing/presentation/campaignhub/hub_widgets.dart';
import 'package:nizan_crm/features/marketing/presentation/kit/mkt_kit.dart';
import 'package:nizan_crm/features/marketing/presentation/leadreport/lead_report_widgets.dart' show LeadPager, LeadSearchField;
import 'package:nizan_crm/features/marketing/presentation/team/team_filter_bar.dart';
import 'package:nizan_crm/features/marketing/services/marketing_clients_service.dart';
import 'package:nizan_crm/features/marketing/services/team_service.dart';
import 'package:nizan_crm/features/marketing/utils/clients_excel.dart';
import 'package:nizan_crm/services/district_service.dart';

/// Marketing → Clients & Reviews: every live booking whose EVENT falls in Marketing's shared dates (and brand), with what the client said on
/// her review form — ratings, NPS, what she liked, what could be better, her testimonial and what she agreed to. Read-only, with an Excel
/// download. Phone and email are MASKED unless she ticked "You may contact me about offers and new looks" on the form (backend
/// utils/marketingClients.js); her Instagram shows only with that tick or "You may tag my social media". No street address, no staff notes.
class MarketingClientsScreen extends ConsumerWidget {
  const MarketingClientsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(marketingClientsProvider);
    return MktPage(
      child: Material(
        type: MaterialType.transparency,
        child: RefreshIndicator(
          onRefresh: () async => ref.invalidate(marketingClientsProvider),
          child: ListView(
            key: const Key('cl_list'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              MktHeader(
                icon: Icons.people_alt_outlined,
                title: 'Clients & Reviews',
                subtitle: 'Booked clients by event date, with what they said on the review form',
                actions: [...teamFilterActions(context, ref, showMember: false), const _ExcelButton()],
              ),
              const SizedBox(height: 14),
              async.when(
                loading: () => const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator())),
                error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(marketingClientsProvider)),
                data: (p) => _Body(page: p),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.page});
  final ClientsPage page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = page.kpis;
    final q = ref.watch(clientsQueryProvider);
    void set(ClientsQuery next) => ref.read(clientsQueryProvider.notifier).state = next;
    final districts = ref.watch(districtsProvider).value ?? const [];
    final districtOptions = <(String, String)>[
      ('all', 'Any district'),
      for (final d in [...districts]..sort((a, b) => a.name.compareTo(b.name))) (d.id, d.name),
      // the one chosen stays choosable even when the list has not loaded
      if (q.district != 'all' && !districts.any((d) => d.id == q.district)) (q.district, page.districts.where((g) => g.key == q.district).firstOrNull?.label ?? 'Chosen district'),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        key: const Key('cl_contact_note'),
        padding: const EdgeInsets.all(10),
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(color: Mkt.primarySoft, borderRadius: BorderRadius.circular(10)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.lock_outline_rounded, size: 16, color: Mkt.primary),
          const SizedBox(width: 8),
          Expanded(child: Text('Phone and email show in full only for clients who ticked "You may contact me about offers and new looks" on their review form. The others stay masked.', style: mktText(12, height: 1.3))),
        ]),
      ),
      if (page.truncated)
        Container(
          key: const Key('cl_truncated'),
          padding: const EdgeInsets.all(10),
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(color: Mkt.tint(Mkt.warn, 0.1), borderRadius: BorderRadius.circular(10)),
          child: Text('These dates hold more bookings than one view reads: the list may be short. Choose fewer dates.', style: mktText(12)),
        ),
      MktKpiRow(minWidth: 170, children: [
        MktKpiCard(key: const Key('cl_kpi_clients'), icon: Icons.people_alt_outlined, value: hubCount(k.clients), label: 'Clients', note: 'Events in these dates', tint: Mkt.primary),
        MktKpiCard(key: const Key('cl_kpi_reviewed'), icon: Icons.rate_review_outlined, value: hubCount(k.reviewed), label: 'Reviewed', note: k.reviewsSent == 0 ? 'No review sent yet' : '${hubPct(k.responseRate, digits: 1)} of ${hubCount(k.reviewsSent)} sent', tint: Mkt.pink),
        MktKpiCard(key: const Key('cl_kpi_rating'), icon: Icons.star_rounded, value: k.avgRating == null ? '—' : '${k.avgRating!.toStringAsFixed(1)} ★', label: 'Average Rating', note: 'Overall, out of 5', tint: Mkt.warn),
        MktKpiCard(
          key: const Key('cl_kpi_nps'),
          icon: Icons.thumb_up_alt_outlined,
          value: k.nps == null ? '—' : '${k.nps! > 0 ? '+' : ''}${k.nps}',
          label: 'NPS',
          note: k.npsAnswers == 0 ? 'No answers yet' : '${k.promoters} promoters · ${k.detractors} detractors',
          good: k.nps == null ? null : k.nps! >= 0,
          tint: Mkt.good,
        ),
        MktKpiCard(key: const Key('cl_kpi_contact'), icon: Icons.contact_phone_outlined, value: hubCount(k.mayContact), label: 'May Contact', note: 'May use review ${k.mayUse} · may tag ${k.mayTag}', tint: Mkt.blue),
      ]),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        // full width on a phone, so the hint is not cut short
        SizedBox(width: MediaQuery.sizeOf(context).width < 600 ? double.infinity : 240, child: LeadSearchField(key: const Key('cl_search'), initial: q.q, hint: 'Name, booking no., pincode, place', onChanged: (s) => set(q.copyWith(q: s)))),
        KeyedSubtree(key: const Key('cl_f_review'), child: MktDropdownPill<String>(value: q.review, options: kClientReviewFilters, onChanged: (v) => set(q.copyWith(review: v)), icon: Icons.rate_review_outlined)),
        KeyedSubtree(key: const Key('cl_f_rating'), child: MktDropdownPill<String>(value: q.rating, options: kClientRatingFilters, onChanged: (v) => set(q.copyWith(rating: v)), icon: Icons.star_outline_rounded)),
        KeyedSubtree(key: const Key('cl_f_consent'), child: MktDropdownPill<String>(value: q.consent, options: kClientConsentFilters, onChanged: (v) => set(q.copyWith(consent: v)), icon: Icons.verified_user_outlined)),
        KeyedSubtree(key: const Key('cl_f_culture'), child: MktDropdownPill<String>(value: q.culture, options: kClientCultureFilters, onChanged: (v) => set(q.copyWith(culture: v)), icon: Icons.diversity_3_outlined)),
        KeyedSubtree(key: const Key('cl_f_district'), child: MktDropdownPill<String>(value: q.district, options: districtOptions, onChanged: (v) => set(q.copyWith(district: v)), icon: Icons.location_city_outlined)),
        if (q.filtered) TextButton(key: const Key('cl_clear'), onPressed: () => set(ClientsQuery(size: q.size)), child: const Text('Clear filters')),
      ]),
      const SizedBox(height: 12),
      MktCard(
        title: 'Clients',
        icon: Icons.table_rows_outlined,
        subtitle: 'Tap a client for her review',
        child: page.items.isEmpty
            ? MktEmpty(q.filtered ? 'No client matches these filters.' : 'No booked event in these dates.', icon: Icons.people_outline_rounded, height: 120)
            : Column(children: [
                MktTable(
                  key: const Key('cl_table'),
                  minWidth: 1000,
                  rowHeight: 56,
                  columns: const [MktCol('Client', flex: 5), MktCol('Event', flex: 3), MktCol('Place', flex: 4), MktCol('Culture', flex: 2), MktCol('Package', flex: 4), MktCol('Artist', flex: 3), MktCol('Review', flex: 3), MktCol('Agreed', flex: 2)],
                  onRowTap: (i) => showClientDetail(context, page.items[i]),
                  rowKeys: [for (final c in page.items) Key('cl_row_${c.id}')],
                  rows: [for (final c in page.items) _row(c)],
                ),
                const SizedBox(height: 8),
                LeadPager(page: page.page, pageSize: page.pageSize, total: page.total, keyPrefix: 'cl', noun: 'clients', onPage: (n) => set(q.copyWith(page: n))),
              ]),
      ),
      const SizedBox(height: 12),
      MktGrid(rows: [
        [(6, _GroupCard(title: 'By Culture', icon: Icons.diversity_3_outlined, keyPrefix: 'cl_culture', groups: page.cultures)), (6, _GroupCard(title: 'By District', icon: Icons.location_city_outlined, keyPrefix: 'cl_district', groups: page.districts))],
      ]),
    ]);
  }

  List<Widget> _row(ClientRow c) {
    final r = c.review;
    return [
      Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(c.name.isEmpty ? '—' : c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: mktText(12.5, weight: FontWeight.w700)),
        Text([c.bookingNumber, c.phone].where((s) => s.isNotEmpty).join(' · '), key: Key('cl_phone_${c.id}'), maxLines: 1, overflow: TextOverflow.ellipsis, style: mktText(11, color: Mkt.inkSoft)),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(c.eventDate.isEmpty ? '—' : hubDay(c.eventDate, pattern: 'd MMM yyyy'), style: mktText(12)),
        if (c.days > 1) Text('${c.days} days', style: mktText(10.5, color: Mkt.inkSoft)),
      ]),
      Text(c.place.isEmpty ? '—' : c.place, maxLines: 2, overflow: TextOverflow.ellipsis, style: mktText(11.5)),
      Text(c.culture.isEmpty ? '—' : c.culture, maxLines: 1, overflow: TextOverflow.ellipsis, style: mktText(11.5, color: c.cultureSet ? Mkt.ink : Mkt.inkSoft)),
      Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(c.packageName.isEmpty ? '—' : c.packageName, maxLines: 1, overflow: TextOverflow.ellipsis, style: mktText(11.5)),
        Text(hubInr(c.value, compact: true), style: mktText(10.5, color: Mkt.inkSoft)),
      ]),
      Text(c.artists.isEmpty ? '—' : c.artists.join(', '), maxLines: 2, overflow: TextOverflow.ellipsis, style: mktText(11.5)),
      r.submitted
          ? Text(r.overall > 0 ? '${r.overall} ★${r.nps == null ? '' : ' · NPS ${r.nps}'}' : 'Reviewed', key: Key('cl_review_${c.id}'), style: mktText(12, weight: FontWeight.w700, color: r.overall >= 4 ? Mkt.good : (r.overall > 0 && r.overall <= 3 ? Mkt.bad : Mkt.ink)))
          : Text(r.stateLabel, key: Key('cl_review_${c.id}'), maxLines: 1, overflow: TextOverflow.ellipsis, style: mktText(11.5, color: Mkt.inkSoft)),
      Row(children: [
        if (r.mayContact) const Tooltip(message: 'May contact', child: Icon(Icons.contact_phone_outlined, size: 15, color: Mkt.good)),
        if (r.mayUse) const Tooltip(message: 'May use her review', child: Icon(Icons.format_quote_rounded, size: 15, color: Mkt.primaryLight)),
        if (r.mayTag) const Tooltip(message: 'May tag her', child: Icon(Icons.alternate_email_rounded, size: 15, color: Mkt.blue)),
        if (!r.mayContact && !r.mayUse && !r.mayTag) Text('—', style: mktText(12, color: Mkt.inkSoft)),
      ]),
    ];
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.title, required this.icon, required this.keyPrefix, required this.groups});
  final String title, keyPrefix;
  final IconData icon;
  final List<ClientGroup> groups;

  @override
  Widget build(BuildContext context) => MktCard(
        title: title,
        icon: icon,
        subtitle: 'Clients, and the average rating of those who reviewed',
        child: groups.isEmpty
            ? MktEmpty('Nothing to group.', icon: icon, height: 90)
            : Column(children: [
                for (final g in groups)
                  Container(
                    key: Key('${keyPrefix}_${g.key}'),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Mkt.border))),
                    child: Row(children: [
                      Expanded(child: Text(g.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: mktText(12.5, weight: FontWeight.w600))),
                      SizedBox(width: 70, child: Text('${g.clients} client${g.clients == 1 ? '' : 's'}', textAlign: TextAlign.right, style: mktText(12))),
                      SizedBox(width: 70, child: Text(g.avgRating == null ? '—' : '${g.avgRating!.toStringAsFixed(1)} ★', textAlign: TextAlign.right, style: mktText(12, weight: FontWeight.w700))),
                    ]),
                  ),
              ]),
      );
}

/// One client's booking and review, read-only.
Future<void> showClientDetail(BuildContext context, ClientRow c) => showHubForm<void>(context, _ClientDetail(c: c), maxWidth: 640);

class _ClientDetail extends StatelessWidget {
  const _ClientDetail({required this.c});
  final ClientRow c;

  Widget _line(String label, String value, {Key? key}) => Padding(
        key: key,
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 130, child: Text(label, style: mktText(11.5, color: Mkt.inkSoft, weight: FontWeight.w600))),
          Expanded(child: Text(value.isEmpty ? '—' : value, style: mktText(12.5))),
        ]),
      );

  Widget _head(String t) => Padding(padding: const EdgeInsets.only(top: 14, bottom: 4), child: Text(t, style: mktText(13, weight: FontWeight.w800)));

  @override
  Widget build(BuildContext context) {
    final r = c.review;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Flexible(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text(c.name.isEmpty ? 'Client' : c.name, key: const Key('cl_det_name'), style: mktText(19, weight: FontWeight.w800))),
              IconButton(key: const Key('cl_det_close'), visualDensity: VisualDensity.compact, onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
            ]),
            Wrap(spacing: 6, runSpacing: 4, children: [
              if (c.bookingNumber.isNotEmpty) MktChip(c.bookingNumber, color: Mkt.primaryLight),
              MktChip(c.brand == 'kerala' ? 'Kerala' : 'Main', color: Mkt.blue),
              MktChip(r.stateLabel, color: r.submitted ? Mkt.good : Mkt.grey),
            ]),
            _head('Contact'),
            _line('Phone', c.phone, key: const Key('cl_det_phone')),
            _line('Email', c.email, key: const Key('cl_det_email')),
            if (!c.contactShown)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(r.submitted ? 'Masked: she did not agree to be contacted on her review form.' : 'Masked: she has not filled the review form, where she can agree to be contacted.', key: const Key('cl_det_masked'), style: mktText(11.5, color: Mkt.inkSoft)),
              ),
            if (r.instagram.isNotEmpty) _line('Instagram', r.instagram, key: const Key('cl_det_instagram')),
            _head('Booking'),
            _line('Event', [if (c.eventDate.isNotEmpty) hubDay(c.eventDate), if (c.days > 1) '${c.days} days'].join(' · ')),
            _line('Booked on', c.bookedOn.isEmpty ? '' : hubDay(c.bookedOn)),
            _line('Place', c.place),
            _line('Culture', c.culture.isEmpty ? '' : '${c.culture}${c.cultureSet ? '' : ' (read from the package)'}'),
            _line('Package', [c.packageName, hubInr(c.value)].where((s) => s.isNotEmpty).join(' · ')),
            _line('Artist', c.artists.join(', ')),
            _line('Came from', [c.source, c.campaign].where((s) => s.isNotEmpty).join(' · ')),
            _head('Review'),
            if (!r.submitted)
              Text(r.state == 'not_sent' ? 'No review form was sent for this booking.' : 'The review form was sent${r.sentAt == null ? '' : ' on ${hubDay(TeamFilter.day(r.sentAt!))}'}; she has not filled it yet.', key: const Key('cl_det_no_review'), style: mktText(12, color: Mkt.inkSoft))
            else ...[
              _line('Overall', r.overall > 0 ? '${r.overall} ★' : '', key: const Key('cl_det_overall')),
              _line('Makeup · Hair · Saree', [r.makeup, r.hair, r.saree].map((v) => v > 0 ? '$v' : '—').join(' · ')),
              _line('NPS (0–10)', r.nps?.toString() ?? ''),
              _line('Look as expected', clientAnswer(r.lookMatch)),
              _line('Comfortable', clientAnswer(r.comfortable)),
              _line('Would recommend', clientAnswer(r.recommend)),
              _line('Would book again', clientAnswer(r.bookAgain)),
              _line('Liked most', r.likedMost, key: const Key('cl_det_liked')),
              _line('Could be better', r.couldBeBetter, key: const Key('cl_det_better')),
              _line('Testimonial', r.testimonial, key: const Key('cl_det_testimonial')),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 4, children: [
                MktChip(r.mayUse ? 'May use her review & photos' : 'Do not use her review', color: r.mayUse ? Mkt.good : Mkt.bad, icon: Icons.format_quote_rounded),
                MktChip(r.mayTag ? 'May tag her' : 'Do not tag', color: r.mayTag ? Mkt.good : Mkt.grey, icon: Icons.alternate_email_rounded),
                MktChip(r.mayContact ? 'May contact her' : 'Do not contact', color: r.mayContact ? Mkt.good : Mkt.grey, icon: Icons.contact_phone_outlined),
              ]),
            ],
          ]),
        ),
      ),
    ]);
  }
}

/// "Download Excel": every client the filters show (up to 5,000), with the review answers.
class _ExcelButton extends ConsumerStatefulWidget {
  const _ExcelButton();

  @override
  ConsumerState<_ExcelButton> createState() => _ExcelButtonState();
}

class _ExcelButtonState extends ConsumerState<_ExcelButton> {
  bool _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    try {
      final f = ref.read(teamFilterProvider);
      final q = ref.read(clientsQueryProvider);
      final all = await ref.read(marketingClientsServiceProvider).all(f, q);
      final filters = [
        if (q.review != 'all') kClientReviewFilters.firstWhere((e) => e.$1 == q.review).$2,
        if (q.rating != 'all') kClientRatingFilters.firstWhere((e) => e.$1 == q.rating).$2,
        if (q.consent != 'all') kClientConsentFilters.firstWhere((e) => e.$1 == q.consent).$2,
        if (q.culture != 'all') kClientCultureFilters.firstWhere((e) => e.$1 == q.culture).$2,
        if (q.district != 'all') 'One district',
        if (q.q.trim().isNotEmpty) 'Search "${q.q.trim()}"',
      ];
      final bytes = clientsXlsx(all.items, from: f.fromDay, to: f.toDay, brand: f.brand.wire, filters: filters, capped: all.exportCapped);
      final name = 'marketing-clients-${f.fromDay}_${f.toDay}.xlsx';
      await ref.read(clientsXlsxSaverProvider)(name, bytes);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${all.items.length} clients saved as $name')));
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        key: const Key('cl_excel'),
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36), padding: const EdgeInsets.symmetric(horizontal: 12), foregroundColor: Mkt.primary, side: const BorderSide(color: Mkt.border)),
        onPressed: _busy ? null : _run,
        icon: _busy ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.download_rounded, size: 16),
        label: Text('Download Excel', style: mktText(12, weight: FontWeight.w700, color: Mkt.primary)),
      );
}
