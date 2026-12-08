// Portfolio Management → Celebrities and Vendors (backend controllers/marketingContactsController.js; the lists and labels mirror
// utils/marketingContacts.js).

import 'package:nizan_crm/features/marketing/data/portfolio_models.dart' show ShootAsset;

int _i(dynamic v) => (v as num?)?.toInt() ?? 0;
int? _in(dynamic v) => (v as num?)?.toInt();
String _s(dynamic v) => v?.toString() ?? '';
String? _sn(dynamic v) => v == null || v.toString().isEmpty ? null : v.toString();
Map<String, dynamic> _m(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> _l(dynamic v) => ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

const kCelebrityProfessions = [
  ('actress', 'Actress'),
  ('actor', 'Actor'),
  ('model', 'Model'),
  ('influencer', 'Influencer'),
  ('singer', 'Singer'),
  ('dancer', 'Dancer'),
  ('anchor', 'Anchor / Host'),
  ('sports', 'Sports'),
  ('other', 'Other'),
];

/// Where the relationship stands.
const kCelebrityStatuses = [
  ('prospect', 'Prospect'),
  ('in_talks', 'In talks'),
  ('active', 'Working with us'),
  ('past', 'Worked with us'),
  ('do_not_contact', 'Do not contact'),
];

const kInteractionKinds = [
  ('call', 'Call'),
  ('meeting', 'Meeting'),
  ('message', 'Message'),
  ('shoot', 'Shoot'),
  ('event', 'Event'),
  ('gift', 'Gift / PR box'),
  ('other', 'Other'),
];

const kVendorTypes = [
  ('photographer', 'Photographer'),
  ('videographer', 'Videographer'),
  ('jewellery', 'Jewellery'),
  ('costume', 'Costume'),
  ('stylist', 'Stylist'),
  ('makeup', 'Makeup'),
  ('hair', 'Hair'),
  ('location', 'Location'),
  ('decor', 'Decor'),
  ('props', 'Props'),
  ('equipment', 'Equipment'),
  ('other', 'Other'),
];

/// A vendor's rate is "₹15,000 a day" — the unit as it is read after the amount.
const kRateUnits = [
  ('per_day', 'a day'),
  ('per_shoot', 'a shoot'),
  ('per_hour', 'an hour'),
  ('per_item', 'an item'),
  ('other', 'other'),
];

/// The label of [key] in one of the lists above (the key itself when the list does not know it).
String contactLabel(List<(String, String)> list, String key) => list.firstWhere((e) => e.$1 == key, orElse: () => (key, key)).$2;

/// A shoot as a celebrity's or a vendor's page lists it.
class ContactShoot {
  const ContactShoot({required this.id, required this.title, this.shootDate = '', this.status = 'planned', this.brand = 'main', this.category = '', this.coverUrl = ''});
  final String id, title, shootDate, status, brand, category, coverUrl;
  factory ContactShoot.fromJson(Map<String, dynamic> j) => ContactShoot(id: _s(j['id']), title: _s(j['title']), shootDate: _s(j['shootDate']), status: _s(j['status']), brand: _s(j['brand']).isEmpty ? 'main' : _s(j['brand']), category: _s(j['category']), coverUrl: _s(j['coverUrl']));
}

/// A list with the number in each status (celebrities) or type (vendors), counted before the search and the chip.
class ContactList<T> {
  const ContactList({this.counts = const {}, this.items = const []});
  final Map<String, int> counts;
  final List<T> items;
  int count(String key) => counts[key] ?? 0;
}

/// The search, the chip (a status or a type; 'all') and whether the archived ones are shown.
class ContactsQuery {
  const ContactsQuery({this.q = '', this.filter = 'all', this.archived = false});
  final String q, filter;
  final bool archived;
  ContactsQuery copyWith({String? q, String? filter, bool? archived}) => ContactsQuery(q: q ?? this.q, filter: filter ?? this.filter, archived: archived ?? this.archived);
  @override
  bool operator ==(Object other) => other is ContactsQuery && other.q == q && other.filter == filter && other.archived == archived;
  @override
  int get hashCode => Object.hash(q, filter, archived);
}

class CelebrityRow {
  const CelebrityRow({
    required this.id, required this.name, this.profession = 'other', this.professionLabel = '', this.city = '', this.instagram = '', this.followers, this.photoUrl = '', this.managerName = '',
    this.managerPhone = '', this.managerEmail = '', this.feeMin, this.feeMax, this.feeText = '', this.status = 'prospect', this.statusLabel = '', this.notes = '', this.archived = false, this.shoots = 0,
    this.lastShoot, this.portfolio = 0, this.lastContact, this.interactionCount = 0,
  });
  final String id, name, profession, professionLabel, city, instagram, photoUrl, managerName, managerPhone, managerEmail, feeText, status, statusLabel, notes;
  final int? followers, feeMin, feeMax;
  final bool archived;

  /// Shoots that name them (not cancelled), the latest one's day, and the gallery items of those shoots — their portfolio.
  final int shoots, portfolio, interactionCount;
  final String? lastShoot, lastContact;

  factory CelebrityRow.fromJson(Map<String, dynamic> j) => CelebrityRow(
        id: _s(j['id']),
        name: _s(j['name']),
        profession: _s(j['profession']).isEmpty ? 'other' : _s(j['profession']),
        professionLabel: _s(j['professionLabel']).isEmpty ? contactLabel(kCelebrityProfessions, _s(j['profession'])) : _s(j['professionLabel']),
        city: _s(j['city']),
        instagram: _s(j['instagram']),
        followers: _in(j['followers']),
        photoUrl: _s(j['photoUrl']),
        managerName: _s(j['managerName']),
        managerPhone: _s(j['managerPhone']),
        managerEmail: _s(j['managerEmail']),
        feeMin: _in(j['feeMin']),
        feeMax: _in(j['feeMax']),
        feeText: _s(j['feeText']),
        status: _s(j['status']).isEmpty ? 'prospect' : _s(j['status']),
        statusLabel: _s(j['statusLabel']).isEmpty ? contactLabel(kCelebrityStatuses, _s(j['status'])) : _s(j['statusLabel']),
        notes: _s(j['notes']),
        archived: j['archived'] == true,
        shoots: _i(j['shoots']),
        lastShoot: _sn(j['lastShoot']),
        portfolio: _i(j['portfolio']),
        lastContact: _sn(j['lastContact']),
        interactionCount: _i(j['interactionCount']),
      );
}

/// One contact with a celebrity (or their manager): the day, what kind, what happened, who wrote it.
class CelebrityInteraction {
  const CelebrityInteraction({required this.key, this.date = '', this.kind = 'other', this.kindLabel = '', this.note = '', this.byName = '', this.mine = false});
  final String key, date, kind, kindLabel, note, byName;

  /// Written by this login (the writer or a manager may remove it).
  final bool mine;
  factory CelebrityInteraction.fromJson(Map<String, dynamic> j) => CelebrityInteraction(
        key: _s(j['key']),
        date: _s(j['date']),
        kind: _s(j['kind']),
        kindLabel: _s(j['kindLabel']).isEmpty ? contactLabel(kInteractionKinds, _s(j['kind'])) : _s(j['kindLabel']),
        note: _s(j['note']),
        byName: _s(j['byName']),
        mine: j['mine'] == true,
      );
}

class CelebrityDetail {
  const CelebrityDetail({required this.row, this.shootList = const [], this.assets = const [], this.interactions = const [], this.canDelete = false, this.canManage = false});
  final CelebrityRow row;

  /// Every shoot that names them, newest first (cancelled ones too, marked so).
  final List<ContactShoot> shootList;

  /// Their portfolio: the gallery items of those shoots, finals first (up to 60; [CelebrityRow.portfolio] is the whole number).
  final List<ShootAsset> assets;
  final List<CelebrityInteraction> interactions;

  /// A manager, and no shoot names them; [canManage] = may remove anyone's contact entry.
  final bool canDelete, canManage;
  factory CelebrityDetail.fromJson(Map<String, dynamic> j) => CelebrityDetail(
        row: CelebrityRow.fromJson(j),
        shootList: _l(j['shootList']).map(ContactShoot.fromJson).toList(),
        assets: _l(j['assets']).map(ShootAsset.fromJson).toList(),
        interactions: _l(j['interactions']).map(CelebrityInteraction.fromJson).toList(),
        canDelete: j['canDelete'] == true,
        canManage: j['canManage'] == true,
      );
}

class VendorRow {
  const VendorRow({
    required this.id, required this.name, this.type = 'other', this.typeLabel = '', this.contactName = '', this.phone = '', this.email = '', this.instagram = '', this.portfolioUrl = '',
    this.city = '', this.rate, this.rateUnit = 'per_day', this.rateText = '', this.rateNote = '', this.rating = 0, this.notes = '', this.archived = false, this.shoots = 0, this.agreedTotal = 0, this.lastShoot,
  });
  final String id, name, type, typeLabel, contactName, phone, email, instagram, portfolioUrl, city, rateUnit, rateText, rateNote, notes;
  final int? rate;

  /// The team's rating, 0 (none) to 5.
  final int rating;
  final bool archived;

  /// Shoots they are on (not cancelled), the amounts agreed on those, and the latest shoot's day.
  final int shoots, agreedTotal;
  final String? lastShoot;

  factory VendorRow.fromJson(Map<String, dynamic> j) => VendorRow(
        id: _s(j['id']),
        name: _s(j['name']),
        type: _s(j['type']).isEmpty ? 'other' : _s(j['type']),
        typeLabel: _s(j['typeLabel']).isEmpty ? contactLabel(kVendorTypes, _s(j['type'])) : _s(j['typeLabel']),
        contactName: _s(j['contactName']),
        phone: _s(j['phone']),
        email: _s(j['email']),
        instagram: _s(j['instagram']),
        portfolioUrl: _s(j['portfolioUrl']),
        city: _s(j['city']),
        rate: _in(j['rate']),
        rateUnit: _s(j['rateUnit']).isEmpty ? 'per_day' : _s(j['rateUnit']),
        rateText: _s(j['rateText']),
        rateNote: _s(j['rateNote']),
        rating: _i(j['rating']),
        notes: _s(j['notes']),
        archived: j['archived'] == true,
        shoots: _i(j['shoots']),
        agreedTotal: _i(j['agreedTotal']),
        lastShoot: _sn(j['lastShoot']),
      );
}

/// A shoot a vendor worked on: what they did there and the amount agreed (null = not written).
class VendorJob {
  const VendorJob({required this.shoot, this.service = '', this.amount});
  final ContactShoot shoot;
  final String service;
  final int? amount;
  factory VendorJob.fromJson(Map<String, dynamic> j) => VendorJob(shoot: ContactShoot.fromJson(_m(j['shoot'])), service: _s(j['service']), amount: _in(j['amount']));
}

class VendorDetail {
  const VendorDetail({required this.row, this.jobs = const [], this.canDelete = false});
  final VendorRow row;
  final List<VendorJob> jobs;
  final bool canDelete;
  factory VendorDetail.fromJson(Map<String, dynamic> j) => VendorDetail(row: VendorRow.fromJson(j), jobs: _l(j['jobs']).map(VendorJob.fromJson).toList(), canDelete: j['canDelete'] == true);
}

/// A celebrity named on a shoot.
class CelebrityChip {
  const CelebrityChip({required this.id, required this.name, this.profession = '', this.status = '', this.statusLabel = '', this.photoUrl = '', this.archived = false});
  final String id, name, profession, status, statusLabel, photoUrl;
  final bool archived;
  factory CelebrityChip.fromJson(Map<String, dynamic> j) => CelebrityChip(id: _s(j['id']), name: _s(j['name']), profession: _s(j['profession']), status: _s(j['status']), statusLabel: _s(j['statusLabel']), photoUrl: _s(j['photoUrl']), archived: j['archived'] == true);
}

/// A vendor hired for a shoot: who, what they do on it, the amount agreed.
class ShootVendorLine {
  const ShootVendorLine({required this.vendorId, required this.name, this.type = 'other', this.typeLabel = '', this.phone = '', this.contactName = '', this.service = '', this.amount, this.archived = false});
  final String vendorId, name, type, typeLabel, phone, contactName, service;
  final int? amount;
  final bool archived;
  factory ShootVendorLine.fromJson(Map<String, dynamic> j) => ShootVendorLine(
        vendorId: _s(j['vendorId']),
        name: _s(j['name']),
        type: _s(j['type']),
        typeLabel: _s(j['typeLabel']),
        phone: _s(j['phone']),
        contactName: _s(j['contactName']),
        service: _s(j['service']),
        amount: _in(j['amount']),
        archived: j['archived'] == true,
      );
}

/// The shoot form's pickers: celebrities and vendors not archived.
typedef SetupCelebrity = ({String id, String name, String profession});
typedef SetupVendor = ({String id, String name, String type, String typeLabel, int? rate, String rateUnit});

SetupCelebrity setupCelebrityFromJson(Map<String, dynamic> j) => (id: _s(j['id']), name: _s(j['name']), profession: _s(j['profession']));
SetupVendor setupVendorFromJson(Map<String, dynamic> j) => (id: _s(j['id']), name: _s(j['name']), type: _s(j['type']), typeLabel: _s(j['typeLabel']), rate: _in(j['rate']), rateUnit: _s(j['rateUnit']).isEmpty ? 'per_day' : _s(j['rateUnit']));
