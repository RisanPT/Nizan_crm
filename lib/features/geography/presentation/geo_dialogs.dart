import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/crm_theme.dart';
import 'package:nizan_crm/features/geography/data/geography_models.dart';
import 'package:nizan_crm/features/geography/services/geography_service.dart';

/// "Kerala North (Kerala)" — a place with the one above it, so two of the same name can be told apart.
String geoPickLabel(GeoTree tree, GeoNode n) {
  final p = tree.parentOf(n.id);
  return p == null ? n.name : '${n.name} (${p.name})';
}

List<GeoNode> _sorted(List<GeoNode> list) => [...list]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

/// Add a place, or rename / move / (de)activate one. → true when saved.
Future<bool> showGeoLevelDialog(BuildContext context, {required GeoLevel level, required GeoTree tree, GeoNode? node, String parentId = ''}) async =>
    await showDialog<bool>(context: context, builder: (_) => _LevelDialog(level: level, tree: tree, node: node, parentId: parentId)) ?? false;

class _LevelDialog extends ConsumerStatefulWidget {
  const _LevelDialog({required this.level, required this.tree, this.node, this.parentId = ''});
  final GeoLevel level;
  final GeoTree tree;
  final GeoNode? node;
  final String parentId;

  @override
  ConsumerState<_LevelDialog> createState() => _LevelDialogState();
}

class _LevelDialogState extends ConsumerState<_LevelDialog> {
  late final _name = TextEditingController(text: widget.node?.name ?? '');
  late String _parent = widget.node != null ? (widget.tree.parentOf(widget.node!.id)?.id ?? '') : widget.parentId;
  late bool _active = widget.node?.isActive ?? true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final parentLevel = widget.level.parent;
    if (name.isEmpty) return setState(() => _error = 'Enter the ${widget.level.label.toLowerCase()}\'s name.');
    if (parentLevel != null && _parent.isEmpty) return setState(() => _error = 'Choose the ${parentLevel.label.toLowerCase()} it is in.');
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(geographyServiceProvider).saveLevel(widget.level, id: widget.node?.id, name: name, status: _active ? 'active' : 'inactive', parentId: _parent);
      refreshGeography(ref);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final parentLevel = widget.level.parent;
    final parents = parentLevel == null ? const <GeoNode>[] : _sorted(widget.tree.all(parentLevel));
    final editing = widget.node != null;
    return AlertDialog(
      title: Text(editing ? 'Edit ${widget.node!.name}' : 'Add ${widget.level.label.toLowerCase()}'),
      content: SizedBox(
        width: 420,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            key: const Key('geo_level_name'),
            controller: _name,
            autofocus: !editing,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: '${widget.level.label} name', border: const OutlineInputBorder()),
            onSubmitted: (_) => _save(),
          ),
          if (parentLevel != null) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: const Key('geo_level_parent'),
              initialValue: parents.any((p) => p.id == _parent) ? _parent : null,
              isExpanded: true,
              decoration: InputDecoration(labelText: 'In ${parentLevel.label.toLowerCase()}', border: const OutlineInputBorder()),
              items: [for (final p in parents) DropdownMenuItem(value: p.id, child: Text(geoPickLabel(widget.tree, p), overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setState(() => _parent = v ?? ''),
            ),
          ],
          const SizedBox(height: 8),
          SwitchListTile(
            key: const Key('geo_level_active'),
            contentPadding: EdgeInsets.zero,
            value: _active,
            onChanged: (v) => setState(() => _active = v),
            title: const Text('Active'),
            subtitle: Text(_active ? 'Shown on forms and in prices' : 'Kept for old records, hidden from new ones', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
          ),
          if (editing && widget.level == GeoLevel.district && parentLevel != null)
            Text('Moving a district moves all its pincodes with it.', style: TextStyle(fontSize: 12, color: crm.textSecondary)),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, key: const Key('geo_level_error'), style: TextStyle(color: crm.destructive, fontWeight: FontWeight.w600)),
          ],
        ]),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(false), child: const Text('Cancel')),
        FilledButton(key: const Key('geo_level_save'), onPressed: _saving ? null : _save, child: Text(_saving ? 'Saving…' : 'Save')),
      ],
    );
  }
}

/// Add a pincode to a district, or change one. → true when saved.
Future<bool> showPincodeDialog(BuildContext context, {required GeoTree tree, required String districtId, GeoPincodeRow? row}) async =>
    await showDialog<bool>(context: context, builder: (_) => _PincodeDialog(tree: tree, districtId: districtId, row: row)) ?? false;

class _PincodeDialog extends ConsumerStatefulWidget {
  const _PincodeDialog({required this.tree, required this.districtId, this.row});
  final GeoTree tree;
  final String districtId;
  final GeoPincodeRow? row;

  @override
  ConsumerState<_PincodeDialog> createState() => _PincodeDialogState();
}

class _PincodeDialogState extends ConsumerState<_PincodeDialog> {
  late final _code = TextEditingController(text: widget.row?.code ?? '');
  late String _district = widget.districtId;
  late bool _active = widget.row?.isActive ?? true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final code = _code.text.trim();
    if (!RegExp(r'^[1-9]\d{5}$').hasMatch(code)) return setState(() => _error = 'A pincode is 6 digits.');
    if (_district.isEmpty) return setState(() => _error = 'Choose its district.');
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(geographyServiceProvider).savePincode(id: widget.row?.id, code: code, districtId: _district, status: _active ? 'active' : 'inactive');
      refreshGeography(ref);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final crm = context.crmColors;
    final districts = _sorted(widget.tree.all(GeoLevel.district));
    return AlertDialog(
      title: Text(widget.row == null ? 'Add pincode' : 'Edit ${widget.row!.code}'),
      content: SizedBox(
        width: 420,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            key: const Key('geo_pin_code'),
            controller: _code,
            autofocus: widget.row == null,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
            decoration: const InputDecoration(labelText: 'Pincode', border: OutlineInputBorder()),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: const Key('geo_pin_district'),
            initialValue: districts.any((d) => d.id == _district) ? _district : null,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'District', border: OutlineInputBorder()),
            items: [for (final d in districts) DropdownMenuItem(value: d.id, child: Text(geoPickLabel(widget.tree, d), overflow: TextOverflow.ellipsis))],
            onChanged: (v) => setState(() => _district = v ?? ''),
          ),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: _active, onChanged: (v) => setState(() => _active = v), title: const Text('Active')),
          if (_error != null) Text(_error!, key: const Key('geo_pin_error'), style: TextStyle(color: crm.destructive, fontWeight: FontWeight.w600)),
        ]),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(false), child: const Text('Cancel')),
        FilledButton(key: const Key('geo_pin_save'), onPressed: _saving ? null : _save, child: Text(_saving ? 'Saving…' : 'Save')),
      ],
    );
  }
}

/// Choose a district to move pincodes to. → its id, or null.
Future<String?> pickGeoDistrict(BuildContext context, {required GeoTree tree, required String title, String exceptId = ''}) {
  final districts = _sorted(tree.all(GeoLevel.district)).where((d) => d.id != exceptId && d.isActive).toList();
  return showDialog<String>(
    context: context,
    builder: (ctx) {
      var picked = '';
      return StatefulBuilder(builder: (ctx, setState) {
        return AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 420,
            child: DropdownButtonFormField<String>(
              key: const Key('geo_move_district'),
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'District', border: OutlineInputBorder()),
              items: [for (final d in districts) DropdownMenuItem(value: d.id, child: Text(geoPickLabel(tree, d), overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setState(() => picked = v ?? ''),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
            FilledButton(key: const Key('geo_move_ok'), onPressed: picked.isEmpty ? null : () => Navigator.of(ctx).pop(picked), child: const Text('Move')),
          ],
        );
      });
    },
  );
}

/// Yes / no before a change. → true for yes.
Future<bool> confirmGeo(BuildContext context, {required String title, required String message, required String action, bool danger = false}) async {
  final crm = context.crmColors;
  return await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: SizedBox(width: 420, child: Text(message)),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
            FilledButton(
              key: const Key('geo_confirm'),
              style: danger ? FilledButton.styleFrom(backgroundColor: crm.destructive) : null,
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;
}

/// The server's reason a change was refused (a place still in use…), in a dialog of its own so it can be read in full.
Future<void> showGeoRefusal(BuildContext context, Object error, {String title = 'Not done'}) => showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SizedBox(width: 420, child: Text(friendlyErrorMessage(error), key: const Key('geo_refusal'))),
        actions: [FilledButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK'))],
      ),
    );

/// Delete a place after asking. A place still in use is refused by the server — its reason is shown. → true when deleted.
Future<bool> deleteGeoNode(BuildContext context, WidgetRef ref, GeoNode node) async {
  final yes = await confirmGeo(
    context,
    title: 'Delete ${node.name}?',
    message: 'This removes the ${node.level.label.toLowerCase()} for good. A place that pincodes, bookings, prices or teams still use can\'t be deleted — make it inactive instead.',
    action: 'Delete',
    danger: true,
  );
  if (!yes || !context.mounted) return false;
  try {
    await ref.read(geographyServiceProvider).deleteLevel(node.level, node.id);
    refreshGeography(ref);
    if (context.mounted) showSuccessSnackBar(context, '${node.name} deleted');
    return true;
  } catch (e) {
    if (context.mounted) await showGeoRefusal(context, e, title: '${node.name} can\'t be deleted');
    return false;
  }
}
