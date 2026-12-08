import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/hr/artist_training/data/artist_training_models.dart';
import 'package:nizan_crm/features/hr/artist_training/presentation/artist_training_widgets.dart'
    show atDayText, atDateText;
import 'package:nizan_crm/features/hr/my_training/data/my_training_models.dart';
import 'package:nizan_crm/features/hr/my_training/service/my_training_service.dart';
import 'package:nizan_crm/features/hr/shared/hr_ui.dart';
import 'package:nizan_crm/features/portfolio/presentation/artist_gallery_screen.dart'
    show playGalleryVideos, showGalleryWork;
import 'package:nizan_crm/features/portfolio/presentation/feed_tile.dart';
import 'package:nizan_crm/features/portfolio/presentation/reel_style.dart';

// My Training (2026-12-08): the signed-in employee's own trainings — an artist's above all. Opened from the training notification, the
// artist's MY HR menu, her Home's quick actions and HR Home. Only ever their own (the server decides — backend services/myTraining.js).

DateTime? _utcDay(String day) {
  final d = DateTime.tryParse(day);
  return d == null ? null : DateTime.utc(d.year, d.month, d.day);
}

/// [day] against [today]: 'Today', 'Tomorrow', 'In 5 days', 'Was yesterday', 'Was 3 days ago' ('' without both).
String mtRelative(String day, String today) {
  final d = _utcDay(day), t = _utcDay(today);
  if (d == null || t == null) return '';
  final n = d.difference(t).inDays;
  return switch (n) {
    0 => 'Today',
    1 => 'Tomorrow',
    -1 => 'Was yesterday',
    _ when n > 1 => 'In $n days',
    _ => 'Was ${-n} days ago',
  };
}

/// '2026-12-20' → 'Sun, 20 Dec 2026'.
String mtDayText(String day) {
  final d = DateTime.tryParse(day);
  return d == null ? '' : DateFormat('EEE, d MMM y').format(d);
}

Color _statusColor(CrmTheme crm, String status) => switch (status) {
  'approved' => crm.success,
  'submitted' => const Color(0xFF1D4ED8),
  'in_training' => crm.primary,
  _ => crm.warning,
};

class MyTrainingScreen extends ConsumerWidget {
  const MyTrainingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final async = ref.watch(myTrainingProvider);
    final phone = MediaQuery.sizeOf(context).width < 700;
    Future<void> reload() async => ref.invalidate(myTrainingProvider);
    return Container(
      key: const Key('my_training_screen'),
      color: crm.background,
      child: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorView(error: e, onRetry: reload),
        data: (r) => RefreshIndicator(
          onRefresh: reload,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              phone ? 12 : 24,
              phone ? 14 : 24,
              phone ? 12 : 24,
              32,
            ),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 920),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _header(crm, onRefresh: reload),
                      const SizedBox(height: 16),
                      if (!r.linked)
                        _message(
                          crm,
                          key: const Key('mt_not_linked'),
                          icon: Icons.link_off_rounded,
                          title:
                              'Your login is not linked to an employee record',
                          text:
                              'Please contact HR — trainings are set for employees.',
                        )
                      else if (r.isEmpty)
                        _message(
                          crm,
                          key: const Key('mt_empty'),
                          icon: Icons.school_outlined,
                          title: 'No training set for you yet',
                          text:
                              'Trainings assigned to you show here. When HR assigns one, you also get a notification.',
                        )
                      else ...[
                        _kpis(r, phone),
                        const SizedBox(height: 20),
                        if (r.open.isNotEmpty) ...[
                          HrSectionLabel('To do (${r.open.length})'),
                          for (final (i, t) in r.open.indexed)
                            MtTrainingCard(
                              training: t,
                              today: r.today,
                              highlight: i == 0 && t.when != 'past',
                            ),
                        ],
                        if (r.giving.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          HrSectionLabel(
                            'Trainings you give (${r.giving.length})',
                          ),
                          HrCard(
                            key: const Key('mt_giving'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            child: Column(
                              children: [
                                for (final (i, t) in r.giving.indexed) ...[
                                  if (i > 0)
                                    Divider(height: 1, color: crm.border),
                                  _givingRow(crm, t, r.today),
                                ],
                              ],
                            ),
                          ),
                        ],
                        if (r.done.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          HrSectionLabel('Done (${r.done.length})'),
                          HrCard(
                            key: const Key('mt_done'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            child: Column(
                              children: [
                                for (final (i, t) in r.done.indexed) ...[
                                  if (i > 0)
                                    Divider(height: 1, color: crm.border),
                                  _doneRow(crm, t),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(CrmTheme crm, {required VoidCallback onRefresh}) => SizedBox(
    width: double.infinity,
    child: Wrap(
      spacing: 12,
      runSpacing: 8,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'MY HR',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  color: crm.primary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'My Training',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: crm.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'The trainings set for you — when, with whom, what you will learn and why.',
                style: TextStyle(
                  fontSize: 13,
                  color: crm.textSecondary,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          key: const Key('mt_refresh'),
          tooltip: 'Refresh',
          onPressed: onRefresh,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
  );

  Widget _kpis(MyTrainingReport r, bool phone) {
    final w = phone ? 108.0 : 160.0;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        HrStatCard(
          key: const Key('mt_kpi_open'),
          icon: Icons.pending_actions_outlined,
          value: '${r.open.length}',
          label: 'To do',
          width: w,
        ),
        HrStatCard(
          key: const Key('mt_kpi_done'),
          icon: Icons.verified_outlined,
          value: '${r.done.length}',
          label: 'Done',
          color: const Color(0xFF15803D),
          width: w,
        ),
        if (r.giving.isNotEmpty)
          HrStatCard(
            key: const Key('mt_kpi_giving'),
            icon: Icons.co_present_outlined,
            value: '${r.giving.length}',
            label: 'You train',
            color: const Color(0xFF7C3AED),
            width: w,
          ),
      ],
    );
  }

  Widget _message(
    CrmTheme crm, {
    required Key key,
    required IconData icon,
    required String title,
    required String text,
  }) => HrCard(
    key: key,
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
    child: Center(
      child: Column(
        children: [
          Icon(icon, size: 40, color: crm.textSecondary),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: crm.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
          ),
        ],
      ),
    ),
  );

  Widget _givingRow(CrmTheme crm, MyTraining t, String today) {
    final when = [
      mtDayText(t.day),
      if (t.timeText.isNotEmpty) t.timeText,
    ].where((x) => x.isNotEmpty).join(' · ');
    final rel = mtRelative(t.day, today);
    return Padding(
      key: Key('mt_give_${t.id}'),
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: crm.primary.withValues(alpha: 0.1),
            child: Text(
              t.traineeName.isEmpty ? '?' : t.traineeName[0].toUpperCase(),
              style: TextStyle(fontWeight: FontWeight.w800, color: crm.primary),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.traineeName,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: crm.textPrimary,
                  ),
                ),
                Text(
                  [
                    t.courseTitle,
                    if (when.isNotEmpty) when,
                    if (rel.isNotEmpty) rel,
                  ].join(' · '),
                  style: TextStyle(fontSize: 12, color: crm.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 110),
            child: hrStatusChip(t.statusLabel, _statusColor(crm, t.status)),
          ),
        ],
      ),
    );
  }

  Widget _doneRow(CrmTheme crm, MyTraining t) => Padding(
    key: Key('mt_done_${t.id}'),
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      children: [
        Icon(Icons.verified_rounded, color: crm.success, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.courseTitle,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: crm.textPrimary,
                ),
              ),
              Text(
                [
                  'Approved${t.approvedDay.isEmpty ? '' : ' ${atDayText(t.approvedDay)}'}'
                      '${t.approvedByName.isEmpty ? '' : ' by ${t.approvedByName}'}',
                  if (t.trainerName.isNotEmpty) 'Trainer ${t.trainerName}',
                ].join(' · '),
                style: TextStyle(fontSize: 12, color: crm.textSecondary),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// One training still to do: what, when, with whom, where it stands, why it was set and what it covers.
class MtTrainingCard extends ConsumerWidget {
  const MtTrainingCard({
    super.key,
    required this.training,
    required this.today,
    this.highlight = false,
  });
  final MyTraining training;
  final String today;

  /// The next one — drawn a little forward.
  final bool highlight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final t = training;
    final late = t.when == 'past';
    final rel = mtRelative(t.day, today);
    final when = [
      mtDayText(t.day),
      if (t.timeText.isNotEmpty) t.timeText,
    ].where((x) => x.isNotEmpty).join(' · ');
    Widget iconText(IconData icon, String text, {Key? key}) => Row(
      key: key,
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: crm.textSecondary),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: crm.textPrimary,
            ),
          ),
        ),
      ],
    );
    final relColor = late
        ? crm.warning
        : t.when == 'today'
        ? crm.primary
        : crm.textSecondary;
    return Container(
      key: Key('mt_training_${t.id}'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: hrCardDecoration(
        crm,
        elevated: highlight,
        borderColor: late
            ? crm.warning.withValues(alpha: 0.5)
            : highlight
            ? crm.primary.withValues(alpha: 0.35)
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: crm.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.school_outlined,
                  color: crm.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.courseTitle.isEmpty ? 'Training' : t.courseTitle,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: crm.textPrimary,
                      ),
                    ),
                    if (t.subject.isNotEmpty)
                      Text(
                        t.subject,
                        style: TextStyle(
                          fontSize: 12,
                          color: crm.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 110),
                child: hrStatusChip(t.statusLabel, _statusColor(crm, t.status)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              iconText(
                Icons.event_outlined,
                when.isEmpty ? 'The day is to be fixed' : when,
                key: Key('mt_when_${t.id}'),
              ),
              if (rel.isNotEmpty)
                Container(
                  key: Key('mt_rel_${t.id}'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: relColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    rel,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: relColor,
                    ),
                  ),
                ),
              if (t.trainerName.isNotEmpty)
                iconText(
                  Icons.person_outline_rounded,
                  'Trainer ${t.trainerName}',
                ),
            ],
          ),
          if (late) ...[
            const SizedBox(height: 6),
            Text(
              'Its day has gone by and it is not finished — talk to your trainer to fix a new time.',
              key: Key('mt_late_${t.id}'),
              style: TextStyle(fontSize: 12, color: crm.warning),
            ),
          ],
          const SizedBox(height: 14),
          MtSteps(key: Key('mt_steps_${t.id}'), step: t.step),
          if (t.work != null) ...[
            const SizedBox(height: 14),
            MtWhy(trainingId: t.id, item: t.work!),
          ],
          if (t.notes.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text.rich(
              key: Key('mt_note_${t.id}'),
              TextSpan(
                children: [
                  TextSpan(
                    text: 'Note: ',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: crm.textPrimary,
                    ),
                  ),
                  TextSpan(text: t.notes),
                ],
              ),
              style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
            ),
          ],
          if (t.course != null && t.course!.hasOutline) ...[
            const SizedBox(height: 4),
            MtOutline(trainingId: t.id, course: t.course!),
          ],
          if (t.photos.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '${t.photos.length} result ${t.photos.length == 1 ? 'photo' : 'photos'} added by your trainer',
              key: Key('mt_photos_${t.id}'),
              style: TextStyle(fontSize: 12, color: crm.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}

/// Assigned → In training → Submitted → Approved, the reached steps lit.
class MtSteps extends StatelessWidget {
  const MtSteps({super.key, required this.step});
  final int step;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    return Row(
      children: [
        for (final (i, label) in kMyTrainingSteps.indexed) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: i <= step ? crm.primary : crm.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: i == step ? FontWeight.w800 : FontWeight.w500,
                    color: i <= step ? crm.primary : crm.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Why the training was set: the photo / video of her work that was rejected — it plays (or opens) in the gallery's own player.
class MtWhy extends ConsumerWidget {
  const MtWhy({super.key, required this.trainingId, required this.item});
  final String trainingId;
  final AtItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final p = item.post;
    final r = p.rejection;
    void open() => p.isVideo
        ? playGalleryVideos(
            context,
            ref,
            post: p,
            posts: [p],
            label: 'My Training',
          )
        : showGalleryWork(context, post: p);
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'WHY THIS TRAINING',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
            color: crm.destructive,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final x
                in r?.reasons ?? const <({String key, String label})>[])
              hrStatusChip(x.label, crm.destructive),
          ],
        ),
        if (r != null && r.note.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            '"${r.note}"',
            style: TextStyle(
              fontSize: 12.5,
              fontStyle: FontStyle.italic,
              color: crm.textPrimary,
            ),
          ),
        ],
        const SizedBox(height: 4),
        Text(
          [
            if (r != null && r.byName.isNotEmpty)
              'Rejected by ${r.byName}'
            else
              'Rejected',
            if (r?.at != null) atDateText(r!.at),
          ].join(' · '),
          style: TextStyle(fontSize: 11.5, color: crm.textSecondary),
        ),
        Text(
          [
            if (item.work.client.isNotEmpty) item.work.client,
            if (item.work.bookingNumber.isNotEmpty)
              '#${item.work.bookingNumber}',
            if (item.work.day.isNotEmpty) atDayText(item.work.day),
          ].join(' · '),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: crm.textPrimary,
          ),
        ),
        TextButton.icon(
          key: Key('mt_play_$trainingId'),
          onPressed: open,
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
          ),
          icon: Icon(
            p.isVideo
                ? Icons.play_circle_outline_rounded
                : Icons.image_outlined,
            size: 18,
          ),
          label: Text(p.isVideo ? 'Play the video' : 'View the photo'),
        ),
      ],
    );
    return Container(
      key: Key('mt_why_$trainingId'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: crm.destructive.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: crm.destructive.withValues(alpha: 0.18)),
      ),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: box.maxWidth < 420 ? 96 : 128,
              child: FeedTile(
                picture: p.picture,
                video: p.isVideo,
                byline: item.work.client,
                badge: 'Rejected',
                badgeColor: Reel.red,
                previewId: p.previewId,
                onTap: open,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: details),
          ],
        ),
      ),
    );
  }
}

/// What the course covers: its description, level and length, and its modules in order.
class MtOutline extends StatelessWidget {
  const MtOutline({super.key, required this.trainingId, required this.course});
  final String trainingId;
  final MyCourse course;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final c = course;
    final facts = [
      if (c.modules.isNotEmpty)
        '${c.modules.length} ${c.modules.length == 1 ? 'module' : 'modules'}',
      if (c.duration.isNotEmpty) c.duration,
      if (c.level.isNotEmpty) c.level,
    ];
    // its own (clear) Material: on the card's colour the tap's ripple would not show
    return Material(
      type: MaterialType.transparency,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: Key('mt_outline_$trainingId'),
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 6),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          dense: true,
          title: Text(
            'What you will learn',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: crm.textPrimary,
            ),
          ),
          subtitle: facts.isEmpty
              ? null
              : Text(
                  facts.join(' · '),
                  style: TextStyle(fontSize: 11.5, color: crm.textSecondary),
                ),
          children: [
            if (c.description.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  c.description,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: crm.textSecondary,
                    height: 1.4,
                  ),
                ),
              ),
            for (final m in c.modules)
              Padding(
                key: Key('mt_module_${trainingId}_${m.index}'),
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: crm.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${m.index + 1}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: crm.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        m.title,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: crm.textPrimary,
                        ),
                      ),
                    ),
                    if (m.duration.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Text(
                        m.duration,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: crm.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
