import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/hr/artist_training/data/artist_training_models.dart';
import 'package:nizan_crm/features/hr/artist_training/presentation/artist_training_widgets.dart';
import 'package:nizan_crm/features/hr/artist_training/presentation/assign_training_dialog.dart';
import 'package:nizan_crm/features/hr/artist_training/service/artist_training_service.dart';
import 'package:nizan_crm/features/hr/shared/hr_ui.dart';

/// Opens one artist's / assistant's training page over the current screen.
Future<void> openArtistTrainingPerson(
  BuildContext context, {
  required String id,
  required String name,
  required AtPeriod period,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) =>
        ArtistTrainingPersonScreen(personId: id, name: name, period: period),
  ),
);

/// One artist / assistant: who she is, what was rejected (the videos, with whoever she worked with), why, her trainings and whether her
/// rejections dropped after the last one.
class ArtistTrainingPersonScreen extends ConsumerWidget {
  const ArtistTrainingPersonScreen({
    super.key,
    required this.personId,
    required this.name,
    required this.period,
  });
  final String personId, name;
  final AtPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crm = context.crmColors;
    final q = (id: personId, period: period);
    final data = ref.watch(artistTrainingPersonProvider(q));
    final access = ref.watch(effectiveAccessProvider);
    final canAssign = canAssignArtistTraining(access);
    final phone = MediaQuery.sizeOf(context).width < 700;

    return Scaffold(
      key: const Key('at_person_screen'),
      backgroundColor: crm.background,
      appBar: AppBar(
        title: Text('$name — training', overflow: TextOverflow.ellipsis),
      ),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AppErrorView(
          error: e,
          onRetry: () => ref.invalidate(artistTrainingPersonProvider(q)),
        ),
        data: (d) {
          final p = d.person;
          void assign({AtItem? from}) => assignArtistTraining(
            context,
            ref,
            personId: p.id,
            name: p.name,
            suggested: d.suggested,
            note: from != null
                ? atNoteFor(from)
                : (d.reasons.isEmpty
                      ? ''
                      : 'For: ${d.reasons.take(3).map((x) => x.label).join('; ')}'),
            portfolioItemId: from?.id ?? '',
          );
          final improvement = atImprovementLine(crm, d.improvement);
          return RefreshIndicator(
            onRefresh: () async =>
                ref.invalidate(artistTrainingPersonProvider(q)),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                phone ? 12 : 24,
                16,
                phone ? 12 : 24,
                40,
              ),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1100),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // who she is, how much was rejected, where she stands
                        HrCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // full width, so the button sits at the right edge (a bare Wrap is only as wide as its children)
                              SizedBox(
                                width: double.infinity,
                                child: Wrap(
                                  spacing: 14,
                                  runSpacing: 12,
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        atAvatar(
                                          crm,
                                          p.name,
                                          p.photo,
                                          radius: 26,
                                        ),
                                        const SizedBox(width: 12),
                                        ConstrainedBox(
                                          constraints: BoxConstraints(
                                            maxWidth: phone
                                                ? MediaQuery.sizeOf(
                                                        context,
                                                      ).width -
                                                      130
                                                : 560,
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Wrap(
                                                spacing: 8,
                                                runSpacing: 4,
                                                crossAxisAlignment:
                                                    WrapCrossAlignment.center,
                                                children: [
                                                  Text(
                                                    p.name,
                                                    style:
                                                        GoogleFonts.plusJakartaSans(
                                                          fontSize: 18,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          color:
                                                              crm.textPrimary,
                                                        ),
                                                  ),
                                                  atRoleChip(crm, p),
                                                  if (!p.active)
                                                    hrStatusChip(
                                                      'Left',
                                                      crm.textSecondary,
                                                    ),
                                                ],
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                [
                                                  if (p.employeeCode.isNotEmpty)
                                                    p.employeeCode,
                                                  if (p.department.isNotEmpty)
                                                    p.department,
                                                  if (p.joined.isNotEmpty)
                                                    'Joined ${atDayText(p.joined)}',
                                                ].join(' · '),
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  color: crm.textSecondary,
                                                ),
                                              ),
                                              if (p.phone.isNotEmpty)
                                                SelectableText(
                                                  p.phone,
                                                  style: TextStyle(
                                                    fontSize: 12.5,
                                                    color: crm.textSecondary,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (canAssign && p.active)
                                      FilledButton.icon(
                                        key: const Key('at_person_assign'),
                                        onPressed: assign,
                                        icon: const Icon(
                                          Icons.add_task_rounded,
                                          size: 18,
                                        ),
                                        label: const Text('Assign training'),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                '${d.rejected} rejected in ${atDayText(d.from)} – ${atDayText(d.to)}: '
                                '${d.videos} ${d.videos == 1 ? 'video' : 'videos'}, ${d.photos} ${d.photos == 1 ? 'photo' : 'photos'}',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: crm.textPrimary,
                                ),
                              ),
                              if (d.reasons.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    for (final x in d.reasons)
                                      hrStatusChip(
                                        '${x.label} × ${x.count}',
                                        crm.destructive,
                                      ),
                                  ],
                                ),
                              ],
                              if (d.rejected > 0) ...[
                                const SizedBox(height: 10),
                                atTrainingLine(
                                  crm,
                                  AtPerson(
                                    id: p.id,
                                    name: p.name,
                                    trainingState: d.trainingState,
                                    training:
                                        d.trainingState == 'none' ||
                                            d.trainings.isEmpty
                                        ? null
                                        : d.trainings.first,
                                  ),
                                  key: const Key('at_person_state'),
                                ),
                              ],
                              if (improvement != null) ...[
                                const SizedBox(height: 6),
                                improvement,
                              ],
                              if (d.suggested.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Wrap(
                                  key: const Key('at_person_suggested'),
                                  spacing: 6,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.lightbulb_outline_rounded,
                                      size: 16,
                                      color: crm.primary,
                                    ),
                                    Text(
                                      'Suggested:',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: crm.primary,
                                      ),
                                    ),
                                    for (final c in d.suggested)
                                      hrStatusChip(c.title, crm.primary),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        _section(
                          crm,
                          'Trainings (${d.trainings.length})',
                          const Key('at_person_trainings'),
                        ),
                        if (d.trainings.isEmpty)
                          Text(
                            'No training assigned yet.',
                            style: TextStyle(color: crm.textSecondary),
                          )
                        else
                          for (final t in d.trainings)
                            Container(
                              margin: const EdgeInsets.only(bottom: 6),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: hrCardDecoration(crm),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          t.courseTitle,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: crm.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          [
                                            if (t.trainerName.isNotEmpty)
                                              'Trainer ${t.trainerName}',
                                            if (t.day.isNotEmpty)
                                              atDayText(t.day),
                                            if (t.time.isNotEmpty) t.time,
                                            if (t.notes.isNotEmpty) t.notes,
                                          ].join(' · '),
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: crm.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  // capped, not Flexible — a Flexible takes half the row and leaves the chip mid-card
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 160,
                                    ),
                                    child: hrStatusChip(
                                      t.statusLabel,
                                      t.isFinished ? crm.success : crm.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        const SizedBox(height: 18),
                        _section(
                          crm,
                          'Rejected photos & videos (${d.rejected})',
                          const Key('at_person_items'),
                        ),
                        if (d.items.isEmpty)
                          Text(
                            'Nothing was rejected in these days.',
                            style: TextStyle(color: crm.textSecondary),
                          )
                        else ...[
                          for (final it in d.items)
                            AtItemCard(
                              item: it,
                              selfId: p.id,
                              canAssign: canAssign,
                              onPlay: () =>
                                  openAtItem(context, ref, it, d.items),
                              onPerson: (x) => openArtistTrainingPerson(
                                context,
                                id: x.id,
                                name: x.name,
                                period: period,
                              ),
                              onAssign: (x) => x.id == p.id
                                  ? assign(from: it)
                                  : assignArtistTraining(
                                      context,
                                      ref,
                                      personId: x.id,
                                      name: x.name,
                                      suggested: d.suggested,
                                      note: atNoteFor(it),
                                      portfolioItemId: it.id,
                                    ),
                            ),
                          if (d.rejected > d.items.length)
                            Text(
                              'The latest ${d.items.length} of ${d.rejected}.',
                              style: TextStyle(
                                fontSize: 12,
                                color: crm.textSecondary,
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

Widget _section(CrmTheme crm, String title, Key key) => Padding(
  key: key,
  padding: const EdgeInsets.only(bottom: 8),
  child: Text(
    title,
    style: GoogleFonts.plusJakartaSans(
      fontSize: 15,
      fontWeight: FontWeight.w800,
      color: crm.textPrimary,
    ),
  ),
);
