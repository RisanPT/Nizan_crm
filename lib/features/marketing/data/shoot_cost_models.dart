// A shoot's Cost & Approval (backend utils/shootCost.js, controllers/shootCostController.js): the cost = the vendors' agreed amounts +
// the other cost lines. It goes to the Finance Head; a shoot with a cost goes into production only once it was approved.

int _i(dynamic v) => (v as num?)?.toInt() ?? 0;
String _s(dynamic v) => v?.toString() ?? '';
bool _b(dynamic v) => v == true;
DateTime? _dt(dynamic v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
Map<String, dynamic> _m(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> _l(dynamic v) => ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

/// What a cost line is for, in the order the form lists them.
const kShootCostCategories = [
  ('studio', 'Studio / location'),
  ('travel', 'Travel'),
  ('food', 'Food'),
  ('props', 'Props & decor'),
  ('wardrobe', 'Costume & jewellery'),
  ('talent', 'Models & talent'),
  ('celebrity_fee', 'Celebrity fee'),
  ('equipment', 'Equipment hire'),
  ('editing', 'Editing'),
  ('other', 'Other'),
];
String shootCostCategoryLabel(String key) => kShootCostCategories.firstWhere((c) => c.$1 == key, orElse: () => (key, 'Other')).$2;

/// Where a shoot's cost stands — a short label for a chip (the server's longer one is [ShootCost.label]).
const kShootCostStateChips = {
  'draft': 'Cost not sent',
  'pending': 'Cost waiting',
  'returned': 'Cost sent back',
  'approved': 'Cost approved',
  'over': 'Over approved cost',
};

class ShootCostLine {
  const ShootCostLine({required this.category, this.label = '', required this.amount});
  final String category, label;
  final int amount;
  String get categoryLabel => shootCostCategoryLabel(category);
  factory ShootCostLine.fromJson(Map<String, dynamic> j) => ShootCostLine(category: _s(j['category']).isEmpty ? 'other' : _s(j['category']), label: _s(j['label']), amount: _i(j['amount']));
  Map<String, dynamic> toJson() => {'category': category, 'label': label, 'amount': amount};
}

/// One step of the cost's story: sent, a change sent, approved, sent back, withdrawn.
class ShootCostEvent {
  const ShootCostEvent({this.at, this.byName = '', required this.action, this.label = '', this.amount = 0, this.note = ''});
  final DateTime? at;
  final String byName, action, label, note;
  final int amount;
  factory ShootCostEvent.fromJson(Map<String, dynamic> j) => ShootCostEvent(at: _dt(j['at']), byName: _s(j['byName']), action: _s(j['action']), label: _s(j['label']), amount: _i(j['amount']), note: _s(j['note']));
}

class ShootCostDecision {
  const ShootCostDecision({this.at, this.byName = '', this.note = '', this.amount = 0, this.approved = false});
  final DateTime? at;
  final String byName, note;
  final int amount;
  final bool approved;
  factory ShootCostDecision.fromJson(Map<String, dynamic> j) => ShootCostDecision(at: _dt(j['at']), byName: _s(j['byName']), note: _s(j['note']), amount: _i(j['amount']), approved: _b(j['approved']));
}

/// The shoot's Cost & Approval.
class ShootCost {
  const ShootCost({
    this.state = 'none',
    this.label = 'No cost',
    this.total = 0,
    this.vendors = 0,
    this.other = 0,
    this.approved = 0,
    this.asked = 0,
    this.lines = const [],
    this.requestedAt,
    this.requestedByName = '',
    this.changeReason = '',
    this.decision,
    this.history = const [],
    this.mayProduce = true,
    this.unapprovedProduction = false,
    this.canSend = false,
    this.needsReason = false,
  });

  /// none · draft (not sent) · pending (with the Finance Head) · returned (sent back) · approved · over (grew past the approved amount)
  final String state, label;
  final int total, vendors, other, approved, asked;
  final List<ShootCostLine> lines;
  final DateTime? requestedAt;
  final String requestedByName, changeReason;
  final ShootCostDecision? decision;
  final List<ShootCostEvent> history;

  /// May go into production: no cost, or a cost approved once (its approved amount is the limit).
  final bool mayProduce;

  /// In production (work was logged) while the cost was never approved.
  final bool unapprovedProduction;
  final bool canSend;

  /// Sending is a change to an approved cost: it needs a reason.
  final bool needsReason;

  bool get waiting => state == 'pending';

  factory ShootCost.fromJson(Map<String, dynamic> j) => ShootCost(
        state: _s(j['state']).isEmpty ? 'none' : _s(j['state']),
        label: _s(j['label']),
        total: _i(j['total']),
        vendors: _i(j['vendors']),
        other: _i(j['other']),
        approved: _i(j['approved']),
        asked: _i(j['asked']),
        lines: _l(j['lines']).map(ShootCostLine.fromJson).toList(),
        requestedAt: _dt(j['requestedAt']),
        requestedByName: _s(j['requestedByName']),
        changeReason: _s(j['changeReason']),
        decision: j['decision'] is Map ? ShootCostDecision.fromJson(_m(j['decision'])) : null,
        history: _l(j['history']).map(ShootCostEvent.fromJson).toList(),
        mayProduce: j['mayProduce'] != false,
        unapprovedProduction: _b(j['unapprovedProduction']),
        canSend: _b(j['canSend']),
        needsReason: _b(j['needsReason']),
      );
}

/// A vendor line as the Finance Head sees it on a waiting shoot.
class PendingShootVendor {
  const PendingShootVendor({required this.name, this.type = '', this.service = '', this.amount = 0});
  final String name, type, service;
  final int amount;
  factory PendingShootVendor.fromJson(Map<String, dynamic> j) => PendingShootVendor(name: _s(j['name']), type: _s(j['type']), service: _s(j['service']), amount: _i(j['amount']));
}

/// A shoot's cost waiting for the Finance Head (Finance → Project budgets → Marketing shoots).
class PendingShootCost {
  const PendingShootCost({
    required this.id,
    required this.title,
    this.brand = 'main',
    this.category = '',
    this.shootDate = '',
    this.status = '',
    this.location = '',
    this.celebrities = const [],
    this.asked = 0,
    this.approved = 0,
    this.isChange = false,
    this.changeReason = '',
    this.requestedByName = '',
    this.requestedAt,
    this.vendorsTotal = 0,
    this.otherTotal = 0,
    this.vendors = const [],
    this.lines = const [],
    this.inProduction = false,
    this.canDecide = false,
  });
  final String id, title, brand, category, shootDate, status, location, changeReason, requestedByName;
  final List<String> celebrities;
  final int asked, approved, vendorsTotal, otherTotal;
  final bool isChange, inProduction, canDecide;
  final DateTime? requestedAt;
  final List<PendingShootVendor> vendors;
  final List<ShootCostLine> lines;

  factory PendingShootCost.fromJson(Map<String, dynamic> j) => PendingShootCost(
        id: _s(j['id']),
        title: _s(j['title']),
        brand: _s(j['brand']).isEmpty ? 'main' : _s(j['brand']),
        category: _s(j['category']),
        shootDate: _s(j['shootDate']),
        status: _s(j['status']),
        location: _s(j['location']),
        celebrities: ((j['celebrities'] as List?) ?? const []).map(_s).toList(),
        asked: _i(j['asked']),
        approved: _i(j['approved']),
        isChange: _b(j['isChange']),
        changeReason: _s(j['changeReason']),
        requestedByName: _s(j['requestedByName']),
        requestedAt: _dt(j['requestedAt']),
        vendorsTotal: _i(j['vendorsTotal']),
        otherTotal: _i(j['otherTotal']),
        vendors: _l(j['vendors']).map(PendingShootVendor.fromJson).toList(),
        lines: _l(j['lines']).map(ShootCostLine.fromJson).toList(),
        inProduction: _b(j['inProduction']),
        canDecide: _b(j['canDecide']),
      );
}
