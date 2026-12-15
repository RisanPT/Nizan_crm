import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/core/utils/lead_priority.dart';
import 'package:nizan_crm/features/marketing/services/campaign_service.dart';
import 'package:nizan_crm/features/sales/data/lead_advanced_filter.dart';
import 'package:nizan_crm/services/district_service.dart';

final _dayFmt = DateFormat('d MMM yyyy');

/// What the Advanced filters dialog answered: the filters, and whether to also download their leads — 'xlsx' (Excel) or 'pdf' (the
/// report) — or only show them ('').
typedef LeadFiltersChoice = ({AdvancedLeadFilter filters, String download});

/// The download formats the dialog offers: (format, title, what is in it).
const kLeadDownloadFormats = <(String, String, String)>[
  ('xlsx', 'Excel (.xlsx)', 'Every lead with every column — ready to sort and filter'),
  ('pdf', 'PDF report', 'Summary, staff-wise and month-wise tables, and the list'),
];

/// Leads → "Advanced filters": event dates (Date Enquired For), priority, event type, place, campaign, budget, booked, follow-up.
/// "Show leads" applies them; "Download" applies them and downloads the leads they show. → the choice, or null when closed.
/// Opened from "Most demanded" ([showEventDates] and [allowDownload] off): its window sets the dates and it downloads its own list.
Future<LeadFiltersChoice?> showLeadAdvancedFilters(
  BuildContext context, {
  required AdvancedLeadFilter current,
  required List<String> eventTypes,
  bool showEventDates = true,
  bool allowDownload = true,
}) =>
    showDialog<LeadFiltersChoice>(
      context: context,
      builder: (_) => _AdvancedFiltersDialog(current: current, eventTypes: eventTypes, showEventDates: showEventDates, allowDownload: allowDownload),
    );

class _AdvancedFiltersDialog extends ConsumerStatefulWidget {
  const _AdvancedFiltersDialog({required this.current, required this.eventTypes, this.showEventDates = true, this.allowDownload = true});
  final AdvancedLeadFilter current;
  final List<String> eventTypes;
  final bool showEventDates, allowDownload;
  @override
  ConsumerState<_AdvancedFiltersDialog> createState() => _AdvancedFiltersDialogState();
}

/// The quick event-date ranges: (label, from today, days long); null = a month (this / next).
const _quickDates = <(String, int, int)>[('Next 7 days', 0, 7), ('Next 30 days', 0, 30), ('Next 90 days', 0, 90)];

class _AdvancedFiltersDialogState extends ConsumerState<_AdvancedFiltersDialog> {
  late DateTime? _from = widget.current.eventFrom;
  late DateTime? _to = widget.current.eventTo;
  late final Set<String> _priorities = {...widget.current.priorities};
  late final Set<String> _types = {...widget.current.eventTypes};
  late String _district = widget.current.district;
  late final _city = TextEditingController(text: widget.current.city);
  late String _campaign = widget.current.campaignId;
  late String _campaignLabel = widget.current.campaignLabel;
  late final _min = TextEditingController(text: widget.current.budgetMin?.toString() ?? '');
  late final _max = TextEditingController(text: widget.current.budgetMax?.toString() ?? '');
  late String _booked = widget.current.booked;
  late String _followUp = widget.current.followUp;
  String? _error;

  @override
  void dispose() {
    _city.dispose();
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  bool _isRange(DateTime from, DateTime to) =>
      _from != null && _to != null && DateUtils.isSameDay(_from, from) && DateUtils.isSameDay(_to, to);

  void _setRange(DateTime? from, DateTime? to) => setState(() {
        _from = from;
        _to = to;
      });

  Future<void> _pickRange() async {
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(_today.year - 3),
      lastDate: DateTime(_today.year + 3, 12, 31),
      initialDateRange: _from != null && _to != null ? DateTimeRange(start: _from!, end: _to!) : null,
      helpText: 'Event dates (Date Enquired For)',
    );
    if (r != null) _setRange(r.start, r.end);
  }

  int? _rupees(TextEditingController c) {
    final s = c.text.replaceAll(RegExp(r'[,\s₹]'), '');
    return s.isEmpty ? null : int.tryParse(s);
  }

  void _apply([String download = '']) {
    final min = _rupees(_min), max = _rupees(_max);
    if (min != null && max != null && max < min) {
      setState(() => _error = 'The highest budget is below the lowest.');
      return;
    }
    Navigator.of(context).pop((filters: AdvancedLeadFilter(
      eventFrom: _from,
      eventTo: _to,
      priorities: [for (final p in LeadPriority.all) if (_priorities.contains(p.value)) p.value],
      eventTypes: [for (final t in widget.eventTypes) if (_types.contains(t)) t],
      district: _district,
      city: _city.text.trim(),
      campaignId: _campaign,
      campaignLabel: _campaign == 'none' ? '' : _campaignLabel,
      budgetMin: min,
      budgetMax: max,
      booked: _booked,
      followUp: _followUp,
    ), download: download));
  }

  /// "Download ▾": Excel or the PDF report of the leads these filters show.
  Widget _downloadMenu(CrmTheme crm, {required bool compact}) => PopupMenuButton<String>(
        key: const Key('adv_download'),
        tooltip: 'Download the leads these filters show',
        onSelected: _apply,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        itemBuilder: (_) => [
          for (final (fmt, title, about) in kLeadDownloadFormats)
            PopupMenuItem(
              key: Key('adv_download_$fmt'),
              value: fmt,
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(fmt == 'pdf' ? Icons.picture_as_pdf_outlined : Icons.table_chart_outlined, color: crm.primary),
                title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(about, style: const TextStyle(fontSize: 11.5)),
              ),
            ),
        ],
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 14, vertical: 9),
          decoration: BoxDecoration(border: Border.all(color: crm.primary.withValues(alpha: 0.45)), borderRadius: BorderRadius.circular(20)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.download_rounded, size: 18, color: crm.primary),
            if (!compact) ...[
              const SizedBox(width: 6),
              Text('Download', style: TextStyle(color: crm.primary, fontWeight: FontWeight.w700)),
              Icon(Icons.arrow_drop_down_rounded, color: crm.primary),
            ],
          ]),
        ),
      );

  Widget _section(CrmTheme crm, String title, Widget child, {String? hint}) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: crm.textPrimary)),
          if (hint != null) Text(hint, style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
          const SizedBox(height: 8),
          child,
        ]),
      );

  ChoiceChip _choice(String label, bool on, VoidCallback onTap, {Key? key}) =>
      ChoiceChip(key: key, label: Text(label), selected: on, onSelected: (_) => onTap(), visualDensity: VisualDensity.compact);

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final today = _today;
    final thisMonth = (DateTime(today.year, today.month, 1), DateTime(today.year, today.month + 1, 0));
    final nextMonth = (DateTime(today.year, today.month + 1, 1), DateTime(today.year, today.month + 2, 0));
    final districts = ref.watch(districtsProvider).asData?.value ?? const [];
    final districtNames = <String>{for (final d in districts) if (d.name.trim().isNotEmpty) d.name.trim()}.toList()..sort();
    final campaigns = ref.watch(campaignOptionsProvider).asData?.value ?? const [];
    final custom = _from != null && _to != null &&
        !_quickDates.any((q) => _isRange(DateTime(today.year, today.month, today.day + q.$2), DateTime(today.year, today.month, today.day + q.$2 + q.$3 - 1))) &&
        !_isRange(thisMonth.$1, thisMonth.$2) &&
        !_isRange(nextMonth.$1, nextMonth.$2);

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600, maxHeight: 760),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 8, 6),
            child: Row(children: [
              Icon(Icons.tune_rounded, color: crm.primary),
              const SizedBox(width: 10),
              Expanded(child: Text('Advanced filters', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: crm.textPrimary))),
              IconButton(tooltip: 'Close', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close_rounded)),
            ]),
          ),
          const Divider(height: 1),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (widget.showEventDates)
                _section(
                  crm,
                  'Event date',
                  hint: 'The day the client wants (Date Enquired For).',
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      _choice('Any', _from == null && _to == null, () => _setRange(null, null), key: const Key('adv_event_any')),
                      for (final q in _quickDates)
                        _choice(
                          q.$1,
                          _isRange(DateTime(today.year, today.month, today.day + q.$2), DateTime(today.year, today.month, today.day + q.$2 + q.$3 - 1)),
                          () => _setRange(DateTime(today.year, today.month, today.day + q.$2), DateTime(today.year, today.month, today.day + q.$2 + q.$3 - 1)),
                          key: Key('adv_event_${q.$3}'),
                        ),
                      _choice('This month', _isRange(thisMonth.$1, thisMonth.$2), () => _setRange(thisMonth.$1, thisMonth.$2), key: const Key('adv_event_this_month')),
                      _choice('Next month', _isRange(nextMonth.$1, nextMonth.$2), () => _setRange(nextMonth.$1, nextMonth.$2), key: const Key('adv_event_next_month')),
                      ActionChip(
                        key: const Key('adv_event_pick'),
                        avatar: const Icon(Icons.date_range_rounded, size: 16),
                        label: Text(custom ? '${_dayFmt.format(_from!)} – ${_dayFmt.format(_to!)}' : 'Pick dates…'),
                        onPressed: _pickRange,
                        visualDensity: VisualDensity.compact,
                      ),
                    ]),
                  ]),
                ),
                _section(
                  crm,
                  'Priority',
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final p in LeadPriority.all)
                      FilterChip(
                        key: Key('adv_priority_${p.value}'),
                        avatar: Icon(p.icon, size: 16, color: p.color),
                        label: Text(p.label),
                        selected: _priorities.contains(p.value),
                        onSelected: (on) => setState(() => on ? _priorities.add(p.value) : _priorities.remove(p.value)),
                        visualDensity: VisualDensity.compact,
                      ),
                  ]),
                ),
                _section(
                  crm,
                  'Event type',
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final t in widget.eventTypes)
                      FilterChip(
                        key: Key('adv_type_$t'),
                        label: Text(t),
                        selected: _types.contains(t),
                        onSelected: (on) => setState(() => on ? _types.add(t) : _types.remove(t)),
                        visualDensity: VisualDensity.compact,
                      ),
                  ]),
                ),
                _section(
                  crm,
                  'Place',
                  LayoutBuilder(builder: (context, c) {
                    final district = DropdownButtonFormField<String>(
                      key: const Key('adv_district'),
                      initialValue: _district.isEmpty || !districtNames.contains(_district) ? '' : _district,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'District', prefixIcon: Icon(Icons.map_outlined), isDense: true),
                      items: [
                        const DropdownMenuItem(value: '', child: Text('Any district')),
                        if (_district.isNotEmpty && !districtNames.contains(_district)) DropdownMenuItem(value: _district, child: Text(_district)),
                        for (final d in districtNames) DropdownMenuItem(value: d, child: Text(d, overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (v) => setState(() => _district = v ?? ''),
                    );
                    final city = TextField(
                      key: const Key('adv_city'),
                      controller: _city,
                      decoration: const InputDecoration(labelText: 'City (as on the lead)', prefixIcon: Icon(Icons.location_city_outlined), isDense: true),
                    );
                    return c.maxWidth < 420
                        ? Column(children: [district, const SizedBox(height: 10), city])
                        : Row(children: [Expanded(child: district), const SizedBox(width: 12), Expanded(child: city)]);
                  }),
                ),
                _section(
                  crm,
                  'Campaign',
                  DropdownButtonFormField<String>(
                    key: const Key('adv_campaign'),
                    initialValue: _campaign.isEmpty || _campaign == 'none' || campaigns.any((c) => c.id == _campaign) ? _campaign : '',
                    isExpanded: true,
                    decoration: const InputDecoration(prefixIcon: Icon(Icons.ads_click_outlined), isDense: true),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('Any campaign')),
                      const DropdownMenuItem(value: 'none', child: Text('No campaign')),
                      for (final c in campaigns) DropdownMenuItem(value: c.id, child: Text(c.title, overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (v) => setState(() {
                      _campaign = v ?? '';
                      _campaignLabel = campaigns.where((c) => c.id == _campaign).map((c) => c.title).firstOrNull ?? '';
                    }),
                  ),
                ),
                _section(
                  crm,
                  'Budget (₹)',
                  Row(children: [
                    Expanded(
                      child: TextField(
                        key: const Key('adv_budget_min'),
                        controller: _min,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: const InputDecoration(labelText: 'From', isDense: true),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        key: const Key('adv_budget_max'),
                        controller: _max,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: const InputDecoration(labelText: 'Up to', isDense: true),
                      ),
                    ),
                  ]),
                ),
                _section(
                  crm,
                  'Booked',
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    _choice('Any', _booked.isEmpty, () => setState(() => _booked = ''), key: const Key('adv_booked_any')),
                    for (final e in kLeadBookedStates.entries) _choice(e.value, _booked == e.key, () => setState(() => _booked = e.key), key: Key('adv_booked_${e.key}')),
                  ]),
                ),
                _section(
                  crm,
                  'Follow-up',
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    _choice('Any', _followUp.isEmpty, () => setState(() => _followUp = ''), key: const Key('adv_follow_any')),
                    for (final e in const {'overdue': 'Overdue', 'today': 'Due today', 'upcoming': 'Upcoming', 'none': 'None set'}.entries)
                      _choice(e.value, _followUp == e.key, () => setState(() => _followUp = e.key), key: Key('adv_follow_${e.key}')),
                  ]),
                ),
                if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_error!, style: TextStyle(color: crm.destructive, fontWeight: FontWeight.w600))),
              ]),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 16, 12),
            // (the ✕ at the top closes without applying)
            child: Row(children: [
              TextButton(
                key: const Key('adv_clear'),
                onPressed: () => Navigator.of(context).pop((filters: const AdvancedLeadFilter(), download: '')),
                child: const Text('Clear all'),
              ),
              const SizedBox(width: 8),
              if (widget.allowDownload) ...[
                _downloadMenu(crm, compact: MediaQuery.sizeOf(context).width < 440),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    key: const Key('adv_apply'),
                    style: FilledButton.styleFrom(backgroundColor: crm.primary),
                    onPressed: _apply,
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Show leads', overflow: TextOverflow.ellipsis),
                  ),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// The row under the Leads filter bar: "Advanced filters" (with how many are on), "Most demanded", and one removable chip per filter on.
class LeadAdvancedBar extends StatelessWidget {
  const LeadAdvancedBar({super.key, required this.advanced, required this.onOpen, required this.onDemand, required this.onRemove, required this.onClear});
  final AdvancedLeadFilter advanced;
  final VoidCallback onOpen, onDemand, onClear;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final n = advanced.count;
    final button = OutlinedButton.styleFrom(
      foregroundColor: crm.primary,
      side: BorderSide(color: crm.primary.withValues(alpha: 0.45)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    );
    return Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
      OutlinedButton.icon(
        key: const Key('leads_advanced_button'),
        style: button,
        onPressed: onOpen,
        icon: const Icon(Icons.tune_rounded, size: 18),
        label: Text(n == 0 ? 'Advanced filters' : 'Advanced filters · $n'),
      ),
      OutlinedButton.icon(
        key: const Key('leads_demand_button'),
        style: button,
        onPressed: onDemand,
        icon: const Icon(Icons.local_fire_department_rounded, size: 18),
        label: const Text('Most demanded'),
      ),
      for (final (k, label) in advanced.parts)
        InputChip(
          key: Key('leads_filter_chip_$k'),
          label: Text(label, overflow: TextOverflow.ellipsis),
          onPressed: onOpen,
          onDeleted: () => onRemove(k),
          deleteButtonTooltipMessage: 'Remove this filter',
          visualDensity: VisualDensity.compact,
          backgroundColor: crm.primary.withValues(alpha: 0.08),
          side: BorderSide(color: crm.primary.withValues(alpha: 0.25)),
        ),
      if (n > 1) TextButton(key: const Key('leads_filters_clear'), onPressed: onClear, child: const Text('Clear all')),
    ]);
  }
}
