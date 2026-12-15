import 'package:flutter/material.dart';

import 'package:nizan_crm/features/marketing/presentation/kit/mkt_kit.dart';
import '../../data/daily_report_models.dart';
import 'daily_eod_fields.dart';

/// The Competitor watch inside the Social Media EOD: which competitor (one from the Competitor Tracker, or a new name that is
/// added to the Tracker on submit), its Category and Type, then the deep-dive sections from the template. Optional.
class CompetitorWatchForm extends StatefulWidget {
  const CompetitorWatchForm({super.key, required this.watch, required this.competitors, required this.onChanged, this.enabled = true});
  final CompetitorWatch watch;
  final List<CompetitorOption> competitors;
  final VoidCallback onChanged;
  final bool enabled;

  @override
  State<CompetitorWatchForm> createState() => _CompetitorWatchFormState();
}

class _CompetitorWatchFormState extends State<CompetitorWatchForm> {
  CompetitorWatch get w => widget.watch;
  int _rev = 0; // a new competitor picked → the category / type chips start again from it

  void _set(VoidCallback f) {
    setState(f);
    widget.onChanged();
  }

  CompetitorOption? _byName(String name) {
    final n = name.trim().toLowerCase();
    if (n.isEmpty) return null;
    for (final c in widget.competitors) {
      if (c.name.toLowerCase() == n) return c;
    }
    return null;
  }

  void _pick(CompetitorOption c) => _set(() {
    w.competitorId = c.id;
    w.competitorName = c.name;
    w.newName = '';
    w.newInstagram = '';
    // the Tracker's own category / type are what the watch starts from
    if (kCompetitorCategories.contains(c.category)) w.category = c.category;
    if (kCompetitorTiers.contains(c.tier)) w.tier = c.tier;
    _rev++;
  });

  void _typed(String name) => _set(() {
    final match = _byName(name);
    if (match != null) {
      w.competitorId = match.id;
      w.competitorName = match.name;
      w.newName = '';
    } else {
      w.competitorId = null;
      w.competitorName = '';
      w.newName = name;
    }
  });

  void _clear() => _set(() {
    w
      ..competitorId = null
      ..competitorName = ''
      ..newName = ''
      ..newInstagram = ''
      ..category = ''
      ..tier = '';
    _rev++;
  });

  @override
  Widget build(BuildContext context) {
    final en = widget.enabled;
    final isNew = w.competitorId == null && w.newName.trim().isNotEmpty;
    final er = w.liveEngagementRate;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EodWide(
          max: 460,
          child: Autocomplete<CompetitorOption>(
            key: ValueKey('watch-pick-$_rev'),
            initialValue: TextEditingValue(text: w.displayName),
            displayStringForOption: (c) => c.name,
            optionsBuilder: (v) {
              final q = v.text.trim().toLowerCase();
              if (q.isEmpty) return widget.competitors.take(30);
              return widget.competitors.where((c) => c.name.toLowerCase().contains(q) || c.instagram.toLowerCase().contains(q)).take(30);
            },
            onSelected: _pick,
            fieldViewBuilder: (context, controller, focus, onSubmit) => TextField(
              key: const ValueKey('watch-competitor'),
              controller: controller,
              focusNode: focus,
              enabled: en,
              style: mktText(13.5, weight: FontWeight.w600),
              decoration: eodDecoration(
                'Competitor name',
                hint: 'Pick from the Competitor Tracker, or type a new one',
                suffixIcon: w.hasCompetitor && en
                    ? IconButton(
                        tooltip: 'No competitor watch today',
                        icon: const Icon(Icons.close, size: 16),
                        onPressed: () {
                          controller.clear();
                          _clear();
                        },
                      )
                    : const Icon(Icons.search, size: 17, color: Mkt.inkSoft),
              ),
              onChanged: _typed,
            ),
            optionsViewBuilder: (context, onSelected, options) => Align(
              alignment: Alignment.topLeft,
              child: Material(
                elevation: 4,
                borderRadius: BorderRadius.circular(10),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 260, maxWidth: 420),
                  child: ListView(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    shrinkWrap: true,
                    children: [
                      for (final c in options)
                        ListTile(
                          dense: true,
                          title: Text(c.name, style: mktText(13, weight: FontWeight.w600)),
                          subtitle: Text(
                            [
                              if (c.category.isNotEmpty) c.category,
                              if (c.tier.isNotEmpty) tierLabel(c.tier),
                              if (c.city.isNotEmpty) c.city,
                              if (c.instagram.isNotEmpty) c.instagram,
                            ].join(' · '),
                            style: mktText(11.5, color: Mkt.inkSoft),
                          ),
                          onTap: () => onSelected(c),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (isNew) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                const Icon(Icons.add_circle_outline, size: 15, color: Mkt.good),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'New — "${w.newName.trim()}" is added to the Competitor Tracker when you submit.',
                    style: mktText(12, color: Mkt.good, weight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          EodRow([
            EodTextField(
              label: 'Instagram handle',
              hint: '@handle',
              width: 220,
              initial: w.newInstagram,
              enabled: en,
              onChanged: (v) => _set(() => w.newInstagram = v),
            ),
          ]),
        ],
        if (w.hasCompetitor) ...[
          EodRow([
            EodChoice(
              key: ValueKey('cat-$_rev'),
              label: 'Category',
              options: kCompetitorCategories,
              value: w.category,
              enabled: en,
              onChanged: (v) => _set(() => w.category = v),
            ),
            EodChoice(
              key: ValueKey('tier-$_rev'),
              label: 'Type',
              options: kCompetitorTiers,
              labels: kTierLabel,
              value: w.tier,
              enabled: en,
              onChanged: (v) => _set(() => w.tier = v),
            ),
          ]),
          if (w.competitorId != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                'A category or type already set in the Competitor Tracker is not changed from here.',
                style: mktText(11.5, color: Mkt.inkSoft),
              ),
            ),
          EodFold(
            title: 'Instagram numbers',
            summary: [if (w.followers != null) '${dash(w.followers)} followers', if (er != null) '$er% engagement'].join(' · '),
            initiallyOpen: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EodRow([
                  EodNumField(
                    label: 'Followers',
                    initial: w.followers,
                    enabled: en,
                    onChanged: (v) => _set(() => w.followers = v?.toInt()),
                  ),
                  EodNumField(
                    label: 'Posts / week',
                    decimals: true,
                    initial: w.postsPerWeek,
                    enabled: en,
                    onChanged: (v) => _set(() => w.postsPerWeek = v?.toDouble()),
                  ),
                  EodNumField(
                    label: 'Avg likes',
                    decimals: true,
                    initial: w.avgLikes,
                    enabled: en,
                    onChanged: (v) => _set(() => w.avgLikes = v?.toDouble()),
                  ),
                  EodNumField(
                    label: 'Avg comments',
                    decimals: true,
                    initial: w.avgComments,
                    enabled: en,
                    onChanged: (v) => _set(() => w.avgComments = v?.toDouble()),
                  ),
                ]),
                Text(
                  er == null
                      ? 'Engagement rate: – (needs followers and likes or comments)'
                      : 'Engagement rate: $er%  ·  (likes + comments) ÷ followers',
                  style: mktText(12, weight: FontWeight.w700, color: er == null ? Mkt.inkSoft : Mkt.primary),
                ),
              ],
            ),
          ),
          EodFold(
            title: 'Content',
            summary: w.contentMix,
            child: Column(
              children: [
                EodWide(
                  child: EodTextField(
                    label: 'Content mix',
                    hint: 'e.g. 60% reels, 30% carousels, 10% stories',
                    initial: w.contentMix,
                    enabled: en,
                    onChanged: (v) => _set(() => w.contentMix = v),
                  ),
                ),
                EodRow([
                  EodTextField(
                    label: 'Best post link',
                    width: 300,
                    initial: w.bestPostLink,
                    enabled: en,
                    onChanged: (v) => _set(() => w.bestPostLink = v),
                  ),
                  EodNumField(
                    label: 'Views',
                    width: 120,
                    initial: w.bestPostViews,
                    enabled: en,
                    onChanged: (v) => _set(() => w.bestPostViews = v?.toInt()),
                  ),
                  EodNumField(
                    label: 'Likes',
                    width: 120,
                    initial: w.bestPostLikes,
                    enabled: en,
                    onChanged: (v) => _set(() => w.bestPostLikes = v?.toInt()),
                  ),
                ]),
                EodWide(
                  child: EodTextField(
                    label: 'What their best posts have in common',
                    lines: 2,
                    initial: w.commonThread,
                    enabled: en,
                    onChanged: (v) => _set(() => w.commonThread = v),
                  ),
                ),
                EodWide(
                  child: EodTextField(
                    label: 'Hooks and captions',
                    lines: 2,
                    initial: w.hooksCaptions,
                    enabled: en,
                    onChanged: (v) => _set(() => w.hooksCaptions = v),
                  ),
                ),
                EodRow([
                  EodTextField(
                    label: 'Hashtags',
                    width: 300,
                    initial: w.hashtags,
                    enabled: en,
                    onChanged: (v) => _set(() => w.hashtags = v),
                  ),
                  EodYesNo(
                    label: 'Trending audio?',
                    value: w.trendingAudio,
                    enabled: en,
                    onChanged: (v) => _set(() => w.trendingAudio = v),
                  ),
                ]),
              ],
            ),
          ),
          EodFold(
            title: 'Highlights and collaborations',
            child: Column(
              children: [
                EodRow([
                  EodTextField(label: 'Pricing', width: 300, initial: w.pricing, enabled: en, onChanged: (v) => _set(() => w.pricing = v)),
                  EodTextField(label: 'Reviews', width: 300, initial: w.reviews, enabled: en, onChanged: (v) => _set(() => w.reviews = v)),
                  EodTextField(label: 'FAQs', width: 300, initial: w.faqs, enabled: en, onChanged: (v) => _set(() => w.faqs = v)),
                  EodTextField(
                    label: 'Bookings',
                    width: 300,
                    initial: w.bookings,
                    enabled: en,
                    onChanged: (v) => _set(() => w.bookings = v),
                  ),
                ]),
                EodWide(
                  child: EodTextField(
                    label: 'Collaborations (influencers, brands, venues)',
                    lines: 2,
                    initial: w.collaborations,
                    enabled: en,
                    onChanged: (v) => _set(() => w.collaborations = v),
                  ),
                ),
              ],
            ),
          ),
          EodFold(
            title: 'Other platforms',
            child: EodRow([
              EodTextField(label: 'YouTube', width: 300, initial: w.youtube, enabled: en, onChanged: (v) => _set(() => w.youtube = v)),
              EodTextField(label: 'Facebook', width: 300, initial: w.facebook, enabled: en, onChanged: (v) => _set(() => w.facebook = v)),
              EodTextField(
                label: 'WhatsApp Business',
                width: 300,
                initial: w.whatsappBusiness,
                enabled: en,
                onChanged: (v) => _set(() => w.whatsappBusiness = v),
              ),
            ]),
          ),
          EodFold(
            title: 'Paid ads',
            summary: w.adFormat,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EodRow([
                  EodTextField(
                    label: 'Ad format',
                    width: 220,
                    initial: w.adFormat,
                    enabled: en,
                    onChanged: (v) => _set(() => w.adFormat = v),
                  ),
                  EodTextField(
                    label: 'Offer / hook',
                    width: 300,
                    initial: w.offerHook,
                    enabled: en,
                    onChanged: (v) => _set(() => w.offerHook = v),
                  ),
                  EodTextField(label: 'Call to action', width: 220, initial: w.cta, enabled: en, onChanged: (v) => _set(() => w.cta = v)),
                  EodDateField(
                    label: 'Running since',
                    value: w.runningSince,
                    enabled: en,
                    onChanged: (v) => _set(() => w.runningSince = v),
                  ),
                  EodTextField(
                    label: 'Leads go to',
                    hint: 'WhatsApp, form, DM…',
                    width: 220,
                    initial: w.leadsGoTo,
                    enabled: en,
                    onChanged: (v) => _set(() => w.leadsGoTo = v),
                  ),
                ]),
              ],
            ),
          ),
          EodFold(
            title: 'Online presence',
            summary: w.googleRating == null ? null : '${dash(w.googleRating)}★ Google',
            child: EodRow([
              EodNumField(
                label: 'Google rating',
                decimals: true,
                width: 130,
                initial: w.googleRating,
                enabled: en,
                onChanged: (v) => _set(() => w.googleRating = v?.toDouble()),
              ),
              EodNumField(
                label: 'Review count',
                width: 130,
                initial: w.reviewCount,
                enabled: en,
                onChanged: (v) => _set(() => w.reviewCount = v?.toInt()),
              ),
              EodYesNo(label: 'Replies to reviews?', value: w.replies, enabled: en, onChanged: (v) => _set(() => w.replies = v)),
              EodTextField(label: 'Website', width: 260, initial: w.website, enabled: en, onChanged: (v) => _set(() => w.website = v)),
              EodTextField(
                label: 'SEO rank',
                hint: 'e.g. #3 for "bridal makeup Kochi"',
                width: 260,
                initial: w.seoRank,
                enabled: en,
                onChanged: (v) => _set(() => w.seoRank = v),
              ),
              EodTextField(
                label: 'Social proof',
                width: 260,
                initial: w.socialProof,
                enabled: en,
                onChanged: (v) => _set(() => w.socialProof = v),
              ),
            ]),
          ),
          EodFold(
            title: 'Client feedback',
            summary: w.sentiment,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EodWide(
                  child: EodTextField(
                    label: 'Their weakness',
                    lines: 2,
                    initial: w.weakness,
                    enabled: en,
                    onChanged: (v) => _set(() => w.weakness = v),
                  ),
                ),
                EodWide(
                  child: EodTextField(
                    label: 'Complaints',
                    lines: 2,
                    initial: w.complaints,
                    enabled: en,
                    onChanged: (v) => _set(() => w.complaints = v),
                  ),
                ),
                EodWide(
                  child: EodTextField(
                    label: 'Praise',
                    lines: 2,
                    initial: w.praise,
                    enabled: en,
                    onChanged: (v) => _set(() => w.praise = v),
                  ),
                ),
                EodChoice(
                  label: 'Overall sentiment',
                  options: kSentiments,
                  labels: const {'positive': 'Positive', 'mixed': 'Mixed', 'negative': 'Negative'},
                  value: w.sentiment,
                  enabled: en,
                  onChanged: (v) => _set(() => w.sentiment = v),
                ),
              ],
            ),
          ),
          EodFold(
            title: 'Team and operations',
            child: EodRow([
              EodNumField(
                label: 'Team size',
                width: 120,
                initial: w.teamSize,
                enabled: en,
                onChanged: (v) => _set(() => w.teamSize = v?.toInt()),
              ),
              EodYesNo(label: 'Runs an academy?', value: w.academy, enabled: en, onChanged: (v) => _set(() => w.academy = v)),
              EodTextField(
                label: 'Academy fee',
                width: 160,
                initial: w.academyFee,
                enabled: en,
                onChanged: (v) => _set(() => w.academyFee = v),
              ),
              EodNumField(
                label: 'Events / day',
                decimals: true,
                width: 120,
                initial: w.eventsPerDay,
                enabled: en,
                onChanged: (v) => _set(() => w.eventsPerDay = v?.toDouble()),
              ),
              EodTextField(label: 'Branches', width: 240, initial: w.branches, enabled: en, onChanged: (v) => _set(() => w.branches = v)),
            ]),
          ),
          EodFold(
            title: 'Takeaways for us',
            initiallyOpen: true,
            child: Column(
              children: [
                EodWide(
                  child: EodTextField(
                    label: 'A gap we can use',
                    lines: 2,
                    initial: w.gap,
                    enabled: en,
                    onChanged: (v) => _set(() => w.gap = v),
                  ),
                ),
                EodWide(
                  child: EodTextField(
                    label: 'An idea to adapt',
                    lines: 2,
                    initial: w.ideaToAdapt,
                    enabled: en,
                    onChanged: (v) => _set(() => w.ideaToAdapt = v),
                  ),
                ),
                EodWide(
                  child: EodTextField(
                    label: 'Pricing move',
                    lines: 2,
                    initial: w.pricingMove,
                    enabled: en,
                    onChanged: (v) => _set(() => w.pricingMove = v),
                  ),
                ),
              ],
            ),
          ),
        ] else
          Text('Optional — pick a competitor you looked at today to note what they are doing.', style: mktText(12, color: Mkt.inkSoft)),
      ],
    );
  }
}
