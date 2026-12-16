import 'package:flutter/material.dart';

import 'package:nizan_crm/features/hr/assets/data/employee_asset_models.dart';

// Category-specific fields of the Issue / Edit asset forms (2026-12-14):
//   laptop / desktop → brand, model, charger model, accessories
//   phone / tablet   → brand, model, IMEI 1, IMEI 2, accessories
//   SIM              → mobile number, operator, IMEI (1/2), SIM card no., phone it is in
//   kit / uniform / other → quantity (kit also accessories)

/// The editable values behind [AssetDetailFields] for one item.
class AssetDetailsDraft {
  final brand = TextEditingController();
  final model = TextEditingController();
  final charger = TextEditingController();
  final imei1 = TextEditingController();
  final imei2 = TextEditingController();
  final simNumber = TextEditingController();
  final simCardNo = TextEditingController();
  final quantity = TextEditingController(text: '1');
  final otherAccessories = TextEditingController();
  String simOperator = '';
  final List<String> accessories = [];

  /// SIM → an existing phone/tablet id, or 'row:N' (N = row uid) for a phone being issued
  /// in the same dialog. '' = not linked.
  String linkedAssetId = '';

  AssetDetailsDraft();

  factory AssetDetailsDraft.from(EmployeeAsset a) {
    final d = AssetDetailsDraft();
    d.brand.text = a.brand;
    d.model.text = a.model;
    d.charger.text = a.chargerModel;
    d.imei1.text = a.imei1;
    d.imei2.text = a.imei2;
    d.simNumber.text = a.simNumber;
    d.simCardNo.text = a.simCardNo;
    d.quantity.text = '${a.quantity}';
    d.simOperator = a.simOperator;
    d.linkedAssetId = a.linkedAssetId;
    final options = assetAccessoryOptions(a.category).map((s) => s.toLowerCase()).toSet();
    d.accessories.addAll(a.accessories.where((s) => options.contains(s.toLowerCase())));
    d.otherAccessories.text = a.accessories.where((s) => !options.contains(s.toLowerCase())).join(', ');
    return d;
  }

  void dispose() {
    for (final c in [brand, model, charger, imei1, imei2, simNumber, simCardNo, quantity, otherAccessories]) {
      c.dispose();
    }
  }

  /// Ticked + typed accessories, de-duplicated, ticked ones limited to the
  /// category's options (so switching category drops stale ticks).
  List<String> allAccessories(String category) {
    final options = assetAccessoryOptions(category);
    final out = <String>[];
    void add(String s) {
      final t = s.trim();
      if (t.isNotEmpty && !out.any((x) => x.toLowerCase() == t.toLowerCase())) out.add(t);
    }

    for (final o in options) {
      if (accessories.any((a) => a.toLowerCase() == o.toLowerCase())) add(o);
    }
    otherAccessories.text.split(',').forEach(add);
    return out;
  }

  /// Body fields for the API. Fields that don't belong to [category] are sent
  /// empty, so changing a record's category clears them.
  Map<String, dynamic> toJson(String category) {
    String t(TextEditingController c, bool keep) => keep ? c.text.trim() : '';
    final bm = assetHasBrandModel(category);
    final sim = assetIsSim(category);
    final imei = assetHasImei(category);
    return {
      'brand': t(brand, bm),
      'model': t(model, bm),
      'chargerModel': t(charger, assetHasCharger(category)),
      'imei1': t(imei1, imei),
      'imei2': t(imei2, imei),
      'simNumber': t(simNumber, sim),
      'simOperator': sim ? simOperator.trim() : '',
      'simCardNo': t(simCardNo, sim),
      'accessories': assetHasAccessories(category) ? allAccessories(category) : <String>[],
      'quantity': assetHasQuantity(category) ? (int.tryParse(quantity.text.trim()) ?? 1).clamp(1, 999) : 1,
    };
  }

  String autoName(String category) => buildEmployeeAssetName(category,
      brand: brand.text, model: model.text, simOperator: simOperator, simNumber: simNumber.text);

  /// First problem with the typed values, or null (mirrors backend checks).
  String? validate(String category) {
    if (assetHasImei(category)) {
      for (final (label, c) in [('IMEI 1', imei1), ('IMEI 2', imei2)]) {
        final s = c.text.replaceAll(RegExp(r'[\s-]'), '');
        if (s.isNotEmpty && !RegExp(r'^\d{14,17}$').hasMatch(s)) return '$label should be 15 digits';
      }
    }
    if (assetIsSim(category)) {
      final s = simNumber.text.replaceAll(RegExp(r'[\s()-]'), '');
      if (s.isNotEmpty && !RegExp(r'^\+?\d{10,13}$').hasMatch(s)) return 'SIM mobile number should be 10 digits';
    }
    return null;
  }
}

/// The fields for [category], laid out in a Wrap. [phoneOptions] feeds the
/// SIM's "In phone" picker as (id, label) pairs.
class AssetDetailFields extends StatelessWidget {
  const AssetDetailFields({
    super.key,
    required this.category,
    required this.draft,
    required this.onChanged,
    this.phoneOptions = const [],
    this.enabled = true,
  });
  final String category;
  final AssetDetailsDraft draft;
  final VoidCallback onChanged;
  final List<(String, String)> phoneOptions;
  final bool enabled;

  Widget _field(TextEditingController c, String label, {double width = 180, TextInputType? keyboard, String? hint}) {
    return SizedBox(
      width: width,
      child: TextField(
        controller: c,
        enabled: enabled,
        keyboardType: keyboard,
        onChanged: (_) => onChanged(),
        decoration: InputDecoration(labelText: label, hintText: hint, isDense: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = draft;
    final fields = <Widget>[
      if (assetHasBrandModel(category)) ...[
        _field(d.brand, 'Brand', hint: category == 'phone' ? 'e.g. Vivo' : 'e.g. HP'),
        _field(d.model, 'Model', hint: category == 'phone' ? 'e.g. V25 Pro' : 'e.g. Pavilion 15'),
      ],
      if (assetHasCharger(category)) _field(d.charger, 'Charger model'),
      if (assetHasImei(category) && !assetIsSim(category)) ...[
        _field(d.imei1, 'IMEI 1', keyboard: TextInputType.number),
        _field(d.imei2, 'IMEI 2 (dual SIM)', keyboard: TextInputType.number),
      ],
      if (assetIsSim(category)) ...[
        _field(d.simNumber, 'Mobile number *', keyboard: TextInputType.phone),
        SizedBox(
          width: 150,
          child: DropdownButtonFormField<String>(
            initialValue: kSimOperators.contains(d.simOperator) ? d.simOperator : null,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Operator', isDense: true),
            items: kSimOperators.map((o) => DropdownMenuItem(value: o, child: Text(o))).toList(),
            onChanged: enabled
                ? (v) {
                    d.simOperator = v ?? '';
                    onChanged();
                  }
                : null,
          ),
        ),
        _field(d.imei1, 'IMEI', keyboard: TextInputType.number),
        _field(d.imei2, 'IMEI 2 (if two)', keyboard: TextInputType.number),
        _field(d.simCardNo, 'SIM card no. (optional)'),
        SizedBox(
          width: 260,
          child: DropdownButtonFormField<String>(
            initialValue: phoneOptions.any((p) => p.$1 == d.linkedAssetId) ? d.linkedAssetId : '',
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'In phone', isDense: true),
            items: [
              const DropdownMenuItem(value: '', child: Text('— Not linked —')),
              for (final (id, label) in phoneOptions)
                DropdownMenuItem(value: id, child: Text(label, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: enabled
                ? (v) {
                    d.linkedAssetId = v ?? '';
                    onChanged();
                  }
                : null,
          ),
        ),
      ],
      if (assetHasQuantity(category)) _field(d.quantity, 'Quantity', width: 100, keyboard: TextInputType.number),
    ];
    final options = assetAccessoryOptions(category);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      if (fields.isNotEmpty) Wrap(spacing: 10, runSpacing: 8, children: fields),
      if (assetHasAccessories(category)) ...[
        const SizedBox(height: 10),
        const Text('Accessories given with it', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Wrap(spacing: 6, runSpacing: 4, children: [
          for (final o in options)
            FilterChip(
              label: Text(o, style: const TextStyle(fontSize: 12)),
              visualDensity: VisualDensity.compact,
              selected: d.accessories.any((a) => a.toLowerCase() == o.toLowerCase()),
              onSelected: !enabled
                  ? null
                  : (on) {
                      d.accessories.removeWhere((a) => a.toLowerCase() == o.toLowerCase());
                      if (on) d.accessories.add(o);
                      onChanged();
                    },
            ),
        ]),
        const SizedBox(height: 6),
        _field(d.otherAccessories, 'Other accessories (comma separated)', width: 320, hint: 'e.g. Laptop stand, USB hub'),
      ],
    ]);
  }
}
