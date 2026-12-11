import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/core/widgets/date_pickers.dart' show showBrandedDateRangePicker;
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';

// THE ARTIST GALLERY'S WORK FINDER (backend GET /artist-portfolio/manage/works) — what the Creative Director / admin add a Dropbox link
// or credit an Instagram post to. One row per event DAY: a bride with two events (engagement + wedding) has two rows, each with that
// day's packages and artists, so each video goes to the artists who did that look. Found by the bride's name, her phone or the
// booking number; an artist (only the days she was on); dates; or only the works with nothing in the gallery yet.

final _ymd = DateFormat('yyyy-MM-dd');

/// '2027-01-02' → 'Sat, 2 Jan 2027' (a group header) or, [short], '2 Jan'.
String galleryDay(String day, {bool short = false}) {
  final d = DateTime.tryParse(day);
  if (d == null) return day;
  return DateFormat(short ? 'd MMM' : 'EEE, d MMM yyyy').format(d);
}

/// Opens the finder; → the work day picked, or null.
Future<GalleryWork?> pickGalleryWork(BuildContext context, {GalleryWork? selected}) =>
    showDialog<GalleryWork>(context: context, builder: (_) => _WorkFinder(selected: selected));

/// The dates the finder offers: 'auto' = the server's own (the last 45 days; any date for a search or an artist).
const _ranges = [('auto', ''), ('7', 'Last 7 days'), ('30', 'Last 30 days'), ('90', 'Last 90 days'), ('365', 'Last 12 months'), ('custom', 'Pick dates…')];

class _WorkFinder extends ConsumerStatefulWidget {
  const _WorkFinder({this.selected});
  final GalleryWork? selected;
  @override
  ConsumerState<_WorkFinder> createState() => _WorkFinderState();
}

class _WorkFinderState extends ConsumerState<_WorkFinder> {
  final _search = TextEditingController();
  Timer? _typing;
  String _artist = '', _artistName = '';
  String _range = 'auto';
  DateTimeRange? _custom;
  bool _empty = false;
  final List<GalleryWork> _works = [];
  int _page = 1, _total = 0;
  bool _more = false, _loading = false, _capped = false;
  String _from = '', _to = '';
  Object? _error;
  int _ask = 0; // the newest request: an older answer that arrives late is dropped

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _typing?.cancel();
    _search.dispose();
    super.dispose();
  }

  ({String from, String to}) get _days {
    final today = DateTime.now();
    switch (_range) {
      case 'custom':
        final c = _custom;
        return c == null ? (from: '', to: '') : (from: _ymd.format(c.start), to: _ymd.format(c.end));
      case 'auto':
        return (from: '', to: '');
      default:
        return (from: _ymd.format(today.subtract(Duration(days: int.parse(_range) - 1))), to: _ymd.format(today));
    }
  }

  bool get _filtered => _search.text.trim().isNotEmpty || _artist.isNotEmpty || _range != 'auto' || _empty;

  String get _rangeLabel {
    if (_range == 'custom' && _custom != null) return '${galleryDay(_ymd.format(_custom!.start), short: true)} – ${galleryDay(_ymd.format(_custom!.end), short: true)}';
    if (_range == 'auto') return _search.text.trim().isEmpty && _artist.isEmpty ? 'Last 45 days' : 'Any date';
    return _ranges.firstWhere((r) => r.$1 == _range).$2;
  }

  Future<void> _load({bool reset = false}) async {
    final ask = ++_ask;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _works.clear();
        _page = 1;
      }
    });
    try {
      final d = _days;
      final r = await ref.read(portfolioServiceProvider).galleryWorks(GalleryWorkQuery(q: _search.text, artist: _artist, from: d.from, to: d.to, empty: _empty, page: _page));
      if (!mounted || ask != _ask) return;
      setState(() {
        _works.addAll(r.works);
        _more = r.hasMore;
        _total = r.total;
        _capped = r.capped;
        _from = r.from;
        _to = r.to;
      });
    } catch (e) {
      if (mounted && ask == _ask) setState(() => _error = e);
    } finally {
      if (mounted && ask == _ask) setState(() => _loading = false);
    }
  }

  Future<void> _pickRange(String v) async {
    if (v == 'custom') {
      final now = DateTime.now();
      final picked = await showBrandedDateRangePicker(
        context,
        initialDateRange: _custom ?? DateTimeRange(start: now.subtract(const Duration(days: 30)), end: now),
        lastDate: DateTime(now.year + 1, 12, 31),
        helpText: 'The work days to show',
      );
      if (picked == null || !mounted) return;
      _custom = picked;
    }
    setState(() => _range = v);
    _load(reset: true);
  }

  void _clear() {
    _search.clear();
    setState(() {
      _artist = '';
      _artistName = '';
      _range = 'auto';
      _custom = null;
      _empty = false;
    });
    _load(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final artists = ref.watch(portfolioArtistsProvider).value ?? const <PortfolioArtist>[];
    final phone = MediaQuery.sizeOf(context).width < 600;

    final filters = Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
      DropdownMenu<String>(
        key: const Key('work_artist'),
        width: phone ? 200 : 230,
        initialSelection: _artist,
        enableFilter: true,
        requestFocusOnTap: true,
        leadingIcon: const Icon(Icons.brush_outlined, size: 18),
        hintText: 'Every artist',
        inputDecorationTheme: const InputDecorationTheme(isDense: true, border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 10)),
        menuHeight: 320,
        dropdownMenuEntries: [
          const DropdownMenuEntry(value: '', label: 'Every artist'),
          for (final a in artists) DropdownMenuEntry(value: a.id, label: a.name),
        ],
        onSelected: (v) {
          setState(() {
            _artist = v ?? '';
            _artistName = artists.where((a) => a.id == _artist).map((a) => a.name).firstOrNull ?? '';
          });
          _load(reset: true);
        },
      ),
      PopupMenuButton<String>(
        key: const Key('work_dates'),
        tooltip: 'The work days',
        onSelected: _pickRange,
        itemBuilder: (_) => [
          for (final (v, label) in _ranges)
            CheckedPopupMenuItem(
              key: Key('work_dates_$v'),
              value: v,
              checked: _range == v,
              child: Text(v == 'auto' ? 'Recent (last 45 days; any date when searching)' : label),
            ),
        ],
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), border: Border.all(color: _range == 'auto' ? crm.border : crm.primary)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.date_range_outlined, size: 18, color: crm.textSecondary),
            const SizedBox(width: 6),
            Text(_rangeLabel, key: const Key('work_dates_label')),
            const Icon(Icons.arrow_drop_down),
          ]),
        ),
      ),
      FilterChip(
        key: const Key('work_empty'),
        label: const Text('Nothing in the gallery yet'),
        selected: _empty,
        onSelected: (v) {
          setState(() => _empty = v);
          _load(reset: true);
        },
      ),
      if (_filtered) TextButton.icon(key: const Key('work_clear'), onPressed: _clear, icon: const Icon(Icons.filter_alt_off_outlined, size: 18), label: const Text('Clear')),
    ]);

    // the rows, under a header per day
    final list = <Widget>[];
    String? lastDay;
    for (final w in _works) {
      if (w.day != lastDay) {
        lastDay = w.day;
        list.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
          child: Text(galleryDay(w.day), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: crm.textSecondary, letterSpacing: 0.3)),
        ));
      }
      list.add(_WorkRow(work: w, selected: widget.selected?.key == w.key, onTap: () => Navigator.pop(context, w)));
    }

    final summary = [
      '$_total work day${_total == 1 ? '' : 's'}',
      if (_from.isNotEmpty && _to.isNotEmpty)
        '${galleryDay(_from, short: true)} – ${galleryDay(_to, short: true)}'
      else if (_to.isNotEmpty)
        'up to ${galleryDay(_to, short: true)}'
      else if (_from.isNotEmpty)
        'from ${galleryDay(_from, short: true)}',
      if (_artistName.isNotEmpty) 'with $_artistName',
    ].join(' · ');

    final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        key: const Key('work_search'),
        controller: _search,
        autofocus: !phone,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          isDense: true,
          border: const OutlineInputBorder(),
          prefixIcon: const Icon(Icons.search),
          hintText: 'Bride\'s name, phone or booking number',
          suffixIcon: _search.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear the search',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _search.clear();
                    _load(reset: true);
                  },
                ),
        ),
        onChanged: (_) {
          setState(() {});
          _typing?.cancel();
          _typing = Timer(const Duration(milliseconds: 350), () => _load(reset: true));
        },
      ),
      const SizedBox(height: 10),
      filters,
      const SizedBox(height: 8),
      if (!_loading || _works.isNotEmpty)
        Text(summary, key: const Key('work_summary'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: crm.textSecondary)),
      if (_capped)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('Only the newest matches are shown — search by name or pick an artist or dates.', style: TextStyle(fontSize: 12, color: crm.warning)),
        ),
      Flexible(
        child: _error != null
            ? AppErrorView(error: _error, onRetry: () => _load(reset: true))
            : _works.isEmpty && !_loading
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      _filtered ? 'No work matches. Try another name or dates, or clear the filters.' : 'No work in the last 45 days. Search by the bride\'s name or pick dates.',
                      key: const Key('work_none'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: crm.textSecondary),
                    ),
                  )
                : ListView(shrinkWrap: true, children: [
                    ...list,
                    if (_loading) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
                    if (_more && !_loading)
                      Center(
                        child: TextButton(
                          key: const Key('work_more'),
                          onPressed: () {
                            _page += 1;
                            _load();
                          },
                          child: const Text('Show more'),
                        ),
                      ),
                  ]),
      ),
    ]);
    return GalleryFrame(
      key: const Key('work_finder'),
      title: 'Find the work',
      subtitle: 'One row per event day — a bride with two events has two, each with that day\'s artists.',
      maxWidth: 720,
      body: body,
    );
  }
}

/// One work day: the bride, the booking, the packages, the place, which day of how many, its artists — and what the gallery holds.
class _WorkRow extends StatelessWidget {
  const _WorkRow({required this.work, required this.selected, required this.onTap});
  final GalleryWork work;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final w = work;
    final ok = w.hasArtists;
    final details = [
      if (w.packages.isNotEmpty) w.packages.join(', '),
      if (w.district.isNotEmpty) w.district,
      if (w.dayCount > 1) 'Day ${w.dayIndex} of ${w.dayCount} (also ${w.otherDays.map((d) => galleryDay(d, short: true)).join(', ')})',
    ].join(' · ');
    // each one with her likely part (Makeup / Hair / Saree draping), else the lead marked
    String people(({String id, String name, String role, List<String> parts, List<String> skills}) a) => a.parts.isNotEmpty
        ? '${a.name} (${a.parts.map(partLabel).join(' + ')})'
        : a.role == 'Lead Artist'
            ? '${a.name} (lead)'
            : a.name;
    return Material(
      color: selected ? crm.primary.withValues(alpha: 0.08) : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        key: Key('work_row_${w.bookingId}_${w.day}'),
        borderRadius: BorderRadius.circular(10),
        onTap: ok ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                w.inGallery ? Icons.check_circle_rounded : Icons.event_note_outlined,
                color: !ok ? crm.textSecondary.withValues(alpha: 0.5) : w.inGallery ? crm.success : crm.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Opacity(
                opacity: ok ? 1 : 0.55,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(text: w.client.isEmpty ? 'Client' : w.client, style: const TextStyle(fontWeight: FontWeight.w800)),
                      if (w.bookingNumber.isNotEmpty) TextSpan(text: '  #${w.bookingNumber}', style: TextStyle(color: crm.textSecondary, fontSize: 12.5)),
                    ]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (details.isNotEmpty) Text(details, style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
                  const SizedBox(height: 2),
                  ok
                      ? Text(w.artists.where((a) => a.name.isNotEmpty).map(people).join(', '), style: TextStyle(fontSize: 12.5, color: crm.textPrimary))
                      : Text('Nobody on this day yet — add the artists to the booking first.', style: TextStyle(fontSize: 12.5, color: crm.warning)),
                ]),
              ),
            ),
            const SizedBox(width: 8),
            _GalleryBadge(work: w),
          ]),
        ),
      ),
    );
  }
}

/// What the gallery holds for a work day already: "2 videos · 1 photo · 1 Instagram", or "Nothing yet".
class _GalleryBadge extends StatelessWidget {
  const _GalleryBadge({required this.work});
  final GalleryWork work;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final parts = [
      if (work.videos > 0) '${work.videos} video${work.videos == 1 ? '' : 's'}',
      if (work.photos > 0) '${work.photos} photo${work.photos == 1 ? '' : 's'}',
      if (work.instagram > 0) '${work.instagram} Instagram',
    ];
    final has = parts.isNotEmpty;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: (has ? crm.success : crm.textSecondary).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
      child: Text(has ? parts.join(' · ') : 'Nothing yet', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: has ? crm.success : crm.textSecondary)),
    );
  }
}

/// A gallery dialog's frame: full screen on a phone, a card on a wide screen.
class GalleryFrame extends StatelessWidget {
  const GalleryFrame({super.key, required this.title, required this.subtitle, required this.body, this.actions, this.maxWidth = 620});
  final String title, subtitle;
  final Widget body;
  final List<Widget>? actions;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final content = Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: crm.textPrimary))),
          IconButton(tooltip: 'Close', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
        ]),
        Text(subtitle, style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
        const SizedBox(height: 12),
        Flexible(child: body),
        if (actions != null) ...[const SizedBox(height: 10), Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: actions!)],
      ]),
    );
    if (MediaQuery.sizeOf(context).width < 600) return Dialog.fullscreen(backgroundColor: crm.surface, child: SafeArea(child: content));
    return Dialog(
      backgroundColor: crm.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: 760), child: content),
    );
  }
}
