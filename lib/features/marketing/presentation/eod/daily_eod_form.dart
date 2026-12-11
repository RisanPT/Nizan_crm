import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/marketing/presentation/kit/mkt_kit.dart';
import '../../data/daily_report_models.dart';
import '../../services/marketing_eod_service.dart';
import 'competitor_watch_form.dart';
import 'daily_eod_fields.dart';

/// Asks why a manager is filing / deleting for someone else or for an older day. Null = cancelled.
Future<String?> askEodReason(BuildContext context, {required String title, String hint = 'Why? (kept in the audit log)'}) async {
  final c = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        maxLines: 2,
        decoration: InputDecoration(hintText: hint, border: const OutlineInputBorder()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Continue')),
      ],
    ),
  );
  final text = c.text.trim();
  c.dispose();
  if (ok != true || text.isEmpty) return null;
  return text;
}

/// After a save / submit / delete: everything that reads the day's numbers loads again.
void refreshAfterDailyReport(WidgetRef ref, DailyReportQuery query) {
  ref.invalidate(dailyReportProvider(query));
  ref.invalidate(dailyReportsTeamProvider(query.date));
  ref.invalidate(marketingIndividualDashboardProvider);
  ref.invalidate(marketingMissedEodsProvider);
  ref.invalidate(marketingTeamSummaryProvider);
  ref.invalidate(competitorWatchesProvider);
}

/// The Daily EOD form: the header, the Social Media page and its Competitor watch and / or the Production page (by the member's
/// pages), then the wrap-up. Parts the server could work out for the day are filled in and marked "from …"; all stay editable.
class DailyEodForm extends ConsumerStatefulWidget {
  const DailyEodForm({super.key, required this.payload, required this.query, this.onCancel});
  final DailyReportPayload payload;
  final DailyReportQuery query;

  /// Editing a submitted report: back to the read view without saving.
  final VoidCallback? onCancel;

  @override
  ConsumerState<DailyEodForm> createState() => _DailyEodFormState();
}

class _DailyEodFormState extends ConsumerState<DailyEodForm> {
  late DailyReport r = widget.payload.draft();
  int _rev = 0; // bumped when the form fills itself again → the fields start from the new values
  bool _busy = false;

  DailyReportPayload get p => widget.payload;

  void _set(VoidCallback f) => setState(f);

  Future<void> _refill() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Fill from today\'s data?'),
        content: const Text(
          'Posts, leads, ads and the production pipeline are filled in again from the day\'s data. What you typed in those parts is replaced; your notes, priorities and blockers stay.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Fill in')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() {
      r.applyPrefill(p.prefillValues, p.prefillSources);
      _rev++;
    });
  }

  String? _checkSubmit() {
    if (r.inTime.isEmpty || r.outTime.isEmpty) return 'Add your In and Out times before you submit.';
    if (r.hours == null) return 'The Out time has to be after the In time.';
    return null;
  }

  Future<void> _save(String action) async {
    if (action == 'submit') {
      final problem = _checkSubmit();
      if (problem != null) {
        showErrorSnackBar(context, problem);
        return;
      }
    }
    String? reason;
    if (p.reasonRequired) {
      reason = await askEodReason(context, title: p.self ? 'Changing an older day' : 'Filing for ${p.member.shortName}');
      if (reason == null || !mounted) return;
    }
    setState(() => _busy = true);
    try {
      final res = await ref
          .read(marketingEodServiceProvider)
          .saveDailyReport(r.toJson(action: action, memberId: p.self ? null : p.member.id, overrideReason: reason));
      if (!mounted) return;
      final submitted = res.report['status'] == 'submitted';
      showSuccessSnackBar(
        context,
        action == 'submit' || submitted
            ? 'Daily EOD submitted${res.warnings.isEmpty ? '' : ' — ${res.warnings.length} note${res.warnings.length == 1 ? '' : 's'} below'}'
            : 'Draft saved — it counts once you submit.',
      );
      refreshAfterDailyReport(ref, widget.query);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this report?'),
        content: Text(
          r.isSubmitted
              ? 'The report and its competitor watch are removed, and its numbers come off ${p.self ? 'your' : '${p.member.shortName}\'s'} EOD for the day. Logged activities stay.'
              : 'The saved draft is removed.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Mkt.bad),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    String? reason;
    if (p.reasonRequired) {
      reason = await askEodReason(context, title: 'Deleting ${p.self ? 'an older report' : '${p.member.shortName}\'s report'}');
      if (reason == null || !mounted) return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(marketingEodServiceProvider).deleteDailyReport(date: r.date, memberId: p.self ? null : p.member.id, reason: reason);
      if (!mounted) return;
      showSuccessSnackBar(context, 'Report deleted');
      refreshAfterDailyReport(ref, widget.query);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: ValueKey('daily-form-$_rev'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _statusStrip(),
          _headerCard(),
          if (r.hasSocial) ...[_socialCard(), _watchCard()],
          if (r.hasProduction) _productionCard(),
          _wrapUpCard(),
          _footer(),
        ],
      ),
    );
  }

  // ── the parts ─────────────────────────────────────────────────────────────

  Widget _statusStrip() {
    final chips = <Widget>[
      if (r.status == 'new') const MktChip('Not saved yet', color: Mkt.grey, icon: Icons.edit_note),
      if (r.status == 'draft') const MktChip('Draft — not counted yet', color: Mkt.warn, icon: Icons.save_outlined),
      if (r.isSubmitted) const MktChip('Submitted — editing', color: Mkt.good, icon: Icons.check_circle_outline),
      if (!p.self) MktChip('Filing for ${p.member.name}', color: Mkt.blue, icon: Icons.person_outline),
    ];
    final notes = [...p.notices, ...r.warnings];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(spacing: 8, runSpacing: 6, children: chips),
          for (final n in notes)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, size: 15, color: Mkt.warn),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(n, style: mktText(12.5, color: Mkt.inkSoft)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _headerCard() {
    final hours = r.hours;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: MktCard(
        title: '${r.pages.map((x) => kReportPageLabel[x]).join(' + ')} Daily EOD',
        subtitle: '${p.member.name}${p.roleName.isEmpty ? '' : ' · ${p.roleName}'}',
        icon: Icons.assignment_outlined,
        trailing: MktPill(label: 'Fill from data', icon: Icons.auto_awesome, trailing: false, onTap: _busy ? null : _refill),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            EodSubhead('Your day', source: r.sources['header.inTime']),
            EodRow([
              EodTimeField(label: 'In time', value: r.inTime, onChanged: (v) => _set(() => r.inTime = v)),
              EodTimeField(label: 'Out time', value: r.outTime, onChanged: (v) => _set(() => r.outTime = v)),
              EodTextField(label: 'Reporting manager', width: 220, initial: r.managerName, onChanged: (v) => r.managerName = v),
            ]),
            Text(
              hours == null
                  ? 'Hours: – (add In and Out)'
                  : 'Hours: ${dash(hours)} h  ·  if you also log activities for the day, their logged time counts instead',
              style: mktText(12, weight: FontWeight.w700, color: hours == null ? Mkt.inkSoft : Mkt.primary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _socialCard() {
    final s = r.social!;
    final handled = p.brands.isEmpty ? kBrands : p.brands;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: MktCard(
        title: 'Social Media',
        icon: Icons.photo_camera_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            EodSubhead('Posted today', source: r.sources['social.pages']),
            _postedGrid(s),
            if (handled.length < kBrands.length)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Only ${handled.map((b) => kBrandLabel[b]).join(', ')} counts toward ${p.self ? 'your' : 'their'} numbers.',
                  style: mktText(11.5, color: Mkt.inkSoft),
                ),
              ),
            const SizedBox(height: 10),
            EodSubhead('Other platforms', source: r.sources['social.otherPlatforms']),
            EodRow([
              for (final k in kOtherPlatforms)
                EodNumField(
                  label: kOtherPlatformLabel[k]!,
                  width: 120,
                  initial: s.otherPlatforms[k],
                  onChanged: (v) => _set(() => s.otherPlatforms[k] = v?.toInt()),
                ),
            ]),
            EodSubhead('Leads today', source: r.sources['social.leads']),
            EodRow([
              EodNumField(
                label: 'IG — Team N Makeovers',
                width: 170,
                initial: s.igMain,
                onChanged: (v) => _set(() => s.igMain = v?.toInt()),
              ),
              EodNumField(
                label: 'IG — Team N Kerala',
                width: 170,
                initial: s.igKerala,
                onChanged: (v) => _set(() => s.igKerala = v?.toInt()),
              ),
              EodNumField(label: 'WhatsApp', width: 130, initial: s.whatsapp, onChanged: (v) => _set(() => s.whatsapp = v?.toInt())),
            ]),
            Text(
              'Total leads: ${(s.igMain ?? 0) + (s.igKerala ?? 0) + (s.whatsapp ?? 0)}  ·  company numbers — they are not added to anyone\'s own targets',
              style: mktText(11.5, color: Mkt.inkSoft),
            ),
            const SizedBox(height: 12),
            EodSubhead(
              'Meta ads today',
              source: r.sources['social.ads'],
              trailing: s.adsFilled ? null : const MktChip('NOT REPORTED', color: Mkt.grey),
            ),
            EodRow([
              EodNumField(
                label: 'Spend',
                prefix: '₹ ',
                decimals: true,
                width: 140,
                initial: s.spend,
                onChanged: (v) => _set(() => s.spend = v?.toDouble()),
              ),
              EodNumField(label: 'Reach', width: 130, initial: s.reach, onChanged: (v) => _set(() => s.reach = v?.toInt())),
              EodNumField(label: 'Clicks', width: 120, initial: s.clicks, onChanged: (v) => _set(() => s.clicks = v?.toInt())),
              EodNumField(label: 'Leads', width: 120, initial: s.adLeads, onChanged: (v) => _set(() => s.adLeads = v?.toInt())),
            ]),
            EodWide(
              max: 520,
              child: EodTextField(
                label: 'Best ad today',
                hint: 'Which ad and why',
                initial: s.bestAd,
                onChanged: (v) => _set(() => s.bestAd = v),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Posts · Reels · Trial reels · Stories · Drafts · Collab — one column per page, and the total.
  Widget _postedGrid(SocialPart s) {
    final rows = <(String, int? Function(PageCounts), void Function(PageCounts, int?))>[
      ('Posts', (x) => x.posts, (x, v) => x.posts = v),
      ('Reels', (x) => x.reels, (x, v) => x.reels = v),
      ('Trial reels', (x) => x.trialReels, (x, v) => x.trialReels = v),
      ('Stories', (x) => x.stories, (x, v) => x.stories = v),
      ('Drafts ready', (x) => x.drafts, (x, v) => x.drafts = v),
      ('Collab', (x) => x.collab, (x, v) => x.collab = v),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final narrow = c.maxWidth < 460;
        final numW = narrow ? 74.0 : 110.0;
        Widget head(String t) => SizedBox(
          width: numW,
          child: Text(
            t,
            textAlign: TextAlign.center,
            style: mktText(11, weight: FontWeight.w700, color: Mkt.inkSoft),
            maxLines: 2,
          ),
        );
        return ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            children: [
              Row(
                children: [
                  const Expanded(child: SizedBox()),
                  head(narrow ? 'Makeovers' : 'Team N Makeovers'),
                  const SizedBox(width: 6),
                  head(narrow ? 'Kerala' : 'Team N Kerala'),
                  SizedBox(
                    width: 44,
                    child: Text(
                      'Total',
                      textAlign: TextAlign.center,
                      style: mktText(11, weight: FontWeight.w700, color: Mkt.inkSoft),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              for (final (label, get, put) in rows)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(label, style: mktText(13, weight: FontWeight.w600)),
                      ),
                      for (final b in kBrands) ...[
                        SizedBox(
                          width: numW,
                          child: EodGridNum(
                            semantic: '$label — ${kBrandLabel[b]}',
                            initial: get(s.pages[b]!),
                            onChanged: (v) => _set(() => put(s.pages[b]!, v)),
                          ),
                        ),
                        if (b != kBrands.last) const SizedBox(width: 6),
                      ],
                      SizedBox(
                        width: 44,
                        child: Text(
                          '${s.total(get)}',
                          textAlign: TextAlign.center,
                          style: mktText(13.5, weight: FontWeight.w800, color: Mkt.primary),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _watchCard() {
    final w = r.watch;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: MktCard(
        title: 'Competitor watch',
        subtitle: 'Saved on the competitor in the Competitor Tracker',
        icon: Icons.travel_explore_outlined,
        child: CompetitorWatchForm(watch: w, competitors: p.competitors, onChanged: () => setState(() {})),
      ),
    );
  }

  Widget _productionCard() {
    final pr = r.production!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: MktCard(
        title: 'Production',
        icon: Icons.movie_creation_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const EodSubhead('Ideation'),
            EodWide(
              child: EodTextField(
                label: 'Ideas collected from',
                hint: 'Trends, competitor reels, client requests…',
                initial: pr.collectedFrom,
                onChanged: (v) => pr.collectedFrom = v,
              ),
            ),
            for (var i = 0; i < pr.ideas.length; i++)
              EodRow([
                EodTextField(label: 'Idea ${i + 1}', width: 260, initial: pr.ideas[i].title, onChanged: (v) => pr.ideas[i].title = v),
                EodTextField(
                  label: 'Format',
                  hint: 'Reel, carousel…',
                  width: 150,
                  initial: pr.ideas[i].format,
                  onChanged: (v) => pr.ideas[i].format = v,
                ),
                EodTextField(
                  label: 'Goal',
                  hint: 'Leads, reach, trust…',
                  width: 170,
                  initial: pr.ideas[i].goal,
                  onChanged: (v) => pr.ideas[i].goal = v,
                ),
              ]),
            EodWide(
              child: EodTextField(label: 'Best hook of the day', initial: pr.bestHook, onChanged: (v) => pr.bestHook = v),
            ),
            EodSubhead('Pipeline today', source: r.sources['production.pipeline']),
            EodRow([
              EodNumField(label: 'Plans made', width: 120, initial: pr.plans, onChanged: (v) => _set(() => pr.plans = v?.toInt())),
              EodNumField(
                label: 'Storyboards',
                width: 120,
                initial: pr.storyboards,
                onChanged: (v) => _set(() => pr.storyboards = v?.toInt()),
              ),
              EodNumField(label: 'Shot', width: 120, initial: pr.shot, onChanged: (v) => _set(() => pr.shot = v?.toInt())),
              EodNumField(label: 'Uploaded', width: 120, initial: pr.uploaded, onChanged: (v) => _set(() => pr.uploaded = v?.toInt())),
              EodNumField(
                label: 'Assigned to editors',
                width: 160,
                initial: pr.assigned,
                onChanged: (v) => _set(() => pr.assigned = v?.toInt()),
              ),
            ]),
            EodRow([
              EodTextField(label: 'Stuck / waiting on', width: 300, initial: pr.stuck, onChanged: (v) => pr.stuck = v),
              EodNumField(
                label: 'Turnaround',
                suffix: 'h',
                decimals: true,
                width: 120,
                initial: pr.turnaroundHours,
                onChanged: (v) => pr.turnaroundHours = v?.toDouble(),
              ),
              EodTextField(label: 'Next owner', width: 180, initial: pr.nextOwner, onChanged: (v) => pr.nextOwner = v),
            ]),
            EodRow([
              EodTextField(label: 'Dropbox folder', width: 220, initial: pr.folderName, onChanged: (v) => pr.folderName = v),
              EodTextField(label: 'Folder link', width: 300, initial: pr.folderLink, onChanged: (v) => pr.folderLink = v),
            ]),
            EodSubhead(
              'Editor assignment log',
              source: r.sources['production.editorLog'],
              trailing: pr.editorLog.length >= 20
                  ? null
                  : TextButton.icon(
                      onPressed: () => _set(() => pr.editorLog.add(EditorRow(status: 'Assigned'))),
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Add video'),
                    ),
            ),
            if (pr.editorLog.isEmpty) Text('No videos with the editors today.', style: mktText(12, color: Mkt.inkSoft)),
            for (final row in pr.editorLog) _editorRow(pr, row),
            const SizedBox(height: 6),
            EodSubhead('Shoot coordination', source: r.sources['production.shoot']),
            EodRow([
              EodTextField(label: 'Next shoot — when', width: 260, initial: pr.shootWhen, onChanged: (v) => pr.shootWhen = v),
              EodTextField(label: 'Location', width: 220, initial: pr.shootLocation, onChanged: (v) => pr.shootLocation = v),
              EodYesNo(
                label: 'Artist & model confirmed?',
                value: pr.artistModelConfirmed,
                onChanged: (v) => _set(() => pr.artistModelConfirmed = v),
              ),
              EodTextField(label: 'Props', hint: 'ready / pending / list', width: 200, initial: pr.props, onChanged: (v) => pr.props = v),
              EodTextField(label: 'Permissions', width: 200, initial: pr.permissions, onChanged: (v) => pr.permissions = v),
            ]),
            EodSubhead('After the shoot', source: r.sources['production.afterShoot']),
            EodRow([
              EodYesNo(label: 'Raw footage backed up?', value: pr.rawBackedUp, onChanged: (v) => _set(() => pr.rawBackedUp = v)),
              EodTextField(
                label: 'Edited cut',
                hint: 'link or status',
                width: 240,
                initial: pr.editedCut,
                onChanged: (v) => pr.editedCut = v,
              ),
              EodNumField(
                label: 'Revision rounds',
                width: 130,
                initial: pr.revisionRounds,
                onChanged: (v) => pr.revisionRounds = v?.toInt(),
              ),
              EodTextField(label: 'Approved by', width: 180, initial: pr.approvedBy, onChanged: (v) => pr.approvedBy = v),
              EodDateField(label: 'Approved on', value: pr.approvedOn, onChanged: (v) => _set(() => pr.approvedOn = v)),
              EodTextField(
                label: 'Scheduled on (platform)',
                width: 200,
                initial: pr.scheduledPlatform,
                onChanged: (v) => pr.scheduledPlatform = v,
              ),
              EodDateField(label: 'Scheduled for', value: pr.scheduledOn, onChanged: (v) => _set(() => pr.scheduledOn = v)),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _editorRow(ProductionPart pr, EditorRow row) {
    return Container(
      key: ObjectKey(row),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 10, 4, 0),
      decoration: BoxDecoration(
        color: const Color(0xFFFBF9F6),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Mkt.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: EodRow([
              EodTextField(label: 'Video', width: 240, initial: row.video, onChanged: (v) => row.video = v),
              EodTextField(label: 'Editor', width: 160, initial: row.editor, onChanged: (v) => row.editor = v),
              EodDateField(label: 'Due', width: 160, value: row.due, onChanged: (v) => _set(() => row.due = v)),
              SizedBox(
                width: 170,
                child: DropdownButtonFormField<String>(
                  initialValue: row.status.isEmpty ? null : row.status,
                  isExpanded: true,
                  decoration: eodDecoration('Status'),
                  items: [
                    for (final st in kEditorStatuses)
                      DropdownMenuItem(
                        value: st,
                        child: Text(st, style: mktText(13)),
                      ),
                  ],
                  onChanged: (v) => _set(() => row.status = v ?? ''),
                ),
              ),
              EodTextField(label: 'Storyboard link', width: 240, initial: row.storyboardLink, onChanged: (v) => row.storyboardLink = v),
              EodTextField(label: 'Dropbox link', width: 240, initial: row.dropboxLink, onChanged: (v) => row.dropboxLink = v),
            ]),
          ),
          IconButton(
            tooltip: 'Remove this video',
            icon: const Icon(Icons.delete_outline, size: 19, color: Mkt.inkSoft),
            onPressed: () => _set(() => pr.editorLog.remove(row)),
          ),
        ],
      ),
    );
  }

  Widget _wrapUpCard() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: MktCard(
        title: 'Wrap-up',
        icon: Icons.checklist_rtl_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const EodSubhead('Also done today'),
            for (var i = 0; i < r.alsoDone.length; i++)
              EodWide(
                child: EodTextField(label: '${i + 1}.', initial: r.alsoDone[i], onChanged: (v) => r.alsoDone[i] = v),
              ),
            const EodSubhead('Priorities for tomorrow'),
            for (var i = 0; i < r.priorities.length; i++)
              EodWide(
                child: EodTextField(label: '${i + 1}.', initial: r.priorities[i], onChanged: (v) => r.priorities[i] = v),
              ),
            const EodSubhead('Blockers'),
            EodWide(
              child: EodTextField(
                label: 'Anything stopping you?',
                hint: 'None',
                lines: 3,
                initial: r.blockers,
                onChanged: (v) => r.blockers = v,
              ),
            ),
            Text('A blocker is sent to the Marketing Manager when you submit.', style: mktText(11.5, color: Mkt.inkSoft)),
          ],
        ),
      ),
    );
  }

  Widget _footer() {
    final credit = creditPreview(r, p.creditMetrics, p.brands);
    final hours = r.hours;
    final counts = credit.isEmpty ? 'No activity numbers' : credit.map((c) => '${c.name} ${c.value}').join(' · ');
    return MktCard(
      title: r.isSubmitted ? 'Save the changes' : 'Submit',
      icon: Icons.send_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'Counts toward ${p.self ? 'your' : '${p.member.shortName}\'s'} EOD: ',
                  style: mktText(12.5, color: Mkt.inkSoft),
                ),
                TextSpan(
                  text: counts,
                  style: mktText(12.5, weight: FontWeight.w700),
                ),
                TextSpan(
                  text: hours == null ? '' : '  ·  a reported day (${dash(hours)} h)',
                  style: mktText(12.5, color: Mkt.inkSoft),
                ),
              ],
            ),
          ),
          if (r.hasSocial && !r.watch.hasCompetitor)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'No competitor watch yet — it is optional, but the manager sees it is missing.',
                style: mktText(12, color: Mkt.warn, weight: FontWeight.w600),
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!r.isSubmitted)
                OutlinedButton.icon(
                  key: const ValueKey('daily-save'),
                  onPressed: _busy ? null : () => _save('save'),
                  icon: const Icon(Icons.save_outlined, size: 18),
                  label: const Text('Save draft'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Mkt.primary,
                    side: const BorderSide(color: Mkt.primary),
                  ),
                ),
              MktPrimaryButton(
                key: const ValueKey('daily-submit'),
                label: r.isSubmitted ? 'Save changes' : 'Submit EOD',
                icon: Icons.send_rounded,
                onPressed: _busy ? null : () => _save('submit'),
              ),
              if (widget.onCancel != null) TextButton(onPressed: _busy ? null : widget.onCancel, child: const Text('Cancel')),
              if (r.status != 'new')
                TextButton.icon(
                  onPressed: _busy ? null : _delete,
                  icon: const Icon(Icons.delete_outline, size: 18, color: Mkt.bad),
                  label: Text(
                    'Delete',
                    style: mktText(13, weight: FontWeight.w600, color: Mkt.bad),
                  ),
                ),
              if (_busy) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
            ],
          ),
        ],
      ),
    );
  }
}
