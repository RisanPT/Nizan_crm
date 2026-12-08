import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/hr/artist_training/data/artist_training_models.dart';
import 'package:nizan_crm/features/hr/artist_training/presentation/artist_training_person_screen.dart';
import 'package:nizan_crm/features/hr/artist_training/presentation/artist_training_widgets.dart';
import 'package:nizan_crm/features/hr/artist_training/presentation/assign_training_dialog.dart';
import 'package:nizan_crm/features/hr/artist_training/service/artist_training_service.dart';
import 'package:nizan_crm/features/hr/shared/hr_ui.dart';

export 'package:nizan_crm/features/hr/artist_training/presentation/artist_training_widgets.dart'
    show canSeeArtistTraining;

// HRMS → Growth & Performance → ARTIST TRAINING (/hr/artist-training; the user, 2026-12-08: "separate the training screen of artist
// training — when a portfolio video is added to the rejected category, that artist and assistant and their details show, with the
// video"). Every photo / video the Creative Director or the Artist Head kept out of the gallery as Rejected — for training: why, the
// work, the video itself (tap → plays), and the artists and assistants on it with their details and their training since; HR assigns
// one from there. Backend: GET /api/lms/artist-training (controllers/artistTrainingController.js).

const _periods = <(int, String)>[
  (30, '30 days'),
  (90, '90 days'),
  (182, '6 months'),
  (365, '1 year'),
];

class ArtistTrainingScreen extends ConsumerStatefulWidget {
  const ArtistTrainingScreen({super.key});
  @override
  ConsumerState<ArtistTrainingScreen> createState() =>
      _ArtistTrainingScreenState();
}

class _ArtistTrainingScreenState extends ConsumerState<ArtistTrainingScreen> {
  int _days = 90;
  AtFilter _filter = atNoFilter;

  /// The last answer, shown (with a thin bar) while a new filter loads, so the figures do not blink.
  ArtistTrainingReport? _last;

  void _set(AtFilter f) => setState(() => _filter = f);

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final access = ref.watch(effectiveAccessProvider);
    final width = MediaQuery.sizeOf(context).width;
    final phone = width < 700;
    final pad = phone ? 12.0 : 24.0;

    if (!canSeeArtistTraining(access)) {
      return Scaffold(
        backgroundColor: crm.background,
        body: Padding(
          padding: EdgeInsets.all(pad),
          child: HrCard(
            child: Text(
              "Artist Training is for HR, the Artist Head and the artists' department head.",
              style: TextStyle(color: crm.textSecondary),
            ),
          ),
        ),
      );
    }
    final period = atLastDays(_days);
    final q = (period: period, filter: _filter);
    final report = ref.watch(artistTrainingProvider(q));
    if (report.hasValue) _last = report.value;
    final r = report.value ?? (report.isLoading ? _last : null);
    final canAssign = canAssignArtistTraining(access);

    return Scaffold(
      key: const Key('artist_training_screen'),
      backgroundColor: crm.background,
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(artistTrainingProvider),
        child: ListView(
          padding: EdgeInsets.fromLTRB(pad, phone ? 14 : 20, pad, 40),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1240),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _header(crm),
                    const SizedBox(height: 16),
                    if (r != null) ...[
                      if (report.isLoading)
                        const LinearProgressIndicator(minHeight: 2),
                      _figures(crm, r.totals, phone, width - 2 * pad),
                      const SizedBox(height: 14),
                      _filters(crm, r),
                      const SizedBox(height: 14),
                      ..._list(context, crm, r, period, canAssign),
                    ] else
                      report.when(
                        loading: () => const Padding(
                          padding: EdgeInsets.all(40),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                        error: (e, _) => AppErrorView(
                          error: e,
                          onRetry: () => ref.invalidate(artistTrainingProvider),
                        ),
                        data: (_) => const SizedBox.shrink(),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(CrmTheme crm) => Wrap(
    spacing: 12,
    runSpacing: 12,
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'GROWTH & PERFORMANCE',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
                color: crm.primary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Artist Training',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: crm.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Every photo and video rejected from the portfolio — why, the video itself, and the artist and assistant on that work. '
              'Assign a training to whoever needs it.',
              style: TextStyle(
                fontSize: 13,
                color: crm.textSecondary,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final (d, label) in _periods)
            ChoiceChip(
              key: Key('at_period_$d'),
              label: Text(label, style: const TextStyle(fontSize: 12)),
              selected: _days == d,
              onSelected: (_) => setState(() => _days = d),
            ),
        ],
      ),
    ],
  );

  Widget _figures(CrmTheme crm, AtTotals t, bool phone, double room) {
    final w = phone ? (room - 10) / 2 : 200.0;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        HrStatCard(
          key: const Key('at_kpi_rejected'),
          width: w,
          icon: Icons.video_library_outlined,
          value: '${t.rejected}',
          label:
              'Rejected · ${t.videos} ${t.videos == 1 ? 'video' : 'videos'}, ${t.photos} ${t.photos == 1 ? 'photo' : 'photos'}',
          color: crm.destructive,
        ),
        HrStatCard(
          key: const Key('at_kpi_people'),
          width: w,
          icon: Icons.groups_2_outlined,
          value: '${t.people}',
          label:
              '${t.artists} ${t.artists == 1 ? 'artist' : 'artists'} · ${t.assistants} ${t.assistants == 1 ? 'assistant' : 'assistants'}',
        ),
        HrStatCard(
          key: const Key('at_kpi_untrained'),
          width: w,
          icon: Icons.warning_amber_rounded,
          value: '${t.untrained}',
          label: 'No training yet',
          color: crm.warning,
        ),
        HrStatCard(
          key: const Key('at_kpi_open'),
          width: w,
          icon: Icons.event_note_outlined,
          value: '${t.trainingOpen}',
          label: 'Training running',
        ),
        HrStatCard(
          key: const Key('at_kpi_trained'),
          width: w,
          icon: Icons.verified_outlined,
          value: '${t.trained}',
          label: 'Trained since',
          color: crm.success,
        ),
      ],
    );
  }

  Widget _filters(CrmTheme crm, ArtistTrainingReport r) {
    final f = _filter;
    Widget chip(String key, String label, bool on, VoidCallback tap) =>
        ChoiceChip(
          key: Key(key),
          label: Text(label, style: const TextStyle(fontSize: 12)),
          selected: on,
          onSelected: (_) => tap(),
        );
    final picked = r.people.any((p) => p.id == f.person) ? f.person : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            chip(
              'at_type_all',
              'Photos & videos',
              f.type.isEmpty,
              () => _set((
                type: '',
                reason: f.reason,
                person: f.person,
                untrained: f.untrained,
              )),
            ),
            chip(
              'at_type_video',
              'Videos (${r.totals.videos})',
              f.type == 'video',
              () => _set((
                type: 'video',
                reason: f.reason,
                person: f.person,
                untrained: f.untrained,
              )),
            ),
            chip(
              'at_type_image',
              'Photos (${r.totals.photos})',
              f.type == 'image',
              () => _set((
                type: 'image',
                reason: f.reason,
                person: f.person,
                untrained: f.untrained,
              )),
            ),
            const SizedBox(width: 6),
            FilterChip(
              key: const Key('at_untrained'),
              label: const Text(
                'No training yet',
                style: TextStyle(fontSize: 12),
              ),
              selected: f.untrained,
              onSelected: (v) => _set((
                type: f.type,
                reason: f.reason,
                person: f.person,
                untrained: v,
              )),
            ),
            if (r.people.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: crm.border),
                  color: crm.surface,
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    key: const Key('at_person_filter'),
                    value: picked,
                    style: TextStyle(fontSize: 12.5, color: crm.textPrimary),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('Everyone'),
                      ),
                      for (final p in r.people)
                        DropdownMenuItem(
                          value: p.id,
                          child: Text(
                            '${p.name.isEmpty ? 'Unknown' : p.name} · ${p.roleLabel} (${p.count})',
                          ),
                        ),
                    ],
                    onChanged: (v) => _set((
                      type: f.type,
                      reason: f.reason,
                      person: v ?? '',
                      untrained: f.untrained,
                    )),
                  ),
                ),
              ),
          ],
        ),
        if (r.reasons.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              chip(
                'at_reason_all',
                'Every reason',
                f.reason.isEmpty,
                () => _set((
                  type: f.type,
                  reason: '',
                  person: f.person,
                  untrained: f.untrained,
                )),
              ),
              for (final x in r.reasons)
                chip(
                  'at_reason_${x.key}',
                  '${x.label} (${x.count})',
                  f.reason == x.key,
                  () => _set((
                    type: f.type,
                    reason: x.key,
                    person: f.person,
                    untrained: f.untrained,
                  )),
                ),
            ],
          ),
        ],
      ],
    );
  }

  List<Widget> _list(
    BuildContext context,
    CrmTheme crm,
    ArtistTrainingReport r,
    AtPeriod period,
    bool canAssign,
  ) {
    if (r.items.isEmpty) {
      final filtered = _filter != atNoFilter;
      return [
        HrCard(
          key: const Key('at_empty'),
          child: Text(
            filtered
                ? 'Nothing rejected matches these filters.'
                : r.totals.rejected == 0
                ? 'No photo or video was rejected in these days. When the Creative Director or the Artist Head rejects one from the '
                      'portfolio, it shows here with the artist and the assistant on that work.'
                : 'Nothing to show.',
            style: TextStyle(color: crm.textSecondary, height: 1.4),
          ),
        ),
      ];
    }
    return [
      for (final it in r.items)
        AtItemCard(
          item: it,
          canAssign: canAssign,
          onPlay: () => openAtItem(context, ref, it, r.items),
          onPerson: (p) => openArtistTrainingPerson(
            context,
            id: p.id,
            name: p.name,
            period: period,
          ),
          onAssign: (p) => assignArtistTraining(
            context,
            ref,
            personId: p.id,
            name: p.name,
            suggested: r.coursesFor(it.reasonKeys),
            note: atNoteFor(it),
            portfolioItemId: it.id,
          ),
        ),
      if (r.total > r.items.length)
        Padding(
          key: const Key('at_more'),
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            'Showing the latest ${r.items.length} of ${r.total} — pick a person, a reason or fewer days to see the rest.',
            style: TextStyle(fontSize: 12, color: crm.textSecondary),
          ),
        ),
    ];
  }
}
