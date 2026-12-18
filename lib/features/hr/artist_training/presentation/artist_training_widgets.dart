import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/hr/artist_training/data/artist_training_models.dart';
import 'package:nizan_crm/features/hr/shared/hr_ui.dart';
import 'package:nizan_crm/features/portfolio/presentation/artist_gallery_screen.dart'
    show playGalleryVideos, showGalleryWork;
import 'package:nizan_crm/features/portfolio/presentation/feed_tile.dart';
import 'package:nizan_crm/features/portfolio/presentation/reel_style.dart';

// HRMS → Artist Training: the pieces both screens use — a rejected photo / video with the artist and the assistant on it, one person's
// tile (details + her training since), the training lines, and who may see / assign.

/// Who opens Artist Training (the server's utils/artistTrainingAccess.js): HR, the Artist Head, department heads (their own people).
bool canSeeArtistTraining(Access a) =>
    a.canSeeArtistHead ||
    a.isFullAccess ||
    a.isHrRole ||
    a.isDepartmentHead ||
    a.has('lms', false) ||
    a.canSeeStaff;

/// Who assigns a training (the server's trainingController canManage): HR, department heads, the staff / lms keys.
bool canAssignArtistTraining(Access a) =>
    a.isFullAccess ||
    a.isHrRole ||
    a.isDepartmentHead ||
    a.has('lms', false) ||
    a.canSeeStaff;

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// '2026-12-10' → '10 Dec 2026'.
String atDayText(String day) {
  final d = DateTime.tryParse(day);
  return d == null ? day : '${d.day} ${_months[d.month - 1]} ${d.year}';
}

/// A moment → '30 Nov 2026'.
String atDateText(DateTime? d) =>
    d == null ? '' : '${d.day} ${_months[d.month - 1]} ${d.year}';

/// Plays a rejected video (with the other videos of [all] to move through), or opens a photo — the gallery's own player and viewer.
Future<void> openAtItem(
  BuildContext context,
  WidgetRef ref,
  AtItem item,
  List<AtItem> all,
) => item.post.isVideo
    ? playGalleryVideos(
        context,
        ref,
        post: item.post,
        posts: [for (final x in all) x.post],
        label: 'Artist Training',
        details: (p) => showGalleryWork(context, post: p),
      )
    : showGalleryWork(context, post: item.post);

/// Her training since a rejection, as one line.
Widget atTrainingLine(CrmTheme crm, AtPerson p, {Key? key}) {
  final t = p.training;
  final (icon, color, text) = switch (p.trainingState) {
    'open' when t != null => (
      Icons.event_note_outlined,
      crm.primary,
      [
        t.courseTitle,
        t.statusLabel,
        if (t.day.isNotEmpty)
          '${atDayText(t.day)}${t.time.isNotEmpty ? ', ${t.time}' : ''}',
        if (t.trainerName.isNotEmpty) 'Trainer ${t.trainerName}',
      ].join(' · '),
    ),
    'done' when t != null => (
      Icons.verified_outlined,
      crm.success,
      'Trained: ${t.courseTitle} — finished',
    ),
    _ => (
      Icons.warning_amber_rounded,
      crm.warning,
      'No training since this rejection',
    ),
  };
  return Row(
    key: key,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 15, color: color),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: color == crm.warning ? crm.warning : crm.textPrimary,
          ),
        ),
      ),
    ],
  );
}

/// "Fewer rejections after Flawless Base: 3 → 1 (30 days before vs since)" — and the other outcomes. null when there is nothing to say.
Widget? atImprovementLine(CrmTheme crm, AtImprovement? imp) {
  if (imp == null || imp.state == 'open') return null;
  final span = '${imp.days} days before vs since';
  Widget line(IconData icon, Color color, String text) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 15, color: color),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: crm.textPrimary,
          ),
        ),
      ),
    ],
  );
  return switch ((imp.state, imp.verdict)) {
    ('too_early', _) => line(
      Icons.hourglass_bottom_rounded,
      crm.textSecondary,
      'Finished ${imp.course} ${imp.days} days ago — too early to tell',
    ),
    ('done', 'better') => line(
      Icons.trending_down_rounded,
      crm.success,
      'Fewer rejections after ${imp.course}: ${imp.before} → ${imp.after} ($span)',
    ),
    ('done', 'clean') => line(
      Icons.check_circle_outline_rounded,
      crm.success,
      'No rejections before or since ${imp.course}',
    ),
    ('done', 'worse') => line(
      Icons.trending_up_rounded,
      crm.destructive,
      'More rejections since ${imp.course}: ${imp.before} → ${imp.after} ($span)',
    ),
    ('done', _) => line(
      Icons.trending_flat_rounded,
      crm.warning,
      'No change after ${imp.course}: ${imp.before} → ${imp.after} ($span)',
    ),
    _ => null,
  };
}

/// The role as a small coloured chip: Artist (the theme colour), Assistant (teal).
Widget atRoleChip(CrmTheme crm, AtPerson p) => hrStatusChip(
  p.roleLabel.isEmpty ? 'Staff' : p.roleLabel,
  p.isAssistant ? const Color(0xFF0F766E) : crm.primary,
);

/// Her picture, else her first letter.
Widget atAvatar(
  CrmTheme crm,
  String name,
  String photo, {
  double radius = 18,
}) => CircleAvatar(
  radius: radius,
  backgroundColor: crm.primary.withValues(alpha: 0.12),
  foregroundImage: photo.isEmpty ? null : NetworkImage(photo),
  onForegroundImageError: photo.isEmpty ? null : (_, _) {},
  child: Text(
    name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase(),
    style: TextStyle(
      fontWeight: FontWeight.w800,
      color: crm.primary,
      fontSize: radius * 0.8,
    ),
  ),
);

/// One person on a rejected work: who she is (role, code, department, phone), her training since, and what to do.
class AtPersonTile extends StatelessWidget {
  const AtPersonTile({
    super.key,
    required this.itemId,
    required this.person,
    required this.canAssign,
    required this.onOpen,
    required this.onAssign,
    this.showDetails = true,
  });
  final String itemId;
  final AtPerson person;
  final bool canAssign;
  final VoidCallback onOpen, onAssign;

  /// false on her own page — "Details" would open the page she is already on
  final bool showDetails;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final p = person;
    final facts = [
      if (p.employeeCode.isNotEmpty) p.employeeCode,
      if (p.department.isNotEmpty) p.department,
      if (!p.active) 'Left',
    ];
    return Container(
      key: Key('at_person_${itemId}_${p.id}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: crm.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: p.trainingState == 'none'
              ? crm.warning.withValues(alpha: 0.45)
              : crm.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              atAvatar(crm, p.name, p.photo),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          p.name.isEmpty
                              ? 'Someone no longer on the books'
                              : p.name,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: crm.textPrimary,
                          ),
                        ),
                        atRoleChip(crm, p),
                      ],
                    ),
                    if (facts.isNotEmpty)
                      Text(
                        facts.join(' · '),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: crm.textSecondary,
                        ),
                      ),
                    if (p.limited)
                      Text(
                        'Not in your department',
                        key: Key('at_limited_${itemId}_${p.id}'),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: crm.textSecondary,
                        ),
                      ),
                    if (p.phone.isNotEmpty)
                      Row(
                        children: [
                          Icon(
                            Icons.phone_outlined,
                            size: 13,
                            color: crm.textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: SelectableText(
                              p.phone,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: crm.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          atTrainingLine(crm, p, key: Key('at_training_${itemId}_${p.id}')),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              // not one of hers: no details page, no training to assign (the server refuses both — 2026-12-17)
              if (showDetails && !p.limited)
                OutlinedButton(
                  key: Key('at_details_${itemId}_${p.id}'),
                  onPressed: p.name.isEmpty ? null : onOpen,
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Details'),
                ),
              if (canAssign && p.name.isNotEmpty && p.active && !p.limited)
                p.trainingState == 'none'
                    ? FilledButton.icon(
                        key: Key('at_assign_${itemId}_${p.id}'),
                        onPressed: onAssign,
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.add_task_rounded, size: 16),
                        label: const Text('Assign training'),
                      )
                    : TextButton(
                        key: Key('at_assign_${itemId}_${p.id}'),
                        onPressed: onAssign,
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        child: const Text('Assign another'),
                      ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One rejected photo / video: the file (tap → plays), why it was rejected and by whom, the work, and the artists and assistants on it.
class AtItemCard extends StatelessWidget {
  const AtItemCard({
    super.key,
    required this.item,
    required this.canAssign,
    required this.onPlay,
    required this.onPerson,
    required this.onAssign,
    this.selfId = '',
  });
  final AtItem item;
  final bool canAssign;

  /// the person whose page this card is on ('' on the main screen)
  final String selfId;
  final VoidCallback onPlay;
  final void Function(AtPerson) onPerson, onAssign;

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final p = item.post;
    final r = p.rejection;
    final tile = FeedTile(
      picture: p.picture,
      video: p.isVideo,
      byline: item.work.client,
      badge: 'Rejected',
      badgeColor: Reel.red,
      previewId: p.previewId,
      onTap: onPlay,
    );
    final why = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            hrStatusChip(p.isVideo ? 'Video' : 'Photo', crm.textSecondary),
            for (final x
                in r?.reasons ?? const <({String key, String label})>[])
              hrStatusChip(x.label, crm.destructive),
          ],
        ),
        if (r != null && r.note.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            '"${r.note}"',
            style: TextStyle(
              fontSize: 13,
              fontStyle: FontStyle.italic,
              color: crm.textPrimary,
            ),
          ),
        ],
        const SizedBox(height: 6),
        Text(
          [
            if (r != null && r.byName.isNotEmpty)
              'Rejected by ${r.byName}'
            else
              'Rejected',
            if (r?.at != null) atDateText(r!.at),
          ].join(' · '),
          style: TextStyle(fontSize: 12, color: crm.textSecondary),
        ),
        const SizedBox(height: 4),
        Text(
          [
            if (item.work.client.isNotEmpty) item.work.client,
            if (item.work.bookingNumber.isNotEmpty)
              '#${item.work.bookingNumber}',
            if (item.work.day.isNotEmpty) atDayText(item.work.day),
          ].join(' · '),
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: crm.textPrimary,
          ),
        ),
        if (p.title.isNotEmpty || p.fileName.isNotEmpty)
          Text(
            [
              if (p.title.isNotEmpty) p.title,
              if (p.fileName.isNotEmpty) p.fileName,
            ].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: crm.textSecondary),
          ),
        const SizedBox(height: 6),
        TextButton.icon(
          key: Key('at_play_${item.id}'),
          onPressed: onPlay,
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
    final people = Column(
      key: Key('at_people_${item.id}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            item.people.isEmpty
                ? 'Nobody was credited on this work'
                : 'On this work',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
              color: crm.textSecondary,
            ),
          ),
        ),
        for (final x in item.people)
          AtPersonTile(
            itemId: item.id,
            person: x,
            canAssign: canAssign,
            showDetails: x.id != selfId,
            onOpen: () => onPerson(x),
            onAssign: () => onAssign(x),
          ),
      ],
    );

    return Container(
      key: Key('at_item_${item.id}'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: hrCardDecoration(
        crm,
        borderColor: item.untrained
            ? crm.warning.withValues(alpha: 0.35)
            : null,
      ),
      // by the room it gets (the HRMS menu takes some): the file and why on top, the people under it — or the three side by side
      child: LayoutBuilder(
        builder: (context, box) => box.maxWidth < 800
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 112, child: tile),
                      const SizedBox(width: 12),
                      Expanded(child: why),
                    ],
                  ),
                  const SizedBox(height: 12),
                  people,
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 160, child: tile),
                  const SizedBox(width: 16),
                  Expanded(child: why),
                  const SizedBox(width: 16),
                  SizedBox(
                    width: box.maxWidth < 1000 ? 300 : 360,
                    child: people,
                  ),
                ],
              ),
      ),
    );
  }
}
