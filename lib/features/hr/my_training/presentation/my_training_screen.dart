import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/hr/artist_training/data/artist_training_models.dart';
import 'package:nizan_crm/features/hr/artist_training/presentation/artist_training_widgets.dart'
    show atDayText, atDateText;
import 'package:nizan_crm/features/hr/lms/service/lms_service.dart'
    show lmsServiceProvider;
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
                        // a new joiner's orientation comes first while it runs; a finished one goes to the end
                        for (final o in r.orientations.where((o) => !o.done))
                          MtOrientationCard(orientation: o),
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
                          Column(
                            key: const Key('mt_giving'),
                            children: [
                              for (final t in r.giving)
                                MtGivingCard(
                                  key: Key('mt_give_${t.id}'),
                                  training: t,
                                  today: r.today,
                                ),
                            ],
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
                        if (r.orientations.any((o) => o.done)) ...[
                          const SizedBox(height: 16),
                          for (final o in r.orientations.where((o) => o.done))
                            MtOrientationCard(orientation: o),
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
    final running = r.orientations.where((o) => !o.done).firstOrNull;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        if (running != null)
          HrStatCard(
            key: const Key('mt_kpi_orientation'),
            icon: Icons.flag_outlined,
            value: '${running.signedDays}/${running.totalDays}',
            label: 'Orientation days',
            color: const Color(0xFF0F766E),
            width: w,
          ),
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

// ── The trainer runs her session here (2026-12-08) ──────────────────────────────────────────────────────────────────────────────────────
// Start training → Add result photos → Submit for approval. HR or the Artist Head approves it or sends it back (never the trainer —
// backend controllers/trainingController.js), and HR is told when she submits.

/// One result photo picked on the device: its bytes and a file name the server takes (.jpg / .jpeg / .png / .webp).
typedef MtPickedPhoto = ({List<int> bytes, String name});

const _kPhotoExt = ['jpg', 'jpeg', 'png', 'webp'];

/// At most this many result photos on one training (the backend's limit).
const kMtMaxPhotos = 20;

/// [name] with an extension the server takes: kept when it has one, else from [mime] ('blob' + image/png → 'blob.png'; JPEG otherwise).
String mtPhotoName(String name, {String? mime}) {
  final n = name.trim().isEmpty ? 'result' : name.trim();
  final dot = n.lastIndexOf('.');
  final ext = dot < 0 ? '' : n.substring(dot + 1).toLowerCase();
  if (_kPhotoExt.contains(ext)) return n;
  final fromMime = switch ((mime ?? '').toLowerCase()) {
    'image/png' => 'png',
    'image/webp' => 'webp',
    _ => 'jpg',
  };
  return '${dot < 0 ? n : n.substring(0, dot)}.$fromMime';
}

Future<List<MtPickedPhoto>> _pickPhotos({required bool camera}) async {
  if (camera) {
    final x = await ImagePicker().pickImage(
      source: ImageSource.camera,
      imageQuality: 80,
      maxWidth: 2400,
    );
    if (x == null) return const [];
    return [
      (
        bytes: await x.readAsBytes(),
        name: mtPhotoName(x.name, mime: x.mimeType),
      ),
    ];
  }
  final r = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: _kPhotoExt,
    allowMultiple: true,
    withData: true,
  );
  return [
    for (final f in r?.files ?? const <PlatformFile>[])
      if (f.bytes != null) (bytes: f.bytes!, name: mtPhotoName(f.name)),
  ];
}

/// Picks result photos — [camera]: one from the phone's camera; else any number from the gallery / files. A provider so a test can
/// stand in for the device.
final mtPhotoPickerProvider =
    Provider<Future<List<MtPickedPhoto>> Function({required bool camera})>(
      (ref) => _pickPhotos,
    );

/// Can the camera be offered? In the phone app, yes; in a browser the file chooser offers the phone's camera itself.
final mtCameraAvailableProvider = Provider<bool>(
  (ref) =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS),
);

String _photosText(int n) => '$n ${n == 1 ? 'photo' : 'photos'}';

/// A training she gives as the trainer: whom, when, where it stands — and the buttons to run it.
class MtGivingCard extends ConsumerStatefulWidget {
  const MtGivingCard({super.key, required this.training, required this.today});
  final MyTraining training;
  final String today;

  @override
  ConsumerState<MtGivingCard> createState() => _MtGivingCardState();
}

class _MtGivingCardState extends ConsumerState<MtGivingCard> {
  /// What is running ('Starting…', 'Uploading 2 of 3…') — the buttons wait meanwhile.
  String? _busy;

  MyTraining get _t => widget.training;

  Future<void> _run(
    String label,
    Future<String> Function(void Function(String) progress) job,
  ) async {
    setState(() => _busy = label);
    Object? error;
    var done = '';
    try {
      done = await job((l) {
        if (mounted) setState(() => _busy = l);
      });
    } catch (e) {
      error = e;
    }
    if (!mounted) return;
    setState(() => _busy = null);
    // also after a failure: some photos may have gone up before one did not
    ref.invalidate(myTrainingProvider);
    if (error != null) {
      showErrorSnackBar(context, error);
    } else {
      showSuccessSnackBar(context, done);
    }
  }

  // [from]: the step this card shows — when it has moved on since (a stale card, a double tap) the server answers "This training
  // changed — look again." and nothing moves; _run shows that and reloads (2026-12-17).
  Future<void> _start() => _run('Starting…', (_) async {
    await ref.read(lmsServiceProvider).advanceTraining(_t.id, from: 'assigned');
    return 'Training started — add the result photos when the practical is done';
  });

  Future<void> _submit() => _run('Sending for approval…', (_) async {
    await ref.read(lmsServiceProvider).advanceTraining(_t.id, from: 'in_training');
    return 'Sent for approval — HR has been told';
  });

  Future<void> _addPhotos() async {
    var camera = false;
    if (ref.read(mtCameraAvailableProvider)) {
      final c = await showModalBottomSheet<bool>(
        context: context,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                key: const Key('mt_photo_camera'),
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Take a photo'),
                onTap: () => Navigator.pop(c, true),
              ),
              ListTile(
                key: const Key('mt_photo_gallery'),
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Choose from gallery'),
                subtitle: const Text('Pick one or more'),
                onTap: () => Navigator.pop(c, false),
              ),
            ],
          ),
        ),
      );
      if (c == null || !mounted) return;
      camera = c;
    }
    final List<MtPickedPhoto> picked;
    try {
      picked = await ref.read(mtPhotoPickerProvider)(camera: camera);
    } catch (e) {
      if (mounted) {
        showErrorSnackBar(
          context,
          e,
          fallback: camera
              ? 'Could not open the camera'
              : 'Could not open your photos',
        );
      }
      return;
    }
    if (picked.isEmpty || !mounted) return;
    final take = picked.take(kMtMaxPhotos - _t.photos.length).toList();
    final left = picked.length - take.length;
    if (take.isEmpty) return;
    await _run('Uploading…', (progress) async {
      for (final (i, p) in take.indexed) {
        if (take.length > 1) progress('Uploading ${i + 1} of ${take.length}…');
        await ref
            .read(lmsServiceProvider)
            .addTrainingPhoto(_t.id, p.bytes, p.name);
      }
      return '${_photosText(take.length)} added'
          '${left > 0 ? ' — at most $kMtMaxPhotos per training, $left left out' : ''}';
    });
  }

  Future<void> _removePhoto(String url) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Remove this photo?'),
        content: const Text('It is taken off this training.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('mt_photo_remove_confirm'),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run('Removing the photo…', (_) async {
      await ref.read(lmsServiceProvider).removeTrainingPhoto(_t.id, url);
      return 'Photo removed';
    });
  }

  void _view(String url) => showDialog<void>(
    context: context,
    builder: (c) => Dialog(
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          InteractiveViewer(
            child: Image.network(
              url,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const Padding(
                padding: EdgeInsets.all(40),
                child: Text('The photo could not be shown'),
              ),
            ),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: IconButton.filledTonal(
              tooltip: 'Close',
              onPressed: () => Navigator.pop(c),
              icon: const Icon(Icons.close_rounded),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _thumb(CrmTheme crm, int i, String url, {required bool removable}) =>
      SizedBox(
        key: Key('mt_photo_${_t.id}_$i'),
        width: 72,
        height: 72,
        child: Stack(
          children: [
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: GestureDetector(
                  onTap: () => _view(url),
                  child: Image.network(
                    url,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => ColoredBox(
                      color: crm.border.withValues(alpha: 0.5),
                      child: Icon(
                        Icons.image_outlined,
                        color: crm.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (removable)
              Positioned(
                top: 3,
                right: 3,
                child: Semantics(
                  button: true,
                  label: 'Remove photo',
                  child: GestureDetector(
                    key: Key('mt_photo_remove_${_t.id}_$i'),
                    onTap: () => _removePhoto(url),
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        color: Colors.black54,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );

  Widget _actions(CrmTheme crm) {
    final t = _t;
    final small = TextStyle(fontSize: 12, color: crm.textSecondary);
    if (_busy != null) {
      return Row(
        key: Key('mt_give_busy_${t.id}'),
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 10),
          Flexible(child: Text(_busy!, style: small)),
        ],
      );
    }
    switch (t.status) {
      case 'assigned':
        return Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.icon(
              key: Key('mt_start_${t.id}'),
              onPressed: _start,
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Start training'),
            ),
            Text('Start it when the session begins.', style: small),
          ],
        );
      case 'in_training':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: Key('mt_add_photos_${t.id}'),
                  onPressed: t.photos.length >= kMtMaxPhotos
                      ? null
                      : _addPhotos,
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: const Text('Add result photos'),
                ),
                FilledButton.icon(
                  key: Key('mt_submit_${t.id}'),
                  onPressed: t.photos.isEmpty ? null : _submit,
                  icon: const Icon(Icons.send_rounded),
                  label: const Text('Submit for approval'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              t.photos.isEmpty
                  ? 'Add at least one photo of the practical result to submit it.'
                  : 'HR or the Artist Head approves it after you submit.',
              key: Key('mt_give_hint_${t.id}'),
              style: small,
            ),
          ],
        );
      case 'submitted':
        const blue = Color(0xFF1D4ED8);
        return Container(
          key: Key('mt_waiting_${t.id}'),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: blue.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: blue.withValues(alpha: 0.2)),
          ),
          child: Row(
            children: [
              const Icon(Icons.hourglass_top_rounded, size: 18, color: blue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Sent for approval — HR or the Artist Head approves it, or sends it back to redo.',
                  style: TextStyle(fontSize: 12.5, color: crm.textPrimary),
                ),
              ),
            ],
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final t = _t;
    final when = [
      mtDayText(t.day),
      if (t.timeText.isNotEmpty) t.timeText,
    ].where((x) => x.isNotEmpty).join(' · ');
    final rel = mtRelative(t.day, widget.today);
    final canRemove = t.status == 'in_training' && _busy == null;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: hrCardDecoration(crm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: crm.primary.withValues(alpha: 0.1),
                child: Text(
                  t.traineeName.isEmpty ? '?' : t.traineeName[0].toUpperCase(),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: crm.primary,
                  ),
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
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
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
          const SizedBox(height: 12),
          MtSteps(key: Key('mt_give_steps_${t.id}'), step: t.step),
          if (t.notes.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Note: ${t.notes}',
              style: TextStyle(fontSize: 12.5, color: crm.textSecondary),
            ),
          ],
          if (t.photos.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Result photos (${t.photos.length})',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: crm.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              key: Key('mt_give_photos_${t.id}'),
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, u) in t.photos.indexed)
                  _thumb(crm, i, u, removable: canRemove),
              ],
            ),
          ],
          const SizedBox(height: 14),
          _actions(crm),
        ],
      ),
    );
  }
}

// ── A new joiner's orientation (2026-12-08): her plan day by day, read-only — HR / the facilitator signs a day off ────────────────────

const _kTeal = Color(0xFF0F766E);

/// One orientation plan of hers: the role, with whom, how far it is, and each day (today's open).
class MtOrientationCard extends StatelessWidget {
  const MtOrientationCard({super.key, required this.orientation});
  final MyOrientation orientation;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final o = orientation;
    final total = o.totalDays > 0 ? o.totalDays : o.days.length;
    final progress = total == 0 ? 0.0 : (o.signedDays / total).clamp(0.0, 1.0);
    final colour = o.done ? crm.success : _kTeal;
    return Container(
      key: Key('mt_orientation_${o.id}'),
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: hrCardDecoration(
        crm,
        elevated: !o.done,
        borderColor: o.done ? null : _kTeal.withValues(alpha: 0.35),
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
                  color: colour.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.flag_outlined, color: colour, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'YOUR ORIENTATION',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: colour,
                      ),
                    ),
                    Text(
                      o.roleTitle.isEmpty ? 'Orientation' : o.roleTitle,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: crm.textPrimary,
                      ),
                    ),
                    Text(
                      [
                        if (o.department.isNotEmpty) o.department,
                        if (o.trainerName.isNotEmpty) 'With ${o.trainerName}',
                        if (o.startDay.isNotEmpty)
                          'Started ${atDayText(o.startDay)}',
                      ].join(' · '),
                      style: TextStyle(fontSize: 12, color: crm.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: hrStatusChip(
                  o.done ? 'Completed' : 'Day ${o.currentDay} of $total',
                  colour,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: crm.border,
              color: colour,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${o.signedDays} of $total ${total == 1 ? 'day' : 'days'} signed off',
            key: Key('mt_orientation_progress_${o.id}'),
            style: TextStyle(fontSize: 11.5, color: crm.textSecondary),
          ),
          const SizedBox(height: 4),
          for (final d in o.days)
            MtOrientationDay(orientationId: o.id, day: d, open: !o.done),
          if (!o.done)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'HR or your trainer signs each day off when it is done.',
                style: TextStyle(fontSize: 11.5, color: crm.textSecondary),
              ),
            ),
        ],
      ),
    );
  }
}

/// One day of her orientation: its state, and (opened) its goal, topics, sessions and notes.
class MtOrientationDay extends StatelessWidget {
  const MtOrientationDay({
    super.key,
    required this.orientationId,
    required this.day,
    this.open = true,
  });
  final String orientationId;
  final MyOrientationDay day;

  /// Today's day starts opened (in a running plan).
  final bool open;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final d = day;
    final (label, colour) = switch (d.state) {
      'signed' => ('Signed off', crm.success),
      'current' => ('Today', _kTeal),
      'pending' => ('Not signed off yet', crm.warning),
      _ => ('Coming up', crm.textSecondary),
    };
    final small = TextStyle(fontSize: 12, color: crm.textSecondary);
    final leading = CircleAvatar(
      radius: 14,
      backgroundColor: colour.withValues(alpha: 0.12),
      child: d.state == 'signed'
          ? Icon(Icons.check_rounded, size: 16, color: colour)
          : Text(
              '${d.dayNumber}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: colour,
              ),
            ),
    );
    final title = Text(
      'Day ${d.dayNumber}${d.title.isEmpty ? '' : ' · ${d.title}'}',
      style: TextStyle(
        fontSize: 13,
        fontWeight: d.state == 'current' ? FontWeight.w800 : FontWeight.w700,
        color: crm.textPrimary,
      ),
    );
    final subtitle = Text(
      [
        label,
        if (d.state == 'signed' && d.signedOffBy.isNotEmpty)
          'by ${d.signedOffBy}',
        if (d.state == 'signed' && d.signedOffDay.isNotEmpty)
          atDayText(d.signedOffDay),
      ].join(' · '),
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        color: colour,
      ),
    );
    final more = [
      if (d.objective.isNotEmpty) Text('Goal: ${d.objective}', style: small),
      if (d.topics.isNotEmpty)
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [for (final x in d.topics) hrStatusChip(x, crm.primary)],
        ),
      for (final s in d.sessions)
        Text(
          [
            s.time,
            s.activity,
            s.facilitator,
          ].where((x) => x.isNotEmpty).join(' · '),
          style: TextStyle(fontSize: 12.5, color: crm.textPrimary),
        ),
      if (d.notes.isNotEmpty) Text('Note: ${d.notes}', style: small),
    ];
    final key = Key('mt_oday_${orientationId}_${d.dayNumber}');
    if (more.isEmpty) {
      return ListTile(
        key: key,
        dense: true,
        contentPadding: EdgeInsets.zero,
        leading: leading,
        title: title,
        subtitle: subtitle,
      );
    }
    return Material(
      type: MaterialType.transparency,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: key,
          initiallyExpanded: open && d.state == 'current',
          dense: true,
          tilePadding: EdgeInsets.zero,
          leading: leading,
          title: title,
          subtitle: subtitle,
          childrenPadding: const EdgeInsets.only(left: 44, bottom: 10),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, w) in more.indexed) ...[
              if (i > 0) const SizedBox(height: 6),
              w,
            ],
          ],
        ),
      ),
    );
  }
}
