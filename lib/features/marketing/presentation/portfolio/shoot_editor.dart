import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/utils/rupees.dart';
import 'package:nizan_crm/features/marketing/data/contacts_models.dart';
import 'package:nizan_crm/features/marketing/data/portfolio_models.dart';
import 'package:nizan_crm/features/marketing/data/team_models.dart';
import 'package:nizan_crm/features/marketing/presentation/kit/mkt_kit.dart';
import 'package:nizan_crm/features/marketing/presentation/portfolio/link_pickers.dart';
import 'package:nizan_crm/features/marketing/presentation/portfolio/portfolio_widgets.dart';
import 'package:nizan_crm/features/marketing/services/portfolio_service.dart';
import 'package:nizan_crm/features/marketing/services/team_service.dart';
import 'package:nizan_crm/services/district_service.dart';
import 'package:nizan_crm/services/package_service.dart';

/// Plan a shoot (on [day]) or change [shoot]: the brand, content pillar, date, crew (the team and makeup artists), the work (CRM booking)
/// it covers and what it should produce — typed once. The planned outputs are what Shoot Reports compare the delivered assets against.
/// [booking] opens a new plan for that work: the work is linked and its day and client fill the plan. [celebrity] opens a new plan with
/// that celebrity on it (their page's "Plan a shoot with them").
/// [makeupOn] opens it with Makeup switched on (the plan's "Book the makeup").
Future<void> showShootEditor(BuildContext context, WidgetRef ref, {ShootDetail? shoot, DateTime? day, BookingBrief? booking, CelebrityChip? celebrity, bool makeupOn = false}) {
  final form = _ShootForm(shoot: shoot, day: day, booking: booking, celebrity: celebrity, makeupOn: makeupOn);
  if (MediaQuery.sizeOf(context).width >= 760) {
    return showDialog<void>(context: context, builder: (_) => Dialog(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: form)));
  }
  return showModalBottomSheet<void>(context: context, isScrollControlled: true, useSafeArea: true, showDragHandle: true, builder: (_) => Padding(padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom), child: form));
}

class _ShootForm extends ConsumerStatefulWidget {
  const _ShootForm({this.shoot, this.day, this.booking, this.celebrity, this.makeupOn = false});
  final ShootDetail? shoot;
  final bool makeupOn;
  final DateTime? day;
  final BookingBrief? booking;
  final CelebrityChip? celebrity;

  @override
  ConsumerState<_ShootForm> createState() => _ShootFormState();
}

class _ShootFormState extends ConsumerState<_ShootForm> {
  late final _title = TextEditingController(text: widget.shoot?.summary.title ?? (widget.booking == null ? '' : [widget.booking!.customerName, widget.booking!.service].where((x) => x.isNotEmpty).join(' – ')));
  late final _category = TextEditingController(text: widget.shoot?.summary.category ?? '');
  late final _pillar = TextEditingController(text: widget.shoot?.pillar ?? '');
  late final _location = TextEditingController(text: widget.shoot?.summary.location ?? '');
  late final _cover = TextEditingController(text: widget.shoot?.summary.coverUrl ?? '');
  late final _objective = TextEditingController(text: widget.shoot?.objective ?? '');
  late final _audience = TextEditingController(text: widget.shoot?.audience ?? '');
  late final _notes = TextEditingController(text: widget.shoot?.notes ?? '');
  late final _otherCrew = TextEditingController(text: (widget.shoot?.crew ?? const []).where((c) => c.memberId == null && c.employeeId == null).map((c) => c.role.isEmpty ? c.name : '${c.name} – ${c.role}').join(', '));
  late final Map<String, TextEditingController> _planned = {for (final o in kOutputKeys) o.$1: TextEditingController(text: (widget.shoot?.summary.planned[o.$1] ?? 0) == 0 ? '' : '${widget.shoot!.summary.planned[o.$1]}')};
  late String _brand = widget.shoot?.summary.brand ?? 'main';
  late String _type = widget.shoot?.summary.shootType.isNotEmpty == true ? widget.shoot!.summary.shootType : 'Full Shoot';
  late String _status = widget.shoot?.summary.status ?? 'planned';
  late DateTime _date = DateTime.tryParse(widget.shoot?.summary.shootDate ?? '') ?? widget.day ?? DateTime.tryParse(widget.booking?.eventDate ?? '') ?? DateTime.now();
  // the work the shoot covers; a saved shoot's link may only be known by its id
  late BookingBrief? _booking = widget.shoot?.booking ?? widget.booking;
  late String? _bookingId = widget.shoot?.summary.bookingId ?? widget.booking?.id;
  // the makeup artists on the crew, with the name and role saved on the plan
  late final Map<String, CrewMember> _artists = {for (final c in widget.shoot?.crew ?? const <CrewMember>[]) if (c.employeeId != null && c.memberId == null) c.employeeId!: c};
  TimeOfDay? _start, _end;
  late final Set<String> _crew = {for (final c in widget.shoot?.crew ?? const <CrewMember>[]) if (c.memberId != null) c.memberId!};
  // the celebrities on the shoot (id → name, in the order picked) and the vendors hired, each line with what they do and the amount
  late final Map<String, String> _celebs = {for (final c in widget.shoot?.summary.celebrities ?? const <CelebrityChip>[]) c.id: c.name, if (widget.celebrity != null) widget.celebrity!.id: widget.celebrity!.name};
  late final List<_VendorLine> _vendors = [for (final v in widget.shoot?.vendors ?? const <ShootVendorLine>[]) _VendorLine(vendorId: v.vendorId, name: v.name, typeLabel: v.typeLabel, service: v.service, amount: v.amount)];
  // the shoot's Makeup part: Makeup needed → the server books its makeup artists (a ₹0 "Marketing shoot" work named after the shoot,
  // for the Artist Head to staff) and keeps that booking on the shoot's day and place, with these packages and times
  late bool _makeupOn = widget.makeupOn || (widget.shoot?.makeup.needed ?? false);
  late final Map<String, String> _makeupPkgs = {for (final p in widget.shoot?.makeup.packages ?? const <MakeupPackage>[]) p.id: p.name};
  late String? _makeupDistrict = widget.shoot?.makeup.districtId;
  late final _makeupPin = TextEditingController(text: widget.shoot?.makeup.pincode ?? '');
  late TimeOfDay? _makeupStart = _timeOf(widget.shoot?.makeup.startTime ?? '');
  late TimeOfDay? _makeupEnd = _timeOf(widget.shoot?.makeup.endTime ?? '');
  bool _saving = false;
  String? _error;

  /// The shoot's own makeup booking (made from its Makeup part) is the work it names: linked and let go only by Makeup.
  bool get _ownMakeup => widget.shoot?.booking?.workType == 'marketing_shoot' && _bookingId == widget.shoot?.summary.bookingId;

  /// It covers another work (a bride's, an influencer's): that booking is its makeup — no Makeup part of its own.
  bool get _coversOtherWork => _bookingId != null && !_ownMakeup;

  /// Booked as a live marketing-shoot / influencer-collaboration work (and still linked to it): the day, time and place are the work's — changed on the booking.
  bool get _followsWork => widget.shoot?.booking?.followsWork == true && _bookingId == widget.shoot?.summary.bookingId;

  int get _vendorTotal => _vendors.fold(0, (t, v) => t + (int.tryParse(v.amount.text.replaceAll(RegExp(r'[,₹\s]'), '')) ?? 0));

  @override
  void initState() {
    super.initState();
    _start = _timeOf(widget.shoot?.summary.startTime ?? '');
    _end = _timeOf(widget.shoot?.summary.endTime ?? '');
  }

  @override
  void dispose() {
    for (final c in [_title, _category, _pillar, _location, _cover, _objective, _audience, _notes, _otherCrew, _makeupPin, ..._planned.values]) {
      c.dispose();
    }
    for (final v in _vendors) {
      v.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(now.year - 2), lastDate: DateTime(now.year + 2));
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickTime(bool start) async {
    final t = await showTimePicker(context: context, initialTime: (start ? _start : _end) ?? const TimeOfDay(hour: 9, minute: 0));
    if (t != null) setState(() => start ? _start = t : _end = t);
  }

  Future<void> _pickMakeupTime(bool start) async {
    final t = await showTimePicker(context: context, initialTime: (start ? _makeupStart ?? _start : _makeupEnd) ?? const TimeOfDay(hour: 9, minute: 0));
    if (t != null) setState(() => start ? _makeupStart = t : _makeupEnd = t);
  }

  Future<void> _pickBooking() async {
    final r = await pickBooking(context, selectedId: _bookingId, around: TeamFilter.day(_date));
    if (r == null || !mounted) return;
    setState(() {
      _booking = r.value;
      _bookingId = r.value?.id;
    });
  }

  Future<void> _save(ShootSetup setup) async {
    if (_title.text.trim().length < 2) {
      setState(() => _error = 'Give the shoot a title.');
      return;
    }
    final makeupOn = _makeupOn && !_coversOtherWork;
    if (makeupOn && _makeupPkgs.isEmpty) {
      setState(() => _error = 'Pick the makeup package(s), or turn Makeup off.');
      return;
    }
    if (makeupOn && _makeupStart == null && _start == null) {
      setState(() => _error = 'Give the makeup a start time (or the shoot one).');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final crew = <CrewMember>[
      for (final m in setup.members) if (_crew.contains(m.id)) CrewMember(memberId: m.id, name: m.name, role: m.role),
      // a team member on the plan who is not in the list just now (it has not loaded, or they are no longer active) stays on it as saved
      for (final c in widget.shoot?.crew ?? const <CrewMember>[])
        if (c.memberId != null && _crew.contains(c.memberId) && !setup.members.any((m) => m.id == c.memberId)) CrewMember(memberId: c.memberId, name: c.name, role: c.role),
      for (final a in _artists.values) CrewMember(employeeId: a.employeeId, name: a.name, role: a.role),
      for (final part in _otherCrew.text.split(',').map((x) => x.trim()).where((x) => x.isNotEmpty))
        CrewMember(name: part.split(RegExp(r'\s[–-]\s')).first.trim(), role: part.contains(RegExp(r'\s[–-]\s')) ? part.split(RegExp(r'\s[–-]\s')).last.trim() : ''),
    ];
    final body = <String, dynamic>{
      'title': _title.text.trim(),
      'brand': _brand,
      'category': _category.text.trim(),
      'pillar': _pillar.text.trim(),
      'shootType': _type,
      // a plan that follows its work never sends them (the server keeps them in step with the work)
      if (!_followsWork) ...{
        'shootDate': TeamFilter.day(_date),
        'startTime': _start == null ? '' : hhmm(_start!),
        'endTime': _end == null ? '' : hhmm(_end!),
        'location': _location.text.trim(),
      },
      'coverUrl': _cover.text.trim(),
      'brief': {'objective': _objective.text.trim(), 'audience': _audience.text.trim(), 'notes': _notes.text.trim()},
      'planned': {for (final e in _planned.entries) e.key: int.tryParse(e.value.text.trim()) ?? (e.value.text.trim().isEmpty ? 0 : -1)},
      'crew': [for (final c in crew) c.toJson()],
      'bookingId': _bookingId,
      'celebrityIds': _celebs.keys.toList(),
      'vendors': [for (final v in _vendors) {'vendorId': v.vendorId, 'service': v.service.text.trim(), 'amount': v.amount.text.trim()}],
      if (widget.shoot != null) 'status': _status,
      // the Makeup part — not on a shoot that covers another work (that booking is its makeup)
      if (!_coversOtherWork)
        'makeup': {
          'needed': makeupOn,
          'packageIds': _makeupPkgs.keys.toList(),
          'districtId': _makeupDistrict,
          'pincode': _makeupPin.text.replaceAll(RegExp(r'\s'), ''),
          'startTime': _makeupStart == null ? '' : hhmm(_makeupStart!),
          'endTime': _makeupEnd == null ? '' : hhmm(_makeupEnd!),
        },
    };
    try {
      await ref.read(marketingPortfolioServiceProvider).saveShoot(body, id: widget.shoot?.summary.id);
      refreshPortfolio(ref);
      if (mounted) Navigator.pop(context);
    } on TeamRefusal catch (r) {
      if (mounted) setState(() { _error = r.message; _saving = false; });
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showErrorSnackBar(context, e);
      }
    }
  }

  /// Makeup: needed → the artists are booked from here (the Artist Head staffs the booking); off → that booking is cancelled.
  Widget _makeup() {
    final booked = _ownMakeup ? widget.shoot!.booking! : null;
    final fromBooking = [for (final a in _artists.values) if (a.fromWork) a.name];
    if (_coversOtherWork) {
      return Column(key: const Key('shoot_makeup_covered'), crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Makeup', style: mktText(13, weight: FontWeight.w800)),
        Text('The work this shoot covers${_booking == null ? '' : ' (${_booking!.label})'} is its makeup — its artists are booked there.', style: mktText(11.5, color: Mkt.inkSoft)),
      ]);
    }
    final pkgs = _makeupOn ? ref.watch(packagesProvider).maybeWhen(data: (l) => l, orElse: () => const []) : const [];
    final districts = _makeupOn ? ref.watch(districtsProvider).maybeWhen(data: (l) => l, orElse: () => const []) : const [];
    final districtItems = <String, String>{for (final d in districts) d.id: d.name};
    if (_makeupDistrict != null && !districtItems.containsKey(_makeupDistrict)) districtItems[_makeupDistrict!] = widget.shoot?.makeup.districtName.isNotEmpty == true ? widget.shoot!.makeup.districtName : 'Saved district';
    return Column(key: const Key('shoot_makeup'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Makeup', style: mktText(13, weight: FontWeight.w800)),
            Text('Books the makeup artists from here — a ₹0 Marketing-shoot work named after this shoot, on its day and place, for the Artist Head to staff.', style: mktText(11.5, color: Mkt.inkSoft)),
          ]),
        ),
        Switch(key: const Key('shoot_makeup_switch'), value: _makeupOn, activeThumbColor: Mkt.maroon, onChanged: (v) => setState(() => _makeupOn = v)),
      ]),
      if (booked != null)
        Padding(
          key: const Key('shoot_makeup_booking'),
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            'Booked as work ${booked.bookingNumber}${fromBooking.isEmpty ? ' · waiting for the Artist Head to assign artists' : ' · ${fromBooking.join(', ')}'}',
            style: mktText(11.5, weight: FontWeight.w700, color: Mkt.primary),
          ),
        ),
      if (!_makeupOn && booked != null && widget.shoot!.makeup.needed)
        Padding(
          key: const Key('shoot_makeup_off_note'),
          padding: const EdgeInsets.only(top: 4),
          child: Text('Saving cancels its makeup booking ${booked.bookingNumber} — its artists are freed.', style: mktText(11.5, weight: FontWeight.w600, color: Mkt.bad)),
        ),
      if (_makeupOn) ...[
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          for (final e in _makeupPkgs.entries)
            InputChip(key: Key('shoot_makeup_pkg_${e.key}'), avatar: const Icon(Icons.brush_rounded, size: 15, color: Mkt.maroon), label: Text(e.value.isEmpty ? 'Package' : e.value, style: mktText(11.5)), onDeleted: () => setState(() => _makeupPkgs.remove(e.key)), visualDensity: VisualDensity.compact),
          PopupMenuButton<String>(
            key: const Key('shoot_makeup_pkg_add'),
            tooltip: 'Add a makeup package',
            enabled: pkgs.any((p) => !_makeupPkgs.containsKey(p.id)),
            onSelected: (id) => setState(() => _makeupPkgs[id] = pkgs.firstWhere((p) => p.id == id).name),
            itemBuilder: (_) => [for (final p in pkgs) if (!_makeupPkgs.containsKey(p.id)) PopupMenuItem(value: p.id, child: Text(p.name))],
            child: Chip(avatar: const Icon(Icons.add_rounded, size: 16, color: Mkt.primary), label: Text(pkgs.isEmpty ? 'Packages load here…' : 'Add a package', style: mktText(11.5, weight: FontWeight.w700, color: Mkt.primary)), visualDensity: VisualDensity.compact),
          ),
        ]),
        const SizedBox(height: 10),
        LayoutBuilder(builder: (context, box) {
          final district = DropdownButtonFormField<String>(
            key: const Key('shoot_makeup_district'),
            isExpanded: true,
            initialValue: _makeupDistrict,
            decoration: _dec('District (prices the packages)'),
            items: [for (final e in districtItems.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
            onChanged: (v) => setState(() => _makeupDistrict = v),
          );
          final pin = TextField(key: const Key('shoot_makeup_pincode'), controller: _makeupPin, keyboardType: TextInputType.number, maxLength: 6, decoration: _dec('Pincode').copyWith(counterText: ''));
          if (box.maxWidth >= 420) return Row(children: [Expanded(flex: 3, child: district), const SizedBox(width: 10), Expanded(flex: 2, child: pin)]);
          return Column(children: [district, const SizedBox(height: 10), pin]);
        }),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          MktPill(key: const Key('shoot_makeup_start'), label: _makeupStart == null ? 'Makeup starts' : 'Makeup ${_makeupStart!.format(context)}', icon: Icons.brush_rounded, trailing: false, onTap: () => _pickMakeupTime(true)),
          MktPill(key: const Key('shoot_makeup_end'), label: _makeupEnd == null ? 'Makeup ends' : 'Ends ${_makeupEnd!.format(context)}', icon: Icons.schedule_rounded, trailing: false, onTap: () => _pickMakeupTime(false)),
        ]),
        const SizedBox(height: 4),
        Text('No makeup start = the shoot\'s start; no end = two hours.', style: mktText(11, color: Mkt.inkSoft)),
      ],
    ]);
  }

  InputDecoration _dec(String label, {String? hint}) => InputDecoration(labelText: label, hintText: hint, isDense: true, border: const OutlineInputBorder());

  /// The celebrities on the shoot — a celebrity shoot; its gallery items become their portfolio.
  Widget _celebrities(ShootSetup setup) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Celebrities', style: mktText(13, weight: FontWeight.w800)),
        Text('A celebrity shoot — its photos and videos become their portfolio.', style: mktText(11.5, color: Mkt.inkSoft)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          for (final e in _celebs.entries)
            InputChip(key: Key('shoot_celeb_${e.key}'), avatar: const Icon(Icons.star_rounded, size: 15, color: Mkt.pink), label: Text(e.value, style: mktText(11.5)), onDeleted: () => setState(() => _celebs.remove(e.key)), visualDensity: VisualDensity.compact),
          if (setup.celebrities.any((c) => !_celebs.containsKey(c.id)))
            PopupMenuButton<String>(
              key: const Key('shoot_celeb_add'),
              tooltip: 'Add a celebrity',
              onSelected: (id) => setState(() => _celebs[id] = setup.celebrities.firstWhere((c) => c.id == id).name),
              itemBuilder: (_) => [for (final c in setup.celebrities) if (!_celebs.containsKey(c.id)) PopupMenuItem(value: c.id, child: Text('${c.name} · ${c.profession}'))],
              child: Chip(avatar: const Icon(Icons.add_rounded, size: 16, color: Mkt.primary), label: Text('Add a celebrity', style: mktText(11.5, weight: FontWeight.w700, color: Mkt.primary)), visualDensity: VisualDensity.compact),
            )
          else if (_celebs.isEmpty)
            Text('No celebrities in the list yet — add them in the Celebrities tab.', style: mktText(11.5, color: Mkt.inkSoft)),
        ]),
      ]);

  /// A line off the form; its fields are let go once the form has redrawn without them.
  void _removeVendor(int i) {
    final gone = _vendors.removeAt(i);
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => gone.dispose());
  }

  /// The vendors hired: who, what they do on this shoot, the amount agreed (₹, optional).
  Widget _vendorLines(ShootSetup setup) {
    final total = _vendorTotal;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text('Vendors', style: mktText(13, weight: FontWeight.w800))),
        if (total > 0) Text('Agreed ${rupees(total.toDouble())}', key: const Key('shoot_vendor_total'), style: mktText(12, weight: FontWeight.w800, color: Mkt.primary)),
      ]),
      Text('Photographers, jewellery, costume, stylists… and the amount agreed with each.', style: mktText(11.5, color: Mkt.inkSoft)),
      const SizedBox(height: 6),
      for (final (i, v) in _vendors.indexed)
        Padding(
          key: ObjectKey(v),
          padding: const EdgeInsets.only(bottom: 8),
          child: LayoutBuilder(key: Key('shoot_vendor_line_$i'), builder: (context, box) {
            final who = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(v.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: mktText(12.5, weight: FontWeight.w700)),
              Text(v.typeLabel, maxLines: 1, overflow: TextOverflow.ellipsis, style: mktText(10.5, color: Mkt.inkSoft)),
            ]);
            final service = TextField(key: Key('shoot_vendor_service_$i'), controller: v.service, decoration: _dec('What they do', hint: 'Bridal stills'));
            final amount = TextField(key: Key('shoot_vendor_amount_$i'), controller: v.amount, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: _dec('Amount ₹', hint: v.rateHint));
            final remove = IconButton(key: Key('shoot_vendor_remove_$i'), tooltip: 'Remove', visualDensity: VisualDensity.compact, onPressed: () => _removeVendor(i), icon: const Icon(Icons.close_rounded, size: 18));
            if (box.maxWidth >= 480) return Row(children: [Expanded(flex: 4, child: who), const SizedBox(width: 8), Expanded(flex: 5, child: service), const SizedBox(width: 8), SizedBox(width: 120, child: amount), remove]);
            return Column(children: [
              Row(children: [Expanded(child: who), remove]),
              const SizedBox(height: 6),
              Row(children: [Expanded(child: service), const SizedBox(width: 8), SizedBox(width: 120, child: amount)]),
            ]);
          }),
        ),
      if (setup.vendors.isNotEmpty)
        PopupMenuButton<String>(
          key: const Key('shoot_vendor_add'),
          tooltip: 'Add a vendor',
          onSelected: (id) {
            final x = setup.vendors.firstWhere((v) => v.id == id);
            setState(() => _vendors.add(_VendorLine(vendorId: x.id, name: x.name, typeLabel: x.typeLabel, rateHint: x.rate == null ? '' : '${rupees(x.rate!.toDouble())} ${contactLabel(kRateUnits, x.rateUnit)}')));
          },
          itemBuilder: (_) => [for (final v in setup.vendors) PopupMenuItem(value: v.id, child: Text('${v.name} · ${v.typeLabel}'))],
          child: Chip(avatar: const Icon(Icons.add_rounded, size: 16, color: Mkt.primary), label: Text('Add a vendor', style: mktText(11.5, weight: FontWeight.w700, color: Mkt.primary)), visualDensity: VisualDensity.compact),
        )
      else
        Text('No vendors in the list yet — add them in the Vendors tab.', style: mktText(11.5, color: Mkt.inkSoft)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final setup = ref.watch(shootSetupProvider).maybeWhen(data: (s) => s, orElse: () => const ShootSetup());
    final editing = widget.shoot != null;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Flexible(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(editing ? 'Edit shoot plan' : 'New shoot plan', style: mktText(19, weight: FontWeight.w800)),
            const SizedBox(height: 12),
            TextField(key: const Key('shoot_title'), controller: _title, decoration: _dec('Shoot title')),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: DropdownButtonFormField<String>(key: const Key('shoot_brand'), isExpanded: true, initialValue: _brand, decoration: _dec('Brand'), items: const [DropdownMenuItem(value: 'main', child: Text('Main')), DropdownMenuItem(value: 'kerala', child: Text('Kerala'))], onChanged: (v) => setState(() => _brand = v ?? _brand))),
              const SizedBox(width: 10),
              Expanded(child: DropdownButtonFormField<String>(key: const Key('shoot_type'), isExpanded: true, initialValue: setup.shootTypes.contains(_type) ? _type : null, decoration: _dec('Shoot type'), items: [for (final t in {...setup.shootTypes, _type}) DropdownMenuItem(value: t, child: Text(t))], onChanged: (v) => setState(() => _type = v ?? _type))),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: TextField(key: const Key('shoot_category'), controller: _category, decoration: _dec('Category', hint: 'Bridal Makeup'))),
              const SizedBox(width: 10),
              Expanded(child: TextField(key: const Key('shoot_pillar'), controller: _pillar, decoration: _dec('Content pillar', hint: 'Bridal · Trust'))),
            ]),
            if (setup.categories.isNotEmpty)
              Padding(padding: const EdgeInsets.only(top: 6), child: Wrap(spacing: 6, runSpacing: 4, children: [for (final c in setup.categories.take(8)) ActionChip(label: Text(c, style: mktText(11)), visualDensity: VisualDensity.compact, onPressed: () => setState(() => _category.text = c))])),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              MktPill(key: const Key('shoot_date'), label: shootDay(TeamFilter.day(_date), pattern: 'EEE d MMM yyyy'), icon: Icons.calendar_today_outlined, trailing: false, onTap: _followsWork ? null : _pickDate),
              MktPill(key: const Key('shoot_start'), label: _start == null ? 'Start time' : _start!.format(context), icon: Icons.schedule_rounded, trailing: false, onTap: _followsWork ? null : () => _pickTime(true)),
              MktPill(key: const Key('shoot_end'), label: _end == null ? 'End time' : _end!.format(context), icon: Icons.schedule_rounded, trailing: false, onTap: _followsWork ? null : () => _pickTime(false)),
            ]),
            const SizedBox(height: 10),
            TextField(key: const Key('shoot_location'), controller: _location, readOnly: _followsWork, decoration: _dec('Location', hint: 'Studio 1, Kozhikode')),
            if (_followsWork)
              Padding(
                key: const Key('shoot_follows_work'),
                padding: const EdgeInsets.only(top: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.lock_outline_rounded, size: 14, color: Mkt.inkSoft),
                  const SizedBox(width: 5),
                  Expanded(child: Text('The day, time, place and makeup artists come from its work ${widget.shoot!.booking!.label} — change them on the booking.', style: mktText(11.5, color: Mkt.inkSoft))),
                ]),
              ),
            const SizedBox(height: 10),
            LinkField(
              key: const Key('shoot_booking'),
              label: _ownMakeup ? 'Its makeup booking' : 'Work (booking) this shoot covers',
              icon: Icons.event_note_outlined,
              hint: 'None — a brand shoot',
              value: _bookingId == null ? null : (_booking == null ? 'A linked booking' : '${_booking!.label}${_booking!.eventDate == null ? '' : ' · ${shootDay(_booking!.eventDate!, pattern: 'd MMM')}'}'),
              // its own makeup booking is made and let go by Makeup below
              locked: _ownMakeup,
              note: _ownMakeup ? 'Made by Makeup below — turn Makeup off to let it go.' : null,
              onTap: _pickBooking,
              onClear: _ownMakeup
                  ? null
                  : () => setState(() {
                        _booking = null;
                        _bookingId = null;
                      }),
            ),
            const SizedBox(height: 14),
            _makeup(),
            if (editing) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(key: const Key('shoot_status'), isExpanded: true, initialValue: _status, decoration: _dec('Status'), items: [for (final s in kShootStatuses) DropdownMenuItem(value: s.$1, child: Text(s.$2))], onChanged: (v) => setState(() => _status = v ?? _status)),
              if (_status == 'cancelled' && widget.shoot!.summary.status != 'cancelled' && (widget.shoot?.booking?.followsWork == true || (_ownMakeup && widget.shoot!.makeup.needed)))
                Padding(
                  key: const Key('shoot_cancel_work_note'),
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('Saving cancels its ${_ownMakeup ? 'makeup booking' : 'work'} ${widget.shoot!.booking!.label} too — its artists are freed.', style: mktText(11.5, weight: FontWeight.w600, color: Mkt.bad)),
                ),
            ],
            const SizedBox(height: 14),
            Text('Crew', style: mktText(13, weight: FontWeight.w800)),
            const SizedBox(height: 6),
            if (setup.members.isEmpty) Text('The team list loads here.', style: mktText(11.5, color: Mkt.inkSoft)) else Wrap(spacing: 6, runSpacing: 6, children: [for (final m in setup.members) MktFilterChip(key: Key('shoot_crew_${m.id}'), label: m.role.isEmpty ? m.name : '${m.name} · ${m.role}', selected: _crew.contains(m.id), onTap: () => setState(() => _crew.contains(m.id) ? _crew.remove(m.id) : _crew.add(m.id)))]),
            const SizedBox(height: 10),
            Text('Makeup artists', style: mktText(12, weight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              for (final a in _artists.values)
                // an artist given on the work stays while the work has them (assigned on the booking, not here)
                a.fromWork && (_followsWork || _ownMakeup)
                    ? Chip(key: Key('shoot_artist_${a.employeeId}'), avatar: const Icon(Icons.lock_outline_rounded, size: 14, color: Mkt.inkSoft), label: Text('${a.role.isEmpty ? a.name : '${a.name} · ${a.role}'} · from the ${_ownMakeup ? 'makeup booking' : 'work'}', style: mktText(11.5)), visualDensity: VisualDensity.compact)
                    : InputChip(key: Key('shoot_artist_${a.employeeId}'), label: Text(a.role.isEmpty ? a.name : '${a.name} · ${a.role}', style: mktText(11.5)), onDeleted: () => setState(() => _artists.remove(a.employeeId)), visualDensity: VisualDensity.compact),
              if (setup.artists.any((a) => !_artists.containsKey(a.id)))
                PopupMenuButton<String>(
                  key: const Key('shoot_artist_add'),
                  tooltip: 'Add a makeup artist',
                  onSelected: (id) {
                    final a = setup.artists.firstWhere((x) => x.id == id);
                    setState(() => _artists[id] = CrewMember(employeeId: a.id, name: a.name, role: a.role));
                  },
                  itemBuilder: (_) => [for (final a in setup.artists) if (!_artists.containsKey(a.id)) PopupMenuItem(value: a.id, child: Text(a.role.isEmpty ? a.name : '${a.name} · ${a.role}'))],
                  child: Chip(avatar: const Icon(Icons.add_rounded, size: 16, color: Mkt.primary), label: Text('Add a makeup artist', style: mktText(11.5, weight: FontWeight.w700, color: Mkt.primary)), visualDensity: VisualDensity.compact),
                )
              else if (_artists.isEmpty)
                Text('No makeup artists on the staff list.', style: mktText(11.5, color: Mkt.inkSoft)),
            ]),
            const SizedBox(height: 8),
            TextField(key: const Key('shoot_other_crew'), controller: _otherCrew, decoration: _dec('Others (name – role, comma separated)', hint: 'Makeup artist – Makeup, Model')),
            const SizedBox(height: 14),
            _celebrities(setup),
            const SizedBox(height: 14),
            _vendorLines(setup),
            const SizedBox(height: 14),
            Text('Planned outputs', style: mktText(13, weight: FontWeight.w800)),
            Text('Shoot Reports compare what is delivered against these.', style: mktText(11.5, color: Mkt.inkSoft)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [for (final o in kOutputKeys) SizedBox(width: 118, child: TextField(key: Key('shoot_planned_${o.$1}'), controller: _planned[o.$1], keyboardType: TextInputType.number, decoration: _dec(o.$2)))]),
            const SizedBox(height: 14),
            TextField(key: const Key('shoot_objective'), controller: _objective, minLines: 2, maxLines: 3, decoration: _dec('Objective')),
            const SizedBox(height: 10),
            TextField(key: const Key('shoot_audience'), controller: _audience, decoration: _dec('Audience')),
            const SizedBox(height: 10),
            TextField(key: const Key('shoot_notes'), controller: _notes, minLines: 2, maxLines: 4, decoration: _dec('Notes')),
            const SizedBox(height: 10),
            TextField(key: const Key('shoot_cover'), controller: _cover, decoration: _dec('Cover picture link (optional)', hint: 'https://…')),
            const SizedBox(height: 6),
            // the moodboard is built in its own tab (pictures from the phone or computer, and links) — an edit here never touches it
            Text('Moodboard pictures and links are added in the plan\'s Moodboard tab.', key: const Key('shoot_moodboard_note'), style: mktText(11.5, color: Mkt.inkSoft)),
          ]),
        ),
      ),
      Container(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: Mkt.border))),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_error!, key: const Key('shoot_error'), style: mktText(12.5, weight: FontWeight.w600, color: Mkt.bad))),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            OutlinedButton(key: const Key('shoot_cancel'), onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
            const SizedBox(width: 10),
            FilledButton(key: const Key('shoot_save'), style: FilledButton.styleFrom(backgroundColor: Mkt.maroon), onPressed: _saving ? null : () => _save(setup), child: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Text(editing ? 'Save' : 'Create plan')),
          ]),
        ]),
      ),
    ]);
  }
}

/// "09:30" → 9:30 ('' or anything else → null).
TimeOfDay? _timeOf(String s) => RegExp(r'^\d{2}:\d{2}$').hasMatch(s) ? TimeOfDay(hour: int.parse(s.substring(0, 2)), minute: int.parse(s.substring(3))) : null;

/// A vendor line on the shoot form: the vendor, and the fields for what they do and the amount agreed.
class _VendorLine {
  _VendorLine({required this.vendorId, required this.name, required this.typeLabel, String service = '', int? amount, this.rateHint = ''})
      : service = TextEditingController(text: service),
        amount = TextEditingController(text: amount == null ? '' : '$amount');
  final String vendorId, name, typeLabel, rateHint;
  final TextEditingController service, amount;
  void dispose() {
    service.dispose();
    amount.dispose();
  }
}
