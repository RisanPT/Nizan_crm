import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/booking_intel/data/booking_intel_models.dart';
import 'package:nizan_crm/features/booking_intel/presentation/dead_slots_tab.dart';
import 'package:nizan_crm/features/booking_intel/presentation/intel_calendar_tab.dart';
import 'package:nizan_crm/features/booking_intel/presentation/intel_results_tab.dart';
import 'package:nizan_crm/features/booking_intel/presentation/intel_settings_tab.dart';
import 'package:nizan_crm/features/booking_intel/presentation/intel_today_tab.dart';
import 'package:nizan_crm/features/booking_intel/presentation/open_date_leads_tab.dart';
import 'package:nizan_crm/features/booking_intel/services/booking_intel_service.dart';

/// BOOKING INTELLIGENCE (2026-12-02, Today / Results 2026-12-03) — sell artist slots before they go to waste.
///   Today              what to do now: slots freed late, Hot leads on last slots, the waitlist, quiet days this week — leads inline
///   Calendar           every day by level and its bookings, with the filters
///   Dead slots         a table by week: money at risk, the leads for each, select many → offered / filler / note
///   Leads for open dates  who to call first, with the WhatsApp line filled in; waitlist for full dates
///   Results            week by week: found, booked, filler, lost, fill rate; who made the most offers
///   Settings           the rules (defaults for the owner to sign), alerts, auspicious days, old vs team count
/// Above the tabs: a warning when the data makes the numbers wrong (teams with no region). The server decides who may do what.
class BookingIntelScreen extends ConsumerStatefulWidget {
  const BookingIntelScreen({super.key, this.initialTab = '', this.today});
  final String initialTab;
  final DateTime? today;

  @override
  ConsumerState<BookingIntelScreen> createState() => _BookingIntelScreenState();
}

const _tabs = ['today', 'calendar', 'slots', 'leads', 'results', 'settings'];

class _BookingIntelScreenState extends ConsumerState<BookingIntelScreen> with SingleTickerProviderStateMixin {
  late final TabController _tab = TabController(length: _tabs.length, vsync: this, initialIndex: _tabs.contains(widget.initialTab) ? _tabs.indexOf(widget.initialTab) : 0);
  bool _hideWarning = false;

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  void _go(String tab) => _tab.animateTo(_tabs.indexOf(tab));

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final access = ref.watch(effectiveAccessProvider);
    final now = widget.today ?? DateTime.now();
    final from = _plus(now, 0);
    // the regions for the worklist's filter (from the calendar's first 30 days, already loaded for the calendar)
    final regions = ref.watch(intelGridProvider((from: from, to: _plus(now, 29)))).value?.regions ?? const [];
    final health = ref.watch(intelHealthProvider).value;
    final phone = MediaQuery.sizeOf(context).width < 700; // the app bar already names the screen there
    return Scaffold(
      backgroundColor: crm.background,
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 8, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: phone
                  ? const SizedBox.shrink()
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Booking Intelligence', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: crm.textPrimary)),
                      Text('Sell every artist slot before it goes to waste: act on today\'s list, work the dead slots, call the right leads first.', style: TextStyle(fontSize: 13, color: crm.textSecondary)),
                    ]),
            ),
            IconButton(key: const Key('intel_refresh'), tooltip: 'Refresh', onPressed: () => refreshBookingIntel(ref), icon: const Icon(Icons.refresh_rounded)),
          ]),
        ),
        if (health != null && !health.ok && !_hideWarning)
          _DataWarning(health: health, canFix: access.canSeeAllocation, short: phone, onClose: () => setState(() => _hideWarning = true)),
        TabBar(
          key: const Key('intel_tabs'),
          controller: _tab,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [Tab(text: 'Today'), Tab(text: 'Calendar'), Tab(text: 'Dead slots'), Tab(text: 'Leads for open dates'), Tab(text: 'Results'), Tab(text: 'Settings')],
        ),
        Expanded(
          child: TabBarView(controller: _tab, children: [
            IntelTodayTab(canAct: access.canActOnBookingIntel, onOpenSlots: () => _go('slots'), onOpenResults: () => _go('results')),
            IntelCalendarTab(today: widget.today),
            DeadSlotsTab(canAct: access.canActOnBookingIntel, canSweep: access.canEditBookingIntel, onFindLeads: () => _go('leads'), today: widget.today),
            OpenDateLeadsTab(regions: regions),
            const IntelResultsTab(),
            IntelSettingsTab(today: widget.today),
          ]),
        ),
      ]),
    );
  }
}

/// "2 artist teams have no region …" — what makes the numbers wrong, and where to fix it.
class _DataWarning extends StatelessWidget {
  const _DataWarning({required this.health, required this.canFix, required this.onClose, this.short = false});
  final IntelHealth health;
  final bool canFix;

  /// A phone: the facts in one line each, without the explanation.
  final bool short;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final names = health.teamsNoRegion.map((t) => t.$2).toList();
    final shownNames = names.length <= 4 ? names.join(', ') : '${names.take(4).join(', ')} and ${names.length - 4} more';
    final lines = <String>[
      if (names.isNotEmpty)
        '${names.length} of ${health.teams} artist team${health.teams == 1 ? '' : 's'} ${names.length == 1 ? 'has' : 'have'} no region ($shownNames).${short ? '' : ' Their free slots can\'t be matched with the bookings of any region, so days look emptier than they are.'}',
      for (final r in health.regionsWithoutTeams.take(3)) '${r.$2}: ${r.$3} booked work${r.$3 == 1 ? '' : 's'} in the next 30 days, but no artist team there.',
    ];
    return Container(
      key: const Key('intel_data_warning'),
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 2),
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(color: crm.warning.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12), border: Border.all(color: crm.warning.withValues(alpha: 0.5))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.report_problem_outlined, color: crm.warning),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('The numbers here are off until this is fixed', style: TextStyle(fontWeight: FontWeight.w800, color: crm.textPrimary)),
            for (final l in lines) Text(l, style: TextStyle(fontSize: 12.5, color: crm.textPrimary)),
            if (!short)
              Text(
              canFix ? 'Set each team\'s region in Artist Management (or the main artist\'s region in HR).' : 'Ask the Artist Head to set each team\'s region in Artist Management.',
              style: TextStyle(fontSize: 12, color: crm.textSecondary),
            ),
            if (canFix)
              TextButton.icon(
                key: const Key('intel_fix_regions'),
                onPressed: () => context.go('/artist-management'),
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                label: const Text('Open Artist Management'),
              ),
          ]),
        ),
        IconButton(tooltip: 'Hide for now', onPressed: onClose, icon: const Icon(Icons.close, size: 18)),
      ]),
    );
  }
}

String _plus(DateTime d, int days) {
  final x = DateTime(d.year, d.month, d.day + days);
  return '${x.year.toString().padLeft(4, '0')}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
}
