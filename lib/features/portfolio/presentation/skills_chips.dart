import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';

/// What an artist / assistant does on a work — Makeup, Hair, Saree draping — as chips (Staff Details). Her portfolio is credited by
/// these parts: her one skill is her part on the works that do not say. HR, the Artist Head, the Creative Director and management
/// change them (each tap saves); everyone else reads them.
class PortfolioSkillsRow extends ConsumerStatefulWidget {
  const PortfolioSkillsRow({super.key, required this.employeeId, required this.skills, this.onSaved});
  final String employeeId;
  final List<String> skills;
  final ValueChanged<List<String>>? onSaved;
  @override
  ConsumerState<PortfolioSkillsRow> createState() => _PortfolioSkillsRowState();
}

class _PortfolioSkillsRowState extends ConsumerState<PortfolioSkillsRow> {
  late List<String> _skills = [...widget.skills];
  bool _busy = false;

  @override
  void didUpdateWidget(PortfolioSkillsRow old) {
    super.didUpdateWidget(old);
    if (old.employeeId != widget.employeeId) _skills = [...widget.skills];
  }

  Future<void> _toggle(String part, bool on) async {
    final next = [
      for (final (key, _) in kParts)
        if (key == part ? on : _skills.contains(key)) key,
    ];
    setState(() => _busy = true);
    try {
      final saved = await ref.read(portfolioServiceProvider).setSkills(widget.employeeId, next);
      if (!mounted) return;
      setState(() => _skills = saved);
      widget.onSaved?.call(saved);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final canEdit = ref.watch(effectiveAccessProvider).canSetArtistSkills;
    return Row(
      key: const Key('portfolio_skills'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.brush_outlined, size: 20, color: crm.textSecondary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Skills (portfolio)', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
              const SizedBox(height: 4),
              if (!canEdit)
                Text(
                  _skills.isEmpty ? 'Not set' : _skills.map(partLabel).join(', '),
                  key: const Key('portfolio_skills_text'),
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: crm.textPrimary),
                )
              else ...[
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final (key, label) in kParts)
                      FilterChip(
                        key: Key('skill_$key'),
                        label: Text(label),
                        visualDensity: VisualDensity.compact,
                        selected: _skills.contains(key),
                        onSelected: _busy ? null : (v) => _toggle(key, v),
                      ),
                  ],
                ),
                Text(
                  'Her portfolio is credited by these parts. With one skill, her works that do not say take it.',
                  style: TextStyle(fontSize: 11.5, color: crm.textSecondary),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
