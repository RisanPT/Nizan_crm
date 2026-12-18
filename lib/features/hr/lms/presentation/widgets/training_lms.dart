import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/utils/branded_pdf.dart';
import 'package:nizan_crm/core/models/employee.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/core/widgets/employee_picker.dart';
import 'package:nizan_crm/features/hr/lms/data/lms_models.dart';
import 'package:nizan_crm/features/hr/shared/hr_person_picker.dart';
import 'package:nizan_crm/features/hr/lms/service/lms_service.dart';
import 'package:nizan_crm/services/employee_service.dart';
import 'package:nizan_crm/features/hr/lms/presentation/widgets/course_video_player.dart';
import 'package:nizan_crm/features/hr/lms/data/youtube_link.dart';

// Training & LMS (2026-12-04) — HR's prototype brought into the ERP: a course
// catalogue (grouped, cover photos, modules, PPT/PDF), the training assignment
// sheet (trainer · slot · course · trainee · status · result photos), reports
// and learning paths. HR edits; trainers move their own trainings; staff view.

// ── Shared helpers ──────────────────────────────────────────────────────────

const _kGold = Color(0xFFC9A66B);
const _kGreen = Color(0xFF0D9488);
const _kBlue = Color(0xFF3B5BA5);

/// Card colours per subject, in the ERP's maroon / gold family.
List<Color> _subjectColors(String subject) {
  final s = subject.toLowerCase();
  if (s.contains('makeup') || s.contains('face')) return const [Color(0xFF7A1840), Color(0xFFB8436E)];
  if (s.contains('saree') || s.contains('drap')) return const [Color(0xFF8A4B12), Color(0xFFC9A66B)];
  if (s.contains('hair')) return const [Color(0xFF4A2A6B), Color(0xFF8B5FBF)];
  if (s.contains('content') || s.contains('camera') || s.contains('video')) return const [Color(0xFF1F5A6B), Color(0xFF3E94A8)];
  return const [Color(0xFF601A29), Color(0xFF9A3A55)];
}

IconData _subjectIcon(String subject) {
  final s = subject.toLowerCase();
  if (s.contains('makeup') || s.contains('face')) return Icons.brush_outlined;
  if (s.contains('saree') || s.contains('drap')) return Icons.checkroom_outlined;
  if (s.contains('hair')) return Icons.content_cut_rounded;
  if (s.contains('content') || s.contains('camera') || s.contains('video')) return Icons.videocam_outlined;
  return Icons.school_outlined;
}

String _fmtDate(DateTime? d) {
  if (d == null) return '';
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${m[d.month - 1]} ${d.year}';
}

String _fmtTime(String t) {
  final p = t.split(':');
  if (p.length != 2) return t;
  final h = int.tryParse(p[0]) ?? 0;
  return '${(h % 12 == 0) ? 12 : h % 12}:${p[1]} ${h < 12 ? 'AM' : 'PM'}';
}

Color _statusColor(String s, CrmTheme crm) => switch (s) {
      'approved' => _kGreen,
      'submitted' => _kGold,
      'in_training' => _kBlue,
      _ => crm.textSecondary,
    };

Widget _pill(String text, Color c) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.withValues(alpha: 0.3)),
      ),
      child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c)),
    );

Future<PlatformFile?> _pick(List<String> ext) async {
  final r = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ext, withData: true);
  final f = r?.files.firstOrNull;
  return (f == null || f.bytes == null) ? null : f;
}

Future<void> _openPresentation(BuildContext context, WidgetRef ref, Course c) async {
  final token = ref.read(authSessionProvider)?.token ?? '';
  final ok = await launchUrl(Uri.parse(LmsService.coursePresentationUrl(c.id, token)), mode: LaunchMode.externalApplication)
      .catchError((_) => false);
  if (!ok && context.mounted) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('Could not open the presentation')));
  }
}

void _photoViewer(BuildContext context, String url) {
  showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: Stack(children: [
        InteractiveViewer(child: Image.network(url, fit: BoxFit.contain)),
        Positioned(
          right: 4,
          top: 4,
          child: IconButton.filledTonal(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
        ),
      ]),
    ),
  );
}

Widget _sectionTitle(CrmTheme crm, String title, String sub, {Widget? trailing}) => Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: GoogleFonts.plusJakartaSans(fontSize: 17, fontWeight: FontWeight.w800, color: crm.textPrimary)),
            if (sub.isNotEmpty) Text(sub, style: TextStyle(fontSize: 12.5, color: crm.textSecondary)),
          ]),
        ),
        ?trailing,
      ],
    );

// ── Courses catalogue ───────────────────────────────────────────────────────

class TrainingCoursesTab extends ConsumerStatefulWidget {
  const TrainingCoursesTab({super.key, required this.crm, required this.canEdit, required this.canAssign});
  final CrmTheme crm;
  final bool canEdit; // HR-wide: add / edit courses
  final bool canAssign; // HR / dept head: assign training
  @override
  ConsumerState<TrainingCoursesTab> createState() => _TrainingCoursesTabState();
}

class _TrainingCoursesTabState extends ConsumerState<TrainingCoursesTab> {
  String _q = '';
  String _subject = '';

  @override
  Widget build(BuildContext context) {
    final crm = widget.crm;
    final async = ref.watch(coursesProvider);
    return async.when(
      loading: () => const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
      error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(coursesProvider)),
      data: (all) {
        final active = all.where((c) => c.active).toList();
        final subjects = {for (final c in active) if (c.subject.isNotEmpty) c.subject}.toList()..sort();
        final q = _q.toLowerCase();
        final shown = active
            .where((c) => _subject.isEmpty || c.subject == _subject)
            .where((c) => q.isEmpty || '${c.title} ${c.subject} ${c.targetRole}'.toLowerCase().contains(q))
            .toList();
        final groups = <String, Map<String, List<Course>>>{};
        for (final c in shown) {
          groups.putIfAbsent(c.group, () => {}).putIfAbsent(c.subject.isEmpty ? 'General' : c.subject, () => []).add(c);
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Hero, in the ERP's colours.
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF601A29), Color(0xFF8E2E48)]),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Your learning journey starts here',
                        style: GoogleFonts.plusJakartaSans(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
                    const SizedBox(height: 4),
                    Text('${active.length} course${active.length == 1 ? '' : 's'} to take every new joiner from first day to client-ready.',
                        style: const TextStyle(fontSize: 13, color: Color(0xFFF5E6EA))),
                  ]),
                ),
                const Icon(Icons.school_rounded, size: 48, color: _kGold),
              ]),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 320,
                  child: TextField(
                    onChanged: (v) => setState(() => _q = v.trim()),
                    decoration: InputDecoration(
                      hintText: 'Search courses, topics or roles…',
                      prefixIcon: const Icon(Icons.search_rounded, size: 18),
                      isDense: true,
                      filled: true,
                      fillColor: crm.surface,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide(color: crm.border)),
                    ),
                  ),
                ),
                SizedBox(
                  width: 220,
                  child: DropdownButtonFormField<String>(
                    initialValue: _subject,
                    isExpanded: true,
                    decoration: InputDecoration(isDense: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('All categories')),
                      for (final s in subjects) DropdownMenuItem(value: s, child: Text(s, overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (v) => setState(() => _subject = v ?? ''),
                  ),
                ),
                if (widget.canEdit)
                  FilledButton.icon(
                    onPressed: () => showCourseEditor(context, ref, null),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('New course'),
                    style: FilledButton.styleFrom(backgroundColor: crm.primary),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            if (shown.isEmpty)
              Container(
                padding: const EdgeInsets.all(32),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: crm.border)),
                child: Text(active.isEmpty
                    ? (widget.canEdit ? 'No courses yet — add the first one with New course.' : 'No courses yet.')
                    : 'No courses match. Clear the search or choose All categories.',
                    style: TextStyle(color: crm.textSecondary)),
              )
            else
              for (final g in groups.entries) ...[
                Text(g.key, style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w800, color: crm.textPrimary)),
                const SizedBox(height: 10),
                for (final s in g.value.entries) ...[
                  Row(children: [
                    Text(s.key, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: crm.textPrimary)),
                    const SizedBox(width: 8),
                    _pill('${s.value.length} course${s.value.length == 1 ? '' : 's'}', crm.textSecondary),
                  ]),
                  const SizedBox(height: 10),
                  LayoutBuilder(builder: (context, box) {
                    final cols = (box.maxWidth / 260).floor().clamp(1, 5);
                    final w = (box.maxWidth - (cols - 1) * 14) / cols;
                    return Wrap(
                      spacing: 14,
                      runSpacing: 14,
                      children: [
                        for (final c in s.value)
                          SizedBox(width: w, child: _CourseCard(course: c, crm: crm, canEdit: widget.canEdit, canAssign: widget.canAssign)),
                      ],
                    );
                  }),
                  const SizedBox(height: 18),
                ],
              ],
          ],
        );
      },
    );
  }
}

class _CourseCard extends ConsumerWidget {
  const _CourseCard({required this.course, required this.crm, required this.canEdit, required this.canAssign});
  final Course course;
  final CrmTheme crm;
  final bool canEdit;
  final bool canAssign;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = course;
    final colors = _subjectColors(c.subject);
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: crm.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: crm.border)),
      child: InkWell(
        onTap: () => showCourseDetail(context, ref, c, canEdit: canEdit, canAssign: canAssign),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 120,
              child: Stack(fit: StackFit.expand, children: [
                if (c.coverUrl.isNotEmpty)
                  Image.network(c.coverUrl, fit: BoxFit.cover, errorBuilder: (_, _, _) => _gradient(colors, c.subject))
                // No cover photo: the first YouTube video's thumbnail (2026-12-17).
                else if (c.modules.any((m) => m.youtubeId.isNotEmpty))
                  Image.network(youtubeThumbnailUrl(c.modules.firstWhere((m) => m.youtubeId.isNotEmpty).youtubeId),
                      fit: BoxFit.cover, errorBuilder: (_, _, _) => _gradient(colors, c.subject))
                else
                  _gradient(colors, c.subject),
                if (c.durationText.isNotEmpty)
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(6)),
                      child: Text(c.durationText, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600)),
                    ),
                  ),
                if (c.modules.any((m) => m.hasVideo))
                  Positioned(
                    left: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(6)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.play_arrow_rounded, size: 14, color: Colors.white),
                        const SizedBox(width: 2),
                        Text('${c.modules.where((m) => m.hasVideo).length} video${c.modules.where((m) => m.hasVideo).length == 1 ? '' : 's'}',
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                      ]),
                    ),
                  ),
                if (c.hasPresentation)
                  Positioned(
                    left: 8,
                    bottom: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.92), borderRadius: BorderRadius.circular(6)),
                      child: const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.slideshow_rounded, size: 13, color: Color(0xFF601A29)),
                        SizedBox(width: 4),
                        Text('Presentation', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF601A29))),
                      ]),
                    ),
                  ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w700, color: crm.textPrimary)),
                const SizedBox(height: 2),
                Text('Team N Academy', style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  if (c.subject.isNotEmpty) _pill(c.subject, crm.primary),
                  if (c.targetRole.isNotEmpty) _pill(c.targetRole, crm.textSecondary),
                ]),
                const SizedBox(height: 8),
                Text('${c.modules.length} module${c.modules.length == 1 ? '' : 's'}${c.level.isNotEmpty ? ' · ${c.level}' : ''}',
                    style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _gradient(List<Color> colors, String subject) => Container(
        decoration: BoxDecoration(gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight)),
        child: Icon(_subjectIcon(subject), size: 44, color: Colors.white.withValues(alpha: 0.9)),
      );
}

/// Course detail: modules, presentation, and (HR) edit / files / assign.
Future<void> showCourseDetail(BuildContext context, WidgetRef ref, Course course, {required bool canEdit, required bool canAssign}) =>
    showDialog<void>(context: context, builder: (_) => _CourseDetail(courseId: course.id, fallback: course, canEdit: canEdit, canAssign: canAssign));

class _CourseDetail extends ConsumerStatefulWidget {
  const _CourseDetail({required this.courseId, required this.fallback, required this.canEdit, required this.canAssign});
  final String courseId;
  final Course fallback;
  final bool canEdit;
  final bool canAssign;
  @override
  ConsumerState<_CourseDetail> createState() => _CourseDetailState();
}

class _CourseDetailState extends ConsumerState<_CourseDetail> {
  String? _busy;

  Future<void> _upload(String kind, Course c) async {
    final f = await _pick(kind == 'cover' ? const ['jpg', 'jpeg', 'png', 'webp'] : const ['pdf', 'ppt', 'pptx']);
    if (f == null || !mounted) return;
    setState(() => _busy = kind);
    try {
      final s = ref.read(lmsServiceProvider);
      if (kind == 'cover') {
        await s.uploadCourseCover(c.id, f.bytes!, f.name);
      } else {
        await s.uploadCoursePresentation(c.id, f.bytes!, f.name);
      }
      ref.invalidate(coursesProvider);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _delete(Course c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${c.title}"?'),
        content: const Text('Courses used by a training or a learning path cannot be deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Theme.of(ctx).colorScheme.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(lmsServiceProvider).deleteCourse(c.id);
      ref.invalidate(coursesProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final c = (ref.watch(coursesProvider).asData?.value ?? const <Course>[]).where((x) => x.id == widget.courseId).firstOrNull ?? widget.fallback;
    final colors = _subjectColors(c.subject);
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 680, maxHeight: MediaQuery.sizeOf(context).height * 0.9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(22, 18, 10, 18),
              decoration: BoxDecoration(
                gradient: c.coverUrl.isEmpty ? LinearGradient(colors: colors) : null,
                image: c.coverUrl.isEmpty
                    ? null
                    : DecorationImage(
                        image: NetworkImage(c.coverUrl),
                        fit: BoxFit.cover,
                        colorFilter: ColorFilter.mode(Colors.black.withValues(alpha: 0.45), BlendMode.darken),
                      ),
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c.title, style: GoogleFonts.plusJakartaSans(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
                    const SizedBox(height: 4),
                    Text(
                      [if (c.targetRole.isNotEmpty) c.targetRole, if (c.durationText.isNotEmpty) c.durationText, if (c.level.isNotEmpty) c.level].join(' · '),
                      style: const TextStyle(color: Color(0xFFF5E6EA), fontSize: 13),
                    ),
                  ]),
                ),
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, color: Colors.white)),
              ]),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(20),
                children: [
                  if (c.description.isNotEmpty) ...[
                    Text(c.description, style: TextStyle(fontSize: 13, color: crm.textPrimary, height: 1.4)),
                    const SizedBox(height: 14),
                  ],
                  Text('Course modules', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: crm.textPrimary)),
                  const SizedBox(height: 6),
                  if (c.modules.isEmpty)
                    Text('No modules added yet.', style: TextStyle(color: crm.textSecondary, fontSize: 12.5)),
                  for (final (i, m) in c.modules.indexed)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: crm.border))),
                      child: Row(children: [
                        SizedBox(width: 26, child: Text('${i + 1}.', style: TextStyle(color: crm.textSecondary, fontSize: 12.5))),
                        Expanded(child: Text(m.title, style: TextStyle(fontSize: 13, color: crm.textPrimary))),
                        Text(m.duration, style: TextStyle(fontSize: 12, color: crm.textSecondary)),
                        // A YouTube video shows its thumbnail; tap to play (2026-12-17).
                        if (m.youtubeId.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: YoutubeThumb(
                              videoId: m.youtubeId,
                              width: 112,
                              onTap: () => showCourseVideo(context, courseId: c.id, index: i, title: m.title, dropboxUrl: m.videoUrl),
                            ),
                          )
                        // The module's Dropbox video (2026-12-04).
                        else if (m.hasVideo)
                          IconButton(
                            tooltip: 'Play video',
                            onPressed: () => showCourseVideo(context, courseId: c.id, index: i, title: m.title, dropboxUrl: m.videoUrl),
                            icon: Icon(Icons.play_circle_fill_rounded, color: crm.primary),
                          ),
                      ]),
                    ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: crm.background, borderRadius: BorderRadius.circular(10), border: Border.all(color: crm.border)),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Icon(Icons.slideshow_rounded, color: c.hasPresentation ? crm.primary : crm.textSecondary),
                        Text(c.hasPresentation ? c.presentationName : 'No presentation uploaded yet',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: crm.textPrimary)),
                        if (c.hasPresentation)
                          OutlinedButton(onPressed: () => _openPresentation(context, ref, c), child: const Text('Open')),
                        if (widget.canEdit)
                          _busy == 'presentation'
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                              : TextButton.icon(
                                  onPressed: () => _upload('presentation', c),
                                  icon: const Icon(Icons.upload_file_rounded, size: 16),
                                  label: Text(c.hasPresentation ? 'Replace PPT / PDF' : 'Upload PPT / PDF'),
                                ),
                        if (widget.canEdit && c.hasPresentation)
                          IconButton(
                            tooltip: 'Remove presentation',
                            onPressed: () async {
                              try {
                                await ref.read(lmsServiceProvider).removeCoursePresentation(c.id);
                                ref.invalidate(coursesProvider);
                              } catch (e) {
                                if (context.mounted) showErrorSnackBar(context, e);
                              }
                            },
                            icon: Icon(Icons.delete_outline, size: 18, color: crm.destructive),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  // 2026-12-17: HR or the Artist Head approves — never the trainer (the server's rule since 2026-12-08)
                  Text('Completion: HR or the Artist Head approves the practical (with result photos) — never the trainer.',
                      style: TextStyle(fontSize: 12, color: crm.textSecondary)),
                ],
              ),
            ),
            if (widget.canEdit || widget.canAssign)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (widget.canEdit) ...[
                      TextButton.icon(
                        onPressed: () => _delete(c),
                        icon: Icon(Icons.delete_outline, size: 16, color: crm.destructive),
                        label: Text('Delete', style: TextStyle(color: crm.destructive)),
                      ),
                      _busy == 'cover'
                          ? const Padding(padding: EdgeInsets.all(10), child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))
                          : OutlinedButton.icon(
                              onPressed: () => _upload('cover', c),
                              icon: const Icon(Icons.image_outlined, size: 16),
                              label: Text(c.coverUrl.isEmpty ? 'Add cover photo' : 'Replace cover photo'),
                            ),
                      OutlinedButton.icon(
                        onPressed: () => showCourseEditor(context, ref, c),
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('Edit course'),
                      ),
                    ],
                    if (widget.canAssign)
                      FilledButton.icon(
                        onPressed: () => showAssignTraining(context, ref, courseId: c.id),
                        icon: const Icon(Icons.assignment_ind_outlined, size: 16),
                        label: const Text('Assign training'),
                        style: FilledButton.styleFrom(backgroundColor: crm.primary),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// New / edit course: title, grouping, role, duration, level, description, modules.
Future<void> showCourseEditor(BuildContext context, WidgetRef ref, Course? course) =>
    showDialog<void>(context: context, builder: (_) => _CourseEditor(course: course));

class _ModRow {
  _ModRow([CourseModule? m])
      : title = TextEditingController(text: m?.title ?? ''),
        duration = TextEditingController(text: m?.duration ?? ''),
        video = TextEditingController(text: m?.videoUrl ?? '');
  final TextEditingController title;
  final TextEditingController duration;
  final TextEditingController video; // Dropbox share link to the module's video
}

class _CourseEditor extends ConsumerStatefulWidget {
  const _CourseEditor({required this.course});
  final Course? course;
  @override
  ConsumerState<_CourseEditor> createState() => _CourseEditorState();
}

class _CourseEditorState extends ConsumerState<_CourseEditor> {
  late final _title = TextEditingController(text: widget.course?.title ?? '');
  late final _group = TextEditingController(text: widget.course?.group ?? 'Operations');
  late final _subject = TextEditingController(text: widget.course?.subject ?? '');
  late final _role = TextEditingController(text: widget.course?.targetRole ?? '');
  late final _duration = TextEditingController(text: widget.course?.durationText ?? '');
  late final _level = TextEditingController(text: widget.course?.level ?? 'Beginner to Advanced');
  late final _desc = TextEditingController(text: widget.course?.description ?? '');
  late final List<_ModRow> _mods = (widget.course?.modules.isNotEmpty ?? false) ? widget.course!.modules.map(_ModRow.new).toList() : [_ModRow()];
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_title, _group, _subject, _role, _duration, _level, _desc]) {
      c.dispose();
    }
    for (final m in _mods) {
      m.title.dispose();
      m.duration.dispose();
      m.video.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty || _subject.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add the course title and its category')));
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(lmsServiceProvider).saveCourse({
        'title': _title.text.trim(),
        'group': _group.text.trim().isEmpty ? 'Operations' : _group.text.trim(),
        'subject': _subject.text.trim(),
        'targetRole': _role.text.trim(),
        'durationText': _duration.text.trim(),
        'level': _level.text.trim(),
        'description': _desc.text.trim(),
        'category': widget.course?.category ?? 'skills',
        'department': widget.course?.department ?? 'Operations',
        'modules': [
          for (final m in _mods)
            if (m.title.text.trim().isNotEmpty) {'title': m.title.text.trim(), 'duration': m.duration.text.trim(), 'videoUrl': m.video.text.trim()},
        ],
      }, id: widget.course?.id);
      ref.invalidate(coursesProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showErrorSnackBar(context, e);
      }
    }
  }

  InputDecoration _dec(String label, [String? hint]) =>
      InputDecoration(labelText: label, hintText: hint, isDense: true, border: const OutlineInputBorder());

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final subjects = {for (final c in ref.watch(coursesProvider).asData?.value ?? const <Course>[]) if (c.subject.isNotEmpty) c.subject}.toList()..sort();
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 720, maxHeight: MediaQuery.sizeOf(context).height * 0.92),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 10, 6),
            child: Row(children: [
              Expanded(
                child: Text(widget.course == null ? 'New course' : 'Edit course',
                    style: GoogleFonts.plusJakartaSans(fontSize: 17, fontWeight: FontWeight.w800, color: crm.textPrimary)),
              ),
              IconButton(onPressed: _saving ? null : () => Navigator.pop(context), icon: const Icon(Icons.close)),
            ]),
          ),
          Flexible(
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(22, 6, 22, 12), children: [
              TextField(controller: _title, decoration: _dec('Course title', 'e.g. Face Makeup Fundamentals to Bridal Techniques')),
              const SizedBox(height: 10),
              Wrap(spacing: 10, runSpacing: 10, children: [
                SizedBox(width: 200, child: TextField(controller: _group, decoration: _dec('Group', 'e.g. Operations'))),
                SizedBox(
                  width: 240,
                  child: Autocomplete<String>(
                    initialValue: TextEditingValue(text: _subject.text),
                    optionsBuilder: (v) => subjects.where((s) => s.toLowerCase().contains(v.text.toLowerCase())),
                    onSelected: (v) => _subject.text = v,
                    fieldViewBuilder: (context, ctrl, focus, onSubmit) {
                      ctrl.addListener(() => _subject.text = ctrl.text);
                      return TextField(controller: ctrl, focusNode: focus, decoration: _dec('Category', 'e.g. Face Makeup'));
                    },
                  ),
                ),
                SizedBox(width: 220, child: TextField(controller: _role, decoration: _dec('For role', 'e.g. Makeup Artist'))),
                SizedBox(width: 140, child: TextField(controller: _duration, decoration: _dec('Duration', 'e.g. 6h 40m'))),
                SizedBox(width: 200, child: TextField(controller: _level, decoration: _dec('Level'))),
              ]),
              const SizedBox(height: 10),
              TextField(controller: _desc, minLines: 2, maxLines: 4, decoration: _dec('Description')),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: Text('Modules', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: crm.textPrimary))),
                TextButton.icon(onPressed: () => setState(() => _mods.add(_ModRow())), icon: const Icon(Icons.add, size: 16), label: const Text('Add module')),
              ]),
              for (final (i, m) in _mods.indexed)
                Padding(
                  key: ObjectKey(m),
                  padding: const EdgeInsets.only(top: 6),
                  child: Column(children: [
                  Row(children: [
                    SizedBox(width: 24, child: Text('${i + 1}.', style: TextStyle(color: crm.textSecondary))),
                    Expanded(child: TextField(controller: m.title, decoration: _dec('Module', 'e.g. Skin prep and base matching'))),
                    const SizedBox(width: 8),
                    SizedBox(width: 120, child: TextField(controller: m.duration, decoration: _dec('Time', '45m'))),
                    IconButton(
                      tooltip: 'Move up',
                      onPressed: i == 0 ? null : () => setState(() => _mods.insert(i - 1, _mods.removeAt(i))),
                      icon: const Icon(Icons.arrow_upward, size: 16),
                    ),
                    IconButton(
                      tooltip: 'Remove module',
                      onPressed: () => setState(() => _mods.removeAt(i)),
                      icon: Icon(Icons.close, size: 16, color: crm.destructive),
                    ),
                  ]),
                  Padding(
                    padding: const EdgeInsets.only(left: 24, top: 6, right: 96),
                    child: TextField(
                      controller: m.video,
                      onChanged: (_) => setState(() {}),
                      decoration: _dec('Video — YouTube link or Dropbox link to the file (optional)', 'https://youtu.be/… or https://www.dropbox.com/scl/fi/…/clip.mp4')
                          .copyWith(prefixIcon: const Icon(Icons.ondemand_video_outlined, size: 18)),
                    ),
                  ),
                  // Pasted a YouTube link → its thumbnail at once (2026-12-17).
                  if (youtubeVideoId(m.video.text).isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 24, top: 6),
                      child: Row(children: [
                        YoutubeThumb(
                          videoId: youtubeVideoId(m.video.text),
                          width: 160,
                          onTap: () => showCourseVideo(context, courseId: '', index: i, title: m.title.text.isEmpty ? 'Preview' : m.title.text, dropboxUrl: m.video.text),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text('YouTube video ✓ — plays inside the ERP. Tap the picture to check it plays.',
                              style: TextStyle(fontSize: 12, color: crm.textSecondary)),
                        ),
                      ]),
                    )
                  else if (isYoutubeLink(m.video.text))
                    Padding(
                      padding: const EdgeInsets.only(left: 24, top: 4),
                      child: Text('This YouTube link is not one video — open the video and use Share → Copy link.',
                          style: TextStyle(fontSize: 12, color: crm.destructive)),
                    ),
                  ]),
                ),
              const SizedBox(height: 8),
              Text('Videos: on YouTube, Share → Copy link (set the video to Unlisted or Public — Private videos will not play). '
                  'Or in Dropbox, Share → Copy link on the video file itself (mp4, mov, m4v or webm), not a folder. '
                  'Cover photo and the PPT / PDF are added from the course after saving.',
                  style: TextStyle(fontSize: 12, color: crm.textSecondary)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 4, 22, 16),
            child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(backgroundColor: crm.primary),
                child: Text(widget.course == null ? 'Create course' : 'Save course'),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ── Assign training ─────────────────────────────────────────────────────────

/// Assign a course (or, with [path], a learning path) to trainees with a trainer and slot.
Future<void> showAssignTraining(BuildContext context, WidgetRef ref, {String? courseId, LearningPath? path}) =>
    showDialog<void>(context: context, builder: (_) => _AssignTraining(courseId: courseId, path: path));

class _AssignTraining extends ConsumerStatefulWidget {
  const _AssignTraining({this.courseId, this.path});
  final String? courseId;
  final LearningPath? path;
  @override
  ConsumerState<_AssignTraining> createState() => _AssignTrainingState();
}

class _AssignTrainingState extends ConsumerState<_AssignTraining> {
  late String? _courseId = widget.courseId;
  String? _trainerId;
  DateTime? _date;
  TimeOfDay _time = const TimeOfDay(hour: 10, minute: 0);
  final Set<String> _trainees = {};
  String _q = '';
  bool _saving = false;

  Future<void> _save() async {
    if ((widget.path == null && _courseId == null) || _trainerId == null || _date == null || _trainees.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Choose the course, trainer, date and at least one trainee')));
      return;
    }
    setState(() => _saving = true);
    final time = '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';
    try {
      final s = ref.read(lmsServiceProvider);
      final msg = widget.path != null
          ? await s.assignPath(widget.path!.id, trainerId: _trainerId!, traineeIds: _trainees.toList(), date: _date!, time: time)
          : await s.assignTraining(courseId: _courseId!, trainerId: _trainerId!, traineeIds: _trainees.toList(), date: _date!, time: time);
      ref.invalidate(trainingsProvider);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showErrorSnackBar(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final courses = (ref.watch(coursesProvider).asData?.value ?? const <Course>[]).where((c) => c.active).toList();
    final staff = (ref.watch(employeesProvider).asData?.value ?? const <Employee>[]).where((e) => e.status == 'active').toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final course = courses.where((c) => c.id == _courseId).firstOrNull;
    final q = _q.toLowerCase();
    // the trainer is not one of her own trainees (the server refuses it, 2026-12-17)
    final pick = staff
        .where((e) => e.id != _trainerId && (q.isEmpty || '${e.name} ${e.role ?? ''} ${e.department ?? ''}'.toLowerCase().contains(q)))
        .toList();

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 620, maxHeight: MediaQuery.sizeOf(context).height * 0.92),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: const EdgeInsets.fromLTRB(22, 18, 10, 16),
            color: crm.primary,
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(widget.path != null ? 'Assign ${widget.path!.title}' : 'Assign training',
                      style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
                  Text(widget.path != null ? 'One training per course, on consecutive days from the start date.' : 'Choose the course, trainer, slot and trainees.',
                      style: const TextStyle(fontSize: 12.5, color: Color(0xFFF5E6EA))),
                ]),
              ),
              IconButton(onPressed: _saving ? null : () => Navigator.pop(context), icon: const Icon(Icons.close, color: Colors.white)),
            ]),
          ),
          Flexible(
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(20), children: [
              if (widget.path == null) ...[
                // 2026-12-17: searchable (title / subject), filter chips by subject
                PersonPickerField(
                  label: 'Course / syllabus',
                  icon: Icons.menu_book_outlined,
                  hint: 'Tap to choose a course',
                  items: [for (final c in courses) PickerItem(id: c.id, name: c.title, department: c.subject)],
                  selectedId: _courseId,
                  onChanged: (v) => setState(() => _courseId = v),
                ),
                if (course != null && course.modules.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                    child: Text(course.modules.map((m) => m.title).join(' · '), style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
                  ),
                const SizedBox(height: 12),
              ],
              // 2026-12-17: searchable (name / role / department) instead of a long plain dropdown
              EmployeePickerField(
                employees: staff,
                selectedId: _trainerId,
                label: 'Trainer',
                icon: Icons.person_outline,
                allowUnassign: false,
                onChanged: (e) => setState(() {
                  _trainerId = e?.id;
                  _trainees.remove(e?.id); // the trainer is not one of the trainees
                }),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _date ?? DateTime.now(),
                        firstDate: DateTime.now().subtract(const Duration(days: 365)),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (d != null) setState(() => _date = d);
                    },
                    icon: const Icon(Icons.event_outlined, size: 16),
                    label: Text(_date == null ? (widget.path != null ? 'Start date' : 'Date') : _fmtDate(_date)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final t = await showTimePicker(context: context, initialTime: _time);
                      if (t != null) setState(() => _time = t);
                    },
                    icon: const Icon(Icons.schedule_outlined, size: 16),
                    label: Text(_time.format(context)),
                  ),
                ),
              ]),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: Text('Trainees (${_trainees.length} selected)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: crm.textPrimary))),
              ]),
              const SizedBox(height: 6),
              TextField(
                onChanged: (v) => setState(() => _q = v.trim()),
                decoration: const InputDecoration(hintText: 'Search staff…', prefixIcon: Icon(Icons.search, size: 18), isDense: true, border: OutlineInputBorder()),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 220,
                child: ListView(children: [
                  for (final e in pick)
                    CheckboxListTile(
                      dense: true,
                      value: _trainees.contains(e.id),
                      onChanged: (v) => setState(() => v == true ? _trainees.add(e.id) : _trainees.remove(e.id)),
                      title: Text(e.name, style: const TextStyle(fontSize: 13)),
                      subtitle: Text([e.role ?? '', e.department ?? ''].where((s) => s.isNotEmpty).join(' · '), style: const TextStyle(fontSize: 11.5)),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                ]),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(backgroundColor: crm.primary),
                child: Text(widget.path != null ? 'Assign path' : 'Assign training'),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ── Training assignments sheet ──────────────────────────────────────────────

class TrainingSheetTab extends ConsumerStatefulWidget {
  const TrainingSheetTab({super.key, required this.crm, required this.canManage});
  final CrmTheme crm;
  final bool canManage;
  @override
  ConsumerState<TrainingSheetTab> createState() => _TrainingSheetTabState();
}

class _TrainingSheetTabState extends ConsumerState<TrainingSheetTab> {
  String _status = 'all';
  final Set<String> _busy = {};

  Future<void> _run(String id, Future<void> Function() action) async {
    setState(() => _busy.add(id));
    try {
      await action();
      ref.invalidate(trainingsProvider);
    } catch (e) {
      // also after a refusal: a 409 "This training changed — look again." shows what it is now (2026-12-17)
      ref.invalidate(trainingsProvider);
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _addPhotos(TrainingRow t) async {
    final r = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'], allowMultiple: true, withData: true);
    final files = (r?.files ?? const <PlatformFile>[]).where((f) => f.bytes != null).toList();
    if (files.isEmpty) return;
    await _run(t.id, () async {
      for (final f in files) {
        await ref.read(lmsServiceProvider).addTrainingPhoto(t.id, f.bytes!, f.name);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final crm = widget.crm;
    final me = ref.watch(authSessionProvider)?.employeeId ?? '';
    final async = ref.watch(trainingsProvider);
    return async.when(
      loading: () => const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
      error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(trainingsProvider)),
      data: (all) {
        int n(String s) => all.where((t) => t.status == s).length;
        final rows = _status == 'all' ? all : all.where((t) => t.status == _status).toList();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _sectionTitle(
            crm,
            widget.canManage ? 'Training assignments' : 'My trainings',
            '${all.length} on the sheet · ${n('assigned')} assigned · ${n('in_training')} in training · ${n('submitted')} awaiting approval · ${n('approved')} approved',
            trailing: widget.canManage
                ? FilledButton.icon(
                    onPressed: () => showAssignTraining(context, ref),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Assign training'),
                    style: FilledButton.styleFrom(backgroundColor: crm.primary),
                  )
                : null,
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final s in ['all', ...kTrainingStatuses])
              ChoiceChip(
                label: Text(s == 'all' ? 'All (${all.length})' : '${trainingStatusLabel(s)} (${n(s)})'),
                selected: _status == s,
                onSelected: (_) => setState(() => _status = s),
                selectedColor: crm.primary,
                labelStyle: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: _status == s ? Colors.white : crm.textPrimary),
                backgroundColor: crm.background,
                side: BorderSide(color: crm.border),
              ),
          ]),
          const SizedBox(height: 12),
          if (rows.isEmpty)
            Container(
              padding: const EdgeInsets.all(28),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: crm.border)),
              child: Text(all.isEmpty ? 'No trainings yet.' : 'Nothing with this status.', style: TextStyle(color: crm.textSecondary)),
            )
          else
            Container(
              decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: crm.border)),
              clipBehavior: Clip.antiAlias,
              child: FullWidthTable(
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(crm.background),
                  dataRowMinHeight: 64,
                  dataRowMaxHeight: 110,
                  columns: const [
                    DataColumn(label: Text('Trainer')),
                    DataColumn(label: Text('Date & time')),
                    DataColumn(label: Text('Course')),
                    DataColumn(label: Text('Trainee')),
                    DataColumn(label: Text('Status')),
                    DataColumn(label: Text('Result photos')),
                    DataColumn(label: Text('')),
                  ],
                  rows: [for (final t in rows) _row(t, crm, me)],
                ),
              ),
            ),
        ]);
      },
    );
  }

  /// One small line under the trainee: did the "training assigned" WhatsApp reach them, and if not, why (HR fixes the number on the profile).
  Widget _whatsAppLine(String status, String error, CrmTheme crm) {
    final (String label, Color color) = switch (status) {
      'sent' => ('WhatsApp sent', _kGreen),
      'no_number' => ('No WhatsApp number on profile', Colors.orange.shade800),
      'invalid_number' => ('WhatsApp number invalid', Colors.orange.shade800),
      'unknown' => ('WhatsApp: no answer, check', Colors.orange.shade800),
      _ => ('WhatsApp failed', Colors.red.shade700),
    };
    return Tooltip(
      message: error.isEmpty ? label : error,
      child: Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.chat_outlined, size: 11, color: color),
          const SizedBox(width: 3),
          Text(label, style: TextStyle(fontSize: 10.5, color: color, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }

  DataRow _row(TrainingRow t, CrmTheme crm, String me) {
    final mayRun = widget.canManage || (me.isNotEmpty && t.trainerId == me);
    // 2026-12-08: HR / the Artist Head approves or sends back — never the trainer of that session; 2026-12-17: never its trainee
    // either (the backend refuses both)
    final mayApprove = trainingMayApprove(t, canManage: widget.canManage, me: me);
    // 2026-12-17: result photos change only while it runs
    final photosOpen = mayRun && trainingPhotosEditable(t.status);
    final busy = _busy.contains(t.id);
    final next = trainingNextAction(t.status);
    return DataRow(cells: [
      DataCell(Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t.trainerName, style: const TextStyle(fontSize: 12.5)),
        if (widget.canManage && t.trStatus.isNotEmpty) _whatsAppLine(t.trStatus, t.trError, crm),
      ])),
      DataCell(Text('${_fmtDate(t.date)}\n${_fmtTime(t.time)}', style: const TextStyle(fontSize: 12))),
      DataCell(SizedBox(
        width: 220,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.courseTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: crm.primary)),
          if (t.subject.isNotEmpty) Text(t.subject, style: TextStyle(fontSize: 11, color: crm.textSecondary)),
        ]),
      )),
      DataCell(Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t.traineeName, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
        if (widget.canManage && t.waStatus.isNotEmpty) _whatsAppLine(t.waStatus, t.waError, crm),
      ])),
      DataCell(Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
        _pill(trainingStatusLabel(t.status), _statusColor(t.status, crm)),
        if (t.status == 'approved' && t.approvedByName.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 4), child: Text('by ${t.approvedByName}', style: TextStyle(fontSize: 10.5, color: crm.textSecondary))),
        if (mayRun && t.status == 'submitted' && !mayApprove)
          Padding(padding: const EdgeInsets.only(top: 4), child: Text('Waiting for HR approval', style: TextStyle(fontSize: 10.5, color: crm.textSecondary))),
        if (mayRun && next != null && (t.status != 'submitted' || mayApprove)) ...[
          const SizedBox(height: 4),
          busy
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : FilledButton(
                  // the step it shows: a stale button is refused, not taken (2026-12-17)
                  onPressed: () => _run(t.id, () => ref.read(lmsServiceProvider).advanceTraining(t.id, from: t.status)),
                  style: FilledButton.styleFrom(
                    backgroundColor: t.status == 'submitted' ? _kGreen : crm.primary,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    minimumSize: Size.zero,
                    textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                  child: Text(next),
                ),
        ],
      ])),
      DataCell(SizedBox(
        width: 230,
        child: Wrap(spacing: 4, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          for (final p in t.photos)
            GestureDetector(
              onTap: () => _photoViewer(context, p.url),
              onLongPress: photosOpen ? () => _run(t.id, () => ref.read(lmsServiceProvider).removeTrainingPhoto(t.id, p.url)) : null,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.network(p.url, width: 40, height: 40, fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(width: 40, height: 40, color: crm.border)),
              ),
            ),
          if (photosOpen)
            TextButton.icon(
              key: Key('training_upload_${t.id}'),
              onPressed: busy ? null : () => _addPhotos(t),
              icon: const Icon(Icons.add_a_photo_outlined, size: 15),
              label: const Text('Upload', style: TextStyle(fontSize: 11.5)),
            ),
          if (t.photos.isEmpty && !photosOpen) Text('—', style: TextStyle(color: crm.textSecondary)),
        ]),
      )),
      DataCell(widget.canManage
          ? PopupMenuButton<String>(
              tooltip: 'More',
              icon: Icon(Icons.more_vert, size: 18, color: crm.textSecondary),
              onSelected: (v) async {
                if (v == 'reopen') await _run(t.id, () => ref.read(lmsServiceProvider).reopenTraining(t.id, from: t.status));
                if (v == 'whatsapp') await _run(t.id, () => ref.read(lmsServiceProvider).resendTrainingWhatsApp(t.id));
                if (v == 'whatsapp_trainer') await _run(t.id, () => ref.read(lmsServiceProvider).resendTrainerWhatsApp(t.id));
                if (v == 'delete' && mounted) {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Delete this training?'),
                      content: Text('${t.traineeName} · ${t.courseTitle}. Its result photos are removed too.'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
                      ],
                    ),
                  );
                  if (ok == true) await _run(t.id, () => ref.read(lmsServiceProvider).deleteTraining(t.id));
                }
              },
              itemBuilder: (_) => [
                if (mayApprove && (t.status == 'submitted' || t.status == 'approved')) const PopupMenuItem(value: 'reopen', child: Text('Send back to In training')),
                if (t.status != 'approved')
                  PopupMenuItem(
                    value: 'whatsapp',
                    child: Text(t.waStatus.isEmpty ? 'Send WhatsApp to trainee' : t.waStatus == 'sent' ? 'Resend WhatsApp' : 'Send WhatsApp again'),
                  ),
                if (t.status != 'approved' && t.trainerId != t.traineeId)
                  PopupMenuItem(
                    value: 'whatsapp_trainer',
                    child: Text(t.trStatus.isEmpty ? 'Send WhatsApp to trainer' : t.trStatus == 'sent' ? 'Resend WhatsApp to trainer' : 'Send WhatsApp to trainer again'),
                  ),
                if (widget.canManage) const PopupMenuItem(value: 'delete', child: Text('Delete training')),
              ],
            )
          : const SizedBox.shrink()),
    ]);
  }
}

// ── Reports ─────────────────────────────────────────────────────────────────

class TrainingReportsTab extends ConsumerWidget {
  const TrainingReportsTab({super.key, required this.crm});
  final CrmTheme crm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(trainingsProvider);
    return async.when(
      loading: () => const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
      error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(trainingsProvider)),
      data: (all) {
        String pct(int a, int b) => b == 0 ? '0%' : '${(a * 100 / b).round()}%';
        int approved(Iterable<TrainingRow> r) => r.where((t) => t.status == 'approved').length;
        final photos = all.fold<int>(0, (s, t) => s + t.photos.length);
        final byCourse = <String, List<TrainingRow>>{};
        final byTrainer = <String, List<TrainingRow>>{};
        for (final t in all) {
          byCourse.putIfAbsent(t.courseTitle, () => []).add(t);
          byTrainer.putIfAbsent(t.trainerName, () => []).add(t);
        }
        Widget kpi(String v, String l, IconData icon) => SizedBox(
              width: 220,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: crm.border)),
                child: Row(children: [
                  Icon(icon, color: crm.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(v, style: GoogleFonts.plusJakartaSans(fontSize: 22, fontWeight: FontWeight.w800, color: crm.textPrimary)),
                      Text(l, style: TextStyle(fontSize: 11.5, color: crm.textSecondary)),
                    ]),
                  ),
                ]),
              ),
            );
        Widget table(List<String> head, List<List<String>> rows) => Container(
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: crm.border)),
              clipBehavior: Clip.antiAlias,
              child: FullWidthTable(
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(crm.background),
                  columns: [for (final h in head) DataColumn(label: Text(h))],
                  rows: [for (final r in rows) DataRow(cells: [for (final c in r) DataCell(Text(c, style: const TextStyle(fontSize: 12.5)))])],
                ),
              ),
            );
        Widget h(String t) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(t, style: GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.w800, color: crm.textPrimary)),
            );

        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _sectionTitle(
            crm,
            'Training reports',
            'From the training sheet',
            trailing: FilledButton.icon(
              key: const Key('training_report_pdf'),
              onPressed: all.isEmpty ? null : () => _downloadTrainingReport(context, all),
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
              label: const Text('Download PDF'),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 12, runSpacing: 12, children: [
            kpi('${all.length}', 'Trainings assigned', Icons.assignment_outlined),
            kpi(pct(approved(all), all.length), 'Completion (approved)', Icons.verified_outlined),
            kpi('${all.where((t) => t.status == 'submitted').length}', 'Awaiting approval', Icons.hourglass_top_rounded),
            kpi('$photos', 'Result photos uploaded', Icons.photo_library_outlined),
          ]),
          const SizedBox(height: 20),
          h('By course'),
          table(
            ['Course', 'Assigned', 'In training', 'Submitted', 'Approved', 'Completion'],
            [
              for (final e in byCourse.entries)
                [
                  e.key,
                  '${e.value.length}',
                  '${e.value.where((t) => t.status == 'in_training').length}',
                  '${e.value.where((t) => t.status == 'submitted').length}',
                  '${approved(e.value)}',
                  pct(approved(e.value), e.value.length),
                ],
            ],
          ),
          h('By trainer'),
          table(['Trainer', 'Trainees', 'Approved', 'Completion'], [
            for (final e in byTrainer.entries) [e.key, '${e.value.length}', '${approved(e.value)}', pct(approved(e.value), e.value.length)],
          ]),
          h('By trainee'),
          table(['Trainee', 'Course', 'Date', 'Status', 'Result photos'], [
            for (final t in all) [t.traineeName, t.courseTitle, _fmtDate(t.date), trainingStatusLabel(t.status), '${t.photos.length}'],
          ]),
        ]);
      },
    );
  }
}

/// Saves the PDF (browser download on web). Tests swap it for a recorder.
typedef TrainingReportSaver = Future<void> Function({
  required String fileName,
  required String title,
  String? subtitle,
  required List<PdfSection> sections,
});
TrainingReportSaver trainingReportSaver = saveBrandedReportPdf;

/// The training report as PDF tables (2026-12-14) — the same figures as the
/// Reports tab: a summary, then by course, by trainer and by trainee.
List<PdfSection> trainingReportSections(List<TrainingRow> all) {
  String pct(int a, int b) => b == 0 ? '0%' : '${(a * 100 / b).round()}%';
  int count(Iterable<TrainingRow> r, String st) => r.where((t) => t.status == st).length;
  final byCourse = <String, List<TrainingRow>>{};
  final byTrainer = <String, List<TrainingRow>>{};
  for (final t in all) {
    byCourse.putIfAbsent(t.courseTitle, () => []).add(t);
    byTrainer.putIfAbsent(t.trainerName, () => []).add(t);
  }
  return [
    PdfSection('Summary', ['Measure', 'Value'], [
      ['Trainings assigned', '${all.length}'],
      ['Completion (approved)', pct(count(all, 'approved'), all.length)],
      ['Awaiting approval', '${count(all, 'submitted')}'],
      ['Result photos uploaded', '${all.fold<int>(0, (s, t) => s + t.photos.length)}'],
    ]),
    PdfSection('By course', ['Course', 'Assigned', 'In training', 'Submitted', 'Approved', 'Completion'], [
      for (final e in byCourse.entries)
        [
          e.key,
          '${e.value.length}',
          '${count(e.value, 'in_training')}',
          '${count(e.value, 'submitted')}',
          '${count(e.value, 'approved')}',
          pct(count(e.value, 'approved'), e.value.length),
        ],
    ]),
    PdfSection('By trainer', ['Trainer', 'Trainees', 'Approved', 'Completion'], [
      for (final e in byTrainer.entries)
        [e.key, '${e.value.length}', '${count(e.value, 'approved')}', pct(count(e.value, 'approved'), e.value.length)],
    ]),
    PdfSection('By trainee', ['Trainee', 'Course', 'Trainer', 'Date', 'Status', 'Approved by', 'Photos'], [
      for (final t in all)
        [t.traineeName, t.courseTitle, t.trainerName, _fmtDate(t.date), trainingStatusLabel(t.status), t.approvedByName, '${t.photos.length}'],
    ]),
  ];
}

Future<void> _downloadTrainingReport(BuildContext context, List<TrainingRow> all) async {
  final now = DateTime.now();
  final stamp = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  try {
    await trainingReportSaver(
      fileName: 'Training_Report_$stamp.pdf',
      title: 'Training Report',
      subtitle: '${all.length} trainings  -  as of ${_fmtDate(now)}',
      sections: trainingReportSections(all),
    );
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text('Could not make the PDF: $e')));
    }
  }
}

// ── Learning paths ──────────────────────────────────────────────────────────

class LearningPathsTab extends ConsumerWidget {
  const LearningPathsTab({super.key, required this.crm, required this.canEdit, required this.canAssign});
  final CrmTheme crm;
  final bool canEdit;
  final bool canAssign;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final courses = ref.watch(coursesProvider).asData?.value ?? const <Course>[];
    final async = ref.watch(learningPathsProvider);
    return async.when(
      loading: () => const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
      error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(learningPathsProvider)),
      data: (paths) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _sectionTitle(
          crm,
          'Learning paths',
          'The courses for each role, in order. Assigning a path creates one training per course.',
          trailing: canEdit
              ? FilledButton.icon(
                  onPressed: () => _editPath(context, ref, null),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('New path'),
                  style: FilledButton.styleFrom(backgroundColor: crm.primary),
                )
              : null,
        ),
        const SizedBox(height: 14),
        if (paths.isEmpty)
          Container(
            padding: const EdgeInsets.all(28),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: crm.border)),
            child: Text('No learning paths yet.', style: TextStyle(color: crm.textSecondary)),
          ),
        for (final p in paths)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: crm.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: crm.border)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.title, style: GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.w800, color: crm.textPrimary)),
                    if (p.role.isNotEmpty) Text('For ${p.role}', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
                  ]),
                  Wrap(spacing: 6, children: [
                    if (canAssign)
                      FilledButton.icon(
                        onPressed: () => showAssignTraining(context, ref, path: p),
                        icon: const Icon(Icons.assignment_ind_outlined, size: 15),
                        label: const Text('Assign path'),
                        style: FilledButton.styleFrom(backgroundColor: crm.primary),
                      ),
                    if (canEdit) ...[
                      IconButton(tooltip: 'Edit path', onPressed: () => _editPath(context, ref, p), icon: const Icon(Icons.edit_outlined, size: 18)),
                      IconButton(
                        tooltip: 'Delete path',
                        onPressed: () async {
                          try {
                            await ref.read(lmsServiceProvider).deletePath(p.id);
                            ref.invalidate(learningPathsProvider);
                          } catch (e) {
                            if (context.mounted) showErrorSnackBar(context, e);
                          }
                        },
                        icon: Icon(Icons.delete_outline, size: 18, color: crm.destructive),
                      ),
                    ],
                  ]),
                ],
              ),
              if (p.description.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(p.description, style: TextStyle(fontSize: 12.5, color: crm.textPrimary)),
              ],
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final (i, id) in p.courseIds.indexed)
                  Builder(builder: (context) {
                    final c = courses.where((x) => x.id == id).firstOrNull;
                    return InputChip(
                      avatar: CircleAvatar(backgroundColor: crm.primary, child: Text('${i + 1}', style: const TextStyle(fontSize: 11, color: Colors.white))),
                      label: Text(c?.title ?? 'Course removed', style: const TextStyle(fontSize: 12)),
                      onPressed: c == null ? null : () => showCourseDetail(context, ref, c, canEdit: canEdit, canAssign: canAssign),
                      deleteIcon: c?.hasPresentation == true ? const Icon(Icons.slideshow_rounded, size: 16) : null,
                      onDeleted: c?.hasPresentation == true ? () => _openPresentation(context, ref, c!) : null,
                      deleteButtonTooltipMessage: 'Open presentation',
                    );
                  }),
              ]),
            ]),
          ),
      ]),
    );
  }

  Future<void> _editPath(BuildContext context, WidgetRef ref, LearningPath? p) =>
      showDialog<void>(context: context, builder: (_) => _PathEditor(path: p));
}

class _PathEditor extends ConsumerStatefulWidget {
  const _PathEditor({required this.path});
  final LearningPath? path;
  @override
  ConsumerState<_PathEditor> createState() => _PathEditorState();
}

class _PathEditorState extends ConsumerState<_PathEditor> {
  late final _title = TextEditingController(text: widget.path?.title ?? '');
  late final _role = TextEditingController(text: widget.path?.role ?? '');
  late final _desc = TextEditingController(text: widget.path?.description ?? '');
  late final List<String> _ids = [...?widget.path?.courseIds];
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _role.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty || _ids.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add a title and at least one course')));
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(lmsServiceProvider).savePath(
            id: widget.path?.id,
            title: _title.text.trim(),
            role: _role.text.trim(),
            description: _desc.text.trim(),
            courseIds: _ids,
          );
      ref.invalidate(learningPathsProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showErrorSnackBar(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final courses = (ref.watch(coursesProvider).asData?.value ?? const <Course>[]).where((c) => c.active).toList();
    String name(String id) => courses.where((c) => c.id == id).firstOrNull?.title ?? 'Course removed';
    return AlertDialog(
      title: Text(widget.path == null ? 'New learning path' : 'Edit learning path'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(controller: _title, decoration: const InputDecoration(labelText: 'Title', hintText: 'e.g. Makeup Artist path', border: OutlineInputBorder(), isDense: true)),
            const SizedBox(height: 10),
            TextField(controller: _role, decoration: const InputDecoration(labelText: 'For role', hintText: 'e.g. Makeup Artist', border: OutlineInputBorder(), isDense: true)),
            const SizedBox(height: 10),
            TextField(controller: _desc, maxLines: 2, decoration: const InputDecoration(labelText: 'Description', border: OutlineInputBorder(), isDense: true)),
            const SizedBox(height: 14),
            Text('Courses, in order', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: crm.textPrimary)),
            for (final (i, id) in _ids.indexed)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(radius: 12, backgroundColor: crm.primary, child: Text('${i + 1}', style: const TextStyle(fontSize: 11, color: Colors.white))),
                title: Text(name(id), style: const TextStyle(fontSize: 13)),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(tooltip: 'Move up', onPressed: i == 0 ? null : () => setState(() => _ids.insert(i - 1, _ids.removeAt(i))), icon: const Icon(Icons.arrow_upward, size: 16)),
                  IconButton(tooltip: 'Remove', onPressed: () => setState(() => _ids.removeAt(i)), icon: Icon(Icons.close, size: 16, color: crm.destructive)),
                ]),
              ),
            DropdownButtonFormField<String>(
              key: ValueKey(_ids.length),
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Add a course', border: OutlineInputBorder(), isDense: true),
              items: [
                for (final c in courses.where((c) => !_ids.contains(c.id)))
                  DropdownMenuItem(value: c.id, child: Text(c.title, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _ids.add(v));
              },
            ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _saving ? null : _save, style: FilledButton.styleFrom(backgroundColor: crm.primary), child: const Text('Save path')),
      ],
    );
  }
}

/// A table that fills its card's width and scrolls sideways only when the
/// columns need more room (2026-12-04: tables used to stop halfway).
class FullWidthTable extends StatelessWidget {
  const FullWidthTable({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(constraints: BoxConstraints(minWidth: box.maxWidth), child: child),
        ),
      );
}

/// A YouTube video's thumbnail with a play mark (2026-12-17).
class YoutubeThumb extends StatelessWidget {
  const YoutubeThumb({super.key, required this.videoId, required this.width, this.onTap});
  final String videoId;
  final double width;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Play video',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            width: width,
            height: width * 9 / 16,
            child: Stack(fit: StackFit.expand, children: [
              Image.network(youtubeThumbnailUrl(videoId), fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const ColoredBox(color: Colors.black12, child: Icon(Icons.smart_display_rounded))),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: const Color(0xE6FF0000), borderRadius: BorderRadius.circular(7)),
                  child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: width < 130 ? 16 : 22),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
