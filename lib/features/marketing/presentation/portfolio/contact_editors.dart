import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/features/marketing/data/contacts_models.dart';
import 'package:nizan_crm/features/marketing/data/team_models.dart' show TeamRefusal;
import 'package:nizan_crm/features/marketing/presentation/kit/mkt_kit.dart';
import 'package:nizan_crm/features/marketing/presentation/portfolio/contacts_widgets.dart';
import 'package:nizan_crm/features/marketing/services/contacts_service.dart';

// Add or change a celebrity or a vendor. The server checks every field (utils/marketingContacts.js) and says what to fix; a name
// already in the list is refused with where to find it.

InputDecoration _dec(String label, {String? hint, String? prefix}) => InputDecoration(labelText: label, hintText: hint, prefixText: prefix, isDense: true, border: const OutlineInputBorder());

/// Add a celebrity, or change [celebrity]. Returns the saved row (null when closed).
Future<CelebrityRow?> showCelebrityEditor(BuildContext context, {CelebrityRow? celebrity}) => showContactForm<CelebrityRow>(context, _CelebrityForm(celebrity: celebrity));

/// Add a vendor, or change [vendor]. Returns the saved row (null when closed).
Future<VendorRow?> showVendorEditor(BuildContext context, {VendorRow? vendor}) => showContactForm<VendorRow>(context, _VendorForm(vendor: vendor));

/// The frame both forms share: the title, the fields (scrolling), the refusal and Cancel / Save.
class _FormFrame extends StatelessWidget {
  const _FormFrame({required this.title, required this.fields, required this.error, required this.saving, required this.onSave, required this.saveLabel, required this.keyPrefix});
  final String title, saveLabel, keyPrefix;
  final List<Widget> fields;
  final String? error;
  final bool saving;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [Text(title, style: mktText(19, weight: FontWeight.w800)), const SizedBox(height: 12), ...fields]),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: Mkt.border))),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (error != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(error!, key: Key('${keyPrefix}_error'), style: mktText(12.5, weight: FontWeight.w600, color: Mkt.bad))),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              OutlinedButton(key: Key('${keyPrefix}_cancel'), onPressed: saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
              const SizedBox(width: 10),
              FilledButton(
                key: Key('${keyPrefix}_save'),
                style: FilledButton.styleFrom(backgroundColor: Mkt.maroon),
                onPressed: saving ? null : onSave,
                child: saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Text(saveLabel),
              ),
            ]),
          ]),
        ),
      ]);
}

/// Two fields side by side on a wide form, one under the other on a phone.
Widget _pair(Widget a, Widget b) => LayoutBuilder(
      builder: (context, box) => box.maxWidth >= 440
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const SizedBox(width: 10), Expanded(child: b)])
          : Column(children: [a, const SizedBox(height: 10), b]),
    );

const _gap = SizedBox(height: 10);

class _CelebrityForm extends ConsumerStatefulWidget {
  const _CelebrityForm({this.celebrity});
  final CelebrityRow? celebrity;
  @override
  ConsumerState<_CelebrityForm> createState() => _CelebrityFormState();
}

class _CelebrityFormState extends ConsumerState<_CelebrityForm> {
  late final CelebrityRow? _c = widget.celebrity;
  late final _name = TextEditingController(text: _c?.name ?? '');
  late final _city = TextEditingController(text: _c?.city ?? '');
  late final _instagram = TextEditingController(text: _c?.instagram ?? '');
  late final _followers = TextEditingController(text: _c?.followers == null ? '' : '${_c!.followers}');
  late final _photo = TextEditingController(text: _c?.photoUrl ?? '');
  late final _manager = TextEditingController(text: _c?.managerName ?? '');
  late final _managerPhone = TextEditingController(text: _c?.managerPhone ?? '');
  late final _managerEmail = TextEditingController(text: _c?.managerEmail ?? '');
  late final _feeMin = TextEditingController(text: _c?.feeMin == null ? '' : '${_c!.feeMin}');
  late final _feeMax = TextEditingController(text: _c?.feeMax == null ? '' : '${_c!.feeMax}');
  late final _notes = TextEditingController(text: _c?.notes ?? '');
  late String _profession = _c?.profession ?? 'actress';
  late String _status = _c?.status ?? 'prospect';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _city, _instagram, _followers, _photo, _manager, _managerPhone, _managerEmail, _feeMin, _feeMax, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().length < 2) {
      setState(() => _error = 'Type the celebrity’s name.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final body = {
      'name': _name.text.trim(),
      'profession': _profession,
      'status': _status,
      'city': _city.text.trim(),
      'instagram': _instagram.text.trim(),
      'followers': _followers.text.trim(),
      'photoUrl': _photo.text.trim(),
      'managerName': _manager.text.trim(),
      'managerPhone': _managerPhone.text.trim(),
      'managerEmail': _managerEmail.text.trim(),
      'feeMin': _feeMin.text.trim(),
      'feeMax': _feeMax.text.trim(),
      'notes': _notes.text.trim(),
    };
    try {
      final saved = await ref.read(marketingContactsServiceProvider).saveCelebrity(body, id: _c?.id);
      refreshContacts(ref);
      if (mounted) Navigator.pop(context, saved);
    } on TeamRefusal catch (r) {
      if (mounted) setState(() { _error = r.message; _saving = false; });
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showErrorSnackBar(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) => _FormFrame(
        keyPrefix: 'celeb',
        title: _c == null ? 'Add a celebrity' : 'Edit ${_c.name}',
        saveLabel: _c == null ? 'Add' : 'Save',
        error: _error,
        saving: _saving,
        onSave: _save,
        fields: [
          TextField(key: const Key('celeb_name'), controller: _name, decoration: _dec('Name')),
          _gap,
          _pair(
            DropdownButtonFormField<String>(key: const Key('celeb_profession'), isExpanded: true, initialValue: _profession, decoration: _dec('Known as'), items: [for (final p in kCelebrityProfessions) DropdownMenuItem(value: p.$1, child: Text(p.$2))], onChanged: (v) => setState(() => _profession = v ?? _profession)),
            DropdownButtonFormField<String>(key: const Key('celeb_status'), isExpanded: true, initialValue: _status, decoration: _dec('Relationship'), items: [for (final s in kCelebrityStatuses) DropdownMenuItem(value: s.$1, child: Text(s.$2))], onChanged: (v) => setState(() => _status = v ?? _status)),
          ),
          _gap,
          _pair(
            TextField(key: const Key('celeb_instagram'), controller: _instagram, decoration: _dec('Instagram', hint: '@handle or link')),
            TextField(key: const Key('celeb_followers'), controller: _followers, keyboardType: TextInputType.number, decoration: _dec('Followers', hint: '250000')),
          ),
          _gap,
          _pair(
            TextField(key: const Key('celeb_city'), controller: _city, decoration: _dec('City', hint: 'Kochi')),
            TextField(key: const Key('celeb_photo'), controller: _photo, decoration: _dec('Photo link (optional)', hint: 'https://…')),
          ),
          const SizedBox(height: 14),
          Text('Manager / contact', style: mktText(13, weight: FontWeight.w800)),
          _gap,
          TextField(key: const Key('celeb_manager'), controller: _manager, decoration: _dec('Manager’s name')),
          _gap,
          _pair(
            TextField(key: const Key('celeb_manager_phone'), controller: _managerPhone, keyboardType: TextInputType.phone, decoration: _dec('Phone')),
            TextField(key: const Key('celeb_manager_email'), controller: _managerEmail, keyboardType: TextInputType.emailAddress, decoration: _dec('Email')),
          ),
          const SizedBox(height: 14),
          Text('Fee (₹, what they usually ask)', style: mktText(13, weight: FontWeight.w800)),
          _gap,
          _pair(
            TextField(key: const Key('celeb_fee_min'), controller: _feeMin, keyboardType: TextInputType.number, decoration: _dec('From', prefix: '₹ ')),
            TextField(key: const Key('celeb_fee_max'), controller: _feeMax, keyboardType: TextInputType.number, decoration: _dec('Up to', prefix: '₹ ')),
          ),
          _gap,
          TextField(key: const Key('celeb_notes'), controller: _notes, minLines: 2, maxLines: 4, decoration: _dec('Notes', hint: 'Likes, dislikes, dates to avoid…')),
        ],
      );
}

class _VendorForm extends ConsumerStatefulWidget {
  const _VendorForm({this.vendor});
  final VendorRow? vendor;
  @override
  ConsumerState<_VendorForm> createState() => _VendorFormState();
}

class _VendorFormState extends ConsumerState<_VendorForm> {
  late final VendorRow? _v = widget.vendor;
  late final _name = TextEditingController(text: _v?.name ?? '');
  late final _contact = TextEditingController(text: _v?.contactName ?? '');
  late final _phone = TextEditingController(text: _v?.phone ?? '');
  late final _email = TextEditingController(text: _v?.email ?? '');
  late final _city = TextEditingController(text: _v?.city ?? '');
  late final _instagram = TextEditingController(text: _v?.instagram ?? '');
  late final _portfolio = TextEditingController(text: _v?.portfolioUrl ?? '');
  late final _rate = TextEditingController(text: _v?.rate == null ? '' : '${_v!.rate}');
  late final _rateNote = TextEditingController(text: _v?.rateNote ?? '');
  late final _notes = TextEditingController(text: _v?.notes ?? '');
  late String _type = _v?.type ?? 'photographer';
  late String _unit = _v?.rateUnit ?? 'per_day';
  late int _rating = _v?.rating ?? 0;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _contact, _phone, _email, _city, _instagram, _portfolio, _rate, _rateNote, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().length < 2) {
      setState(() => _error = 'Type the vendor’s name.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final body = {
      'name': _name.text.trim(),
      'type': _type,
      'contactName': _contact.text.trim(),
      'phone': _phone.text.trim(),
      'email': _email.text.trim(),
      'city': _city.text.trim(),
      'instagram': _instagram.text.trim(),
      'portfolioUrl': _portfolio.text.trim(),
      'rate': _rate.text.trim(),
      'rateUnit': _unit,
      'rateNote': _rateNote.text.trim(),
      'rating': _rating,
      'notes': _notes.text.trim(),
    };
    try {
      final saved = await ref.read(marketingContactsServiceProvider).saveVendor(body, id: _v?.id);
      refreshContacts(ref);
      if (mounted) Navigator.pop(context, saved);
    } on TeamRefusal catch (r) {
      if (mounted) setState(() { _error = r.message; _saving = false; });
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showErrorSnackBar(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) => _FormFrame(
        keyPrefix: 'vendor',
        title: _v == null ? 'Add a vendor' : 'Edit ${_v.name}',
        saveLabel: _v == null ? 'Add' : 'Save',
        error: _error,
        saving: _saving,
        onSave: _save,
        fields: [
          _pair(
            TextField(key: const Key('vendor_name'), controller: _name, decoration: _dec('Name', hint: 'Studio or person')),
            DropdownButtonFormField<String>(key: const Key('vendor_type'), isExpanded: true, initialValue: _type, decoration: _dec('What they do'), items: [for (final t in kVendorTypes) DropdownMenuItem(value: t.$1, child: Text(t.$2))], onChanged: (v) => setState(() => _type = v ?? _type)),
          ),
          _gap,
          _pair(
            TextField(key: const Key('vendor_contact'), controller: _contact, decoration: _dec('Contact person')),
            TextField(key: const Key('vendor_phone'), controller: _phone, keyboardType: TextInputType.phone, decoration: _dec('Phone')),
          ),
          _gap,
          _pair(
            TextField(key: const Key('vendor_email'), controller: _email, keyboardType: TextInputType.emailAddress, decoration: _dec('Email')),
            TextField(key: const Key('vendor_city'), controller: _city, decoration: _dec('City')),
          ),
          _gap,
          _pair(
            TextField(key: const Key('vendor_instagram'), controller: _instagram, decoration: _dec('Instagram', hint: '@handle or link')),
            TextField(key: const Key('vendor_portfolio'), controller: _portfolio, decoration: _dec('Portfolio link', hint: 'https://…')),
          ),
          const SizedBox(height: 14),
          Text('Rate', style: mktText(13, weight: FontWeight.w800)),
          _gap,
          _pair(
            TextField(key: const Key('vendor_rate'), controller: _rate, keyboardType: TextInputType.number, decoration: _dec('Amount', prefix: '₹ ')),
            DropdownButtonFormField<String>(key: const Key('vendor_rate_unit'), isExpanded: true, initialValue: _unit, decoration: _dec('For'), items: [for (final u in kRateUnits) DropdownMenuItem(value: u.$1, child: Text(u.$2))], onChanged: (v) => setState(() => _unit = v ?? _unit)),
          ),
          _gap,
          TextField(key: const Key('vendor_rate_note'), controller: _rateNote, decoration: _dec('Rate note', hint: 'Travel extra, half day ₹8,000…')),
          const SizedBox(height: 14),
          Row(children: [Text('Our rating', style: mktText(13, weight: FontWeight.w800)), const SizedBox(width: 12), KeyedSubtree(key: const Key('vendor_rating'), child: RatingStars(rating: _rating, size: 22, onChanged: (v) => setState(() => _rating = v)))]),
          _gap,
          TextField(key: const Key('vendor_notes'), controller: _notes, minLines: 2, maxLines: 4, decoration: _dec('Notes')),
        ],
      );
}
