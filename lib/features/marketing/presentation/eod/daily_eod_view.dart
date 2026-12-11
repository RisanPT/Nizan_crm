import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/features/marketing/presentation/kit/mkt_kit.dart';
import '../../data/daily_report_models.dart';
import 'daily_eod_fields.dart';

/// A submitted (or someone else's) Daily EOD, laid out like the template: "–" for a blank, NOT REPORTED for ads nobody filled in.
class DailyEodView extends StatelessWidget {
  const DailyEodView({super.key, required this.report, required this.memberName, this.roleName = '', this.actions = const []});
  final DailyReport report;
  final String memberName, roleName;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final r = report;
    final day = DateTime.tryParse(r.date);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: MktCard(
            title: '${r.pages.map((x) => kReportPageLabel[x]).join(' + ')} Daily EOD',
            subtitle: '$memberName${roleName.isEmpty ? '' : ' · $roleName'}',
            icon: Icons.assignment_turned_in_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    r.isSubmitted
                        ? MktChip(
                            r.submittedAt == null ? 'Submitted' : 'Submitted ${DateFormat('d MMM, h:mm a').format(r.submittedAt!)}',
                            color: Mkt.good,
                            icon: Icons.check_circle_outline,
                          )
                        : const MktChip('Draft — not counted', color: Mkt.warn, icon: Icons.save_outlined),
                  ],
                ),
                const SizedBox(height: 10),
                _Facts([
                  ('Date', day == null ? r.date : DateFormat('EEE, d MMM yyyy').format(day)),
                  ('In', r.inTime.isEmpty ? '–' : EodTimeField.pretty(r.inTime)),
                  ('Out', r.outTime.isEmpty ? '–' : EodTimeField.pretty(r.outTime)),
                  ('Hours', r.hours == null ? '–' : '${dash(r.hours)} h'),
                  ('Manager', r.managerName.isEmpty ? '–' : r.managerName),
                ]),
                for (final w in r.warnings)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.info_outline, size: 15, color: Mkt.warn),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(w, style: mktText(12.5, color: Mkt.inkSoft)),
                        ),
                      ],
                    ),
                  ),
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: actions),
                ],
              ],
            ),
          ),
        ),
        if (r.social != null) ...[
          _social(r.social!),
          if (r.watch.hasCompetitor) _block('Competitor watch', Icons.travel_explore_outlined, CompetitorWatchView(watch: r.watch)),
        ],
        if (r.production != null) _production(r.production!),
        _block(
          'Wrap-up',
          Icons.checklist_rtl_outlined,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Head('Also done today'),
              _Lines(r.alsoDone),
              const _Head('Priorities for tomorrow'),
              _Lines(r.priorities),
              const _Head('Blockers'),
              Text(
                r.blockers.trim().isEmpty ? 'None' : r.blockers,
                style: mktText(13, color: r.blockers.trim().isEmpty ? Mkt.inkSoft : Mkt.bad, weight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _block(String title, IconData icon, Widget child) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: MktCard(title: title, icon: icon, child: child),
  );

  Widget _social(SocialPart s) {
    const rows = [
      ('Posts', 'posts'),
      ('Reels', 'reels'),
      ('Trial reels', 'trialReels'),
      ('Stories', 'stories'),
      ('Drafts ready', 'drafts'),
      ('Collab', 'collab'),
    ];
    int? of(PageCounts p, String k) => switch (k) {
      'posts' => p.posts,
      'reels' => p.reels,
      'trialReels' => p.trialReels,
      'stories' => p.stories,
      'drafts' => p.drafts,
      _ => p.collab,
    };
    String total(String k) {
      final vals = [for (final b in kBrands) of(s.pages[b]!, k)];
      return vals.every((v) => v == null) ? '–' : '${vals.fold<int>(0, (a, v) => a + (v ?? 0))}';
    }

    return _block(
      'Social Media',
      Icons.photo_camera_outlined,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Head('Posted today'),
          _Grid(
            header: const ['', 'Makeovers', 'Kerala', 'Total'],
            rows: [
              for (final (label, k) in rows) [label, dash(of(s.pages['main']!, k)), dash(of(s.pages['kerala']!, k)), total(k)],
            ],
          ),
          const _Head('Other platforms'),
          _Facts([for (final k in kOtherPlatforms) (kOtherPlatformLabel[k]!, dash(s.otherPlatforms[k]))]),
          const _Head('Leads today'),
          _Facts([
            ('IG — Makeovers', dash(s.igMain)),
            ('IG — Kerala', dash(s.igKerala)),
            ('WhatsApp', dash(s.whatsapp)),
            (
              'Total',
              s.igMain == null && s.igKerala == null && s.whatsapp == null
                  ? '–'
                  : '${(s.igMain ?? 0) + (s.igKerala ?? 0) + (s.whatsapp ?? 0)}',
            ),
          ]),
          const _Head('Meta ads today'),
          if (!s.adsReported && !s.adsFilled)
            const MktChip('NOT REPORTED', color: Mkt.grey)
          else
            _Facts([
              ('Spend', s.spend == null ? '–' : '₹${NumberFormat('#,##,##0.##', 'en_IN').format(s.spend)}'),
              ('Reach', dash(s.reach)),
              ('Clicks', dash(s.clicks)),
              ('Leads', dash(s.adLeads)),
              ('Best ad', s.bestAd.isEmpty ? '–' : s.bestAd),
            ]),
        ],
      ),
    );
  }

  Widget _production(ProductionPart p) {
    final ideas = p.ideas.where((i) => !i.isEmpty).toList();
    return _block(
      'Production',
      Icons.movie_creation_outlined,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Head('Ideation'),
          _Facts([
            ('Collected from', p.collectedFrom.isEmpty ? '–' : p.collectedFrom),
            ('Best hook', p.bestHook.isEmpty ? '–' : p.bestHook),
          ]),
          if (ideas.isNotEmpty)
            _Grid(
              header: const ['Idea', 'Format', 'Goal'],
              rows: [
                for (final i in ideas) [i.title.isEmpty ? '–' : i.title, i.format.isEmpty ? '–' : i.format, i.goal.isEmpty ? '–' : i.goal],
              ],
            ),
          const _Head('Pipeline today'),
          _Facts([
            ('Plans', dash(p.plans)),
            ('Storyboards', dash(p.storyboards)),
            ('Shot', dash(p.shot)),
            ('Uploaded', dash(p.uploaded)),
            ('Assigned to editors', dash(p.assigned)),
            ('Stuck', p.stuck.isEmpty ? '–' : p.stuck),
            ('Dropbox folder', [p.folderName, p.folderLink].where((x) => x.isNotEmpty).join(' — ').ifEmpty('–')),
            ('Turnaround', p.turnaroundHours == null ? '–' : '${dash(p.turnaroundHours)} h'),
            ('Next owner', p.nextOwner.isEmpty ? '–' : p.nextOwner),
          ]),
          const _Head('Editor assignment log'),
          if (p.editorLog.isEmpty)
            Text('–', style: mktText(13, color: Mkt.inkSoft))
          else
            _Grid(
              header: const ['Video', 'Editor', 'Due', 'Status'],
              rows: [
                for (final e in p.editorLog)
                  [e.video.ifEmpty('–'), e.editor.ifEmpty('–'), e.due.isEmpty ? '–' : EodDateField.pretty(e.due), e.status.ifEmpty('–')],
              ],
            ),
          const _Head('Shoot coordination'),
          _Facts([
            ('When', p.shootWhen.ifEmpty('–')),
            ('Location', p.shootLocation.ifEmpty('–')),
            ('Artist & model confirmed', yesNoDash(p.artistModelConfirmed)),
            ('Props', p.props.ifEmpty('–')),
            ('Permissions', p.permissions.ifEmpty('–')),
          ]),
          const _Head('After the shoot'),
          _Facts([
            ('Raw backed up', yesNoDash(p.rawBackedUp)),
            ('Edited cut', p.editedCut.ifEmpty('–')),
            ('Revision rounds', dash(p.revisionRounds)),
            ('Approved by', p.approvedBy.ifEmpty('–')),
            ('Approved on', p.approvedOn.isEmpty ? '–' : EodDateField.pretty(p.approvedOn)),
            (
              'Scheduled',
              [
                p.scheduledPlatform,
                if (p.scheduledOn.isNotEmpty) EodDateField.pretty(p.scheduledOn),
              ].where((x) => x.isNotEmpty).join(' · ').ifEmpty('–'),
            ),
          ]),
        ],
      ),
    );
  }
}

/// One competitor watch, read-only (inside a report, or in the Competitor Tracker's watch history).
class CompetitorWatchView extends StatelessWidget {
  const CompetitorWatchView({super.key, required this.watch, this.showAuthor = false});
  final CompetitorWatch watch;
  final bool showAuthor;

  @override
  Widget build(BuildContext context) {
    final w = watch;
    final er = w.engagementRate ?? w.liveEngagementRate;
    final day = DateTime.tryParse(w.date);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(w.displayName.ifEmpty('–'), style: mktText(14, weight: FontWeight.w800)),
            if (w.category.isNotEmpty) MktChip(w.category, color: Mkt.primary),
            if (w.tier.isNotEmpty) MktChip(tierLabel(w.tier), color: Mkt.blue),
            if (w.competitorId == null && w.competitorName.isNotEmpty) const MktChip('No longer in the Tracker', color: Mkt.grey),
            if (showAuthor)
              Text(
                '${w.authorName} · ${day == null ? w.date : DateFormat('d MMM yyyy').format(day)}',
                style: mktText(12, color: Mkt.inkSoft),
              ),
          ],
        ),
        const _Head('Instagram'),
        _Facts([
          ('Followers', dash(w.followers)),
          ('Posts / week', dash(w.postsPerWeek)),
          ('Avg likes', dash(w.avgLikes)),
          ('Avg comments', dash(w.avgComments)),
          ('Engagement', er == null ? '–' : '$er%'),
        ]),
        _texts('Content', [
          ('Content mix', w.contentMix),
          (
            'Best post',
            [
              w.bestPostLink,
              if (w.bestPostViews != null) '${dash(w.bestPostViews)} views',
              if (w.bestPostLikes != null) '${dash(w.bestPostLikes)} likes',
            ].where((x) => x.isNotEmpty).join(' · '),
          ),
          ('Common thread', w.commonThread),
          ('Hooks & captions', w.hooksCaptions),
          ('Hashtags', w.hashtags),
          ('Trending audio', w.trendingAudio == null ? '' : yesNoDash(w.trendingAudio)),
        ]),
        _texts('Highlights', [
          ('Pricing', w.pricing),
          ('Reviews', w.reviews),
          ('FAQs', w.faqs),
          ('Bookings', w.bookings),
          ('Collaborations', w.collaborations),
        ]),
        _texts('Other platforms', [('YouTube', w.youtube), ('Facebook', w.facebook), ('WhatsApp Business', w.whatsappBusiness)]),
        _texts('Paid ads', [
          ('Format', w.adFormat),
          ('Offer / hook', w.offerHook),
          ('CTA', w.cta),
          (
            'Running since',
            w.runningSince.isEmpty ? '' : '${EodDateField.pretty(w.runningSince)}${w.daysLive == null ? '' : ' (${w.daysLive} days)'}',
          ),
          ('Leads go to', w.leadsGoTo),
        ]),
        _texts('Online presence', [
          (
            'Google rating',
            w.googleRating == null ? '' : '${dash(w.googleRating)}★${w.reviewCount == null ? '' : ' (${dash(w.reviewCount)} reviews)'}',
          ),
          ('Replies to reviews', w.replies == null ? '' : yesNoDash(w.replies)),
          ('Website', w.website),
          ('SEO rank', w.seoRank),
          ('Social proof', w.socialProof),
        ]),
        _texts('Client feedback', [
          ('Weakness', w.weakness),
          ('Complaints', w.complaints),
          ('Praise', w.praise),
          ('Sentiment', w.sentiment),
        ]),
        _texts('Team & operations', [
          ('Team size', w.teamSize == null ? '' : dash(w.teamSize)),
          ('Academy', w.academy == null ? '' : '${yesNoDash(w.academy)}${w.academyFee.isEmpty ? '' : ' · ${w.academyFee}'}'),
          ('Events / day', w.eventsPerDay == null ? '' : dash(w.eventsPerDay)),
          ('Branches', w.branches),
        ]),
        _texts('Takeaways for us', [('Gap', w.gap), ('Idea to adapt', w.ideaToAdapt), ('Pricing move', w.pricingMove)]),
      ],
    );
  }

  /// A section of text answers — left out when every answer is blank.
  Widget _texts(String title, List<(String, String)> items) {
    final filled = items.where((x) => x.$2.trim().isNotEmpty).toList();
    if (filled.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_Head(title), _Facts(filled, wide: true)]);
  }
}

extension on String {
  String ifEmpty(String other) => trim().isEmpty ? other : this;
}

/// A numbered list ("1. …"), or "–" when nothing was written.
class _Lines extends StatelessWidget {
  const _Lines(this.items);
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final filled = items.where((x) => x.trim().isNotEmpty).toList();
    if (filled.isEmpty) return Text('–', style: mktText(13, color: Mkt.inkSoft));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < filled.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text('${i + 1}. ${filled[i]}', style: mktText(13, weight: FontWeight.w600)),
          ),
      ],
    );
  }
}

class _Head extends StatelessWidget {
  const _Head(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 6),
    child: Text(
      text,
      style: mktText(12.5, weight: FontWeight.w800, color: Mkt.primary),
    ),
  );
}

/// label: value pairs that wrap; [wide] for text answers (each on its own line).
class _Facts extends StatelessWidget {
  const _Facts(this.items, {this.wide = false});
  final List<(String, String)> items;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    if (wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (k, v) in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '$k: ',
                      style: mktText(12.5, color: Mkt.inkSoft),
                    ),
                    TextSpan(
                      text: v,
                      style: mktText(13, weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (k, v) in items)
          Container(
            constraints: const BoxConstraints(minWidth: 96, maxWidth: 320),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFFFBF9F6),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Mkt.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(k, style: mktText(11, color: Mkt.inkSoft)),
                const SizedBox(height: 2),
                Text(
                  v,
                  style: mktText(13.5, weight: FontWeight.w700, color: v == '–' ? Mkt.inkSoft : Mkt.ink),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A small table: the first column takes the room left, the others share the rest.
class _Grid extends StatelessWidget {
  const _Grid({required this.header, required this.rows});
  final List<String> header;
  final List<List<String>> rows;

  @override
  Widget build(BuildContext context) {
    TableRow row(List<String> cells, {bool head = false}) => TableRow(
      decoration: head ? const BoxDecoration(color: Mkt.primarySoft) : null,
      children: [
        for (var i = 0; i < cells.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            child: head
                // a heading shrinks to fit its column on a phone rather than break mid-word ("Makeove/rs")
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: i == 0 || header.length < 4 ? Alignment.centerLeft : Alignment.center,
                    child: Text(
                      cells[i],
                      maxLines: 1,
                      style: mktText(11.5, weight: FontWeight.w800, color: Mkt.primary),
                    ),
                  )
                : Text(
                    cells[i],
                    textAlign: i == 0 || header.length < 4 ? TextAlign.left : TextAlign.center,
                    style: mktText(13, weight: i == 0 ? FontWeight.w600 : FontWeight.w700, color: cells[i] == '–' ? Mkt.inkSoft : Mkt.ink),
                  ),
          ),
      ],
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 640),
      child: Table(
        border: TableBorder.all(color: Mkt.border, borderRadius: BorderRadius.circular(8)),
        columnWidths: {0: const FlexColumnWidth(1.6), for (var i = 1; i < header.length; i++) i: const FlexColumnWidth(1)},
        children: [row(header, head: true), for (final r in rows) row(r)],
      ),
    );
  }
}
