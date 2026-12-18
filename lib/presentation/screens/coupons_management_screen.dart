import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../core/error/errors.dart';
import '../../core/extensions/space_extension.dart';
import '../../core/theme/crm_theme.dart';
import '../../core/models/service_package.dart';
import '../../services/coupon_service.dart';
import '../../services/package_service.dart';

/// Services → Coupons: codes Sales apply in Quotes, each a % off the package
/// price (add-ons and travel stay full price). Quotes already saved keep
/// their coupon even if it is later changed or deleted here.
class CouponsManagementScreen extends ConsumerWidget {
  const CouponsManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final crm = context.crmColors;
    final async = ref.watch(couponsProvider);

    Future<void> handleBack() async {
      final didPop = await Navigator.of(context).maybePop();
      if (!didPop && context.mounted) context.go('/services');
    }

    Future<void> openEditor([Coupon? coupon]) async {
      final saved = await showDialog<bool>(
        context: context,
        builder: (_) => _CouponDialog(coupon: coupon),
      );
      if (saved == true) ref.invalidate(couponsProvider);
    }

    Future<void> remove(Coupon c) async {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Delete ${c.code}?'),
          content: const Text(
              'Sales can no longer apply it. Quotes already saved to a lead keep it. '
              'To pause it instead, edit it and set it Inactive.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('Delete', style: TextStyle(color: crm.destructive)),
            ),
          ],
        ),
      );
      if (ok != true) return;
      try {
        await ref.read(couponServiceProvider).delete(c.id);
        ref.invalidate(couponsProvider);
      } catch (e) {
        if (context.mounted) showErrorSnackBar(context, e);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(onPressed: handleBack, icon: const Icon(Icons.arrow_back)),
            8.w,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Coupons', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                  Text(
                    'A % off the package price, applied by Sales in Quotes. Add-ons and travel stay full price.',
                    style: TextStyle(color: crm.textSecondary),
                  ),
                ],
              ),
            ),
            ElevatedButton.icon(
              key: const Key('addCoupon'),
              onPressed: () => openEditor(),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add coupon'),
            ),
          ],
        ),
        24.h,
        Expanded(
          child: async.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => AppErrorView(error: e, onRetry: () => ref.invalidate(couponsProvider)),
            data: (coupons) {
              if (coupons.isEmpty) {
                return Center(
                  child: Text('No coupons yet. Tap "Add coupon" to make one, e.g. TEAMN10 = 10% off.',
                      style: TextStyle(color: crm.textSecondary), textAlign: TextAlign.center),
                );
              }
              return ListView.separated(
                itemCount: coupons.length,
                separatorBuilder: (_, _) => 12.h,
                itemBuilder: (context, i) {
                  final c = coupons[i];
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: (c.active ? crm.success : crm.textSecondary).withValues(alpha: 0.12),
                        child: Icon(Icons.local_offer_outlined, color: c.active ? crm.success : crm.textSecondary),
                      ),
                      title: Text(c.code, style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.5)),
                      subtitle: Text([
                        '${c.percentText} off ${_pkgText(c, ref.watch(packagesProvider).value ?? const <ServicePackage>[])}',
                        if (c.description.isNotEmpty) c.description,
                        if (!c.active) 'Inactive',
                      ].join(' · ')),
                      trailing: Wrap(
                        spacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          TextButton(onPressed: () => openEditor(c), child: const Text('Edit')),
                          TextButton(
                            onPressed: () => remove(c),
                            child: Text('Delete', style: TextStyle(color: crm.destructive)),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

/// "every package", else the package names.
String _pkgText(Coupon c, List<ServicePackage> all) {
  if (c.packageIds.isEmpty) return 'every package';
  final names = [for (final p in all) if (c.packageIds.contains(p.id)) p.name.trim()];
  return names.isEmpty ? '${c.packageIds.length} package(s)' : names.join(', ');
}

class _CouponDialog extends ConsumerStatefulWidget {
  const _CouponDialog({this.coupon});
  final Coupon? coupon;

  @override
  ConsumerState<_CouponDialog> createState() => _CouponDialogState();
}

class _CouponDialogState extends ConsumerState<_CouponDialog> {
  late final _code = TextEditingController(text: widget.coupon?.code ?? '');
  late final _percent = TextEditingController(
      text: widget.coupon == null ? '' : widget.coupon!.percentText.replaceAll('%', ''));
  late final _description = TextEditingController(text: widget.coupon?.description ?? '');
  late String _status = widget.coupon?.status ?? 'active';
  late final Set<String> _pkgIds = {...?widget.coupon?.packageIds};
  late bool _onlySome = _pkgIds.isNotEmpty;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    _percent.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final code = _code.text.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '');
    final percent = double.tryParse(_percent.text.trim());
    if (!RegExp(r'^[A-Z0-9_-]{3,30}$').hasMatch(code)) {
      setState(() => _error = 'Code: 3–30 letters or numbers, no spaces (e.g. TEAMN10).');
      return;
    }
    if (percent == null || percent < 1 || percent > 100) {
      setState(() => _error = 'The % off must be between 1 and 100.');
      return;
    }
    if (_onlySome && _pkgIds.isEmpty) {
      setState(() => _error = 'Tick at least one package, or choose "All packages".');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(couponServiceProvider).save(
            id: widget.coupon?.id,
            code: code,
            percent: percent,
            description: _description.text.trim(),
            status: _status,
            packageIds: _onlySome ? _pkgIds.toList() : const [],
          );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Which packages the coupon works on: all, or the ticked ones.
  Widget _packagePicker() {
    final async = ref.watch(packagesProvider);
    final pkgs = [...(async.value ?? const <ServicePackage>[])]..sort((a, b) => a.name.compareTo(b.name));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Works on', style: Theme.of(context).textTheme.labelLarge),
        RadioGroup<bool>(
          groupValue: _onlySome,
          onChanged: (v) => setState(() => _onlySome = v ?? false),
          child: const Column(children: [
            RadioListTile<bool>(
              key: Key('couponAllPackages'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: false,
              title: Text('All packages'),
            ),
            RadioListTile<bool>(
              key: Key('couponSomePackages'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: true,
              title: Text('Only the packages I tick'),
            ),
          ]),
        ),
        if (_onlySome)
          if (async.isLoading && pkgs.isEmpty)
            const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator())
          else if (pkgs.isEmpty)
            const Text('No packages found in Services.')
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 200),
              child: SingleChildScrollView(
                child: Column(children: [
                  for (final p in pkgs)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _pkgIds.contains(p.id),
                      title: Text(p.name.trim()),
                      onChanged: (v) => setState(() => v == true ? _pkgIds.add(p.id) : _pkgIds.remove(p.id)),
                    ),
                ]),
              ),
            ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.coupon == null ? 'Add coupon' : 'Edit coupon'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
         child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('couponCode'),
              controller: _code,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9_\-]')), LengthLimitingTextInputFormatter(30)],
              decoration: const InputDecoration(labelText: 'Coupon code', hintText: 'e.g. TEAMN10'),
            ),
            12.h,
            TextField(
              key: const Key('couponPercent'),
              controller: _percent,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: '% off the package price', suffixText: '%'),
            ),
            12.h,
            TextField(
              controller: _description,
              maxLength: 200,
              decoration: const InputDecoration(labelText: 'Note (optional)', hintText: 'e.g. December wedding offer'),
            ),
            _packagePicker(),
            12.h,
            DropdownButtonFormField<String>(
              initialValue: _status,
              items: const [
                DropdownMenuItem(value: 'active', child: Text('Active — Sales can apply it')),
                DropdownMenuItem(value: 'inactive', child: Text('Inactive — paused')),
              ],
              onChanged: (v) => setState(() => _status = v ?? _status),
              decoration: const InputDecoration(labelText: 'Status'),
            ),
            if (_error != null) ...[
              12.h,
              Text(_error!, style: TextStyle(color: context.crmColors.destructive)),
            ],
          ],
         ),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
        ElevatedButton(
          key: const Key('saveCoupon'),
          onPressed: _saving ? null : _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
