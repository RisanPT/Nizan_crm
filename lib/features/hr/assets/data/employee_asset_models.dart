// Employee asset models — mirror backend/models/EmployeeAsset.js.
// (Not the finance fixed-asset register.)

// 'desktop' and 'tablet' added 2026-12-14.
const kEmployeeAssetCategories = <String>['laptop', 'desktop', 'phone', 'tablet', 'sim', 'kit', 'uniform', 'id_card', 'other'];

/// Which detail fields the Issue / Edit form shows for a category (2026-12-14).
bool assetHasBrandModel(String c) => const ['laptop', 'desktop', 'phone', 'tablet'].contains(c);
bool assetHasCharger(String c) => const ['laptop', 'desktop'].contains(c);
// SIM: IMEI of the phone slot it is used in (2026-12-14, as in the office SIM sheet).
bool assetHasImei(String c) => const ['phone', 'tablet', 'sim'].contains(c);
bool assetHasAccessories(String c) => const ['laptop', 'desktop', 'phone', 'tablet', 'kit'].contains(c);
bool assetHasQuantity(String c) => const ['kit', 'uniform', 'other'].contains(c);
bool assetIsSim(String c) => c == 'sim';

/// Tick-boxes offered per category; HR can also type any other accessory.
List<String> assetAccessoryOptions(String c) {
  switch (c) {
    case 'laptop':
      return const ['Charger', 'Mouse', 'Bag', 'Keyboard', 'Headphone'];
    case 'desktop':
      return const ['Keyboard', 'Mouse', 'Monitor', 'Power cable', 'Headphone'];
    case 'phone':
      return const ['Charger', 'Cable', 'Earphones', 'Cover'];
    case 'tablet':
      return const ['Charger', 'Cable', 'Cover', 'Stylus'];
    case 'kit':
      return const ['Charger', 'Battery', 'Bag', 'Memory card'];
    default:
      return const [];
  }
}

const kSimOperators = <String>['Jio', 'VI', 'Airtel', 'BSNL', 'Jio & VI'];

/// Item name from the details, used when HR leaves "Item" empty
/// (same rule as backend utils/employeeAssetFields.js buildAssetName).
String buildEmployeeAssetName(String category, {String brand = '', String model = '', String simOperator = '', String simNumber = ''}) {
  final bm = [brand.trim(), model.trim()].where((s) => s.isNotEmpty).join(' ');
  String withWord(String w) => bm.isEmpty ? '' : (bm.toLowerCase().endsWith(' $w') ? bm : '$bm $w');
  switch (category) {
    case 'sim':
      return ['SIM', simOperator.trim(), simNumber.replaceAll(RegExp(r'[\s()-]'), '')].where((s) => s.isNotEmpty).join(' · ');
    case 'laptop':
      return withWord('laptop');
    case 'desktop':
      return withWord('desktop');
    case 'tablet':
      return withWord('tablet');
    default:
      return bm;
  }
}
const kEmployeeAssetStatuses = <String>['issued', 'returned', 'lost'];

String employeeAssetCategoryLabel(String c) {
  switch (c) {
    case 'laptop':
      return 'Laptop';
    case 'desktop':
      return 'Desktop';
    case 'phone':
      return 'Phone';
    case 'tablet':
      return 'Tablet';
    case 'kit':
      return 'Kit';
    case 'uniform':
      return 'Uniform';
    case 'id_card':
      return 'ID card';
    case 'sim':
      return 'SIM';
    default:
      return 'Other';
  }
}

String employeeAssetStatusLabel(String s) {
  switch (s) {
    case 'issued':
      return 'Issued';
    case 'returned':
      return 'Returned';
    case 'lost':
      return 'Lost';
    default:
      return s;
  }
}

DateTime? _date(dynamic v) => (v == null || v == '') ? null : DateTime.tryParse(v.toString())?.toLocal();
String _s(dynamic v) => v?.toString() ?? '';
List<String> _list(dynamic v) => v is List ? v.map((e) => e.toString()).where((e) => e.isNotEmpty).toList() : const [];

class EmployeeAsset {
  final String id;
  final String employeeId;
  final String employeeName;
  final String department;
  final String item;
  final String category;
  final String serialNo;
  // Category details (2026-12-14).
  final String brand;
  final String model;
  final String chargerModel;
  final String imei1;
  final String imei2;
  final String simNumber;
  final String simOperator;
  final String simCardNo;
  final String linkedAssetId; // SIM → phone/tablet record
  final List<String> accessories;
  final int quantity;
  final List<String> missingAccessories;
  final DateTime? issuedOn;
  final String issuedByName;
  final String condition;
  final DateTime? returnedOn;
  final String returnedToName;
  final String returnCondition;
  final String notes;
  final String status; // issued | returned | lost

  const EmployeeAsset({
    required this.id,
    this.employeeId = '',
    this.employeeName = '',
    this.department = '',
    this.item = '',
    this.category = 'other',
    this.serialNo = '',
    this.brand = '',
    this.model = '',
    this.chargerModel = '',
    this.imei1 = '',
    this.imei2 = '',
    this.simNumber = '',
    this.simOperator = '',
    this.simCardNo = '',
    this.linkedAssetId = '',
    this.accessories = const [],
    this.quantity = 1,
    this.missingAccessories = const [],
    this.issuedOn,
    this.issuedByName = '',
    this.condition = '',
    this.returnedOn,
    this.returnedToName = '',
    this.returnCondition = '',
    this.notes = '',
    this.status = 'issued',
  });

  bool get isIssued => status == 'issued';

  /// Category details as short labels, e.g. ["IMEI 8628…", "Charger, Mouse"].
  List<String> get detailParts => [
        if (model.isNotEmpty && !item.toLowerCase().contains(model.toLowerCase())) model,
        if (quantity > 1) 'Qty $quantity',
        if (imei1.isNotEmpty) 'IMEI $imei1',
        if (imei2.isNotEmpty) 'IMEI 2 $imei2',
        if (simNumber.isNotEmpty && !item.contains(simNumber)) simNumber,
        if (simOperator.isNotEmpty && !item.contains(simOperator)) simOperator,
        if (simCardNo.isNotEmpty) 'SIM card $simCardNo',
        if (chargerModel.isNotEmpty) 'Charger $chargerModel',
      ];

  factory EmployeeAsset.fromJson(Map<String, dynamic> j) {
    final emp = j['employeeId'];
    final empMap = emp is Map<String, dynamic> ? emp : null;
    return EmployeeAsset(
      id: _s(j['_id'] ?? j['id']),
      employeeId: empMap != null ? _s(empMap['_id']) : _s(emp),
      employeeName: _s(empMap?['name'] ?? j['employeeName']),
      department: _s(empMap?['department'] ?? j['department']),
      item: _s(j['item']),
      category: j['category'] as String? ?? 'other',
      serialNo: _s(j['serialNo']),
      brand: _s(j['brand']),
      model: _s(j['model']),
      chargerModel: _s(j['chargerModel']),
      imei1: _s(j['imei1']),
      imei2: _s(j['imei2']),
      simNumber: _s(j['simNumber']),
      simOperator: _s(j['simOperator']),
      simCardNo: _s(j['simCardNo']),
      linkedAssetId: j['linkedAssetId'] is Map ? _s((j['linkedAssetId'] as Map)['_id']) : _s(j['linkedAssetId']),
      accessories: _list(j['accessories']),
      quantity: (j['quantity'] is num) ? (j['quantity'] as num).toInt().clamp(1, 999) : 1,
      missingAccessories: _list(j['missingAccessories']),
      issuedOn: _date(j['issuedOn']),
      issuedByName: _s(j['issuedByName']),
      condition: _s(j['condition']),
      returnedOn: _date(j['returnedOn']),
      returnedToName: _s(j['returnedToName']),
      returnCondition: _s(j['returnCondition']),
      notes: _s(j['notes']),
      status: j['status'] as String? ?? 'issued',
    );
  }
}
