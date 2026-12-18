import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:nizan_crm/core/models/addon_service.dart';
import 'package:nizan_crm/core/models/district.dart';
import 'package:nizan_crm/core/models/service_package.dart';
import 'package:nizan_crm/core/models/spot_invoice.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/widgets/whatsapp_send_buttons.dart';
import 'package:nizan_crm/features/bookings/data/booking_form.dart';
import 'package:nizan_crm/services/addon_service_service.dart';
import 'package:nizan_crm/services/coupon_service.dart';
import 'package:nizan_crm/services/district_service.dart';
import 'package:nizan_crm/services/package_service.dart';
import 'package:nizan_crm/features/sales/utils/whatsapp_enquiry_parser.dart';

import 'sales_leads_screen.dart' show LeadPrefill, kEventTypes, showCreateLeadDialog;

/// Bridal Quote Builder: the builder on the left, a live client-facing quote
/// sheet on the right (stacked on phones). Prices come from the ERP package
/// (district price for the chosen district) unless overridden in
/// the on-device price list. The draft survives reloads.
class QuoteBuilderTab extends ConsumerStatefulWidget {
  final void Function(
    String customer,
    String phone,
    String? districtId,
    List<SpotInvoiceLine> lines,
  )
  onCreateInvoice;

  const QuoteBuilderTab({super.key, required this.onCreateInvoice});

  @override
  ConsumerState<QuoteBuilderTab> createState() => _QuoteBuilderTabState();
}

// ─────────────────────────────────────────────────────────────────────────
//  Catalogue
// ─────────────────────────────────────────────────────────────────────────
/// A package as quoted — always one of the packages set up in Services.
class _Pkg {
  final String id, name, tech, brief;
  final ServicePackage erp;

  /// Inclusion label → true / false / text. Empty when nothing is known
  /// about the package's inclusions.
  final Map<String, Object> features;

  const _Pkg({
    required this.id,
    required this.name,
    required this.tech,
    required this.brief,
    required this.erp,
    required this.features,
  });

  /// Lower-case name, used to match profiles and add-on "free with" rules.
  String get key => name.trim().toLowerCase();

  factory _Pkg.from(ServicePackage s) {
    final key = s.name.trim().toLowerCase();
    final profile = _profiles[key];
    final (prose, bullets) = _splitDescription(s.description);
    final features = <String, Object>{};
    // Inclusions set in Services (or built in for known packages). A row
    // with no value is "not included" (—), never "Ask us".
    final inc = s.effectiveQuoteInclusions;
    if (inc != null) {
      features[QuoteInclusions.techniqueLabel] = inc.technique.isEmpty ? false : inc.technique;
      features[QuoteInclusions.productsLabel] = inc.products.isEmpty ? false : inc.products;
      for (final label in QuoteInclusions.checks) {
        features[label] = inc.included.contains(label);
      }
      for (final extra in inc.included) {
        features.putIfAbsent(extra, () => true);
      }
    }
    for (final b in bullets) {
      features.putIfAbsent(b, () => true);
    }
    return _Pkg(
      id: s.id,
      name: s.name.trim(),
      tech: profile?.$1 ?? '',
      brief: prose.isNotEmpty ? prose : (profile?.$2 ?? ''),
      erp: s,
      features: features,
    );
  }
}

/// Splits a Services description into its prose (the card's blurb) and its
/// bullet lines ("- …", "• …", "1. …"), which become "What's Included" rows.
(String, List<String>) _splitDescription(String text) {
  final bullet = RegExp(r'^\s*(?:[-•*✓✔]|\d+[.)])\s+(.+)$');
  final prose = <String>[];
  final bullets = <String>[];
  for (final line in text.split(RegExp(r'\r?\n'))) {
    final t = line.trim();
    if (t.isEmpty) continue;
    final m = bullet.firstMatch(t);
    if (m != null) {
      bullets.add(m.group(1)!.trim());
    } else {
      prose.add(t);
    }
  }
  return (prose.join(' '), bullets);
}

class _Addon {
  final String id, name, note;
  final double? price;
  final bool perPerson;
  final List<String> includedIn;

  /// True when the add-on comes from Services → Add-on services.
  final bool fromServices;
  const _Addon(
    this.id,
    this.name,
    this.note,
    this.price, {
    this.perPerson = false,
    this.includedIn = const [],
    this.fromServices = false,
  });

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'note': note, 'price': price, 'perPerson': perPerson};

  factory _Addon.fromJson(Map<String, dynamic> m, {bool fromServices = false}) => _Addon(
        m['id'] as String? ?? 'c_${DateTime.now().microsecondsSinceEpoch}',
        m['name'] as String? ?? '',
        m['note'] as String? ?? '',
        (m['price'] as num?)?.toDouble(),
        perPerson: m['perPerson'] == true,
        fromServices: fromServices,
      );
}

String _addonKey(String name) => name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// The add-on picker list: active Services add-ons first, then the quote's
/// own add-ons ([_addons]) that Services doesn't already have.
///
/// A quote add-on whose name matches a Services one is listed once, as the
/// Services one (its name, price and description), but keeps the quote
/// add-on's id and its per-person / free-with-package rules — so saved
/// drafts and on-device price overrides that use that id still apply.
/// Other Services add-ons get the id `svc_<Services id>`.
///
/// [saved] are Services add-ons remembered in the draft; one that is
/// selected but no longer active in Services (deactivated or deleted) is
/// still listed from that copy, so a saved quote doesn't lose it.
List<_Addon> _mergeAddons(
  List<AddonService> services,
  Map<String, _Addon> saved,
  bool Function(String id) selected,
) {
  final standard = {for (final a in _addons) _addonKey(a.name): a};
  final out = <_Addon>[];
  final names = <String>{};
  for (final s in services) {
    if (s.status != 'active') continue;
    final key = _addonKey(s.name);
    if (key.isEmpty || !names.add(key)) continue;
    final std = standard[key];
    final desc = s.description.trim();
    out.add(_Addon(
      std?.id ?? 'svc_${s.id}',
      s.name.trim(),
      desc.isNotEmpty ? desc : (std?.note ?? ''),
      s.price > 0 ? s.price : null,
      perPerson: std?.perPerson ?? false,
      includedIn: std?.includedIn ?? const [],
      fromServices: true,
    ));
  }
  final ids = {for (final a in out) a.id};
  for (final a in saved.values) {
    if (!ids.contains(a.id) && selected(a.id) && names.add(_addonKey(a.name))) {
      out.add(a);
    }
  }
  return [
    ...out,
    for (final a in _addons)
      if (!names.contains(_addonKey(a.name))) a,
  ];
}

/// Extra detail for Services packages, matched by name (lower-case):
/// (technique label, fallback blurb). Their "What's Included" values are
/// [QuoteInclusions.builtInFor] until set in Services. Any other package is
/// quoted from its own Services description and inclusions.
const Map<String, (String, String)> _profiles = {
  'platinum': (
    'HD Makeup',
    'A luxurious HD bridal makeup experience combining premium makeup artistry with elegant styling and attention to detail.',
  ),
  'airbrush': (
    'Airbrush Makeup',
    'A refined, flawless finish with professional airbrush artistry. Lightweight and seamless, and it photographs beautifully.',
  ),
  'team n royal': (
    'Bespoke Airbrush',
    'A personalised package for brides who want an elevated, bespoke experience, with full airbrush artistry.',
  ),
};

/// What we collect to confirm, picked per quote: 'pct' = 15% of package +
/// add-ons, 'flat' = ₹5,000, 'own' = the amount typed in the quote (the
/// typed amount overrides these; with nothing typed 'own' falls back to flat).
/// Never above the amount itself. A package's own advance in Services is not used.
const _kAdvPct = 15;
const _kAdvFlat = 5000.0;
double _advanceAmount(String mode, double amount) {
  if (amount <= 0) return 0;
  final a = mode == 'pct' ? (amount * _kAdvPct / 100).roundToDouble() : _kAdvFlat;
  return a > amount ? amount : a;
}

String _advanceFor(String mode, double? price, {double addons = 0}) =>
    price == null ? 'Advance on request' : 'Advance ${_inr(_advanceAmount(mode, price + (addons > 0 ? addons : 0)))}';


// includedIn holds Services package names (lower-case).
const _addons = [
  _Addon('trial', 'Bridal Trial', 'Try your makeup and hairstyle before the day', null),
  _Addon('styling', 'Bridal Styling',
      '4 online consultations (45 min each) + offline styling & assistance', null,
      includedIn: ['team n royal']),
  _Addon('brideSaree', 'Saree Draping for Bride', 'Professional bridal saree draping', 3000,
      includedIn: ['airbrush', 'team n royal']),
  _Addon('gPremium', 'Bridesmaid / Party Makeup: Premium',
      'Estée Lauder, Huda Beauty, Bobbi Brown & more. Lashes, coloured lens & hairstyle included',
      null, perPerson: true),
  _Addon('gFace', 'Bridesmaid / Party Makeup: Essential', 'Face makeup', 5000, perPerson: true),
  _Addon('gHair', 'Guest Hairstyle', 'Add-on to Essential', 3000, perPerson: true),
  _Addon('gSaree', 'Guest Saree Draping', 'Add-on to Essential', 2000, perPerson: true),
];

const _events = ['Wedding', 'Reception', 'Engagement', 'Nikah', 'Haldi / Mehendi', 'Save the date'];

/// Dropdown value meaning "type your own event".
const _otherEvent = '__other__';
const _defaultNote =
    'Only premium, skin-friendly products are used to ensure a flawless, radiant and long-lasting finish.';
const _kDraft = 'tnm.draft';
const _kPrices = 'tnm.prices';

// ─────────────────────────────────────────────────────────────────────────
//  Palette (builder follows light/dark; the sheet is always light)
// ─────────────────────────────────────────────────────────────────────────
const _wine = Color(0xFF5E1B2A);
const _wineDeep = Color(0xFF451320);

class _Pal {
  final Color bg, surface, fg, muted, line, blush, chip, accent, cream;
  const _Pal(this.bg, this.surface, this.fg, this.muted, this.line, this.blush,
      this.chip, this.accent, this.cream);
  static const light = _Pal(Color(0xFFF6F2F1), Colors.white, Color(0xFF2A1A1E),
      Color(0xFF7A666B), Color(0xFFE7DCDD), Color(0xFFF3E6E8), Color(0xFFF1E4E6),
      Color(0xFF5E1B2A), Color(0xFFF7EED3));
  static const dark = _Pal(Color(0xFF1B1214), Color(0xFF251A1D), Color(0xFFF3E9EA),
      Color(0xFFB59EA3), Color(0xFF3C2A2F), Color(0xFF33212A), Color(0xFF3A242B),
      Color(0xFFF0B9C4), Color(0xFF3B2F1E));
}

// Sheet colours.
const _sFg = Color(0xFF2A1A1E);
const _sMuted = Color(0xFF7A666B);
const _sLine = Color(0xFFEADFE0);
const _sTint = Color(0xFFF8F0E0);
const _sRecCol = Color(0xFFFBF2F3);
const _sBody = Color(0xFF4C3A3F);
const _sHead = Color(0xFF5A4146);
const _sOk = Color(0xFF2F7A4B);

String _inr(num v) {
  final s = v.round().abs().toString();
  String out;
  if (s.length <= 3) {
    out = s;
  } else {
    final last3 = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    out = '${parts.join(',')},$last3';
  }
  return '${v < 0 ? '-' : ''}₹$out';
}

String _fmtDate(DateTime d) => DateFormat('d MMM y').format(d);

// ─────────────────────────────────────────────────────────────────────────
//  Computed quote
// ─────────────────────────────────────────────────────────────────────────
class _Line {
  final _Addon addon;
  final int qty;
  final double? rate;
  double? get amount => rate == null ? null : rate! * qty;
  const _Line(this.addon, this.qty, this.rate);
}

class _Totals {
  /// [base] is the package price she pays (after any coupon); [listBase] the
  /// price before the coupon (same as [base] without one).
  final double base, add, total, listBase;
  const _Totals(this.base, this.add, this.total, [double? listBase]) : listBase = listBase ?? base;
}

class _Quote {
  final String no;
  final DateTime today, validUntil;
  final String name, phone, event, venue, notes;
  final DateTime? date;
  final List<_Pkg> pkgs;

  /// Every Services package (for "free with" names).
  final List<_Pkg> catalog;
  final String rec;
  final Map<String, double?> prices;
  final List<_Line> lines;
  final double travel, discount, advance;
  final Map<String, _Totals> totals;

  /// Coupon from Services → Coupons: [couponPct] % off the package price only
  /// (add-ons and travel stay full price). '' / 0 = none.
  final String couponCode;
  final double couponPct;
  bool get hasCoupon => couponCode.isNotEmpty && couponPct > 0;

  /// Packages the coupon works on (Services package ids); empty = all.
  final List<String> couponPkgIds;

  /// ₹ the coupon takes off this package's price (0 when the coupon does
  /// not cover that package).
  double couponOff(double price, String? pkgId) => hasCoupon && (couponPkgIds.isEmpty || couponPkgIds.contains(pkgId))
      ? (price * couponPct / 100).roundToDouble()
      : 0;

  /// The package price she pays (null = on request).
  double? netPrice(double? price, String? pkgId) => price == null ? null : price - couponOff(price, pkgId);

  /// "10%" / "12.5%"
  String get couponPctText => '${couponPct == couponPct.roundToDouble() ? couponPct.round() : couponPct}%';

  /// Advance per quoted package (package advance; with add-ons 15% of
  /// package + add-ons when higher) and for a multi-day programme.
  final Map<String, double> advances;
  final double programAdvance;

  /// The advance line for the client: the typed override when set, else the
  /// worked-out advance. Empty for an add-ons-only quote with no override.
  String get advanceText {
    if (advance > 0) return _inr(advance);
    if (multi) return programAdvance > 0 ? _inr(programAdvance) : '';
    final shown = [for (final p in pkgs) if ((advances[p.id] ?? 0) > 0) p];
    if (shown.isEmpty) return '';
    if (shown.length == 1) return _inr(advances[shown.first.id]!);
    return shown.map((p) => '${p.name} ${_inr(advances[p.id]!)}').join(' · ');
  }

  /// Multi-day programme mode: [program] lists each day; [pkgs] are the
  /// distinct packages used (for "What's Included").
  final bool multi;
  final List<_DayLine> program;

  bool get onRequest =>
      lines.any((l) => l.amount == null) || (multi && program.any((d) => d.amount == null));

  /// Multi-day: an add-on is free when any package in the programme includes it.
  bool freeInProgram(_Addon a) => pkgs.any((p) => a.includedIn.contains(p.key));

  double get programTotal => program.fold(0.0, (s, d) => s + (d.amount ?? 0));

  /// Multi-day: ₹ the coupon takes off the programme (each day's package price).
  double get programCoupon => program.fold(0.0, (s, d) => s + (d.amount == null ? 0 : couponOff(d.amount!, d.pkg?.id)));
  double get programAddons => lines.fold(
      0.0, (s, l) => s + (l.amount == null || freeInProgram(l.addon) ? 0 : l.amount!));
  double get programGrandTotal => max(0, programTotal - programCoupon + programAddons + travel - discount);

  /// Single-day quote with add-ons but no package ticked (add-ons only).
  bool get addonsOnly => !multi && pkgs.isEmpty && lines.isNotEmpty;

  /// Add-ons only: the priced add-ons (on-request ones are left out).
  double get addonsTotal => lines.fold(0.0, (s, l) => s + (l.amount ?? 0));
  double get addonsGrandTotal => max(0, addonsTotal + travel - discount);

  /// "18 Apr – 22 Apr 2027" for the programme's dated days.
  String get programSpan {
    final dates = [for (final d in program) if (d.date != null) d.date!]..sort();
    if (dates.isEmpty) return 'Dates to be confirmed';
    if (dates.length == 1) return _fmtDate(dates.first);
    final sameYear = dates.first.year == dates.last.year;
    return '${DateFormat(sameYear ? 'd MMM' : 'd MMM y').format(dates.first)} – ${_fmtDate(dates.last)}';
  }

  /// Names of the Services packages an add-on comes free with.
  List<String> freeWith(_Addon a) =>
      [for (final p in catalog) if (a.includedIn.contains(p.key)) p.name];

  const _Quote({
    required this.no,
    required this.today,
    required this.validUntil,
    required this.name,
    required this.phone,
    required this.event,
    required this.venue,
    required this.notes,
    required this.date,
    required this.pkgs,
    required this.catalog,
    required this.rec,
    required this.prices,
    required this.lines,
    required this.travel,
    required this.discount,
    required this.advance,
    required this.totals,
    this.couponCode = '',
    this.couponPct = 0,
    this.couponPkgIds = const [],
    this.advances = const {},
    this.programAdvance = 0,
    this.multi = false,
    this.program = const [],
  });
}

class _AddonSel {
  bool on;
  int qty;
  _AddonSel({this.on = false, this.qty = 1});
}

/// One day of a multi-day programme being edited (date, event, package and an
/// optional custom price — empty means "use the package price").
class _ProgramDay {
  DateTime? date;
  String event;
  String? pkgId;
  final TextEditingController price;

  _ProgramDay({this.date, this.event = 'Wedding', this.pkgId, String price = ''})
      : price = TextEditingController(text: price);

  double? get customPrice {
    final v = double.tryParse(price.text.trim());
    return v == null ? null : max(0, v).toDouble();
  }

  Map<String, dynamic> toJson() => {
        'date': date == null ? '' : DateFormat('yyyy-MM-dd').format(date!),
        'event': event,
        'pkg': pkgId,
        'price': price.text,
      };

  factory _ProgramDay.fromJson(Map<String, dynamic> j) => _ProgramDay(
        date: DateTime.tryParse(j['date'] as String? ?? ''),
        // Any text — the sales team can type their own event type.
        event: j['event'] as String? ?? _events.first,
        pkgId: j['pkg'] as String?,
        price: j['price'] as String? ?? '',
      );
}

/// A computed programme day for the quote sheet.
class _DayLine {
  final int no;
  final DateTime? date;
  final String event;
  final _Pkg? pkg;

  /// Null = price on request (no package price and no custom price).
  final double? amount;
  final bool custom;

  const _DayLine(this.no, this.date, this.event, this.pkg, this.amount, this.custom);
}

// ─────────────────────────────────────────────────────────────────────────
//  State
// ─────────────────────────────────────────────────────────────────────────
class _QuoteBuilderTabState extends ConsumerState<QuoteBuilderTab> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  String? _districtId;
  final _travel = TextEditingController(text: '0');
  final _discount = TextEditingController(text: '0');
  final _validDays = TextEditingController(text: '15');
  final _advance = TextEditingController(text: '0');
  // How the advance is worked out: 'flat' (₹5,000, the default), 'pct' (15%) or 'own' (typed).
  String _advMode = 'flat';
  final _notes = TextEditingController(text: _defaultNote);

  /// Coupon applied to this quote (Services → Coupons); '' / 0 = none.
  final _couponInput = TextEditingController();
  String _couponCode = '';
  double _couponPct = 0;
  List<String> _couponPkgIds = const []; // empty = every package
  bool _checkingCoupon = false;
  final _sheetKey = GlobalKey();
  final _pdfSheetKey = GlobalKey();

  DateTime? _date;
  String _event = _events.first;
  /// Services package ids in the quote; null = the default selection.
  Set<String>? _picked;

  /// Recommended package id; null = none. Optional — set per quote.
  String? _rec;

  /// Services packages, refreshed on every build.
  List<_Pkg> _catalog = const [];
  AsyncValue<List<ServicePackage>> _pkgsAsync = const AsyncLoading();
  Map<String, _AddonSel> _sel = {};
  String? _no;

  /// Multi-day programme mode (several dates/events/packages in one quote).
  bool _multi = false;
  List<_ProgramDay> _days = [];

  /// Services added by the sales team for this quote (beyond the standard list).
  List<_Addon> _customAddons = [];

  /// Services add-ons then the quote's own list (see [_mergeAddons]),
  /// refreshed on every build.
  List<_Addon> _listedAddons = _addons;

  /// Services add-ons this draft selected, as last seen (see [_mergeAddons]).
  Map<String, _Addon> _savedSvcAddons = {};

  /// Listed add-ons followed by this quote's custom ones.
  List<_Addon> get _allAddons => [..._listedAddons, ..._customAddons];

  /// Price-list overrides saved on this device. A key mapped to null means
  /// "price on request"; a missing key means "use the default".
  Map<String, double?> _overrides = {};

  SharedPreferences? _prefs;
  String? _toast;
  Timer? _toastTimer;
  bool _busyPdf = false;

  @override
  void initState() {
    super.initState();
    // Nothing is pre-selected: the sales team ticks what the quote needs.
    _load();
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _travel, _discount, _validDays, _advance, _notes, _couponInput]) {
      c.dispose();
    }
    for (final d in _days) {
      d.price.dispose();
    }
    _toastTimer?.cancel();
    super.dispose();
  }


  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _prefs = prefs;
      final rawPrices = prefs.getString(_kPrices);
      final rawDraft = prefs.getString(_kDraft);
      if (!mounted) return;
      setState(() {
        if (rawPrices != null) {
          final m = jsonDecode(rawPrices) as Map<String, dynamic>;
          _overrides = m.map((k, v) => MapEntry(k, (v as num?)?.toDouble()));
        }
        if (rawDraft != null) _restore(jsonDecode(rawDraft) as Map<String, dynamic>);
      });
    } catch (_) {
      // Storage unavailable or corrupt: start from the example quote.
    }
  }

  void _restore(Map<String, dynamic> d) {
    final picked = d['picked'] as List?;
    if (picked != null) _picked = picked.map((e) => '$e').toSet();
    _rec = d['rec'] as String?;
    _multi = d['multi'] == true;
    final days = d['days'] as List?;
    if (days != null) {
      _days = [for (final x in days) _ProgramDay.fromJson((x as Map).cast<String, dynamic>())];
    }
    final custom = d['customAddons'] as List?;
    if (custom != null) {
      _customAddons = [
        for (final x in custom) _Addon.fromJson((x as Map).cast<String, dynamic>()),
      ];
    }
    final svc = d['svcAddons'] as List?;
    if (svc != null) {
      final saved = [
        for (final x in svc) _Addon.fromJson((x as Map).cast<String, dynamic>(), fromServices: true),
      ];
      _savedSvcAddons = {for (final a in saved) a.id: a};
    }
    final addons = d['addons'] as Map<String, dynamic>?;
    if (addons != null) {
      _sel = addons.map((k, v) {
        final m = v as Map<String, dynamic>;
        return MapEntry(k, _AddonSel(on: m['on'] == true, qty: (m['qty'] as num?)?.toInt() ?? 1));
      });
    }
    _no = d['no'] as String?;
    final f = d['f'] as Map<String, dynamic>? ?? const {};
    _name.text = f['name'] ?? '';
    _phone.text = f['phone'] ?? '';
    final did = f['districtId'] as String?;
    _districtId = (did == null || did.isEmpty) ? null : did;
    _travel.text = f['travel'] ?? '0';
    _discount.text = f['discount'] ?? '0';
    _validDays.text = f['validDays'] ?? '15';
    _advance.text = f['advance'] ?? '0';
    _advMode = f['advMode'] as String? ?? (_num(_advance) > 0 ? 'own' : 'flat');
    _notes.text = f['notes'] ?? _defaultNote;
    _couponCode = f['coupon'] as String? ?? '';
    _couponPct = double.tryParse('${f['couponPct'] ?? ''}') ?? 0;
    _couponPkgIds = [for (final x in (f['couponPkgs'] as List? ?? const [])) x.toString()];
    if (_couponCode.isEmpty || _couponPct <= 0) {
      _couponCode = '';
      _couponPct = 0;
      _couponPkgIds = const [];
    }
    final ev = f['event'] as String?;
    if (ev != null) _event = ev;
    _date = DateTime.tryParse(f['date'] ?? '');
  }

  void _save() {
    final prefs = _prefs;
    if (prefs == null) return;
    final draft = {
      'picked': _picked?.toList(),
      'rec': _rec,
      'multi': _multi,
      'days': [for (final d in _days) d.toJson()],
      'customAddons': [for (final a in _customAddons) a.toJson()],
      // Selected Services-only add-ons, so the quote keeps them if they are
      // later deactivated or deleted in Services.
      'svcAddons': [
        for (final a in _listedAddons)
          if (a.id.startsWith('svc_') && _sel[a.id]?.on == true) a.toJson(),
      ],
      'no': _no,
      'addons': _sel.map((k, v) => MapEntry(k, {'on': v.on, 'qty': v.qty})),
      'f': {
        'name': _name.text,
        'phone': _phone.text,
        'districtId': _districtId ?? '',
        'travel': _travel.text,
        'discount': _discount.text,
        'validDays': _validDays.text,
        'advance': _advance.text,
        'advMode': _advMode,
        'notes': _notes.text,
        'coupon': _couponCode,
        'couponPct': '$_couponPct',
        'couponPkgs': _couponPkgIds,
        'event': _event,
        'date': _date == null ? '' : DateFormat('yyyy-MM-dd').format(_date!),
      },
    };
    unawaited(prefs.setString(_kDraft, jsonEncode(draft)));
  }

  void _changed([VoidCallback? fn]) {
    setState(() => fn?.call());
    _save();
  }

  void _showToast(String msg) {
    _toastTimer?.cancel();
    setState(() => _toast = msg);
    _toastTimer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  String _quoteNo() {
    if (_no == null) {
      final d = DateTime.now();
      _no = 'TNM-${DateFormat('yyMMdd').format(d)}-${100 + Random().nextInt(900)}';
      _save();
    }
    return _no!;
  }

  double _num(TextEditingController c) => max(0, double.tryParse(c.text.trim()) ?? 0);

  // ── Prices ─────────────────────────────────────────────────────────────
  District? _selectedDistrict(List<District> districts) =>
      districts.where((d) => d.id == _districtId).firstOrNull;

  /// The packages the sales team ticked (that still exist in Services).
  /// Nothing is selected by default.
  Set<String> get _selectedIds {
    final ids = {for (final p in _catalog) p.id};
    return _picked?.where(ids.contains).toSet() ?? <String>{};
  }

  /// Recommended package id, only when one was chosen and is still in the
  /// quote. No recommendation by default.
  String? get _recId => _rec != null && _selectedIds.contains(_rec) ? _rec : null;

  /// Services prices — the district price when a district is chosen.
  Map<String, double?> _defaultPrices(District? district) {
    final out = <String, double?>{};
    for (final p in _catalog) {
      out[p.id] = p.erp.effectivePriceForDistrict(district?.id);
    }
    for (final a in _allAddons) {
      out[a.id] = a.price;
    }
    return out;
  }

  Map<String, double?> _prices(Map<String, double?> defaults) => {
    for (final e in defaults.entries)
      e.key: _overrides.containsKey(e.key) ? _overrides[e.key] : e.value,
  };

  /// Multi-day: computed days + the distinct packages they use, in order.
  (List<_DayLine>, List<_Pkg>) _programLines(Map<String, double?> prices) {
    final lines = <_DayLine>[];
    final used = <_Pkg>[];
    for (var i = 0; i < _days.length; i++) {
      final d = _days[i];
      final pkg = _catalog.where((p) => p.id == d.pkgId).firstOrNull;
      if (pkg != null && !used.contains(pkg)) used.add(pkg);
      final custom = d.customPrice;
      lines.add(_DayLine(i + 1, d.date, d.event, pkg, custom ?? (pkg == null ? null : prices[pkg.id]), custom != null));
    }
    return (lines, used);
  }

  /// Switches mode; entering multi-day seeds day 1 from the current quote.
  void _setMulti(bool multi) {
    _changed(() {
      _multi = multi;
      if (multi && _days.isEmpty) {
        final pkgId = _recId ?? (_selectedIds.isEmpty ? null : _selectedIds.first);
        _days = [_ProgramDay(date: _date, event: _event, pkgId: pkgId)];
      }
    });
  }

  void _addDay() {
    final last = _days.isEmpty ? null : _days.last;
    _changed(() => _days = [
          ..._days,
          _ProgramDay(
            date: last?.date?.add(const Duration(days: 1)),
            event: last?.event ?? _events.first,
            pkgId: last?.pkgId ?? (_catalog.isEmpty ? null : _catalog.first.id),
          ),
        ]);
  }

  void _removeDay(int i) {
    final d = _days[i];
    _changed(() => _days = [..._days]..removeAt(i));
    // Dispose after the rebuild has detached its TextField.
    WidgetsBinding.instance.addPostFrameCallback((_) => d.price.dispose());
  }

  _Quote _compute(Map<String, double?> prices, String venue) {
    final sel = _selectedIds;
    final (program, used) = _multi ? _programLines(prices) : (const <_DayLine>[], const <_Pkg>[]);
    final pkgs = _multi ? used : _catalog.where((p) => sel.contains(p.id)).toList();
    final lines = [
      for (final a in _allAddons)
        if (_sel[a.id]?.on == true)
          _Line(a, a.perPerson ? max(1, _sel[a.id]!.qty) : 1, prices[a.id]),
    ];
    final travel = _num(_travel), discount = _num(_discount);
    // The coupon comes off the package price only (same rounding as _Quote.couponOff).
    final hasCoupon = _couponCode.isNotEmpty && _couponPct > 0;
    double net(double price, String? pkgId) => hasCoupon && (_couponPkgIds.isEmpty || _couponPkgIds.contains(pkgId))
        ? price - (price * _couponPct / 100).roundToDouble()
        : price;
    final totals = {
      for (final p in pkgs)
        p.id: () {
          final list = prices[p.id] ?? 0;
          final base = net(list, p.id);
          final add = lines.fold<double>(0, (s, l) =>
              s + (l.amount == null || l.addon.includedIn.contains(p.key) ? 0 : l.amount!));
          return _Totals(base, add, max(0, base + add + travel - discount), list);
        }(),
    };
    // The advance, picked per quote (_advMode): 15% of package + add-ons, a
    // flat ₹5,000, or an amount typed in (q.advance). Before discount, travel
    // not counted, never above the amount. With 2+ packages ticked each is an
    // option of its own, with its own advance; a multi-day programme has one
    // advance for the whole programme.
    final advances = {
      for (final p in pkgs)
        if (prices[p.id] != null)
          p.id: () {
            final t = totals[p.id]!;
            return _advanceAmount(_advMode, t.base + t.add);
          }(),
    };
    var programAdvance = 0.0;
    if (_multi) {
      final pTotal = program.fold<double>(0, (s, d) => s + (d.amount == null ? 0 : net(d.amount!, d.pkg?.id)));
      final pAddons = lines.fold<double>(0, (s, l) =>
          s + (l.amount == null || used.any((p) => l.addon.includedIn.contains(p.key)) ? 0 : l.amount!));
      programAdvance = _advanceAmount(_advMode, pTotal + pAddons);
    }
    final today = DateTime.now();
    final days = _num(_validDays).round();
    return _Quote(
      no: _quoteNo(),
      today: today,
      validUntil: today.add(Duration(days: days == 0 ? 15 : days)),
      name: _name.text.trim(),
      phone: _phone.text.trim(),
      event: _event,
      venue: venue,
      notes: _notes.text.trim(),
      date: _date,
      pkgs: pkgs,
      catalog: _catalog,
      // No "recommended" highlight in a multi-day programme.
      rec: _multi ? '' : (_recId ?? ''),
      prices: prices,
      lines: lines,
      travel: travel,
      discount: discount,
      advance: _advMode == 'own' ? _num(_advance) : 0,
      totals: totals,
      couponCode: hasCoupon ? _couponCode : '',
      couponPct: hasCoupon ? _couponPct : 0,
      couponPkgIds: hasCoupon ? _couponPkgIds : const [],
      advances: advances,
      programAdvance: programAdvance,
      multi: _multi,
      program: program,
    );
  }

  // ── Actions ────────────────────────────────────────────────────────────
  /// WhatsApp text for a multi-day programme.
  String _waProgramText(_Quote q) {
    final l = <String>['*TEAM N MAKEOVERS*', '_Makeup Programme Quote · ${q.no}_', ''];
    if (q.name.isNotEmpty) l.add('Dear ${q.name},');
    l.addAll([
      'Thank you for your enquiry! Here is your ${q.program.length}-day programme'
          ' (${q.programSpan})${q.venue.isNotEmpty ? ' at ${q.venue}' : ''}:',
      '',
    ]);
    if (q.hasCoupon) l.addAll([_waCouponLine(q), '']);
    for (final d in q.program) {
      l.add('*Day ${d.no}* · ${d.date == null ? 'Date TBC' : _fmtDate(d.date!)} · ${d.event}');
      l.add('${d.pkg?.name ?? 'Package to be chosen'}: ${_waPrice(q, d.amount, d.pkg?.id)}');
    }
    l.add('');
    if (q.lines.isNotEmpty) {
      l.add('*ADD-ONS & GUEST SERVICES*');
      for (final x in q.lines) {
        final free = q.freeInProgram(x.addon) ? ' (included)' : '';
        l.add('• ${x.addon.name}${x.qty > 1 ? ' × ${x.qty}' : ''}: '
            '${x.amount == null ? 'on request' : _inr(x.amount!)}$free');
      }
      l.add('');
    }
    l.add('*TOTAL: ${_inr(q.programGrandTotal)}*'
        '${q.travel > 0 ? ' (incl. travel ${_inr(q.travel)})' : ''}'
        '${q.discount > 0 ? ' (after ${_inr(q.discount)} discount)' : ''}');
    if (q.onRequest) l.add('_Items on request are priced during consultation._');
    l.add('');
    if (q.advanceText.isNotEmpty) l.add('Booking advance: *${q.advanceText}* to confirm your dates.');
    l.add('Quote valid until ${_fmtDate(q.validUntil)}.');
    if (q.notes.isNotEmpty) l.addAll(['', q.notes]);
    l.addAll(['', '_Your Look. Your Style. Your Day._ ✨']);
    return l.join('\n');
  }

  /// "🎟️ Coupon *TEAMN10* applied: 10% off the package price"
  String _waCouponLine(_Quote q) => '🎟️ Coupon *${q.couponCode}* applied: ${q.couponPctText} off the package price';

  /// A package price for WhatsApp: "*₹50,000*", or with a coupon
  /// "~₹50,000~ *₹45,000*" (WhatsApp shows ~text~ struck through).
  String _waPrice(_Quote q, double? price, String? pkgId) {
    if (price == null) return '*on request*';
    final net = q.netPrice(price, pkgId)!;
    return net < price ? '~${_inr(price)}~ *${_inr(net)}*' : '*${_inr(price)}*';
  }

  String _waText(_Quote q) {
    if (q.multi) return _waProgramText(q);
    final l = <String>[];
    l.addAll(['*TEAM N MAKEOVERS*', '_Bridal Makeup Quote · ${q.no}_', '']);
    if (q.name.isNotEmpty) l.add('Dear ${q.name},');
    l.addAll([
      'Thank you for your enquiry! Here ${q.addonsOnly ? 'is your quote' : 'are our bridal packages'}'
          '${q.date != null ? ' for your ${q.event.isEmpty ? 'event' : q.event.toLowerCase()} on ${_fmtDate(q.date!)}' : ''}'
          '${q.venue.isNotEmpty ? ' at ${q.venue}' : ''}:',
      '',
    ]);
    if (q.hasCoupon && q.pkgs.isNotEmpty) l.addAll([_waCouponLine(q), '']);
    for (final p in q.pkgs) {
      l.add('*${p.name.toUpperCase()}*${p.id == q.rec ? ' ⭐ _Recommended_' : ''}'
          '${p.tech.isNotEmpty ? ' · ${p.tech}' : ''}');
      l.add(q.prices[p.id] != null ? _waPrice(q, q.prices[p.id], p.id) : '*Price on request*');
      if (p.brief.isNotEmpty) l.add('_${p.brief}_');
      for (final e in p.features.entries) {
        if (e.value == true) l.add('✓ ${e.key}');
      }
      l.add('');
    }
    if (q.lines.isNotEmpty) {
      l.add('*ADD-ONS & GUEST SERVICES*');
      for (final x in q.lines) {
        final names = q.freeWith(x.addon);
        final free = names.isEmpty ? '' : ' (free with ${names.join(' & ')})';
        l.add('• ${x.addon.name}${x.qty > 1 ? ' × ${x.qty}' : ''}: '
            '${x.amount == null ? 'on request' : _inr(x.amount!)}$free');
      }
      l.add('');
    }
    if (q.lines.isNotEmpty || q.travel > 0 || q.discount > 0) {
      l.add('*TOTAL*${q.travel > 0 ? ' (incl. travel ${_inr(q.travel)})' : ''}'
          '${q.discount > 0 ? ' (after ${_inr(q.discount)} discount)' : ''}');
      for (final p in q.pkgs) {
        l.add('${p.name}: *${_inr(q.totals[p.id]!.total)}*');
      }
      if (q.addonsOnly) l.add('*${_inr(q.addonsGrandTotal)}*');
      if (q.onRequest) l.add('_Items on request are priced during consultation._');
      l.add('');
    }
    if (q.advanceText.isNotEmpty) l.add('Booking advance: *${q.advanceText}* to confirm your date.');
    l.add('Quote valid until ${_fmtDate(q.validUntil)}.');
    if (q.notes.isNotEmpty) l.addAll(['', q.notes]);
    l.addAll(['', '_Your Look. Your Style. Your Day._ ✨']);
    return l.join('\n');
  }

  Future<void> _copyWa(_Quote q) async {
    try {
      await Clipboard.setData(ClipboardData(text: _waText(q)));
      _showToast('Message copied. Paste it in WhatsApp');
    } catch (_) {
      _showToast('Could not copy. Please try again');
    }
  }

  Future<void> _openWa(_Quote q) async {
    var digits = q.phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10) digits = '91$digits';
    final uri = Uri.parse(
      'https://wa.me/${digits.isEmpty ? '' : digits}?text=${Uri.encodeComponent(_waText(q))}',
    );
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) _showToast('Could not open WhatsApp');
  }

  String _quotePdfName(_Quote q) {
    final safeName = q.name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_');
    return 'Quote_${q.no}${safeName.isEmpty ? '' : '_$safeName'}.pdf';
  }

  /// The quote sheet as a one-page PDF. Shared by "Download PDF" and the
  /// WhatsApp (TeamN Chat) buttons. Always captures a full-width (820px)
  /// document sheet so that tables and columns are never cut off on mobile.
  Future<Uint8List> _quotePdfBytes() async {
    final renderObject = _pdfSheetKey.currentContext?.findRenderObject()
        ?? _sheetKey.currentContext?.findRenderObject();
    final boundary = renderObject as RenderRepaintBoundary?;
    if (boundary == null) throw StateError('The quote sheet is not ready');

    if (WidgetsBinding.instance.hasScheduledFrame) {
      await WidgetsBinding.instance.endOfFrame;
    }

    final image = await boundary.toImage(pixelRatio: 2.5);
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    final doc = pw.Document();
    const width = 595.0; // A4 width in points; height follows the sheet.
    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat(width, width * image.height / image.width),
      margin: pw.EdgeInsets.zero,
      build: (_) => pw.Image(pw.MemoryImage(bytes), fit: pw.BoxFit.fill),
    ));
    return doc.save();
  }

  Future<void> _downloadPdf(_Quote q) async {
    if (_sheetKey.currentContext == null && _pdfSheetKey.currentContext == null) return;
    setState(() => _busyPdf = true);
    try {
      await Printing.sharePdf(bytes: await _quotePdfBytes(), filename: _quotePdfName(q));
    } catch (_) {
      _showToast('Could not create the PDF');
    } finally {
      if (mounted) setState(() => _busyPdf = false);
    }
  }

  void _createInvoice(_Quote q, District? district) {
    if (q.multi) {
      final lines = <SpotInvoiceLine>[
        for (final d in q.program)
          if (d.amount != null)
            SpotInvoiceLine(
              label: 'Day ${d.no} · ${d.date == null ? 'Date TBC' : DateFormat('d MMM y').format(d.date!)}'
                  ' · ${d.event} — ${d.pkg?.name ?? 'Package'}',
              amount: d.amount!,
            ),
        for (final l in q.lines)
          if (l.amount != null && !q.freeInProgram(l.addon))
            SpotInvoiceLine(label: l.qty > 1 ? '${l.addon.name} × ${l.qty}' : l.addon.name, amount: l.amount!),
        if (q.programCoupon > 0)
          SpotInvoiceLine(label: 'Coupon ${q.couponCode} (${q.couponPctText} off the package)', amount: -q.programCoupon),
        if (q.travel > 0) SpotInvoiceLine(label: 'Travel / location', amount: q.travel),
        if (q.discount > 0) SpotInvoiceLine(label: 'Discount', amount: -q.discount),
      ];
      if (lines.isEmpty) return;
      widget.onCreateInvoice(q.name, q.phone, district?.id, lines);
      return;
    }
    if (q.addonsOnly) {
      // No package: invoice just the priced add-ons.
      final lines = <SpotInvoiceLine>[
        for (final l in q.lines)
          if (l.amount != null)
            SpotInvoiceLine(label: l.qty > 1 ? '${l.addon.name} × ${l.qty}' : l.addon.name, amount: l.amount!),
      ];
      if (lines.isEmpty) {
        _showToast('Add a price to an add-on first (all are on request)');
        return;
      }
      widget.onCreateInvoice(q.name, q.phone, district?.id, [
        ...lines,
        if (q.travel > 0) SpotInvoiceLine(label: 'Travel / location', amount: q.travel),
        if (q.discount > 0) SpotInvoiceLine(label: 'Discount', amount: -q.discount),
      ]);
      return;
    }
    if (q.pkgs.isEmpty) return;
    final pkg =q.pkgs.firstWhere((p) => p.id == q.rec, orElse: () => q.pkgs.first);
    final lines = <SpotInvoiceLine>[
      SpotInvoiceLine(
        label: '${pkg.name}${pkg.tech.isNotEmpty ? ' · ${pkg.tech}' : ''}',
        amount: q.prices[pkg.id] ?? 0,
      ),
      if (q.couponOff(q.prices[pkg.id] ?? 0, pkg.id) > 0)
        SpotInvoiceLine(
          label: 'Coupon ${q.couponCode} (${q.couponPctText} off the package)',
          amount: -q.couponOff(q.prices[pkg.id] ?? 0, pkg.id),
        ),
      for (final l in q.lines)
        if (l.amount != null && !l.addon.includedIn.contains(pkg.key))
          SpotInvoiceLine(label: l.qty > 1 ? '${l.addon.name} × ${l.qty}' : l.addon.name, amount: l.amount!),
      if (q.travel > 0) SpotInvoiceLine(label: 'Travel / location', amount: q.travel),
      if (q.discount > 0) SpotInvoiceLine(label: 'Discount', amount: -q.discount),
    ];
    widget.onCreateInvoice(q.name, q.phone, district?.id, lines);
  }

  /// Lead event type for a quote event: the same name when the lead form has
  /// it, else the closest match, else 'Other' (the exact event goes in remarks).
  String _leadEventType(String event) {
    final e = event.trim().toLowerCase();
    for (final t in kEventTypes) {
      if (t.toLowerCase() == e) return t;
    }
    if (e.contains('haldi')) return 'Haldi';
    if (e.contains('mehendi') || e.contains('mehndi')) return 'Mehendi';
    if (e.contains('engagement')) return 'Engagement';
    if (e.contains('reception')) return 'Reception';
    if (e.contains('wedding') || e.contains('nikah')) return 'Wedding';
    if (e.contains('save the date') || e.contains('shoot')) return 'Photoshoot';
    return 'Other';
  }

  /// Opens the normal Add Lead form prefilled with this quote's client, event,
  /// district and a summary of what was quoted. Nothing is saved until the
  /// salesperson presses Save in that form.
  Future<void> _createLead(_Quote q) async {
    final r = <String>['From quote ${q.no} (${_fmtDate(q.today)})'];
    DateTime? eventDate;
    String event;
    if (q.multi) {
      final dated = [for (final d in q.program) if (d.date != null) d]
        ..sort((a, b) => a.date!.compareTo(b.date!));
      eventDate = dated.isEmpty ? null : dated.first.date;
      event = dated.isNotEmpty ? dated.first.event : (q.program.isEmpty ? 'Wedding' : q.program.first.event);
      for (final d in q.program) {
        r.add('Day ${d.no}: ${d.date == null ? 'Date TBC' : _fmtDate(d.date!)} · ${d.event} · '
            '${d.pkg?.name ?? 'Package TBC'}${d.amount == null ? '' : ' ${_inr(d.amount!)}'}');
      }
    } else {
      eventDate = q.date;
      event = q.event;
      if (event.isNotEmpty) r.add('Event: $event');
      if (q.pkgs.isNotEmpty) {
        r.add('Packages: ${[
          for (final p in q.pkgs)
            '${p.name}${q.prices[p.id] == null ? '' : ' ${_inr(q.prices[p.id]!)}'}${p.id == q.rec ? ' (recommended)' : ''}',
        ].join(', ')}');
      }
    }
    if (q.lines.isNotEmpty) {
      r.add('Add-ons: ${[for (final l in q.lines) l.qty > 1 ? '${l.addon.name} × ${l.qty}' : l.addon.name].join(', ')}');
    }
    if (q.hasCoupon) r.add('Coupon: ${q.couponCode} (${q.couponPctText} off the package price)');
    if (q.travel > 0) r.add('Travel: ${_inr(q.travel)}');
    if (q.discount > 0) r.add('Discount: ${_inr(q.discount)}');
    if (q.multi) {
      r.add('Total: ${_inr(q.programGrandTotal)}');
    } else if (q.pkgs.isNotEmpty) {
      r.add('Total: ${[for (final p in q.pkgs) '${p.name} ${_inr(q.totals[p.id]!.total)}'].join(' / ')}');
    } else if (q.addonsOnly) {
      r.add('Total (add-ons only): ${_inr(q.addonsGrandTotal)}');
    }
    if (q.advanceText.isNotEmpty) r.add('Advance quoted: ${q.advanceText}');

    await showCreateLeadDialog(
      context,
      LeadPrefill(
        name: q.name,
        phone: q.phone,
        location: q.venue,
        eventType: _leadEventType(event),
        eventDate: eventDate,
        remarks: r.join('\n'),
      ),
    );
    // Lead saved → keep this quote on it for the client's booking form
    // (quietly: if the lead was not saved there is nothing to keep it on).
    if (mounted && q.phone.trim().isNotEmpty) await _saveQuoteToLead(q, quiet: true);
  }

  /// The quote as the client's booking form shows it: one option per quoted
  /// package (single-day), the whole programme (multi-day) or the add-ons —
  /// each with its final amount and advance. Prices "on request" are left out.
  BookingFormQuote _formQuote(_Quote q) {
    QuoteAddon addon(_Line l) => QuoteAddon(
          addonServiceId: RegExp(r'^[a-f\d]{24}$').hasMatch(l.addon.id) ? l.addon.id : '',
          service: l.addon.name,
          amount: l.rate ?? 0,
          persons: l.qty,
        );
    String day(DateTime? d) => d == null ? '' : DateFormat('yyyy-MM-dd').format(d);
    // The coupon: each package line carries what she pays and, struck
    // through on her form, the price before the coupon.
    QuoteCoupon? coupon(double off) =>
        q.hasCoupon && off > 0 ? QuoteCoupon(code: q.couponCode, percent: q.couponPct, amount: off) : null;
    final options = <QuoteOption>[];
    if (q.multi) {
      final days = [for (final d in q.program) if (d.amount != null) d];
      if (days.isNotEmpty) {
        options.add(QuoteOption(
          key: 'programme',
          label: '${q.program.length}-day programme',
          recommended: true,
          lines: [
            for (final d in days)
              QuoteLine(
                packageId: d.pkg?.id ?? '',
                service: d.pkg?.name ?? d.event,
                event: d.event,
                date: day(d.date),
                amount: q.netPrice(d.amount, d.pkg?.id)!,
                listAmount: q.couponOff(d.amount!, d.pkg?.id) > 0 ? d.amount : null,
              ),
          ],
          addons: [for (final l in q.lines) if (l.amount != null && !q.freeInProgram(l.addon)) addon(l)],
          travel: q.travel,
          discount: q.discount,
          coupon: coupon(q.programCoupon),
          total: q.programGrandTotal,
          advance: q.advance > 0 ? q.advance : q.programAdvance,
        ));
      }
    } else if (q.pkgs.isNotEmpty) {
      for (final p in q.pkgs) {
        final price = q.prices[p.id];
        if (price == null) continue;
        final off = q.couponOff(price, p.id);
        options.add(QuoteOption(
          key: p.id,
          label: p.name,
          recommended: p.id == q.rec,
          lines: [
            QuoteLine(
              packageId: p.id,
              service: p.name,
              event: q.event,
              date: day(q.date),
              amount: price - off,
              listAmount: off > 0 ? price : null,
            ),
          ],
          addons: [
            for (final l in q.lines)
              if (l.amount != null && !l.addon.includedIn.contains(p.key)) addon(l),
          ],
          travel: q.travel,
          discount: q.discount,
          coupon: coupon(off),
          total: q.totals[p.id]!.total,
          advance: q.advance > 0 ? q.advance : (q.advances[p.id] ?? 0),
        ));
      }
    } else if (q.addonsOnly) {
      options.add(QuoteOption(
        key: 'addons',
        label: 'Add-on services',
        addons: [for (final l in q.lines) if (l.amount != null) addon(l)],
        travel: q.travel,
        discount: q.discount,
        total: q.addonsGrandTotal,
        advance: q.advance,
      ));
    }
    return BookingFormQuote(
      no: q.no,
      multi: q.multi,
      districtId: _districtId ?? '',
      district: q.venue,
      venue: q.venue,
      options: options,
    );
  }

  /// "Save quote to lead": keeps this quote on the lead with the client's
  /// number, so "Convert to booking" can send her the booking form.
  Future<void> _saveQuoteToLead(_Quote q, {bool quiet = false}) async {
    final quote = _formQuote(q);
    // Always say what happened: a quote that silently did not reach the lead
    // leaves "Convert to booking" without its "Copy link for client" button.
    if (quote.options.isEmpty) {
      _showToast(quiet
          ? 'Quote not saved to the lead: no package has a price. Add a price, then tap "Save quote to lead".'
          : 'Pick a package with a price first.');
      return;
    }
    try {
      final svc = ref.read(bookingFormServiceProvider);
      var r = await svc.saveQuote(q.phone, quote, name: q.name);
      if (!r.saved) {
        // The number is on a different client's lead: never save silently.
        if (!mounted) return;
        final other = r.otherLeadName.isEmpty ? 'another client' : r.otherLeadName;
        final go = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            key: const Key('quoteLeadNameMismatch'),
            title: const Text('Number is on another lead'),
            content: Text('${q.phone} is already on $other\'s lead, not ${q.name.isEmpty ? 'this client' : q.name}.\n\n'
                'If the number is wrong, correct it in the quote. A new lead cannot use a number that is already on a lead.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Save to $other\'s lead')),
            ],
          ),
        );
        if (go != true) {
          if (mounted) _showToast('Quote not saved to any lead.');
          return;
        }
        r = await svc.saveQuote(q.phone, quote, name: q.name, leadId: r.otherLeadId);
      }
      final name = r.leadName;
      if (mounted) _showToast('Quote saved to ${name.isEmpty ? 'the lead' : name}\'s lead.');
    } catch (e) {
      if (mounted) _showToast('Quote not saved to the lead: ${friendlyErrorMessage(e)}');
    }
  }

  void _newQuote() {
    final oldDays = _days;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final d in oldDays) {
        d.price.dispose();
      }
    });
    _changed(() {
      _picked = null;
      _rec = null;
      _multi = false;
      _days = [];
      _customAddons = [];
      _savedSvcAddons = {};
      _sel = {};
      _no = null;
      _districtId = null;
      for (final c in [_name, _phone]) {
        c.clear();
      }
      _date = null;
      _event = _events.first;
      _travel.text = '0';
      _discount.text = '0';
      _validDays.text = '15';
      _advance.text = '0';
      _advMode = 'flat';
      _notes.text = _defaultNote;
      _couponCode = '';
      _couponPct = 0;
      _couponPkgIds = const [];
      _couponInput.clear();
    });
    _showToast('Started a new quote');
  }

  /// Applies the typed coupon code: it must be an active coupon from
  /// Services → Coupons (its % comes off the package price only).
  Future<void> _applyCoupon() async {
    final code = _couponInput.text.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '');
    if (code.isEmpty) {
      _showToast('Type the coupon code first');
      return;
    }
    setState(() => _checkingCoupon = true);
    try {
      final coupons = await ref.read(couponServiceProvider).list(activeOnly: true);
      final c = coupons.where((c) => c.code == code).firstOrNull;
      if (!mounted) return;
      if (c == null) {
        _showToast('No active coupon called $code');
        return;
      }
      // A coupon limited to some packages must fit at least one package
      // already in the quote (none picked yet = fine, it applies once picked).
      final inQuote = _multi
          ? {for (final d in _days) if (d.pkgId != null) d.pkgId!}
          : _selectedIds;
      if (inQuote.isNotEmpty && !inQuote.any(c.covers)) {
        final names = [for (final p in _catalog) if (c.packageIds.contains(p.id)) p.name];
        _showToast('${c.code} is not valid for the package(s) in this quote'
            '${names.isEmpty ? '' : ' — it works on ${names.join(', ')}'}');
        return;
      }
      _changed(() {
        _couponCode = c.code;
        _couponPct = c.percent;
        _couponPkgIds = c.packageIds;
        _couponInput.clear();
      });
      _showToast('Coupon ${c.code} applied: ${c.percentText} off the package price');
    } catch (e) {
      if (mounted) _showToast(friendlyErrorMessage(e));
    } finally {
      if (mounted) setState(() => _checkingCoupon = false);
    }
  }

  /// A coupon picked from the list (2026-12-16): applied straight away.
  void _pickCoupon(Coupon c) {
    _changed(() {
      _couponCode = c.code;
      _couponPct = c.percent;
      _couponInput.clear();
    });
    _showToast('Coupon ${c.code} applied: ${c.percentText} off the package price');
  }

  void _removeCoupon() {
    _changed(() {
      _couponCode = '';
      _couponPct = 0;
      _couponPkgIds = const [];
    });
    _showToast('Coupon removed');
  }

  void _setOverride(String id, double? v, Map<String, double?> defaults) {
    setState(() {
      if (v == defaults[id]) {
        _overrides.remove(id);
      } else {
        _overrides[id] = v;
      }
    });
    unawaited(_prefs?.setString(_kPrices, jsonEncode(_overrides)));
  }

  Future<void> _openPriceList(Map<String, double?> defaults, _Pal pal) async {
    await showDialog<void>(
      context: context,
      barrierColor: const Color(0x731E0A0F),
      builder: (ctx) => _PriceListDialog(
        pal: pal,
        catalog: _catalog,
        addons: _listedAddons,
        prices: () => _prices(defaults),
        onChanged: (id, v) => _setOverride(id, v, defaults),
        onRestore: () {
          setState(() => _overrides = {});
          unawaited(_prefs?.remove(_kPrices));
          _showToast('Default prices restored');
        },
      ),
    );
  }

  /// "Paste from WhatsApp": the executive pastes the client's message (our
  /// enquiry template included) and the found details fill the Client fields.
  /// Only fields that were found change; everything else stays as it is.
  Future<void> _pasteFromWhatsapp(_Pal pal, List<District> districts) async {
    final refs = [
      for (final d in districts)
        if (d.isActive) DistrictRef(d.id, d.name),
    ];
    final r = await showDialog<ParsedEnquiry>(
      context: context,
      builder: (_) => _PasteEnquiryDialog(pal: pal, districts: refs, multi: _multi),
    );
    if (r == null || r.isEmpty || !mounted) return;
    final filled = <String>[];
    _changed(() {
      if (r.name.isNotEmpty) {
        _name.text = r.name;
        filled.add('name');
      }
      if (r.phone.isNotEmpty) {
        _phone.text = r.phone;
        filled.add('phone');
      }
      if (r.district != null) {
        _districtId = r.district!.id;
        filled.add('district');
      }
      if (_multi) {
        // One programme day per date: existing days get the dates in order,
        // extra dates add days like "Add day" does.
        final days = [..._days];
        for (var i = 0; i < r.dates.length; i++) {
          if (i < days.length) {
            days[i].date = r.dates[i];
          } else {
            final last = days.isEmpty ? null : days.last;
            days.add(_ProgramDay(
              date: r.dates[i],
              event: last?.event ?? _events.first,
              pkgId: last?.pkgId ?? (_catalog.isEmpty ? null : _catalog.first.id),
            ));
          }
        }
        if (r.event.isNotEmpty && days.isNotEmpty) days.first.event = r.event;
        _days = days;
      } else {
        if (r.dates.isNotEmpty) _date = r.dates.first;
        if (r.event.isNotEmpty) _event = r.event;
      }
      if (r.dates.isNotEmpty) filled.add(r.dates.length > 1 && _multi ? '${r.dates.length} dates' : 'date');
      if (r.event.isNotEmpty) filled.add('event');
    });
    _showToast('Filled ${filled.join(', ')}');
  }

  // ── Build ──────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final pal = Theme.of(context).brightness == Brightness.dark ? _Pal.dark : _Pal.light;
    _pkgsAsync = ref.watch(packagesProvider);
    _catalog = [for (final s in _pkgsAsync.value ?? const <ServicePackage>[]) _Pkg.from(s)];
    _listedAddons = _mergeAddons(
      ref.watch(addonServicesProvider).value ?? const <AddonService>[],
      _savedSvcAddons,
      (id) => _sel[id]?.on == true,
    );
    final districts = ref.watch(districtsProvider).value ?? const <District>[];
    final district = _selectedDistrict(districts);
    final defaults = _defaultPrices(district);
    final q = _compute(_prices(defaults), district?.name ?? '');
    final body = GoogleFonts.archivoTextTheme();

    return Theme(
      data: Theme.of(context).copyWith(textTheme: body),
      child: DefaultTextStyle(
        style: GoogleFonts.archivo(fontSize: 15, height: 1.5, color: pal.fg),
        child: ColoredBox(
          color: pal.bg,
          child: Stack(
            children: [
              Column(
                children: [
                  _AppBar(onPrices: () => _openPriceList(defaults, pal)),
                  Expanded(
                    child: LayoutBuilder(builder: (context, c) {
                      final wide = c.maxWidth >= 960;
                      final builder = _builder(q, pal, district, districts);
                      final sheet = RepaintBoundary(key: _sheetKey, child: _QuoteSheet(q: q));
                      if (!wide) {
                        return SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(16, 24, 16, 60),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [builder, const SizedBox(height: 24), sheet],
                          ),
                        );
                      }
                      final builderWidth = (c.maxWidth * 0.3).clamp(320.0, 420.0);
                      return Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1440),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: builderWidth + 24,
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.fromLTRB(20, 24, 4, 24),
                                  child: builder,
                                ),
                              ),
                              const SizedBox(width: 20),
                              Expanded(
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.fromLTRB(0, 24, 20, 60),
                                  child: sheet,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              ),
              if (_toast != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 24,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(color: pal.fg, borderRadius: BorderRadius.circular(10)),
                      child: Text(_toast!, style: TextStyle(color: pal.bg, fontSize: 14)),
                    ),
                  ),
                ),
              // Offscreen full-width (820px) quote sheet for PDF generation.
              // Guarantees that PDFs sent on WhatsApp or downloaded on mobile
              // have complete, un-clipped details and tables with all columns.
              Positioned(
                left: -99999,
                top: 0,
                child: SizedBox(
                  width: 820,
                  child: RepaintBoundary(
                    key: _pdfSheetKey,
                    child: _QuoteSheet(q: q, forPdf: true),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _districtDropdown(_Pal pal, List<District> districts) {
    final sorted = [...districts.where((d) => d.isActive || d.id == _districtId)]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    // Until districts load, a saved id has no matching item: show the hint
    // and re-seed (via the key) once the list arrives.
    final value = sorted.any((d) => d.id == _districtId) ? _districtId : null;
    return DropdownButtonFormField<String>(
      key: ValueKey('quote-district-${sorted.length}-$value'),
      initialValue: value,
      isExpanded: true,
      isDense: true,
      menuMaxHeight: 360,
      dropdownColor: pal.surface,
      style: TextStyle(fontSize: 15, color: pal.fg),
      hint: Text('Select district', style: TextStyle(fontSize: 15, color: pal.muted.withValues(alpha: 0.7))),
      decoration: _inputDeco(pal, null),
      items: [
        for (final d in sorted)
          DropdownMenuItem(value: d.id, child: Text(d.name, overflow: TextOverflow.ellipsis)),
      ],
      onChanged: (id) => _changed(() => _districtId = id),
    );
  }

  /// The coupon box in Adjustments: the active coupons (Services → Coupons) as
  /// a dropdown you can search by code, % or description — or, when they
  /// can't be loaded, type a code + Apply; once applied, the coupon with a
  /// remove button.
  Widget _couponField(_Quote q, _Pal pal) {
    if (q.hasCoupon) {
      final saved = q.multi
          ? q.programCoupon
          : q.pkgs.fold<double>(0, (m, p) => max(m, q.couponOff(q.prices[p.id] ?? 0, p.id)));
      return Container(
        key: const Key('quoteCouponApplied'),
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        decoration: BoxDecoration(
          color: const Color(0xFFE9F6EE),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFF9CD3B1)),
        ),
        child: Row(children: [
          const Icon(Icons.local_offer_outlined, size: 18, color: Color(0xFF1D7A46)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${q.couponCode} · ${q.couponPctText} off the package'
              '${saved > 0 ? (q.multi || q.pkgs.length == 1 ? ' (−${_inr(saved)})' : ' (up to −${_inr(saved)})') : ''}'
              '${q.couponPkgIds.isEmpty ? '' : '\nOnly on: ${[for (final p in q.catalog) if (q.couponPkgIds.contains(p.id)) p.name].join(', ')}'
                  '${[for (final p in q.pkgs) if (!q.couponPkgIds.contains(p.id)) p.name].isEmpty ? '' : ' · not applied to ${[for (final p in q.pkgs) if (!q.couponPkgIds.contains(p.id)) p.name].join(', ')}'}'}',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF1D7A46)),
            ),
          ),
          IconButton(
            tooltip: 'Remove coupon',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close_rounded, size: 18),
            onPressed: _removeCoupon,
          ),
        ]),
      );
    }
    final coupons = ref.watch(activeCouponsProvider);
    final list = coupons.value;
    // (a failed load is retried by itself: show the typed box meanwhile, not "Loading…")
    if (list == null && coupons.isLoading && !coupons.hasError) {
      return TextField(
        key: const Key('quoteCouponLoading'),
        enabled: false,
        decoration: _inputDeco(pal, 'Loading coupons…'),
      );
    }
    if (list != null && list.isEmpty) {
      return Padding(
        key: const Key('quoteCouponNone'),
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text('No active coupons yet — add one in Services → Coupons', style: TextStyle(fontSize: 13.5, color: pal.muted)),
      );
    }
    if (list != null) return _couponPicker(list, pal);
    // the list could not be loaded: type the code
    return Row(children: [
      Expanded(
        child: TextField(
          key: const Key('quoteCouponInput'),
          controller: _couponInput,
          textCapitalization: TextCapitalization.characters,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9_\- ]'))],
          onSubmitted: (_) => _applyCoupon(),
          style: TextStyle(fontSize: 15, color: pal.fg),
          decoration: _inputDeco(pal, 'e.g. TEAMN10'),
        ),
      ),
      const SizedBox(width: 8),
      SizedBox(
        width: 92,
        child: _Btn(
          pal: pal,
          label: _checkingCoupon ? '…' : 'Apply',
          onTap: _checkingCoupon ? null : _applyCoupon,
        ),
      ),
    ]);
  }

  /// The active coupons as a dropdown: tap to see them all, type to search
  /// (code, % or description); picking one applies it.
  Widget _couponPicker(List<Coupon> list, _Pal pal) {
    final coupons = [...list]..sort((a, b) => a.code.compareTo(b.code));
    OutlineInputBorder b(Color c, [double w = 1]) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: c, width: w));
    return DropdownMenu<Coupon>(
      key: const Key('quoteCouponPicker'),
      controller: _couponInput,
      expandedInsets: EdgeInsets.zero,
      menuHeight: 300,
      enableFilter: true,
      requestFocusOnTap: true, // (phones too: type to search)
      hintText: 'Search or pick a coupon',
      leadingIcon: Icon(Icons.search_rounded, size: 18, color: pal.muted),
      textStyle: TextStyle(fontSize: 15, color: pal.fg),
      inputDecorationTheme: InputDecorationThemeData(
        isDense: true,
        filled: true,
        fillColor: pal.bg,
        hintStyle: TextStyle(color: pal.muted.withValues(alpha: 0.7)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
        border: b(pal.line),
        enabledBorder: b(pal.line),
        focusedBorder: b(pal.accent, 2),
      ),
      menuStyle: MenuStyle(backgroundColor: WidgetStatePropertyAll(pal.surface)),
      filterCallback: (entries, filter) {
        final f = filter.trim().toLowerCase();
        if (f.isEmpty) return entries;
        return entries
            .where((e) =>
                e.value.code.toLowerCase().contains(f) ||
                e.value.description.toLowerCase().contains(f) ||
                e.value.percentText.contains(f))
            .toList();
      },
      dropdownMenuEntries: [
        for (final c in coupons)
          DropdownMenuEntry<Coupon>(
            value: c,
            label: c.code,
            labelWidget: Column(
              key: Key('quoteCouponOption_${c.code}'),
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(c.code, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: pal.fg)),
                if (c.description.trim().isNotEmpty)
                  Text(c.description.trim(), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: pal.muted)),
              ],
            ),
            trailingIcon: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: const Color(0xFFE9F6EE), borderRadius: BorderRadius.circular(999)),
              child: Text('${c.percentText} off',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF1D7A46))),
            ),
          ),
      ],
      onSelected: (c) {
        if (c != null) _pickCoupon(c);
      },
    );
  }

  Widget _builder(_Quote q, _Pal pal, District? district, List<District> districts) {
    Widget field(String label, Widget input) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: TextStyle(fontSize: 12.5, color: pal.muted)),
        const SizedBox(height: 4),
        input,
      ],
    );
    Widget text(TextEditingController c, {String? hint, bool number = false, bool phone = false, int lines = 1}) =>
        TextField(
          controller: c,
          onChanged: (_) => _changed(),
          minLines: lines,
          maxLines: lines == 1 ? 1 : null,
          keyboardType: number
              ? TextInputType.number
              : phone
              ? TextInputType.phone
              : (lines > 1 ? TextInputType.multiline : TextInputType.text),
          inputFormatters: number ? [FilteringTextInputFormatter.digitsOnly] : null,
          style: TextStyle(fontSize: 15, color: pal.fg),
          decoration: _inputDeco(pal, hint),
        );
    Widget row2(Widget a, Widget b) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [Expanded(child: a), const SizedBox(width: 10), Expanded(child: b)],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Quote type: compare package options for one event, or a programme of
        // several dated events (each with its own package) in one quote.
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: false, label: Text('Compare packages'), icon: Icon(Icons.view_column_outlined, size: 18)),
            ButtonSegment(value: true, label: Text('Multi-day program'), icon: Icon(Icons.date_range_outlined, size: 18)),
          ],
          selected: {_multi},
          onSelectionChanged: (s) => _setMulti(s.first),
        ),
        const SizedBox(height: 16),
        _Panel(pal: pal, title: 'Client', children: [
          _Btn(
            pal: pal,
            icon: Icons.content_paste_go_outlined,
            label: 'Paste from WhatsApp',
            onTap: () => _pasteFromWhatsapp(pal, districts),
          ),
          field('Bride / customer name', text(_name, hint: 'e.g. Ayesha Rahman')),
          if (_multi)
            row2(
              field('Phone', text(_phone, hint: '+91', phone: true)),
              field('Venue / district', _districtDropdown(pal, districts)),
            )
          else ...[
            row2(
              field('Phone', text(_phone, hint: '+91', phone: true)),
              field('Wedding date', _DateInput(
                pal: pal,
                value: _date,
                onPick: (d) => _changed(() => _date = d),
              )),
            ),
            row2(
              field('Event', _EventField(
                pal: pal,
                value: _event,
                onChanged: (v) => _changed(() => _event = v),
              )),
              field('Venue / district', _districtDropdown(pal, districts)),
            ),
          ],
        ]),
        const SizedBox(height: 16),
        if (_multi)
          _programPanel(pal, q)
        else
        _Panel(pal: pal, title: 'Packages in this quote', children: [
          if (_catalog.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: _pkgsAsync.isLoading
                  ? const LinearProgressIndicator()
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        _pkgsAsync.hasError
                            ? 'Could not load packages from Services.'
                            : 'No packages yet. Add them in Services → Packages.',
                        style: TextStyle(fontSize: 13, color: pal.muted),
                      ),
                      if (_pkgsAsync.hasError)
                        TextButton(
                          onPressed: () => ref.invalidate(packagesProvider),
                          child: const Text('Try again'),
                        ),
                    ]),
            ),
          for (final p in _catalog)
            _PkgOption(
              pal: pal,
              pkg: p,
              price: q.prices[p.id],
              netPrice: q.netPrice(q.prices[p.id], p.id),
              addons: q.totals[p.id]?.add ?? 0,
              advMode: _advMode,
              districtPrice: district != null &&
                  p.erp.districtPrices.any((d) => d.districtId == district.id),
              on: q.pkgs.contains(p),
              rec: q.rec == p.id,
              onToggle: () {
                final sel = {..._selectedIds};
                if (!sel.remove(p.id)) sel.add(p.id);
                _changed(() {
                  _picked = sel;
                  if (!sel.contains(_rec)) _rec = null;
                });
              },
              // Tap to recommend; tap the recommended one again to clear it.
              onRecommend: () => _changed(() {
                if (q.rec == p.id) {
                  _rec = null;
                } else {
                  _picked = {..._selectedIds, p.id};
                  _rec = p.id;
                }
              }),
            ),
        ]),
        const SizedBox(height: 16),
        _Panel(pal: pal, title: 'Add-ons & guest services', gap: 0, children: [
          for (final (i, a) in _allAddons.indexed)
            _AddonRow(
              pal: pal,
              addon: a,
              first: i == 0,
              price: q.prices[a.id],
              sel: _sel[a.id],
              onToggle: (on) => _changed(() => (_sel[a.id] ??= _AddonSel()).on = on),
              onQty: (n) => _changed(() => _sel[a.id]!.qty = max(1, n)),
              onDelete: _customAddons.contains(a)
                  ? () => _changed(() {
                        _customAddons = [..._customAddons]..remove(a);
                        _sel.remove(a.id);
                      })
                  : null,
            ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: _Btn(
              pal: pal,
              label: 'Add custom service',
              icon: Icons.add_rounded,
              onTap: () => _addCustomAddon(pal),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        _Panel(pal: pal, title: 'Adjustments', children: [
          field('Coupon code (% off the package price)', _couponField(q, pal)),
          row2(
            field('Travel / location charge (₹)', text(_travel, number: true)),
            field('Discount (₹)', text(_discount, number: true)),
          ),
          field('Valid for (days)', text(_validDays, number: true)),
          field(
            'Booking advance to collect',
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SegmentedButton<String>(
                key: const Key('quoteAdvanceMode'),
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'pct', label: Text('15%')),
                  ButtonSegment(value: 'flat', label: Text('₹5,000')),
                  ButtonSegment(value: 'own', label: Text('Own amount')),
                ],
                selected: {_advMode},
                onSelectionChanged: (s) => _changed(() => _advMode = s.first),
              ),
              if (_advMode == 'own') ...[
                const SizedBox(height: 8),
                text(_advance, number: true, hint: 'Advance amount (₹)'),
              ],
            ]),
          ),
          field('Note to client', text(_notes, lines: 3)),
        ]),
        const SizedBox(height: 16),
        _Btn(pal: pal, label: 'Copy WhatsApp message', primary: true, onTap: () => _copyWa(q)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: _Btn(pal: pal, label: 'Send on WhatsApp', icon: Icons.send_rounded, onTap: () => _openWa(q))),
          const SizedBox(width: 8),
          Expanded(
            child: _Btn(
              pal: pal,
              label: _busyPdf ? 'Preparing…' : 'Download PDF',
              icon: Icons.picture_as_pdf_outlined,
              onTap: _busyPdf ? null : () => _downloadPdf(q),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        // TeamN Chat: sends this quote's PDF (the sheet on the right).
        Builder(builder: (context) {
          final problem = q.name.isEmpty
              ? 'Enter the client name'
              : q.phone.replaceAll(RegExp(r'\D'), '').length < 10
                  ? "Enter the client's WhatsApp number"
                  : null;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'TeamN Chat · send the quotation PDF',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: pal.muted),
              ),
              const SizedBox(height: 6),
              WhatsAppSendButtons(
                customerName: q.name,
                enabled: problem == null,
                disabledReason: problem,
                buildDocument: () async => WhatsAppDocument(
                  pdf: await _quotePdfBytes(),
                  filename: _quotePdfName(q),
                  kind: 'quotation',
                  reference: q.no,
                  customerName: q.name,
                  phone: q.phone,
                ),
              ),
            ],
          );
        }),
        const SizedBox(height: 8),
        _Btn(
          pal: pal,
          label: q.multi
              ? 'Create invoice (${q.program.length}-day program)'
              : q.addonsOnly
                  ? 'Create invoice (add-ons only)'
                  : q.pkgs.isEmpty
                      ? 'Create invoice'
                      : 'Create invoice (${q.pkgs.firstWhere((p) => p.id == q.rec, orElse: () => q.pkgs.first).name})',
          icon: Icons.receipt_long_rounded,
          onTap: (q.multi ? q.program.isEmpty : q.pkgs.isEmpty && !q.addonsOnly)
              ? null
              : () => _createInvoice(q, district),
        ),
        const SizedBox(height: 8),
        // Customer took a quote first: turn it into a lead without retyping.
        _Btn(
          pal: pal,
          label: 'Create lead from this quote',
          icon: Icons.person_add_alt_1_rounded,
          onTap: q.name.isEmpty && q.phone.isEmpty ? null : () => _createLead(q),
        ),
        const SizedBox(height: 8),
        // Lead already exists: keep this quote on it for the client's booking form.
        _Btn(
          pal: pal,
          label: 'Save quote to lead',
          icon: Icons.bookmark_add_outlined,
          onTap: q.phone.trim().isEmpty ? null : () => _saveQuoteToLead(q),
        ),
        const SizedBox(height: 8),
        _Btn(pal: pal, label: 'New quote', onTap: _newQuote),
      ],
    );
  }

  /// Lets the sales team add their own service line to this quote.
  Future<void> _addCustomAddon(_Pal pal) async {
    final name = TextEditingController();
    final note = TextEditingController();
    final price = TextEditingController();
    var perPerson = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Add custom service'),
          content: SizedBox(
            width: 400,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(
                controller: name,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Service name *', hintText: 'e.g. Mehendi artist, Groom makeup'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: note,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Details (optional)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: price,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'Price (₹)', hintText: 'Leave empty for "On request"'),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: perPerson,
                onChanged: (v) => setD(() => perPerson = v ?? false),
                title: const Text('Price is per person'),
                controlAffinity: ListTileControlAffinity.leading,
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (name.text.trim().isEmpty) return;
                Navigator.pop(ctx, true);
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      final a = _Addon(
        'c_${DateTime.now().microsecondsSinceEpoch}',
        name.text.trim(),
        note.text.trim(),
        double.tryParse(price.text.trim()),
        perPerson: perPerson,
      );
      // Added on purpose, so it's ticked straight away.
      _changed(() {
        _customAddons = [..._customAddons, a];
        _sel[a.id] = _AddonSel(on: true);
      });
    }
    name.dispose();
    note.dispose();
    price.dispose();
  }

  /// Multi-day programme editor: one card per day.
  Widget _programPanel(_Pal pal, _Quote q) {
    return _Panel(pal: pal, title: 'Program days', children: [
      if (_catalog.isEmpty)
        Text(
          _pkgsAsync.isLoading ? 'Loading packages…' : 'No packages yet. Add them in Services → Packages.',
          style: TextStyle(fontSize: 13, color: pal.muted),
        ),
      for (var i = 0; i < _days.length; i++)
        _ProgramDayCard(
          key: ObjectKey(_days[i]),
          pal: pal,
          no: i + 1,
          day: _days[i],
          catalog: _catalog,
          packagePrice: q.program.length > i && q.program[i].pkg != null ? q.prices[q.program[i].pkg!.id] : null,
          canRemove: _days.length > 1,
          onChanged: () => _changed(),
          onRemove: () => _removeDay(i),
        ),
      _Btn(pal: pal, label: 'Add day', icon: Icons.add_rounded, onTap: _addDay),
      if (q.program.isNotEmpty)
        Row(children: [
          Expanded(
            child: Text('${q.program.length} day${q.program.length == 1 ? '' : 's'} · ${q.programSpan}',
                style: TextStyle(fontSize: 12.5, color: pal.muted)),
          ),
          Text(_inr(q.programTotal),
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: pal.fg)),
        ]),
    ]);
  }
}

/// Editor for one programme day.
class _ProgramDayCard extends StatelessWidget {
  final _Pal pal;
  final int no;
  final _ProgramDay day;
  final List<_Pkg> catalog;
  final double? packagePrice;
  final bool canRemove;
  final VoidCallback onChanged, onRemove;

  const _ProgramDayCard({
    super.key,
    required this.pal,
    required this.no,
    required this.day,
    required this.catalog,
    required this.packagePrice,
    required this.canRemove,
    required this.onChanged,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final pkgValue = catalog.any((p) => p.id == day.pkgId) ? day.pkgId : null;
    Widget label(String t) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(t, style: TextStyle(fontSize: 12, color: pal.muted)),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 12),
      decoration: BoxDecoration(
        color: pal.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: pal.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
            decoration: BoxDecoration(color: _wine, borderRadius: BorderRadius.circular(999)),
            child: Text('Day $no', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
          ),
          const Spacer(),
          if (canRemove)
            IconButton(
              tooltip: 'Remove day $no',
              visualDensity: VisualDensity.compact,
              onPressed: onRemove,
              icon: Icon(Icons.delete_outline_rounded, size: 19, color: pal.muted),
            ),
        ]),
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              label('Date'),
              _DateInput(pal: pal, value: day.date, onPick: (d) {
                day.date = d;
                onChanged();
              }),
            ]),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              label('Event'),
              _EventField(
                pal: pal,
                value: day.event,
                onChanged: (v) {
                  day.event = v;
                  onChanged();
                },
              ),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        label('Package'),
        DropdownButtonFormField<String>(
          key: ValueKey('day-pkg-${catalog.length}-$pkgValue'),
          initialValue: pkgValue,
          isExpanded: true,
          isDense: true,
          dropdownColor: pal.surface,
          style: TextStyle(fontSize: 14, color: pal.fg),
          hint: Text('Choose package', style: TextStyle(color: pal.muted)),
          decoration: _inputDeco(pal, null),
          items: [
            for (final p in catalog)
              DropdownMenuItem(value: p.id, child: Text(p.name, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) {
            day.pkgId = v;
            onChanged();
          },
        ),
        const SizedBox(height: 8),
        label('Price for this day (₹)'),
        TextField(
          controller: day.price,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (_) => onChanged(),
          style: TextStyle(fontSize: 14, color: pal.fg),
          decoration: _inputDeco(
            pal,
            packagePrice == null ? 'Package price' : 'Package price ${_inr(packagePrice!)}',
          ),
        ),
      ]),
    );
  }
}

InputDecoration _inputDeco(_Pal pal, String? hint) {
  OutlineInputBorder b(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(8),
    borderSide: BorderSide(color: c, width: w),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: pal.muted.withValues(alpha: 0.7)),
    isDense: true,
    filled: true,
    fillColor: pal.bg,
    contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
    border: b(pal.line),
    enabledBorder: b(pal.line),
    focusedBorder: b(pal.accent, 2),
  );
}

// ─────────────────────────────────────────────────────────────────────────
//  Builder widgets
// ─────────────────────────────────────────────────────────────────────────
class _AppBar extends StatelessWidget {
  final VoidCallback onPrices;
  const _AppBar({required this.onPrices});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _wine,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        children: [
          Image.asset('assets/images/teamn_logo.png', width: 44, height: 44),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Team N Makeovers',
                    style: GoogleFonts.italiana(fontSize: 24, height: 1, letterSpacing: 0.96, color: Colors.white)),
                const SizedBox(height: 3),
                Text('Bridal Quote Builder',
                    style: TextStyle(fontSize: 12, letterSpacing: 0.24, color: Colors.white.withValues(alpha: 0.75))),
              ],
            ),
          ),
          Material(
            color: Colors.white.withValues(alpha: 0.12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onPrices,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Text('Edit price list', style: TextStyle(fontSize: 13, color: Colors.white)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  final _Pal pal;
  final String title;
  final List<Widget> children;
  final double gap;
  const _Panel({required this.pal, required this.title, required this.children, this.gap = 12});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: pal.surface,
        border: Border.all(color: pal.line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title.toUpperCase(),
              style: TextStyle(fontSize: 12, letterSpacing: 1.2, fontWeight: FontWeight.w600, color: pal.muted)),
          for (final c in children) ...[SizedBox(height: gap == 0 ? 4 : gap), c],
        ],
      ),
    );
  }
}

class _DateInput extends StatelessWidget {
  final _Pal pal;
  final DateTime? value;
  final ValueChanged<DateTime?> onPick;
  const _DateInput({required this.pal, required this.value, required this.onPick});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () async {
        final now = DateTime.now();
        final d = await showDatePicker(
          context: context,
          initialDate: value ?? now,
          firstDate: DateTime(now.year - 1),
          lastDate: DateTime(now.year + 5),
        );
        if (d != null) onPick(d);
      },
      child: InputDecorator(
        decoration: _inputDeco(pal, null).copyWith(
          suffixIcon: value == null
              ? Icon(Icons.calendar_today_outlined, size: 16, color: pal.muted)
              : IconButton(
                  icon: Icon(Icons.close, size: 16, color: pal.muted),
                  onPressed: () => onPick(null),
                ),
          suffixIconConstraints: const BoxConstraints(minWidth: 32, minHeight: 20),
        ),
        child: Text(
          value == null ? 'dd/mm/yyyy' : DateFormat('dd/MM/yyyy').format(value!),
          style: TextStyle(fontSize: 15, color: value == null ? pal.muted.withValues(alpha: 0.7) : pal.fg),
        ),
      ),
    );
  }
}

class _PkgOption extends StatelessWidget {
  final _Pal pal;
  final _Pkg pkg;
  final double? price;

  /// The price after the quote's coupon (shown with [price] struck through).
  final double? netPrice;
  final bool on, rec;

  /// True when [price] is the chosen district's own price.
  final bool districtPrice;

  /// The add-ons ticked that this package does not include (its advance goes up with them).
  final double addons;

  /// 'pct' | 'flat' | 'own' — how the quote's advance is worked out.
  final String advMode;
  final VoidCallback onToggle, onRecommend;
  const _PkgOption({
    this.advMode = 'flat',
    required this.pal,
    required this.pkg,
    required this.price,
    this.netPrice,
    this.districtPrice = false,
    this.addons = 0,
    required this.on,
    required this.rec,
    required this.onToggle,
    required this.onRecommend,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: on ? pal.blush : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: on ? pal.accent : pal.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onToggle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              _Check(pal: pal, value: on, onChanged: (_) => onToggle()),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(TextSpan(children: [
                      TextSpan(text: pkg.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      if (price != null && netPrice != null && netPrice! < price!) ...[
                        const TextSpan(text: '  '),
                        TextSpan(
                          text: _inr(price!),
                          style: TextStyle(color: pal.muted, decoration: TextDecoration.lineThrough),
                        ),
                        TextSpan(text: ' ${_inr(netPrice!)}', style: const TextStyle(fontWeight: FontWeight.w600)),
                      ] else
                        TextSpan(text: '  ${price != null ? _inr(price!) : 'On request'}'),
                    ]), style: TextStyle(fontSize: 15, color: pal.fg)),
                    Text(
                      [
                        if (pkg.tech.isNotEmpty) pkg.tech,
                        _advanceFor(advMode, netPrice ?? price, addons: on ? addons : 0),
                        if (districtPrice) 'district price',
                      ].join(' · '),
                      style: TextStyle(fontSize: 12, color: pal.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Tooltip(
                message: rec ? 'Tap to remove the recommendation' : 'Mark as recommended on this quote',
                child: Material(
                  color: rec ? _wine : pal.surface,
                  shape: StadiumBorder(side: BorderSide(color: rec ? _wine : pal.line)),
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: onRecommend,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(rec ? '★ Recommended' : '☆ Recommend',
                            style: TextStyle(fontSize: 11.5, color: rec ? Colors.white : pal.fg)),
                        if (rec) ...[
                          const SizedBox(width: 4),
                          const Icon(Icons.close_rounded, size: 13, color: Colors.white),
                        ],
                      ]),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Check extends StatelessWidget {
  final _Pal pal;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _Check({required this.pal, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 18,
      height: 18,
      child: Checkbox(
        value: value,
        onChanged: (v) => onChanged(v ?? false),
        activeColor: _wine,
        side: BorderSide(color: pal.muted, width: 1.5),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
      ),
    );
  }
}

class _AddonRow extends StatelessWidget {
  final _Pal pal;
  final _Addon addon;
  final bool first;
  final double? price;
  final _AddonSel? sel;
  final ValueChanged<bool> onToggle;
  final ValueChanged<int> onQty;

  /// Set for custom services: shows a remove button.
  final VoidCallback? onDelete;
  const _AddonRow({
    required this.pal,
    required this.addon,
    required this.first,
    required this.price,
    required this.sel,
    required this.onToggle,
    required this.onQty,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final on = sel?.on == true;
    return Container(
      decoration: BoxDecoration(
        border: first ? null : Border(top: BorderSide(color: pal.line)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: InkWell(
        onTap: () => onToggle(!on),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _Check(pal: pal, value: on, onChanged: onToggle),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(addon.name, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: pal.fg)),
                  if (addon.note.isNotEmpty)
                    Text(addon.note, style: TextStyle(fontSize: 12, height: 1.4, color: pal.muted)),
                  if (addon.perPerson && on) ...[
                    const SizedBox(height: 4),
                    _Qty(pal: pal, value: sel!.qty, onChanged: onQty),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            price == null
                ? Text('On request',
                    style: TextStyle(fontSize: 13, fontStyle: FontStyle.italic, color: pal.muted))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(_inr(price!), style: TextStyle(fontSize: 13, color: pal.fg)),
                      if (addon.perPerson)
                        Text('per person', style: TextStyle(fontSize: 11, color: pal.muted)),
                    ],
                  ),
            if (onDelete != null)
              IconButton(
                tooltip: 'Remove this service',
                visualDensity: VisualDensity.compact,
                onPressed: onDelete,
                icon: Icon(Icons.close_rounded, size: 18, color: pal.muted),
              ),
          ],
        ),
      ),
    );
  }
}

/// Event type: pick from the list, or "Other" to type your own.
class _EventField extends StatelessWidget {
  final _Pal pal;
  final String value;
  final ValueChanged<String> onChanged;
  const _EventField({required this.pal, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final custom = !_events.contains(value);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DropdownButtonFormField<String>(
        key: ValueKey('event-${custom ? _otherEvent : value}'),
        initialValue: custom ? _otherEvent : value,
        isExpanded: true,
        isDense: true,
        dropdownColor: pal.surface,
        style: TextStyle(fontSize: 14, color: pal.fg),
        decoration: _inputDeco(pal, null),
        items: [
          for (final e in _events) DropdownMenuItem(value: e, child: Text(e, overflow: TextOverflow.ellipsis)),
          const DropdownMenuItem(value: _otherEvent, child: Text('Other (type your own)…')),
        ],
        onChanged: (v) {
          if (v == null) return;
          // "Other" starts blank so the sales team types the event name.
          onChanged(v == _otherEvent ? (custom ? value : '') : v);
        },
      ),
      if (custom) ...[
        const SizedBox(height: 6),
        TextFormField(
          initialValue: value,
          autofocus: value.isEmpty,
          textCapitalization: TextCapitalization.words,
          style: TextStyle(fontSize: 14, color: pal.fg),
          decoration: _inputDeco(pal, 'e.g. Sangeet, Baptism, Birthday'),
          onChanged: onChanged,
        ),
      ],
    ]);
  }
}

class _Qty extends StatelessWidget {
  final _Pal pal;
  final int value;
  final ValueChanged<int> onChanged;
  const _Qty({required this.pal, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    Widget btn(String t, int d) => Material(
      color: pal.chip,
      child: InkWell(
        onTap: () => onChanged(value + d),
        child: SizedBox(width: 28, height: 26, child: Center(child: Text(t, style: TextStyle(color: pal.fg)))),
      ),
    );
    return Container(
      decoration: BoxDecoration(border: Border.all(color: pal.line), borderRadius: BorderRadius.circular(8)),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn('−', -1),
          SizedBox(
            width: 38,
            child: Text('$value', textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: pal.fg)),
          ),
          btn('+', 1),
        ],
      ),
    );
  }
}

/// Paste box for a client's WhatsApp reply, with a live preview of what was
/// found. Returns the [ParsedEnquiry] on "Fill", null on cancel.
class _PasteEnquiryDialog extends StatefulWidget {
  final _Pal pal;
  final List<DistrictRef> districts;
  final bool multi;
  const _PasteEnquiryDialog({required this.pal, required this.districts, required this.multi});

  @override
  State<_PasteEnquiryDialog> createState() => _PasteEnquiryDialogState();
}

class _PasteEnquiryDialogState extends State<_PasteEnquiryDialog> {
  final _text = TextEditingController();
  ParsedEnquiry _r = const ParsedEnquiry();

  @override
  void initState() {
    super.initState();
    _text.addListener(_parse);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _parse() => setState(() => _r = parseWhatsappEnquiry(_text.text, widget.districts));

  Future<void> _fromClipboard() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final t = data?.text ?? '';
      if (t.trim().isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Clipboard is empty. Copy the message in WhatsApp first.')),
          );
        }
        return;
      }
      _text.text = t;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not read the clipboard. Paste into the box instead.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = widget.pal;
    final r = _r;
    final typed = _text.text.trim().isNotEmpty;

    Widget row(String label, String? value, {String? note}) {
      final ok = value != null && value.isNotEmpty;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(ok ? Icons.check_circle : Icons.remove_circle_outline,
                size: 18, color: ok ? _sOk : pal.muted.withValues(alpha: 0.6)),
            const SizedBox(width: 8),
            SizedBox(width: 72, child: Text(label, style: TextStyle(fontSize: 13.5, color: pal.muted))),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ok ? value : 'not found',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: ok ? FontWeight.w600 : FontWeight.w400,
                      color: ok ? pal.fg : pal.muted.withValues(alpha: 0.8),
                    )),
                if (note != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(note, style: TextStyle(fontSize: 12, color: pal.muted)),
                  ),
              ]),
            ),
          ],
        ),
      );
    }

    String? dateNote;
    if (r.dates.length > 1) {
      dateNote = widget.multi
          ? 'Fills ${r.dates.length} programme days'
          : 'Only the first date is used. Switch to Multi-day program to use all ${r.dates.length}.';
    }

    return Dialog(
      backgroundColor: pal.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Paste from WhatsApp',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: pal.fg)),
              const SizedBox(height: 4),
              Text(
                'Copy the client\'s whole reply in WhatsApp and paste it here. '
                'No need to delete our message text, it is ignored.',
                style: TextStyle(fontSize: 13, color: pal.muted),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _text,
                autofocus: true,
                minLines: 5,
                maxLines: 9,
                keyboardType: TextInputType.multiline,
                style: TextStyle(fontSize: 14, color: pal.fg),
                decoration: _inputDeco(pal, 'NAME: …\nDISTRICT: …\nPHONE: …\nDATE: …'),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _fromClipboard,
                  icon: const Icon(Icons.content_paste, size: 18),
                  label: const Text('Paste from clipboard'),
                  style: TextButton.styleFrom(foregroundColor: pal.accent),
                ),
              ),
              if (typed) ...[
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: pal.bg,
                    border: Border.all(color: pal.line),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    row('Name', r.name),
                    row('Phone', r.phone),
                    row(
                      'District',
                      r.district?.name,
                      note: r.district == null && r.districtText.isNotEmpty
                          ? '"${r.districtText}" is not in the district list. Pick it yourself.'
                          : null,
                    ),
                    row('Date', r.dates.isEmpty ? null : r.dates.map(_fmtDate).join(', '), note: dateNote),
                    if (r.event.isNotEmpty) row('Event', r.event),
                  ]),
                ),
                const SizedBox(height: 6),
                Text('Only the found details are filled. Other fields stay as they are.',
                    style: TextStyle(fontSize: 12, color: pal.muted)),
              ],
              const SizedBox(height: 16),
              Row(children: [
                Expanded(child: _Btn(pal: pal, label: 'Cancel', onTap: () => Navigator.pop(context))),
                const SizedBox(width: 10),
                Expanded(
                  child: _Btn(
                    pal: pal,
                    primary: true,
                    icon: Icons.check,
                    label: 'Fill details',
                    onTap: r.isEmpty ? null : () => Navigator.pop(context, r),
                  ),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

class _Btn extends StatelessWidget {
  final _Pal pal;
  final String label;
  final bool primary;
  final IconData? icon;
  final VoidCallback? onTap;
  const _Btn({required this.pal, required this.label, this.primary = false, this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    final fg = primary ? Colors.white : pal.fg;
    return Material(
      color: primary ? _wine : pal.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9),
        side: BorderSide(color: primary ? _wine : pal.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[Icon(icon, size: 16, color: fg), const SizedBox(width: 6)],
              Flexible(
                child: Text(label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: fg)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PriceListDialog extends StatefulWidget {
  final _Pal pal;
  final List<_Pkg> catalog;
  final List<_Addon> addons;
  final Map<String, double?> Function() prices;
  final void Function(String id, double? value) onChanged;
  final VoidCallback onRestore;
  const _PriceListDialog({
    required this.pal,
    required this.catalog,
    required this.addons,
    required this.prices,
    required this.onChanged,
    required this.onRestore,
  });

  @override
  State<_PriceListDialog> createState() => _PriceListDialogState();
}

class _PriceListDialogState extends State<_PriceListDialog> {
  late Map<String, TextEditingController> _ctrls = _fresh();

  Map<String, TextEditingController> _fresh() {
    final p = widget.prices();
    String t(double? v) => v == null ? '' : v.round().toString();
    return {
      for (final x in widget.catalog) x.id: TextEditingController(text: t(p[x.id])),
      for (final a in widget.addons) a.id: TextEditingController(text: t(p[a.id])),
    };
  }

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pal = widget.pal;
    final rows = [
      for (final p in widget.catalog)
        (p.id, p.name, [if (p.tech.isNotEmpty) p.tech, 'Services price ${_inr(p.erp.price)}'].join(' · ')),
      for (final a in widget.addons)
        (
          a.id,
          a.name,
          [
            if (a.fromServices) 'Services price ${a.price == null ? 'on request' : _inr(a.price!)}',
            if (a.perPerson) 'per person',
          ].join(' · '),
        ),
    ];
    return Dialog(
      backgroundColor: pal.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 40),
      alignment: Alignment.topCenter,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: DefaultTextStyle(
            style: GoogleFonts.archivo(fontSize: 15, height: 1.5, color: pal.fg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Price list',
                    style: GoogleFonts.italiana(fontSize: 26, height: 1.1, color: pal.accent)),
                const SizedBox(height: 12),
                Text('Package prices come from Services (the district price when a district is chosen). A price changed here applies on this device only. Leave a price empty to show “Price on request”.',
                    style: TextStyle(fontSize: 13, color: pal.muted)),
                const SizedBox(height: 12),
                for (final (id, name, sub) in rows)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.only(top: 8),
                    decoration: BoxDecoration(border: Border(top: BorderSide(color: pal.line))),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(name),
                              if (sub.isNotEmpty)
                                Text(sub, style: TextStyle(fontSize: 11.5, color: pal.muted)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 130,
                          child: TextField(
                            controller: _ctrls[id],
                            textAlign: TextAlign.right,
                            keyboardType: TextInputType.number,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            style: TextStyle(fontSize: 15, color: pal.fg),
                            decoration: _inputDeco(pal, 'On request').copyWith(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                            ),
                            onChanged: (v) => widget.onChanged(id, v.trim().isEmpty ? null : double.parse(v)),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 4),
                Row(children: [
                  Expanded(
                    child: _Btn(
                      pal: pal,
                      label: 'Restore defaults',
                      onTap: () {
                        widget.onRestore();
                        setState(() {
                          for (final c in _ctrls.values) {
                            c.dispose();
                          }
                          _ctrls = _fresh();
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _Btn(pal: pal, label: 'Done', primary: true, onTap: () => Navigator.pop(context)),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
//  Client-facing quote sheet (always light)
// ─────────────────────────────────────────────────────────────────────────
class _QuoteSheet extends StatelessWidget {
  final _Quote q;
  final bool forPdf;
  const _QuoteSheet({required this.q, this.forPdf = false});

  @override
  Widget build(BuildContext context) {
    final display = GoogleFonts.italiana();
    return LayoutBuilder(builder: (context, c) {
      final narrow = forPdf ? false : c.maxWidth < 600;
      return Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xFFFFFDFA),
          borderRadius: forPdf ? BorderRadius.zero : BorderRadius.circular(14),
          boxShadow: forPdf
              ? null
              : const [
                  BoxShadow(color: Color(0x0F3C141E), blurRadius: 2, offset: Offset(0, 1)),
                  BoxShadow(color: Color(0x143C141E), blurRadius: 32, offset: Offset(0, 12)),
                ],
        ),
        child: DefaultTextStyle(
          style: GoogleFonts.archivo(fontSize: 14, height: 1.5, color: _sFg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _head(display, narrow),
              Padding(
                padding: narrow
                    ? const EdgeInsets.fromLTRB(16, 20, 16, 24)
                    : const EdgeInsets.fromLTRB(32, 26, 32, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _client(),
                    const SizedBox(height: 28),
                    if (q.multi) ...[
                      _title(display, 'Your Programme',
                          '${q.program.length} event${q.program.length == 1 ? '' : 's'} · ${q.programSpan}'),
                      _programTable(),
                    ] else if (q.pkgs.isEmpty) ...[
                      if (q.lines.isEmpty)
                        const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Text('Select the packages or add-ons to quote in the builder.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 14, fontStyle: FontStyle.italic, color: _sMuted)),
                        ),
                    ] else ...[
                      _title(display, 'Bridal Makeup Packages', 'Choose the experience that suits your style'),
                      _cards(display, forPdf ? false : c.maxWidth < 760),
                    ],
                    if (_featureRows().isNotEmpty) ...[
                      const SizedBox(height: 28),
                      _title(display, 'What’s Included'),
                      _featuresTable(),
                    ],
                    if (q.lines.isNotEmpty) ...[
                      const SizedBox(height: 28),
                      _title(display, 'Add-ons & Guest Services'),
                      _addonsTable(),
                    ],
                    if (q.multi || q.pkgs.isNotEmpty || q.addonsOnly) ...[
                      const SizedBox(height: 28),
                      _title(
                        display,
                        'Your Total',
                        q.multi
                            ? 'for the whole programme'
                            : q.addonsOnly
                                ? 'for the services above'
                                : 'per package option',
                      ),
                      q.multi
                          ? _programTotalsTable()
                          : q.addonsOnly
                              ? _addonsTotalsTable()
                              : _totalsTable(),
                    ],
                    if (q.onRequest)
                      const Padding(
                        padding: EdgeInsets.fromLTRB(2, 8, 2, 0),
                        child: Text(
                          'Services marked “On request” will be priced during consultation and are not in the totals above.',
                          style: TextStyle(fontSize: 13, fontStyle: FontStyle.italic, color: _sMuted),
                        ),
                      ),
                    if (q.advanceText.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(2, 8, 2, 0),
                        child: Text.rich(TextSpan(children: [
                          const TextSpan(text: 'Booking advance: '),
                          TextSpan(text: q.advanceText, style: const TextStyle(fontWeight: FontWeight.w700)),
                          const TextSpan(text: ' to confirm your date.'),
                        ]), style: const TextStyle(fontSize: 13.5)),
                      ),
                    if (q.notes.isNotEmpty) ...[
                      const SizedBox(height: 28),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: const BoxDecoration(
                          color: Color(0xFFFBF6EF),
                          border: Border(left: BorderSide(color: Color(0xFFD9B98A), width: 3)),
                          borderRadius: BorderRadius.horizontal(right: Radius.circular(8)),
                        ),
                        child: Text(q.notes, style: const TextStyle(fontSize: 13, color: _sBody)),
                      ),
                    ],
                    const SizedBox(height: 28),
                    Container(
                      padding: const EdgeInsets.only(top: 18),
                      decoration: const BoxDecoration(border: Border(top: BorderSide(color: _sLine))),
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 16,
                        runSpacing: 6,
                        children: [
                          Text('Your Look. Your Style. Your Day.',
                              style: display.copyWith(fontSize: 18, letterSpacing: 0.72, color: _wine)),
                          const Text('Team N Makeovers · 8000+ bridal transformations · 6+ years',
                              style: TextStyle(fontSize: 12.5, color: _sMuted)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _head(TextStyle display, bool narrow) {
    TextSpan meta(String k, String v) => TextSpan(children: [
      TextSpan(text: '$k '),
      TextSpan(text: v, style: const TextStyle(color: Color(0xFFF7EED3), fontWeight: FontWeight.w600)),
    ]);
    return Container(
      color: _wine,
      padding: narrow ? const EdgeInsets.symmetric(horizontal: 18, vertical: 22) : const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 22,
        runSpacing: 16,
        children: [
          Image.asset('assets/images/teamn_logo.png', width: 84, height: 84),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 200, maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Bridal Makeup Quote',
                    style: display.copyWith(fontSize: 34, height: 1.05, letterSpacing: 1.7, color: Colors.white)),
                const SizedBox(height: 6),
                const Text('Trained under Feeniya Nizan · Founder, Nizan Makeovers',
                    style: TextStyle(fontSize: 13, color: Color(0xFFF2DFC0))),
              ],
            ),
          ),
          Text.rich(
            TextSpan(children: [
              meta('Quote', q.no),
              const TextSpan(text: '\n'),
              meta('Date', _fmtDate(q.today)),
              const TextSpan(text: '\n'),
              meta('Valid until', _fmtDate(q.validUntil)),
            ]),
            textAlign: narrow ? TextAlign.left : TextAlign.right,
            style: const TextStyle(fontSize: 13, height: 1.7, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _client() {
    final items = [
      ('Prepared for', q.name.isEmpty ? '—' : q.name),
      ('Phone', q.phone.isEmpty ? '—' : q.phone),
      if (q.multi)
        ('Programme', '${q.program.length} day${q.program.length == 1 ? '' : 's'} · ${q.programSpan}')
      else
        ('${q.event.isEmpty ? 'Event' : q.event} date', q.date == null ? 'To be confirmed' : _fmtDate(q.date!)),
      ('Venue', q.venue.isEmpty ? '—' : q.venue),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(color: _sTint, borderRadius: BorderRadius.circular(10)),
      child: LayoutBuilder(builder: (context, c) {
        final cols = max(1, min(4, ((c.maxWidth + 20) / 170).floor()));
        final w = (c.maxWidth - 20 * (cols - 1)) / cols;
        return Wrap(
          spacing: 20,
          runSpacing: 12,
          children: [
            for (final (k, v) in items)
              SizedBox(
                width: w,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(k.toUpperCase(), style: const TextStyle(fontSize: 11, letterSpacing: 1.1, color: _sMuted)),
                    Text(v, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
          ],
        );
      }),
    );
  }

  Widget _title(TextStyle display, String t, [String? sub]) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Wrap(
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 12,
      runSpacing: 4,
      children: [
        Text(t, style: display.copyWith(fontSize: 26, height: 1.1, letterSpacing: 0.78, color: _wine)),
        if (sub != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text(sub, style: const TextStyle(fontSize: 13, fontStyle: FontStyle.italic, color: _sMuted)),
          ),
      ],
    ),
  );

  Widget _cards(TextStyle display, bool stack) {
    Widget card(_Pkg p) {
      final rec = p.id == q.rec;
      final price = q.prices[p.id];
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: rec ? _wine : _sLine, width: rec ? 2 : 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Technique only; the advance is in the line under the prices.
                if (p.tech.isNotEmpty) ...[
                  Text(p.tech.toUpperCase(),
                      style: const TextStyle(fontSize: 11.5, letterSpacing: 1.15, color: _sMuted)),
                  const SizedBox(height: 8),
                ],
                Text(p.name, style: display.copyWith(fontSize: 28, height: 1, letterSpacing: 1.12, color: _wine)),
                const SizedBox(height: 8),
                if (price != null && q.couponOff(price, p.id) > 0) ...[
                  Text(_inr(price),
                      style: const TextStyle(
                          fontSize: 16, height: 1.2, color: _sMuted, decoration: TextDecoration.lineThrough)),
                  Text(_inr(q.netPrice(price, p.id)!),
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, height: 1.3)),
                  _couponTag(),
                ] else
                  Text(price != null ? _inr(price) : 'On request',
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, height: 1.3)),
                if (p.brief.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(p.brief, style: const TextStyle(fontSize: 13.5, fontStyle: FontStyle.italic, color: _sBody)),
                ],
              ],
            ),
          ),
          if (rec)
            Positioned(
              top: -11,
              left: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(color: _wine, borderRadius: BorderRadius.circular(999)),
                child: const Text('RECOMMENDED FOR YOU',
                    style: TextStyle(fontSize: 11, letterSpacing: 0.88, color: Colors.white, height: 1.4)),
              ),
            ),
        ],
      );
    }

    if (stack) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < q.pkgs.length; i++) ...[
            if (i > 0) const SizedBox(height: 14),
            card(q.pkgs[i]),
          ],
        ],
      );
    }
    // Up to three cards per row; more packages wrap onto further rows.
    const perRow = 3;
    final cols = min(perRow, q.pkgs.length);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var start = 0; start < q.pkgs.length; start += perRow)
          Padding(
            padding: const EdgeInsets.only(top: 11, bottom: 6),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < cols; i++) ...[
                    if (i > 0) const SizedBox(width: 14),
                    Expanded(
                      child: start + i < q.pkgs.length ? card(q.pkgs[start + i]) : const SizedBox(),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }

  /// "Coupon TEAMN10 · 10% off" (green pill under a reduced price).
  Widget _couponTag() => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(color: const Color(0xFFE9F6EE), borderRadius: BorderRadius.circular(999)),
          child: Text('Coupon ${q.couponCode} · ${q.couponPctText} off',
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: _sOk)),
        ),
      );

  /// A price cell: "₹45,000", or "~~₹50,000~~ ₹45,000" when the coupon
  /// brought [list] down to [net].
  Widget _strikePrice(double list, double net, {TextStyle style = const TextStyle(), TextAlign align = TextAlign.right}) {
    if (net >= list) return Text(_inr(net), textAlign: align, style: style);
    return Text.rich(
      TextSpan(children: [
        TextSpan(
          text: _inr(list),
          style: style.copyWith(
            fontWeight: FontWeight.w400,
            fontSize: (style.fontSize ?? 14) - 1,
            color: style.color == Colors.white ? const Color(0xFFE6C9CF) : _sMuted,
            decoration: TextDecoration.lineThrough,
          ),
        ),
        const TextSpan(text: '  '),
        TextSpan(text: _inr(net), style: style),
      ]),
      textAlign: align,
    );
  }

  // ── Tables ─────────────────────────────────────────────────────────────
  Widget _table({
    required List<String> header,
    required List<List<Widget>> rows,
    required Map<int, TableColumnWidth> widths,
    required List<TextAlign> align,
    Set<int> recCols = const {},
    bool lastIsTotal = false,
    double minWidth = 0,
  }) {
    Widget cell(Widget child, int col, {Color? bg, TextAlign? a}) => Container(
      color: bg,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      alignment: switch (a ?? align[col]) {
        TextAlign.center => Alignment.topCenter,
        TextAlign.right => Alignment.topRight,
        _ => Alignment.topLeft,
      },
      child: child,
    );
    final table = Table(
      columnWidths: widths,
      defaultVerticalAlignment: TableCellVerticalAlignment.intrinsicHeight,
      children: [
        TableRow(
          decoration: const BoxDecoration(color: _sTint, border: Border(bottom: BorderSide(color: _sLine))),
          children: [
            for (var i = 0; i < header.length; i++)
              cell(
                Text(header[i].toUpperCase(),
                    textAlign: align[i],
                    style: const TextStyle(fontSize: 12.5, letterSpacing: 0.75, fontWeight: FontWeight.w600, color: _sHead)),
                i,
                bg: recCols.contains(i) ? _sRecCol : null,
              ),
          ],
        ),
        for (var r = 0; r < rows.length; r++)
          TableRow(
            decoration: BoxDecoration(
              color: lastIsTotal && r == rows.length - 1 ? _wine : null,
              border: r == rows.length - 1 ? null : const Border(bottom: BorderSide(color: _sLine)),
            ),
            children: [
              for (var i = 0; i < rows[r].length; i++)
                cell(
                  rows[r][i],
                  i,
                  bg: recCols.contains(i)
                      ? (lastIsTotal && r == rows.length - 1 ? _wineDeep : _sRecCol)
                      : null,
                ),
            ],
          ),
      ],
    );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(border: Border.all(color: _sLine), borderRadius: BorderRadius.circular(12)),
      child: LayoutBuilder(builder: (context, c) {
        if (forPdf || c.maxWidth >= minWidth) return table;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(width: minWidth, child: table),
        );
      }),
    );
  }

  /// Multi-day: Day · Date · Event · Package · Amount.
  Widget _programTable() {
    const req = Text('On request', style: TextStyle(fontSize: 13, fontStyle: FontStyle.italic, color: _sMuted));
    return _table(
      header: const ['Day', 'Date', 'Event', 'Package', 'Amount'],
      align: const [TextAlign.center, TextAlign.left, TextAlign.left, TextAlign.left, TextAlign.right],
      widths: const {
        0: FixedColumnWidth(56),
        1: FixedColumnWidth(124),
        2: FlexColumnWidth(1.2),
        3: FlexColumnWidth(1.6),
        4: FixedColumnWidth(120),
      },
      minWidth: 560,
      rows: [
        for (final d in q.program)
          [
            Text('${d.no}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(d.date == null ? 'To be confirmed' : DateFormat('EEE, d MMM y').format(d.date!)),
            Text(d.event),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d.pkg?.name ?? 'To be chosen', style: const TextStyle(fontWeight: FontWeight.w600)),
              if ((d.pkg?.tech ?? '').isNotEmpty)
                Text(d.pkg!.tech, style: const TextStyle(fontSize: 12.5, color: _sMuted)),
            ]),
            d.amount == null ? req : _strikePrice(d.amount!, q.netPrice(d.amount, d.pkg?.id)!),
          ],
      ],
    );
  }

  /// Multi-day: one total for the whole programme.
  Widget _programTotalsTable() {
    const sub = TextStyle(color: _sHead);
    const disc = TextStyle(color: _sOk);
    const tot = TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Colors.white);
    List<Widget> row(String label, String value, TextStyle s) =>
        [Text(label, style: s), Text(value, textAlign: TextAlign.right, style: s)];
    return _table(
      header: const ['', 'Amount'],
      align: const [TextAlign.left, TextAlign.right],
      widths: const {0: FlexColumnWidth(2), 1: FlexColumnWidth(1)},
      lastIsTotal: true,
      rows: [
        [
          Text('Programme (${q.program.length} event${q.program.length == 1 ? '' : 's'})', style: sub),
          _strikePrice(q.programTotal, q.programTotal - q.programCoupon, style: sub),
        ],
        if (q.programCoupon > 0)
          row('Coupon ${q.couponCode} (${q.couponPctText} off the package)', '− ${_inr(q.programCoupon)}', disc),
        if (q.lines.isNotEmpty) row('Add-ons & guests', _inr(q.programAddons), sub),
        if (q.travel > 0) row('Travel / location', _inr(q.travel), sub),
        if (q.discount > 0) row('Discount', '− ${_inr(q.discount)}', disc),
        row('Total', _inr(q.programGrandTotal), tot),
      ],
    );
  }

  /// Add-ons only (no package): one total for the selected services.
  Widget _addonsTotalsTable() {
    const sub = TextStyle(color: _sHead);
    const disc = TextStyle(color: _sOk);
    const tot = TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Colors.white);
    List<Widget> row(String label, String value, TextStyle s) =>
        [Text(label, style: s), Text(value, textAlign: TextAlign.right, style: s)];
    return _table(
      header: const ['', 'Amount'],
      align: const [TextAlign.left, TextAlign.right],
      widths: const {0: FlexColumnWidth(2), 1: FlexColumnWidth(1)},
      lastIsTotal: true,
      rows: [
        row('Add-ons & guests', _inr(q.addonsTotal), sub),
        if (q.travel > 0) row('Travel / location', _inr(q.travel), sub),
        if (q.discount > 0) row('Discount', '− ${_inr(q.discount)}', disc),
        row('Total', _inr(q.addonsGrandTotal), tot),
      ],
    );
  }

  Set<int> _recCols() => {
    for (var i = 0; i < q.pkgs.length; i++)
      if (q.pkgs[i].id == q.rec) i + 1,
  };

  /// Inclusion rows across the quoted packages: the known labels first, then
  /// any extra bullet lines from Services descriptions, in order.
  List<String> _featureRows() {
    final rows = <String>[];
    for (final p in q.pkgs) {
      for (final label in p.features.keys) {
        if (!rows.contains(label)) rows.add(label);
      }
    }
    return rows;
  }

  Widget _featuresTable() {
    final n = q.pkgs.length;
    return _table(
      header: ['Inclusion', for (final p in q.pkgs) p.name],
      align: [TextAlign.left, for (var i = 0; i < n; i++) TextAlign.center],
      widths: {0: const FlexColumnWidth(2.2), for (var i = 1; i <= n; i++) i: const FlexColumnWidth(1)},
      recCols: _recCols(),
      minWidth: 200.0 + 130 * n,
      rows: [
        for (final label in _featureRows())
          [
            Text(label),
            for (final p in q.pkgs)
              // Ticked in Services = ✓; not set = —.
              switch (p.features[label] ?? false) {
                true => const Text('✓', textAlign: TextAlign.center, style: TextStyle(color: _sOk, fontWeight: FontWeight.w700)),
                false => const Text('—', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFC9B6BA))),
                final v => Text('$v', textAlign: TextAlign.center),
              },
          ],
      ],
    );
  }

  Widget _addonsTable() {
    const req = Text('On request', style: TextStyle(fontSize: 13, fontStyle: FontStyle.italic, color: _sMuted));
    return _table(
      header: const ['Service', 'Qty', 'Rate', 'Amount'],
      align: const [TextAlign.left, TextAlign.center, TextAlign.right, TextAlign.right],
      widths: const {
        0: FlexColumnWidth(3),
        1: FixedColumnWidth(64),
        2: FixedColumnWidth(110),
        3: FixedColumnWidth(120),
      },
      minWidth: 520,
      rows: [
        for (final l in q.lines)
          [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.addon.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(l.addon.note, style: const TextStyle(fontSize: 12.5, color: _sMuted)),
                if (q.multi && q.freeInProgram(l.addon))
                  const Text(
                    'Included in your programme',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _sOk),
                  )
                else if (!q.multi && q.freeWith(l.addon).isNotEmpty)
                  Text(
                    'Included free with ${q.freeWith(l.addon).join(' & ')}',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _sOk),
                  ),
              ],
            ),
            Text('${l.qty}', textAlign: TextAlign.center),
            l.rate == null ? req : Text(_inr(l.rate!), textAlign: TextAlign.right),
            l.amount == null ? req : Text(_inr(l.amount!), textAlign: TextAlign.right),
          ],
      ],
    );
  }

  Widget _totalsTable() {
    final n = q.pkgs.length;
    const sub = TextStyle(color: _sHead);
    const disc = TextStyle(color: _sOk);
    const tot = TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Colors.white);
    List<Widget> row(String label, TextStyle s, String Function(_Pkg) v) => [
      Text(label, style: s),
      for (final p in q.pkgs) Text(v(p), textAlign: TextAlign.right, style: s),
    ];
    return _table(
      header: ['', for (final p in q.pkgs) p.name],
      align: [TextAlign.left, for (var i = 0; i < n; i++) TextAlign.right],
      widths: {0: const FlexColumnWidth(1.6), for (var i = 1; i <= n; i++) i: const FlexColumnWidth(1)},
      recCols: _recCols(),
      lastIsTotal: true,
      minWidth: 160.0 + 120 * n,
      rows: [
        [
          Text(q.hasCoupon ? 'Bridal package (coupon ${q.couponCode} · ${q.couponPctText} off)' : 'Bridal package',
              style: sub),
          for (final p in q.pkgs) _strikePrice(q.totals[p.id]!.listBase, q.totals[p.id]!.base, style: sub),
        ],
        if (q.lines.isNotEmpty) row('Add-ons & guests', sub, (p) => _inr(q.totals[p.id]!.add)),
        if (q.travel > 0) row('Travel / location', sub, (_) => _inr(q.travel)),
        if (q.discount > 0) row('Discount', disc, (_) => '− ${_inr(q.discount)}'),
        row('Total', tot, (p) => _inr(q.totals[p.id]!.total)),
      ],
    );
  }
}
