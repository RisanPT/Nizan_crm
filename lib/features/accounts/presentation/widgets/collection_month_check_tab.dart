// Artist Finance → "Month check" (Accounts): every work whose balance falls due in the period — on its last work day — with what the
// artists should bring back, what they logged and what Accounts verified. In one screen: who has not logged (and a reminder to them),
// what is waiting for a check (and "Verify all", each payment mode into its own Bank & Cash account), what came in short, and what is
// still to come this month (the forecast). The rules are the server's (backend utils/collectionCheck.js).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/state/data_refresh.dart';
import 'package:nizan_crm/core/utils/responsive_builder.dart';
import 'package:nizan_crm/features/accounts/controllers/collection_controller.dart';
import 'package:nizan_crm/features/accounts/data/collection_check.dart';
import 'package:nizan_crm/features/accounts/presentation/widgets/artist_finance_common.dart';
import 'package:nizan_crm/features/accounts/presentation/widgets/artist_finance_list_kit.dart';
import 'package:nizan_crm/features/accounts/presentation/widgets/list_common.dart'
    show rupeesWhole;
import 'package:nizan_crm/features/accounts/utils/month_check_excel.dart';
import 'package:nizan_crm/features/finance/data/bank_account.dart';
import 'package:nizan_crm/features/finance/services/bank_account_service.dart';
import 'package:nizan_crm/features/sales/utils/lead_excel_export.dart'
    show leadXlsxSaverProvider;

/// The colour of a state's chip.
Color checkStateColor(CheckState s) => switch (s) {
  CheckState.notLogged => AfTheme.red,
  CheckState.waiting => AfTheme.yellow,
  CheckState.short => AfTheme.coral,
  CheckState.upcoming => AfTheme.purple,
  CheckState.settled => AfTheme.green,
  CheckState.nothingDue => AfTheme.textMuted,
};

String _modeLabel(String m) => switch (m) {
  'cash' => 'Cash',
  'upi' => 'UPI',
  'bank_transfer' => 'Bank transfer',
  _ => 'Other',
};

/// "05 Dec" from 'YYYY-MM-DD' ('' stays '').
String _dayShort(String day) {
  final d = DateTime.tryParse(day);
  return d == null ? day : DateFormat('dd MMM').format(d);
}

class CollectionMonthCheckTab extends ConsumerStatefulWidget {
  /// The period ('YYYY-MM-DD', inclusive) — owned by the screen's period bar. Null = "All time", which this tab does not do.
  final String? from;
  final String? to;

  /// "December 2026" — what the period bar says.
  final String periodText;

  /// True when the tab sits in a NestedScrollView body (the phone layout of Artist Finance).
  final bool inNestedScrollView;

  const CollectionMonthCheckTab({
    super.key,
    required this.from,
    required this.to,
    this.periodText = '',
    this.inNestedScrollView = false,
  });

  @override
  ConsumerState<CollectionMonthCheckTab> createState() =>
      _CollectionMonthCheckTabState();
}

class _CollectionMonthCheckTabState
    extends ConsumerState<CollectionMonthCheckTab> {
  static const _pageSize = 50;

  CheckState? _state; // null = every work
  String? _employeeId; // '' = works with nobody assigned
  String _search = '';
  final Set<String> _selected = {}; // booking ids
  int _shown = _pageSize;
  bool _allArtists = false;
  bool _busy = false;
  CollectionCheck? _last;
  CheckQuery? _lastQuery;
  late final _searchCtrl = TextEditingController();

  @override
  void didUpdateWidget(covariant CollectionMonthCheckTab old) {
    super.didUpdateWidget(old);
    if (old.from != widget.from || old.to != widget.to) {
      _selected.clear();
      _shown = _pageSize;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  CheckQuery? get _query => widget.from == null || widget.to == null
      ? null
      : (from: widget.from!, to: widget.to!);

  /// The rows after the artist and the search (not the chips — the chips count these).
  List<CheckRow> _narrowed(CollectionCheck data) {
    final q = _search.trim().toLowerCase();
    return [
      for (final r in data.rows)
        if ((_employeeId == null ||
                (_employeeId!.isEmpty
                    ? r.responsible.isEmpty
                    : r.hasArtist(_employeeId!))) &&
            (q.isEmpty ||
                r.customerName.toLowerCase().contains(q) ||
                r.bookingNumber.toLowerCase().contains(q) ||
                r.phone.contains(q)))
          r,
    ];
  }

  bool get _narrowing => _employeeId != null || _search.trim().isNotEmpty;

  String _filterText(CollectionCheck data) {
    final parts = <String>[
      if (_state != null) _state!.label,
      if (_employeeId != null) _artistName(data, _employeeId!),
      if (_search.trim().isNotEmpty) '"${_search.trim()}"',
    ];
    return parts.join(' · ');
  }

  String _artistName(CollectionCheck data, String id) {
    if (id.isEmpty) return 'No artist assigned';
    for (final a in data.byArtist) {
      if (a.employeeId == id) return a.name;
    }
    for (final r in data.rows) {
      for (final p in r.team) {
        if (p.employeeId == id && p.name.isNotEmpty) return p.name;
      }
    }
    return 'Artist';
  }

  // ── actions ────────────────────────────────────────────────────────────────

  Future<void> _verify(List<CheckCollection> pending) async {
    if (pending.isEmpty || _busy) return;
    final choice = await showDialog<_BulkChoice>(
      context: context,
      builder: (_) => _BulkVerifyDialog(pending: pending),
    );
    if (choice == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final res = await ref
          .read(collectionServiceProvider)
          .verifyBulk(
            ids: [for (final c in pending) c.id],
            accounts: choice.accounts,
            verifiedAt: choice.verifiedAt,
          );
      if (!mounted) return;
      final skipped = res.skipped;
      final msg = StringBuffer(
        'Verified ${res.verified.length} ${res.verified.length == 1 ? 'collection' : 'collections'} · ${rupeesWhole(res.amount)}',
      );
      if (skipped.isNotEmpty) {
        msg.write(' · ${skipped.length} not verified: ${skipped.first.reason}');
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(msg.toString())));
      _selected.clear();
      ref.refreshData.collections();
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remind(List<CheckRow> rows) async {
    final targets = [
      for (final r in rows)
        if (r.canRemind) r,
    ];
    if (targets.isEmpty || _busy) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          targets.length == 1
              ? 'Remind the artist?'
              : 'Remind the artists of ${targets.length} works?',
        ),
        content: const SizedBox(
          width: 380,
          child: Text(
            'Each lead artist gets a notice in the app to log the balance they collected. '
            'A work already reminded today is skipped.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('mcRemindConfirm'),
            style: FilledButton.styleFrom(backgroundColor: AfTheme.maroon),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Send reminder'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final res = await ref.read(collectionServiceProvider).remindArtists([
        for (final r in targets) r.bookingId,
      ]);
      if (!mounted) return;
      final msg = StringBuffer(
        res.reminded == 0
            ? 'Nobody reminded'
            : 'Reminded ${res.reminded} ${res.reminded == 1 ? 'work' : 'works'} (${res.people} ${res.people == 1 ? 'person' : 'people'})',
      );
      if (res.skipped.isNotEmpty) {
        msg.write(
          ' · ${res.skipped.length} skipped: ${res.skipped.first.reason}',
        );
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(msg.toString())));
      _selected.clear();
      ref.invalidate(collectionMonthCheckProvider);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _excel(
    CollectionCheck data,
    List<CheckRow> rows,
    CheckTotals totals,
  ) async {
    try {
      final bytes = monthCheckXlsx(
        from: data.from,
        to: data.to,
        rows: rows,
        totals: totals,
        byArtist: data.byArtist,
        filterText: _filterText(data),
      );
      await ref.read(leadXlsxSaverProvider)(
        monthCheckFileName(data.from, data.to),
        bytes,
      );
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    }
  }

  void _details(CheckRow r) {
    showDialog<void>(
      context: context,
      builder: (ctx) => _WorkDetailsDialog(
        row: r,
        onVerify: r.pendingCollections.isEmpty
            ? null
            : () {
                Navigator.pop(ctx);
                _verify(r.pendingCollections);
              },
        onRemind: r.canRemind
            ? () {
                Navigator.pop(ctx);
                _remind([r]);
              }
            : null,
      ),
    );
  }

  // ── build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final q = _query;
    if (q == null) {
      return _frame(const [
        AfEmptyList(
          icon: Icons.event_note_outlined,
          title: 'Pick a month',
          subtitle:
              'The month check looks at one stretch of dates at a time — choose a month, a quarter or your own dates above.',
        ),
      ]);
    }
    final async = ref.watch(collectionMonthCheckProvider(q));
    if (async.hasValue) {
      _last = async.value;
      _lastQuery = q;
    }
    // A new period: don't show the old one's works under the new dates.
    final data = async.value ?? (_lastQuery == q ? _last : null);
    if (data == null) {
      if (async.hasError) {
        return _frame([
          AppErrorView(
            error: async.error!,
            onRetry: () => ref.invalidate(collectionMonthCheckProvider),
          ),
        ]);
      }
      return _frame(const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 60),
          child: Center(child: CircularProgressIndicator()),
        ),
      ]);
    }

    final narrowed = _narrowed(data);
    final totals = _narrowing ? CheckTotals.of(narrowed) : data.totals;
    final visible = _state == null
        ? narrowed
        : [
            for (final r in narrowed)
              if (r.state == _state) r,
          ];
    final pendingAll = [for (final r in visible) ...r.pendingCollections];
    final remindable = [
      for (final r in visible)
        if (r.canRemind) r,
    ];
    final selectedRows = [
      for (final r in visible)
        if (_selected.contains(r.bookingId)) r,
    ];

    return _frame([
      if (async.isLoading || _busy)
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: LinearProgressIndicator(minHeight: 3),
        ),
      if (async.hasError && !async.isLoading)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AppErrorView(
            error: async.error!,
            compact: true,
            onRetry: () => ref.invalidate(collectionMonthCheckProvider),
          ),
        ),
      _header(data, visible, totals, pendingAll, remindable),
      const SizedBox(height: 14),
      _kpis(totals),
      const SizedBox(height: 14),
      _progress(totals),
      const SizedBox(height: 14),
      _artists(data),
      const SizedBox(height: 14),
      _works(data, narrowed, visible, selectedRows),
    ]);
  }

  Widget _frame(List<Widget> children) {
    final list = <Widget>[
      if (widget.inNestedScrollView)
        Builder(
          builder: (ctx) => SliverOverlapInjector(
            handle: NestedScrollView.sliverOverlapAbsorberHandleFor(ctx),
          ),
        ),
      SliverPadding(
        padding: const EdgeInsets.only(top: 12, bottom: 32),
        sliver: SliverList.list(children: children),
      ),
    ];
    return ColoredBox(
      color: widget.inNestedScrollView
          ? Colors.transparent
          : AfTheme.background,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal:
                  widget.inNestedScrollView &&
                      ResponsiveBuilder.isMobile(context)
                  ? 16
                  : 24,
            ),
            child: CustomScrollView(
              key: const PageStorageKey<String>('monthCheck'),
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: list,
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(
    CollectionCheck data,
    List<CheckRow> visible,
    CheckTotals totals,
    List<CheckCollection> pendingAll,
    List<CheckRow> remindable,
  ) {
    final pendingSum = pendingAll.fold(0.0, (s, c) => s + c.amount);
    final period = widget.periodText.isNotEmpty
        ? widget.periodText
        : '${_dayShort(data.from)} – ${_dayShort(data.to)}';
    return AfCard(
      padding: const EdgeInsets.all(16),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Month check · $period',
                  key: const Key('mcTitle'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AfTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Every work whose balance falls due in these dates (on its last work day). '
                  'Expected = price − discount − advance. Every collection logged for the work counts, whatever its date.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AfTheme.textSecondary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                key: const Key('mcVerifyAll'),
                style: FilledButton.styleFrom(backgroundColor: AfTheme.green),
                onPressed: pendingAll.isEmpty || _busy
                    ? null
                    : () => _verify(pendingAll),
                icon: const Icon(Icons.done_all, size: 16),
                label: Text(
                  pendingAll.isEmpty
                      ? 'Nothing to verify'
                      : 'Verify all pending (${pendingAll.length} · ${rupeesWhole(pendingSum)})',
                ),
              ),
              OutlinedButton.icon(
                key: const Key('mcRemindAll'),
                onPressed: remindable.isEmpty || _busy
                    ? null
                    : () => _remind(remindable),
                icon: const Icon(Icons.notifications_active_outlined, size: 16),
                label: Text(
                  remindable.isEmpty
                      ? 'No one to remind'
                      : 'Remind not logged (${remindable.length})',
                ),
              ),
              OutlinedButton.icon(
                key: const Key('mcExcel'),
                onPressed: visible.isEmpty
                    ? null
                    : () => _excel(data, visible, totals),
                icon: const Icon(Icons.download, size: 16),
                label: const Text('Excel'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _kpis(CheckTotals t) {
    String works(int n) => '$n ${n == 1 ? 'work' : 'works'}';
    return AfKpiRow(
      cards: [
        AfKpiCard(
          key: const Key('mcKpiExpected'),
          icon: Icons.account_balance_wallet_outlined,
          iconColor: AfTheme.maroon,
          iconBgColor: AfTheme.maroonLight,
          title: 'Expected',
          value: rupeesWhole(t.expected),
          subtext: works(t.works),
        ),
        AfKpiCard(
          key: const Key('mcKpiVerified'),
          icon: Icons.verified_outlined,
          iconColor: AfTheme.green,
          iconBgColor: AfTheme.greenLight,
          title: 'Verified',
          value: rupeesWhole(t.verified),
          subtext: t.verifiedPct == null ? '' : '${t.verifiedPct}% of expected',
          subtextColor: AfTheme.green,
        ),
        AfKpiCard(
          key: const Key('mcKpiWaiting'),
          icon: Icons.hourglass_top_rounded,
          iconColor: AfTheme.yellow,
          iconBgColor: AfTheme.yellowLight,
          title: 'Waiting check',
          value: rupeesWhole(t.pending),
          subtext: '${t.pendingCollections} logged, not checked',
          subtextColor: AfTheme.yellow,
        ),
        AfKpiCard(
          key: const Key('mcKpiNotLogged'),
          icon: Icons.report_gmailerrorred_outlined,
          iconColor: AfTheme.red,
          iconBgColor: AfTheme.redLight,
          title: 'Not logged',
          value: rupeesWhole(t.notLogged),
          subtext: works(t.count(CheckState.notLogged)),
          subtextColor: AfTheme.red,
        ),
        AfKpiCard(
          key: const Key('mcKpiShort'),
          icon: Icons.trending_down_rounded,
          iconColor: AfTheme.coral,
          iconBgColor: AfTheme.coralLight,
          title: 'Short',
          value: rupeesWhole(t.short),
          subtext: works(t.count(CheckState.short)),
          subtextColor: AfTheme.coral,
        ),
        AfKpiCard(
          key: const Key('mcKpiUpcoming'),
          icon: Icons.insights_outlined,
          iconColor: AfTheme.purple,
          iconBgColor: AfTheme.purpleLight,
          title: 'Still to come',
          value: rupeesWhole(t.upcoming),
          subtext: '${works(t.count(CheckState.upcoming))} ahead',
          subtextColor: AfTheme.purple,
        ),
      ],
    );
  }

  /// One bar: verified · waiting check · not in yet (not logged, short, the rest of a part-logged work) · still to come.
  Widget _progress(CheckTotals t) {
    final missing = (t.expected - t.verified - t.pending - t.upcoming)
        .clamp(0, double.infinity)
        .toDouble();
    final parts = <(String, double, Color)>[
      ('Verified', t.verified, AfTheme.green),
      ('Waiting check', t.pending, AfTheme.yellow),
      ('Not in yet', missing, AfTheme.red),
      ('Still to come', t.upcoming, AfTheme.purple),
    ];
    final total = parts.fold(0.0, (s, p) => s + p.$2);
    return AfCard(
      key: const Key('mcProgress'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Flexible(
                child: Text(
                  'Where the balance stands',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AfTheme.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (t.verifiedPct != null)
                Text(
                  '${t.verifiedPct}% verified',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AfTheme.green,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              key: const Key('mcBar'),
              width: double.infinity,
              height: 12,
              child: total <= 0
                  ? const ColoredBox(color: AfTheme.border)
                  // stretch: a ColoredBox with no child is only as tall as it is made to be
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final p in parts)
                          if (p.$2 > 0)
                            Expanded(
                              flex: (p.$2 / total * 1000).round().clamp(
                                1,
                                1000,
                              ),
                              child: ColoredBox(color: p.$3),
                            ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              for (final p in parts)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: p.$3,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${p.$1} ${rupeesWhole(p.$2)}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AfTheme.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// "Who has not logged": per artist, the works not logged first. Tapping one narrows the list to their works.
  Widget _artists(CollectionCheck data) {
    final all = data.byArtist;
    if (all.isEmpty) return const SizedBox.shrink();
    final attention = [
      for (final a in all)
        if (a.notLoggedCount > 0 || a.waitingCount > 0 || a.shortCount > 0) a,
    ];
    final list = _allArtists || attention.isEmpty ? all : attention;
    return AfCard(
      key: const Key('mcArtists'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  attention.isEmpty
                      ? 'Every artist is up to date'
                      : 'Who has not logged',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AfTheme.textPrimary,
                  ),
                ),
              ),
              if (attention.isNotEmpty && attention.length < all.length)
                TextButton(
                  key: const Key('mcArtistsAll'),
                  onPressed: () => setState(() => _allArtists = !_allArtists),
                  child: Text(
                    _allArtists
                        ? 'Only those to chase'
                        : 'All ${all.length} artists',
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final a in list)
                _ArtistChip(
                  artist: a,
                  selected: _employeeId == a.employeeId,
                  onTap: () => setState(() {
                    _employeeId = _employeeId == a.employeeId
                        ? null
                        : a.employeeId;
                    _selected.clear();
                    _shown = _pageSize;
                  }),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _works(
    CollectionCheck data,
    List<CheckRow> narrowed,
    List<CheckRow> visible,
    List<CheckRow> selectedRows,
  ) {
    final counts = {
      for (final s in CheckState.values)
        s: narrowed.where((r) => r.state == s).length,
    };
    final shown = visible.take(_shown).toList();
    return AfCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // search + the artist being looked at
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 280,
                child: TextField(
                  key: const Key('mcSearch'),
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() {
                    _search = v;
                    _shown = _pageSize;
                  }),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Client, booking no. or phone',
                    prefixIcon: const Icon(Icons.search, size: 18),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
              if (_employeeId != null)
                InputChip(
                  key: const Key('mcArtistFilter'),
                  label: Text('Artist: ${_artistName(data, _employeeId!)}'),
                  onDeleted: () => setState(() {
                    _employeeId = null;
                    _selected.clear();
                  }),
                ),
            ],
          ),
          const SizedBox(height: 10),
          // the state chips
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                key: const Key('mcChipAll'),
                label: Text('All ${narrowed.length}'),
                selected: _state == null,
                onSelected: (_) => setState(() {
                  _state = null;
                  _shown = _pageSize;
                }),
              ),
              for (final s in CheckState.values)
                ChoiceChip(
                  key: Key('mcChip_${s.key}'),
                  avatar: CircleAvatar(
                    radius: 4,
                    backgroundColor: checkStateColor(s),
                  ),
                  label: Text('${s.label} ${counts[s]}'),
                  selected: _state == s,
                  onSelected: (_) => setState(() {
                    _state = _state == s ? null : s;
                    _shown = _pageSize;
                  }),
                ),
            ],
          ),
          if (selectedRows.isNotEmpty) ...[
            const SizedBox(height: 10),
            _selectionBar(selectedRows),
          ],
          const SizedBox(height: 10),
          if (visible.isEmpty)
            AfEmptyList(
              icon: Icons.fact_check_outlined,
              title: data.rows.isEmpty
                  ? 'No works fall due in these dates'
                  : 'No works match',
              subtitle: data.rows.isEmpty
                  ? 'A work shows here in the month of its last work day.'
                  : 'Try another chip, artist or search.',
            )
          else ...[
            AfTable<CheckRow>(
              minWidth: 820,
              columns: const [
                AfColumn('', width: 46),
                AfColumn('Due day', width: 92),
                AfColumn('Client', flex: 3),
                AfColumn('Should log', flex: 2),
                AfColumn('Expected', width: 96, right: true),
                AfColumn('Logged', flex: 2),
                AfColumn('State', width: 126),
                AfColumn('', width: 96),
              ],
              items: shown,
              rowKey: (r) => Key('mcRow_${r.bookingId}'),
              cells: (r) => [
                _selectBox(r),
                _dueCell(r),
                InkWell(onTap: () => _details(r), child: _clientCell(r)),
                AfCellText(
                  r.responsibleNames.isEmpty
                      ? 'Nobody assigned'
                      : r.responsibleNames,
                  color: r.responsibleNames.isEmpty ? AfTheme.red : null,
                ),
                AfCellText(rupeesWhole(r.expected), strong: true),
                _loggedCell(r),
                AfFit(_StateChip(state: r.state)),
                _actionCell(r),
              ],
              card: (r) => _card(r),
            ),
            if (visible.length > shown.length)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Center(
                  child: OutlinedButton(
                    key: const Key('mcMore'),
                    onPressed: () => setState(() => _shown += _pageSize),
                    child: Text(
                      'Show ${(visible.length - shown.length).clamp(0, _pageSize)} more of ${visible.length - shown.length}',
                    ),
                  ),
                ),
              ),
          ],
          if (data.truncated)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text(
                'Too many bookings in these dates to list them all — pick a shorter stretch.',
                style: TextStyle(
                  fontSize: 12,
                  color: AfTheme.red,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _selectionBar(List<CheckRow> rows) {
    final pending = [for (final r in rows) ...r.pendingCollections];
    final remind = [
      for (final r in rows)
        if (r.canRemind) r,
    ];
    return Container(
      key: const Key('mcSelectionBar'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AfTheme.maroonLight,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            '${rows.length} selected',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AfTheme.maroon,
            ),
          ),
          TextButton(
            key: const Key('mcVerifySelected'),
            onPressed: pending.isEmpty || _busy ? null : () => _verify(pending),
            child: Text('Verify ${pending.length} pending'),
          ),
          TextButton(
            key: const Key('mcRemindSelected'),
            onPressed: remind.isEmpty || _busy ? null : () => _remind(remind),
            child: Text('Remind ${remind.length}'),
          ),
          TextButton(
            onPressed: () => setState(_selected.clear),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }

  Widget _selectBox(CheckRow r) {
    final can = r.pendingCollections.isNotEmpty || r.canRemind;
    if (!can) return const SizedBox(width: 24);
    return Checkbox(
      key: Key('mcSelect_${r.bookingId}'),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      value: _selected.contains(r.bookingId),
      onChanged: (v) => setState(
        () => v == true
            ? _selected.add(r.bookingId)
            : _selected.remove(r.bookingId),
      ),
    );
  }

  Widget _dueCell(CheckRow r) {
    final late =
        (r.state == CheckState.notLogged || r.state == CheckState.short) &&
        r.daysLate > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AfCellText(_dayShort(r.dueDay), strong: true),
        if (late)
          AfCellText(
            '${r.daysLate} ${r.daysLate == 1 ? 'day' : 'days'} ago',
            muted: true,
            color: AfTheme.red,
          )
        else if (r.days.length > 1)
          AfCellText('${r.days.length} days', muted: true),
      ],
    );
  }

  Widget _clientCell(CheckRow r) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      AfCellText(
        r.customerName.isEmpty ? 'Client' : r.customerName,
        strong: true,
        color: AfTheme.maroon,
      ),
      AfCellText(
        [r.bookingNumber, r.service].where((s) => s.isNotEmpty).join(' · '),
        muted: true,
      ),
    ],
  );

  Widget _loggedCell(CheckRow r) {
    final shown = [
      for (final c in r.collections)
        if (c.status != 'rejected') c,
    ];
    final who = shown.isEmpty
        ? (r.rejected > 0
              ? '${rupeesWhole(r.rejected)} rejected'
              : 'Nothing logged')
        : '${shown.first.by.isEmpty ? '—' : shown.first.by} · ${_modeLabel(shown.first.mode)}${shown.length > 1 ? ' +${shown.length - 1}' : ''}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AfCellText(
          r.logged > 0 ? rupeesWhole(r.logged) : '—',
          strong: r.logged > 0,
        ),
        AfCellText(
          who,
          muted: true,
          color:
              shown.isEmpty && r.expected > 0 && r.state != CheckState.upcoming
              ? AfTheme.red
              : null,
        ),
        // more logged than the balance: a typo, or money for something else — worth a look before verifying
        if (r.overBy > 0)
          AfCellText(
            '${rupeesWhole(r.overBy)} over the balance',
            key: Key('mcOver_${r.bookingId}'),
            muted: true,
            color: AfTheme.coral,
          ),
      ],
    );
  }

  Widget _actionCell(CheckRow r) {
    if (r.pendingCollections.isNotEmpty) {
      return TextButton(
        key: Key('mcVerify_${r.bookingId}'),
        style: TextButton.styleFrom(
          foregroundColor: AfTheme.green,
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
        onPressed: _busy ? null : () => _verify(r.pendingCollections),
        child: const Text(
          'Verify',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      );
    }
    if (r.canRemind) {
      final today =
          r.remindedAt != null &&
          DateUtils.isSameDay(r.remindedAt, DateTime.now());
      return TextButton(
        key: Key('mcRemind_${r.bookingId}'),
        style: TextButton.styleFrom(
          foregroundColor: AfTheme.maroon,
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
        onPressed: _busy || today ? null : () => _remind([r]),
        child: Text(
          today ? 'Reminded' : 'Remind',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      );
    }
    return const SizedBox.shrink();
  }

  /// A work on a narrow window.
  Widget _card(CheckRow r) {
    return InkWell(
      onTap: () => _details(r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (r.pendingCollections.isNotEmpty || r.canRemind) ...[
                _selectBox(r),
                const SizedBox(width: 4),
              ],
              Expanded(child: _clientCell(r)),
              const SizedBox(width: 8),
              _StateChip(state: r.state),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _figure('Due', _dayShort(r.dueDay))),
              Expanded(child: _figure('Expected', rupeesWhole(r.expected))),
              Expanded(
                child: _figure(
                  r.overBy > 0
                      ? 'Logged · ${rupeesWhole(r.overBy)} over'
                      : 'Logged',
                  r.logged > 0 ? rupeesWhole(r.logged) : '—',
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: AfCellText(
                  r.responsibleNames.isEmpty
                      ? 'Nobody assigned'
                      : 'Should log: ${r.responsibleNames}',
                  muted: true,
                  color: r.responsibleNames.isEmpty ? AfTheme.red : null,
                ),
              ),
              _actionCell(r),
            ],
          ),
        ],
      ),
    );
  }

  Widget _figure(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [AfCellText(label, muted: true), AfCellText(value, strong: true)],
  );
}

class _StateChip extends StatelessWidget {
  final CheckState state;
  const _StateChip({required this.state});

  @override
  Widget build(BuildContext context) {
    final c = checkStateColor(state);
    return Tooltip(
      message: state.hint,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c.withValues(alpha: 0.35)),
        ),
        child: Text(
          state.label,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c),
        ),
      ),
    );
  }
}

class _ArtistChip extends StatelessWidget {
  final CheckArtist artist;
  final bool selected;
  final VoidCallback onTap;
  const _ArtistChip({
    required this.artist,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final a = artist;
    final bits = <String>[
      if (a.notLoggedCount > 0)
        '${a.notLoggedCount} not logged · ${rupeesWhole(a.notLogged)}',
      if (a.waitingCount > 0) '${a.waitingCount} to check',
      if (a.shortCount > 0) '${a.shortCount} short',
      if (a.notLoggedCount == 0 && a.waitingCount == 0 && a.shortCount == 0)
        '${a.works} ${a.works == 1 ? 'work' : 'works'}',
    ];
    final alert = a.notLoggedCount > 0;
    return InkWell(
      key: Key('mcArtist_${a.employeeId.isEmpty ? 'none' : a.employeeId}'),
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 300),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? AfTheme.maroonLight
              : (alert
                    ? AfTheme.redLight.withValues(alpha: 0.5)
                    : AfTheme.background),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? AfTheme.maroon : AfTheme.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              a.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: a.employeeId.isEmpty ? AfTheme.red : AfTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              bits.join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: alert ? AfTheme.red : AfTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A work in full: its days and team, the money, every collection logged for it.
class _WorkDetailsDialog extends StatelessWidget {
  final CheckRow row;
  final VoidCallback? onVerify;
  final VoidCallback? onRemind;
  const _WorkDetailsDialog({required this.row, this.onVerify, this.onRemind});

  @override
  Widget build(BuildContext context) {
    final r = row;
    Widget line(
      String label,
      String value, {
      Color? color,
      bool strong = false,
    }) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                color: AfTheme.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
                color: color ?? AfTheme.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
    return AlertDialog(
      key: const Key('mcDetails'),
      title: Row(
        children: [
          Expanded(
            child: Text(
              r.customerName.isEmpty ? 'Work' : r.customerName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          _StateChip(state: r.state),
        ],
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                [
                  r.bookingNumber,
                  r.service,
                ].where((s) => s.isNotEmpty).join(' · '),
                style: const TextStyle(
                  fontSize: 12,
                  color: AfTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                r.state.hint,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: checkStateColor(r.state),
                ),
              ),
              const Divider(height: 20),
              line('Work days', r.days.map(_dayShort).join(', ')),
              line('Balance due on', _dayShort(r.dueDay)),
              line(
                'Team',
                r.team.isEmpty
                    ? 'Nobody assigned'
                    : r.team
                          .map(
                            (p) => p.roleType == 'lead'
                                ? '${p.name} (lead)'
                                : p.name,
                          )
                          .join(', '),
              ),
              const Divider(height: 20),
              line('Price', rupeesWhole(r.price)),
              if (r.discount > 0)
                line('Discount', '− ${rupeesWhole(r.discount)}'),
              line('Advance', '− ${rupeesWhole(r.advance)}'),
              line(
                'Expected from the artists',
                rupeesWhole(r.expected),
                strong: true,
              ),
              line('Verified', rupeesWhole(r.verified), color: AfTheme.green),
              if (r.pending > 0)
                line(
                  'Waiting check',
                  rupeesWhole(r.pending),
                  color: AfTheme.yellow,
                ),
              if (r.rejected > 0)
                line('Rejected', rupeesWhole(r.rejected), color: AfTheme.red),
              if (r.remaining > 0)
                line(
                  'Still to collect',
                  rupeesWhole(r.remaining),
                  color: AfTheme.red,
                  strong: true,
                ),
              if (r.overBy > 0)
                line(
                  'Logged over the balance',
                  rupeesWhole(r.overBy),
                  color: AfTheme.coral,
                ),
              const Divider(height: 20),
              Text(
                r.collections.isEmpty
                    ? 'No collection logged for this work'
                    : 'Logged for this work',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AfTheme.textPrimary,
                ),
              ),
              for (final c in r.collections)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          [
                            c.by.isEmpty ? '—' : c.by,
                            _modeLabel(c.mode),
                            if (c.date != null)
                              DateFormat('dd MMM').format(c.date!),
                            if (c.verifiedByName.isNotEmpty)
                              'checked by ${c.verifiedByName}',
                          ].join(' · '),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AfTheme.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        rupeesWhole(c.amount),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 8),
                      AfStatusBadge(status: c.status),
                    ],
                  ),
                ),
              if (r.remindedAt != null) ...[
                const SizedBox(height: 10),
                Text(
                  'Artists last reminded ${DateFormat('dd MMM, h:mm a').format(r.remindedAt!)}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AfTheme.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        if (onRemind != null)
          OutlinedButton(
            key: const Key('mcDetailsRemind'),
            onPressed: onRemind,
            child: const Text('Remind'),
          ),
        if (onVerify != null)
          FilledButton(
            key: const Key('mcDetailsVerify'),
            style: FilledButton.styleFrom(backgroundColor: AfTheme.green),
            onPressed: onVerify,
            child: Text('Verify ${r.pendingCollections.length} pending'),
          ),
      ],
    );
  }
}

/// What "Verify all" was told: an account per payment mode, and one date for all (null = each on its own payment date).
class _BulkChoice {
  final Map<String, String> accounts;
  final DateTime? verifiedAt;
  const _BulkChoice(this.accounts, this.verifiedAt);
}

/// "Verify all": how many, how much, by payment mode — and for each mode, the Bank & Cash account the money landed in.
class _BulkVerifyDialog extends ConsumerStatefulWidget {
  final List<CheckCollection> pending;
  const _BulkVerifyDialog({required this.pending});

  @override
  ConsumerState<_BulkVerifyDialog> createState() => _BulkVerifyDialogState();
}

class _BulkVerifyDialogState extends ConsumerState<_BulkVerifyDialog> {
  final Map<String, String?> _accounts = {};
  bool _ownDates = true;
  DateTime _date = DateTime.now();

  Map<String, ({int count, double amount})> get _byMode {
    final out = <String, ({int count, double amount})>{};
    for (final c in widget.pending) {
      final prev = out[c.mode] ?? (count: 0, amount: 0.0);
      out[c.mode] = (count: prev.count + 1, amount: prev.amount + c.amount);
    }
    return out;
  }

  /// Cash first for cash; a bank first for everything else.
  List<BankAccount> _ordered(List<BankAccount> all, String mode) {
    final usable = all.where((a) => a.active && a.isLinked).toList();
    final wantCash = mode == 'cash';
    usable.sort(
      (x, y) => (x.isCash == wantCash ? 0 : 1).compareTo(
        y.isCash == wantCash ? 0 : 1,
      ),
    );
    return usable;
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(bankAccountsProvider);
    final byMode = _byMode;
    final total = widget.pending.fold(0.0, (s, c) => s + c.amount);
    return AlertDialog(
      key: const Key('mcBulkDialog'),
      title: Text(
        'Verify ${widget.pending.length} ${widget.pending.length == 1 ? 'collection' : 'collections'}',
      ),
      content: SizedBox(
        width: 440,
        child: async.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: LinearProgressIndicator(),
          ),
          error: (e, _) => AppErrorView(
            error: e,
            compact: true,
            onRetry: () => ref.invalidate(bankAccountsProvider),
          ),
          data: (result) {
            final linked = result.accounts.any((a) => a.active && a.isLinked);
            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${rupeesWhole(total)} received — where did it land?',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AfTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (!linked)
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AfTheme.yellowLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'No bank or cash account is linked to a ledger yet. Link one on Finance → Bank & Cash Balance to track '
                        'where money goes. You can still verify; it will post the old way.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AfTheme.textPrimary,
                        ),
                      ),
                    )
                  else
                    for (final e in byMode.entries) ...[
                      Text(
                        '${_modeLabel(e.key)} · ${e.value.count} · ${rupeesWhole(e.value.amount)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AfTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Builder(
                        builder: (context) {
                          final ordered = _ordered(result.accounts, e.key);
                          final current = _accounts[e.key];
                          final value = ordered.any((a) => a.id == current)
                              ? current
                              : (ordered
                                            .where(
                                              (a) =>
                                                  a.isCash == (e.key == 'cash'),
                                            )
                                            .firstOrNull ??
                                        ordered.firstOrNull)
                                    ?.id;
                          _accounts[e.key] = value;
                          return DropdownButtonFormField<String>(
                            key: Key('mcAccount_${e.key}'),
                            initialValue: value,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Deposited to *',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: [
                              for (final a in ordered)
                                DropdownMenuItem(
                                  value: a.id,
                                  child: Text(
                                    [
                                      a.name,
                                      if (a.accountNumber.isNotEmpty)
                                        a.maskedAccount,
                                    ].join(' · '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (v) =>
                                setState(() => _accounts[e.key] = v),
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                  const SizedBox(height: 4),
                  const Text(
                    'Approved date',
                    style: TextStyle(
                      fontSize: 12,
                      color: AfTheme.textSecondary,
                    ),
                  ),
                  RadioGroup<bool>(
                    groupValue: _ownDates,
                    onChanged: (v) => setState(() => _ownDates = v ?? true),
                    child: Column(
                      children: [
                        const RadioListTile<bool>(
                          key: Key('mcOwnDates'),
                          value: true,
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text('Each on the day it was collected'),
                        ),
                        RadioListTile<bool>(
                          key: const Key('mcOneDate'),
                          value: false,
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            'All on ${DateFormat('dd MMM yyyy').format(_date)}',
                          ),
                          secondary: IconButton(
                            tooltip: 'Pick the date',
                            icon: const Icon(
                              Icons.calendar_today_outlined,
                              size: 18,
                            ),
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: _date,
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2100),
                              );
                              if (picked != null) {
                                setState(() {
                                  _date = picked;
                                  _ownDates = false;
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('mcBulkConfirm'),
          style: FilledButton.styleFrom(backgroundColor: AfTheme.green),
          onPressed: async.hasValue
              ? () =>
                    Navigator.pop(
                      context,
                      _BulkChoice(
                        {
                          for (final e in _accounts.entries)
                            if (e.value != null) e.key: e.value!,
                        },
                        _ownDates
                            ? null
                            : DateTime(_date.year, _date.month, _date.day, 12),
                      ),
                    )
              : null,
          child: Text('Verify ${widget.pending.length}'),
        ),
      ],
    );
  }
}
