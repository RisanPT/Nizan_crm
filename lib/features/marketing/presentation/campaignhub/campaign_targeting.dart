import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/models/district.dart';
import 'package:nizan_crm/features/marketing/data/campaign_targeting_models.dart';
import 'package:nizan_crm/features/marketing/services/team_service.dart' show TeamFilter;
import 'package:nizan_crm/features/marketing/presentation/campaignhub/hub_forms.dart';
import 'package:nizan_crm/features/marketing/presentation/campaignhub/hub_widgets.dart';
import 'package:nizan_crm/features/marketing/presentation/kit/mkt_kit.dart';
import 'package:nizan_crm/features/marketing/services/campaign_hub_service.dart';
import 'package:nizan_crm/services/district_service.dart';

/// "1 lead" / "3 leads".
String _count(int n, String one) => '$n $one${n == 1 ? '' : 's'}';

// CAMPAIGN TARGETING in the app (backend utils/campaignTargeting.js): the campaign form's Targeting section — districts (our list), pincodes,
// cultures, one festival / season, and "Suggest from past demand" — and, on a campaign's page, what it aims at and whether it reached them.

/// What the form holds for the targets. [pending] is a pincode typed but not added yet: Save adds it (or refuses it).
class TargetingDraft {
  const TargetingDraft({this.districts = const [], this.pincodes = const [], this.cultures = const [], this.season = '', this.pending = ''});
  final List<TargetDistrict> districts;
  final List<String> pincodes, cultures;
  final String season, pending;

  factory TargetingDraft.of(CampaignTargets? t) =>
      t == null ? const TargetingDraft() : TargetingDraft(districts: t.districts, pincodes: t.pincodes, cultures: t.cultures, season: t.season);

  TargetingDraft copyWith({List<TargetDistrict>? districts, List<String>? pincodes, List<String>? cultures, String? season, String? pending}) => TargetingDraft(
        districts: districts ?? this.districts,
        pincodes: pincodes ?? this.pincodes,
        cultures: cultures ?? this.cultures,
        season: season ?? this.season,
        pending: pending ?? this.pending,
      );

  bool hasDistrict(String id) => districts.any((d) => d.id == id);
  TargetingDraft addDistrict(String id, String name) => hasDistrict(id) ? this : copyWith(districts: [...districts, TargetDistrict(id: id, name: name)]);
  TargetingDraft addPincode(String code) => pincodes.contains(code) ? this : copyWith(pincodes: [...pincodes, code]);
  TargetingDraft addCulture(String c) => cultures.contains(c) ? this : copyWith(cultures: [...cultures, c]);

  /// Pincodes typed in one go: "673001, 673 002" → (the codes, the first piece that is not a pincode or null).
  static (List<String>, String?) parsePincodes(String text) {
    final codes = <String>[];
    for (final raw in text.split(RegExp(r'[,;\n]+'))) {
      final t = raw.trim();
      if (t.isEmpty) continue;
      // "673001 673002" — two six-digit groups — is two codes; "673 001" is one
      final pieces = RegExp(r'^\d{6}(\s+\d{6})+$').hasMatch(t) ? t.split(RegExp(r'\s+')) : [t];
      for (final p in pieces) {
        if (!isTargetPincode(p)) return (codes, p);
        final c = p.replaceAll(RegExp(r'\s'), '');
        if (!codes.contains(c)) codes.add(c);
      }
    }
    return (codes, null);
  }

  /// What Save sends — or the refusal when the pincode still typed is not one.
  ({Map<String, dynamic>? body, String? error}) toBody() {
    var pins = pincodes;
    if (pending.trim().isNotEmpty) {
      final (codes, bad) = parsePincodes(pending);
      if (bad != null) return (body: null, error: '"$bad" is not a pincode (6 digits).');
      pins = [...pincodes, ...codes.where((c) => !pincodes.contains(c))];
    }
    return (
      body: {
        'targetDistricts': [for (final d in districts) d.id],
        'targetPincodes': pins,
        'targetCultures': [for (final c in kTargetCultures) if (cultures.contains(c)) c],
        'targetSeason': season,
      },
      error: null,
    );
  }
}

/// The suggestions of the open form: (start, end, brand) → where demand was.
final targetingSuggestionsProvider = FutureProvider.autoDispose.family<TargetingSuggestions, ({String? start, String? end, String brand})>(
  (ref, q) => ref.watch(marketingCampaignHubServiceProvider).suggestTargets(start: q.start, end: q.end, brand: q.brand),
  retry: (_, _) => null,
);

/// The Targeting section of the campaign form.
class CampaignTargetingFields extends ConsumerStatefulWidget {
  const CampaignTargetingFields({super.key, required this.value, required this.onChanged, this.brand = 'all', this.start, this.end});
  final TargetingDraft value;
  final ValueChanged<TargetingDraft> onChanged;

  /// The campaign's brand and dates — the suggestions read last season for them.
  final String brand;
  final DateTime? start, end;

  @override
  ConsumerState<CampaignTargetingFields> createState() => _CampaignTargetingFieldsState();
}

class _CampaignTargetingFieldsState extends ConsumerState<CampaignTargetingFields> {
  late final _pin = TextEditingController(text: widget.value.pending);
  String? _pinError;
  bool _showSuggestions = false;

  TargetingDraft get _v => widget.value;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  void _addPins() {
    final (codes, bad) = TargetingDraft.parsePincodes(_pin.text);
    if (bad != null) {
      setState(() => _pinError = '"$bad" is not a pincode (6 digits).');
      return;
    }
    var next = _v;
    for (final c in codes) {
      next = next.addPincode(c);
    }
    _pin.clear();
    setState(() => _pinError = null);
    widget.onChanged(next.copyWith(pending: ''));
  }

  ({String? start, String? end, String brand}) get _query => (
        start: widget.start == null || widget.end == null ? null : TeamFilter.day(widget.start!),
        end: widget.start == null || widget.end == null ? null : TeamFilter.day(widget.end!),
        brand: widget.brand,
      );

  @override
  Widget build(BuildContext context) {
    final setup = ref.watch(hubSetupProvider).value;
    final seasons = setup?.seasons ?? kTargetSeasons;
    final cultures = setup?.cultures ?? kTargetCultures;
    final districts = ref.watch(districtsProvider);
    return Container(
      key: const Key('tg_section'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Mkt.bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: Mkt.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.my_location_rounded, size: 16, color: Mkt.primary),
          const SizedBox(width: 6),
          Expanded(child: Text('Targeting (optional)', style: mktText(13, weight: FontWeight.w800))),
        ]),
        const SizedBox(height: 2),
        Text('Where and whom this campaign is for. Its page then shows how many leads came from each target and how many booked.', style: mktText(11.5, color: Mkt.inkSoft, height: 1.3)),
        // on its own line: it fits a phone
        TextButton.icon(
          key: const Key('tg_suggest'),
          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4), visualDensity: VisualDensity.compact),
          onPressed: () => setState(() => _showSuggestions = !_showSuggestions),
          icon: Icon(_showSuggestions ? Icons.expand_less_rounded : Icons.auto_awesome_outlined, size: 16),
          label: Text(_showSuggestions ? 'Hide suggestions' : 'Suggest from past demand'),
        ),
        if (_showSuggestions) ...[const SizedBox(height: 8), _suggestions()],
        const SizedBox(height: 10),
        // districts
        districts.when(
          loading: () => const LinearProgressIndicator(minHeight: 2),
          error: (e, _) => Text('Could not load the districts.', style: mktText(11.5, color: Mkt.bad)),
          data: (list) => _districtPicker(list),
        ),
        if (_v.districts.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final d in _v.districts)
              InputChip(
                key: Key('tg_district_${d.id}'),
                label: Text(d.name.isEmpty ? 'A district' : d.name, style: mktText(12)),
                onDeleted: () => widget.onChanged(_v.copyWith(districts: _v.districts.where((x) => x.id != d.id).toList())),
                visualDensity: VisualDensity.compact,
              ),
          ]),
        ],
        const SizedBox(height: 10),
        // pincodes
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: TextField(
              key: const Key('tg_pincode'),
              controller: _pin,
              keyboardType: TextInputType.text,
              decoration: hubDec('Pincodes', hint: '673001, 676505', helper: 'Type one or more, then Add').copyWith(errorText: _pinError),
              onChanged: (t) => widget.onChanged(_v.copyWith(pending: t)),
              onSubmitted: (_) => _addPins(),
            ),
          ),
          const SizedBox(width: 8),
          Padding(padding: const EdgeInsets.only(top: 2), child: OutlinedButton(key: const Key('tg_pincode_add'), onPressed: _addPins, child: const Text('Add'))),
        ]),
        if (_v.pincodes.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final p in _v.pincodes)
              InputChip(key: Key('tg_pin_$p'), label: Text(p, style: mktText(12)), onDeleted: () => widget.onChanged(_v.copyWith(pincodes: _v.pincodes.where((x) => x != p).toList())), visualDensity: VisualDensity.compact),
          ]),
        ],
        const SizedBox(height: 10),
        Text('Cultures', style: mktText(12, weight: FontWeight.w700)),
        const SizedBox(height: 4),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final c in cultures)
            FilterChip(
              key: Key('tg_culture_$c'),
              label: Text(c, style: mktText(12)),
              selected: _v.cultures.contains(c),
              selectedColor: Mkt.primarySoft,
              checkmarkColor: Mkt.primary,
              visualDensity: VisualDensity.compact,
              onSelected: (on) => widget.onChanged(_v.copyWith(cultures: on ? [..._v.cultures, c] : _v.cultures.where((x) => x != c).toList())),
            ),
        ]),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          key: const Key('tg_season'),
          isExpanded: true,
          initialValue: seasons.any((s) => s.$1 == _v.season) ? _v.season : '',
          decoration: hubDec('Festival / season'),
          items: [const DropdownMenuItem(value: '', child: Text('None')), for (final s in seasons) DropdownMenuItem(value: s.$1, child: Text(s.$2))],
          onChanged: (v) => widget.onChanged(_v.copyWith(season: v ?? '')),
        ),
      ]),
    );
  }

  Widget _districtPicker(List<District> list) {
    final choices = list.where((d) => !_v.hasDistrict(d.id)).toList()..sort((a, b) => a.name.compareTo(b.name));
    return Autocomplete<District>(
      key: ValueKey('tg_district_picker_${_v.districts.length}'),
      displayStringForOption: (d) => d.name,
      optionsBuilder: (t) {
        final q = t.text.trim().toLowerCase();
        return q.isEmpty ? choices : choices.where((d) => d.name.toLowerCase().contains(q) || d.regionName.toLowerCase().contains(q));
      },
      onSelected: (d) => widget.onChanged(_v.addDistrict(d.id, d.name)),
      fieldViewBuilder: (context, controller, focus, onSubmit) => TextField(
        key: const Key('tg_district_field'),
        controller: controller,
        focusNode: focus,
        decoration: hubDec('Districts', hint: 'Type to search', helper: 'From the district list'),
        onSubmitted: (_) => onSubmit(),
      ),
    );
  }

  Widget _suggestions() {
    final async = ref.watch(targetingSuggestionsProvider(_query));
    return Container(
      key: const Key('tg_suggestions'),
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: Mkt.border)),
      child: async.when(
        loading: () => const Padding(padding: EdgeInsets.all(8), child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
        error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(targetingSuggestionsProvider(_query))),
        data: (s) {
          if (s.isEmpty) return Text('No leads or bookings to learn from in ${s.basisText.toLowerCase()} (${hubDay(s.from)} – ${hubDay(s.to)}).', key: const Key('tg_sug_empty'), style: mktText(12, color: Mkt.inkSoft));
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${s.basisText} · ${hubDay(s.from)} – ${hubDay(s.to)} · ${_count(s.leads, 'lead')}, ${_count(s.bookings, 'booking')}. Tap one to aim at it.', key: const Key('tg_sug_basis'), style: mktText(11.5, color: Mkt.inkSoft)),
            if (s.districts.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('Districts', style: mktText(11.5, weight: FontWeight.w700)),
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final d in s.districts)
                  ActionChip(
                    key: Key('tg_sug_d_${d.districtId}'),
                    avatar: Icon(_v.hasDistrict(d.districtId) ? Icons.check_rounded : Icons.add_rounded, size: 14),
                    label: Text('${d.name} · ${d.bookings} booked · ${_count(d.leads, 'lead')}', style: mktText(11.5)),
                    onPressed: () => widget.onChanged(_v.addDistrict(d.districtId, d.name)),
                    visualDensity: VisualDensity.compact,
                  ),
              ]),
            ],
            if (s.pincodes.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('Pincodes', style: mktText(11.5, weight: FontWeight.w700)),
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final p in s.pincodes)
                  ActionChip(
                    key: Key('tg_sug_p_${p.code}'),
                    avatar: Icon(_v.pincodes.contains(p.code) ? Icons.check_rounded : Icons.add_rounded, size: 14),
                    label: Text('${p.code}${p.district.isEmpty ? '' : ' (${p.district})'} · ${p.bookings} booked · ${_count(p.leads, 'lead')}', style: mktText(11.5)),
                    onPressed: () => widget.onChanged(_v.addPincode(p.code)),
                    visualDensity: VisualDensity.compact,
                  ),
              ]),
            ],
            if (s.cultures.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('Cultures (of the bookings)', style: mktText(11.5, weight: FontWeight.w700)),
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final c in s.cultures)
                  ActionChip(
                    key: Key('tg_sug_c_${c.culture}'),
                    avatar: Icon(_v.cultures.contains(c.culture) ? Icons.check_rounded : Icons.add_rounded, size: 14),
                    label: Text('${c.culture} · ${hubPct(c.share, digits: 1)} (${c.bookings})', style: mktText(11.5)),
                    onPressed: () => widget.onChanged(_v.addCulture(c.culture)),
                    visualDensity: VisualDensity.compact,
                  ),
              ]),
            ],
          ]);
        },
      ),
    );
  }
}

/// On a campaign's page: what it aims at, and — over the selected dates — whether it reached them.
class CampaignTargetsView extends StatelessWidget {
  const CampaignTargetsView({super.key, required this.targets, this.report});
  final CampaignTargets targets;
  final TargetingReport? report;

  Widget _tallyRow(String key, String label, TargetTally t, {bool strong = false, bool leads = true}) => Container(
        key: Key(key),
        padding: const EdgeInsets.symmetric(vertical: 5),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Mkt.border))),
        child: Row(children: [
          Expanded(flex: 5, child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: mktText(12, weight: strong ? FontWeight.w800 : FontWeight.w600))),
          if (leads) Expanded(flex: 2, child: Text(hubCount(t.leads), textAlign: TextAlign.right, style: mktText(12))),
          Expanded(flex: 2, child: Text(hubCount(t.booked), textAlign: TextAlign.right, style: mktText(12))),
          Expanded(flex: 3, child: Text(hubInr(t.revenue, compact: true), textAlign: TextAlign.right, style: mktText(12))),
        ]),
      );

  Widget _head(bool leads) => Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Row(children: [
          Expanded(flex: 5, child: Text('Target', style: mktText(10.5, weight: FontWeight.w700, color: Mkt.inkSoft))),
          if (leads) Expanded(flex: 2, child: Text('Leads', textAlign: TextAlign.right, style: mktText(10.5, weight: FontWeight.w700, color: Mkt.inkSoft))),
          Expanded(flex: 2, child: Text('Booked', textAlign: TextAlign.right, style: mktText(10.5, weight: FontWeight.w700, color: Mkt.inkSoft))),
          Expanded(flex: 3, child: Text('Revenue', textAlign: TextAlign.right, style: mktText(10.5, weight: FontWeight.w700, color: Mkt.inkSoft))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    if (!targets.any) return Text('Not targeted. Edit the campaign to aim it at districts, pincodes, cultures or a festival.', key: const Key('det_targets_none'), style: mktText(12, color: Mkt.inkSoft));
    final places = report?.places;
    final cultures = report?.cultures;
    return Column(key: const Key('det_targets'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final d in targets.districts) MktChip(d.name.isEmpty ? 'A district' : d.name, color: Mkt.primaryLight, icon: Icons.location_city_outlined),
        for (final p in targets.pincodes) MktChip(p, color: Mkt.blue, icon: Icons.pin_drop_outlined),
        for (final c in targets.cultures) MktChip(c, color: Mkt.teal, icon: Icons.diversity_3_outlined),
        if (targets.season.isNotEmpty) MktChip(targets.seasonLabel, color: Mkt.warn, icon: Icons.celebration_outlined),
      ]),
      if (places != null) ...[
        const SizedBox(height: 10),
        Text(
          places.onTargetPct == null ? 'No lead in these dates has a known place yet.' : '${hubPct(places.onTargetPct, digits: 1)} of the leads with a known place came from a target place.',
          key: const Key('det_targets_pct'),
          style: mktText(12, weight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        _head(true),
        for (final r in places.rows) _tallyRow('det_target_${r.kind}_${r.key}', r.kind == 'pincode' ? 'Pincode ${r.label}' : r.label, r),
        _tallyRow('det_target_on', 'On target (all)', places.onTarget, strong: true),
        _tallyRow('det_target_outside', 'Outside the targets', places.outside),
        _tallyRow('det_target_noplace', 'Place not known', places.noPlace),
      ],
      if (cultures != null) ...[
        const SizedBox(height: 10),
        Text('Cultures — read on the bookings the leads made', style: mktText(12, weight: FontWeight.w700)),
        const SizedBox(height: 6),
        _head(false),
        for (final r in cultures.rows) _tallyRow('det_target_culture_${r.key}', r.label, r, leads: false),
        _tallyRow('det_target_culture_other', 'Other cultures', cultures.other, leads: false),
        _tallyRow('det_target_culture_unknown', 'Not known', cultures.unknown, leads: false),
      ],
      if (places == null && cultures == null && targets.season.isNotEmpty)
        Padding(padding: const EdgeInsets.only(top: 6), child: Text('A festival alone has no reach report: aim at places or cultures to see one.', style: mktText(11.5, color: Mkt.inkSoft))),
    ]);
  }
}

/// The body of a save with the targets: the editor's [body] plus the targeting fields — or the refusal.
({Map<String, dynamic>? body, String? error}) withTargets(Map<String, dynamic> body, TargetingDraft t) {
  final r = t.toBody();
  if (r.error != null) return (body: null, error: r.error);
  return (body: {...body, ...r.body!}, error: null);
}

