/// Reads client details (name, phone, district, date, event) out of a
/// WhatsApp message the sales team copies and pastes into the Quote builder.
///
/// The pasted text may contain our own automated enquiry template (greeting,
/// empty `NAME:` lines, "tap below" buttons) and WhatsApp copy prefixes like
/// `[07/12/26, 10:15 am] Ayesha: `. Those are ignored, so the executive can
/// paste everything as it is without deleting anything.
library;

/// A district the parser can match against: its id and display name.
class DistrictRef {
  final String id;
  final String name;
  const DistrictRef(this.id, this.name);
}

class ParsedEnquiry {
  final String name;
  final String phone;

  /// The matched district, or null when none of the list matched.
  final DistrictRef? district;

  /// What the client wrote for the district (shown when it did not match).
  final String districtText;

  /// Every date found, in the order written (first = main date).
  final List<DateTime> dates;

  /// An event type from the quote's own list, or '' when none was mentioned.
  final String event;

  const ParsedEnquiry({
    this.name = '',
    this.phone = '',
    this.district,
    this.districtText = '',
    this.dates = const [],
    this.event = '',
  });

  bool get isEmpty => name.isEmpty && phone.isEmpty && district == null && dates.isEmpty && event.isEmpty;
}

// ─────────────────────────────────────────────────────────────────────────
//  Labels and boilerplate
// ─────────────────────────────────────────────────────────────────────────
enum _Field { name, phone, district, date }

const _labels = <_Field, List<String>>{
  _Field.name: ['name', 'bride name', 'bride', 'client name', 'customer name', 'full name', 'peru'],
  _Field.phone: [
    'phone', 'phone no', 'phone number', 'mobile', 'mobile no', 'mobile number', 'mob', 'mob no',
    'contact', 'contact no', 'contact number', 'number', 'ph', 'ph no', 'whatsapp', 'whatsapp no',
    'whatsapp number', 'no',
  ],
  _Field.district: ['district', 'dist', 'place', 'location', 'venue', 'city', 'area', 'jilla'],
  _Field.date: [
    'date', 'dates', 'wedding date', 'event date', 'function date', 'marriage date', 'date of event',
    'date of wedding',
  ],
};

/// Lines of our own template / WhatsApp UI that never hold client details.
final _boiler = RegExp(
  r'thank you for your enquiry|team\s*n\s*makeovers|check our availability|please reply|'
  r'reply with these|tap below|where you found us|^↩|^\[\s*(instagram|friends|others)|'
  r'^(instagram|friends or family|others|facebook|youtube)$|'
  r'this message was deleted|<media omitted>|messages and calls are end-to-end',
  caseSensitive: false,
);

/// Short replies that are never a name.
const _notNames = {
  'hi', 'hello', 'hai', 'hii', 'hiii', 'helo', 'ok', 'okay', 'k', 'yes', 'no', 'thanks', 'thank you',
  'thanku', 'thankyou', 'dear', 'mam', 'maam', 'madam', 'sir', 'good morning', 'good evening',
  'good afternoon', 'good night', 'details', 'my details', 'instagram', 'friends or family', 'others',
  'friends', 'family', 'facebook', 'youtube', 'google', 'reference', 'wedding', 'bride', 'reception',
  'engagement', 'nikah', 'haldi', 'mehendi', 'kerala', 'india', 'please check', 'available',
};

// ─────────────────────────────────────────────────────────────────────────
//  Entry point
// ─────────────────────────────────────────────────────────────────────────

/// Parses [raw] against [districts]. [today] is only for tests (a date with
/// no year means its next occurrence from today).
ParsedEnquiry parseWhatsappEnquiry(String raw, List<DistrictRef> districts, {DateTime? today}) {
  final now = today ?? DateTime.now();
  final lines = _cleanLines(raw);

  String name = '', phone = '', districtText = '', event = '';
  DistrictRef? district;
  final dates = <DateTime>[];
  final loose = <String>[]; // lines without a label, for the fallback pass

  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (_boiler.hasMatch(line)) continue;

    final lv = _labelled(line);
    if (lv == null) {
      loose.add(line);
      continue;
    }
    var (field, value) = lv;
    // "NAME:" with the answer on the next line.
    if (value.isEmpty && i + 1 < lines.length) {
      final next = lines[i + 1];
      if (_labelled(next) == null && !_boiler.hasMatch(next)) {
        value = next;
        i++;
      }
    }
    if (value.isEmpty) continue; // our template's own empty line

    switch (field) {
      case _Field.name:
        if (name.isEmpty) name = _tidyName(value);
      case _Field.phone:
        if (phone.isEmpty) phone = _phoneIn(value) ?? '';
      case _Field.district:
        if (district == null) {
          districtText = value;
          district = _matchDistrict(value, districts);
        }
      case _Field.date:
        if (dates.isEmpty) dates.addAll(_datesIn(value, now));
        if (event.isEmpty) event = _eventIn(value);
    }
  }

  // Fallback: the client answered without labels, one detail per line (or
  // several on one line separated by commas).
  final nameCandidates = <String>[];
  for (final line in loose) {
    var rest = line;
    final pm = _phoneMatch(rest);
    if (pm != null) {
      if (phone.isEmpty) phone = pm.$1;
      rest = rest.replaceRange(pm.$2, pm.$3, ' ');
    }
    final ds = _datesIn(rest, now);
    if (ds.isNotEmpty) {
      if (dates.isEmpty) dates.addAll(ds);
      rest = _stripDates(rest);
    }
    if (event.isEmpty) event = _eventIn(rest);

    for (final part in rest.split(RegExp(r'[,|;/]'))) {
      final t = part.trim();
      if (t.isEmpty) continue;
      final d = _matchDistrict(t, districts);
      if (d != null) {
        if (district == null) {
          district = d;
          districtText = t;
        }
        continue;
      }
      if (_looksLikeName(t)) nameCandidates.add(t);
    }
  }
  if (name.isEmpty && nameCandidates.isNotEmpty) name = _tidyName(nameCandidates.first);

  return ParsedEnquiry(
    name: name,
    phone: phone,
    district: district,
    districtText: district == null ? districtText : district.name,
    dates: dates,
    event: event,
  );
}

// ─────────────────────────────────────────────────────────────────────────
//  Lines
// ─────────────────────────────────────────────────────────────────────────

/// WhatsApp "copy" prefix: `[07/12/26, 10:15 am] Sender: ` or `[10:15, 07/12/2026] Sender: `.
final _copyPrefix = RegExp(r'^\[[^\]]*\d{1,2}[:.]\d{2}[^\]]*\]\s*[^:]{1,40}:\s*');

/// Exported-chat prefix: `07/12/26, 10:15 am - Sender: `.
final _exportPrefix = RegExp(
  r'^\d{1,2}[/.-]\d{1,2}[/.-]\d{2,4},?\s+\d{1,2}[:.]\d{2}(?:\s*[ap]\.?\s*m\.?)?\s+-\s+[^:]{1,40}:\s*',
  caseSensitive: false,
);

List<String> _cleanLines(String raw) {
  final out = <String>[];
  for (var l in raw.split(RegExp(r'\r?\n'))) {
    l = l.replaceFirst(_copyPrefix, '').replaceFirst(_exportPrefix, '');
    // WhatsApp formatting marks and invisible characters.
    l = l.replaceAll(RegExp(r'[*_~`‎‏​⁠﻿]'), '');
    l = l.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (l.isNotEmpty) out.add(l);
  }
  return out;
}

String _norm(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

/// `NAME: x`, `Name - x`, `name = x`, `Name : x`, `Name x` is not a label.
(_Field, String)? _labelled(String line) {
  final m = RegExp(r'^([A-Za-z][A-Za-z .]{0,25}?)\s*[:：=\-–—]+\s*(.*)$').firstMatch(line);
  if (m == null) return null;
  final key = _norm(m.group(1)!);
  for (final e in _labels.entries) {
    if (e.value.contains(key)) return (e.key, m.group(2)!.trim());
  }
  return null;
}

// ─────────────────────────────────────────────────────────────────────────
//  Name
// ─────────────────────────────────────────────────────────────────────────
bool _looksLikeName(String t) {
  final s = t.trim();
  if (s.length < 2 || s.length > 40) return false;
  if (RegExp(r'\d|@|https?:').hasMatch(s)) return false;
  if (!RegExp(r'^[A-Za-z][A-Za-z .\x27]*$').hasMatch(s)) return false;
  if (s.split(' ').length > 5) return false;
  return !_notNames.contains(_norm(s));
}

/// Trims emoji/punctuation; ALL CAPS or all lower case becomes Title Case.
String _tidyName(String v) {
  var s = v.replaceAll(RegExp(r'[^A-Za-z .\x27ഀ-ൿ]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  s = s.replaceAll(RegExp(r'^[.\x27 ]+|[.\x27 ]+$'), '');
  if (s.isEmpty) return '';
  final letters = s.replaceAll(RegExp(r'[^A-Za-z]'), '');
  if (letters.isNotEmpty && (letters == letters.toUpperCase() || letters == letters.toLowerCase())) {
    s = s
        .split(' ')
        .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1).toLowerCase())
        .join(' ');
  }
  return s;
}

// ─────────────────────────────────────────────────────────────────────────
//  Phone
// ─────────────────────────────────────────────────────────────────────────
final _phoneRe = RegExp(r'(?<![\d/.])\+?\d[\d \-]{8,16}\d(?![\d/.])');

/// An Indian mobile as 10 digits (91 / 0 prefix dropped); other numbers keep
/// their digits with a leading +.
String? _phoneIn(String v) => _phoneMatch(v)?.$1;

/// The first phone number in [v]: (number, start, end).
(String, int, int)? _phoneMatch(String v) {
  for (final m in _phoneRe.allMatches(v)) {
    final raw = m.group(0)!.trim();
    var d = raw.replaceAll(RegExp(r'\D'), '');
    if (d.length == 12 && d.startsWith('91')) d = d.substring(2);
    if (d.length == 11 && d.startsWith('0')) d = d.substring(1);
    if (d.length == 10) return (d, m.start, m.end);
    if (raw.startsWith('+') && d.length >= 10 && d.length <= 15) return ('+$d', m.start, m.end);
  }
  return null;
}

// ─────────────────────────────────────────────────────────────────────────
//  Dates
// ─────────────────────────────────────────────────────────────────────────
const _months = {
  'jan': 1, 'january': 1, 'feb': 2, 'february': 2, 'febuary': 2, 'mar': 3, 'march': 3,
  'apr': 4, 'april': 4, 'may': 5, 'jun': 6, 'june': 6, 'jul': 7, 'july': 7, 'aug': 8, 'august': 8,
  'sep': 9, 'sept': 9, 'september': 9, 'oct': 10, 'october': 10, 'nov': 11, 'november': 11,
  'dec': 12, 'december': 12,
};

const _monthAlt =
    r'january|february|febuary|march|april|may|june|july|august|september|october|november|december|'
    r'sept|jan|feb|mar|apr|jun|jul|aug|sep|oct|nov|dec';

/// `12/01/2027`, `12-1-27`, `12.01.2027` (day first). Without a year only
/// `12/01` or `12-01`, so a time like `10.30` is not read as a date.
final _numDate = RegExp(
  r'(?<![\d+./\-])(\d{1,2})\s*([/.\-])\s*(\d{1,2})(?:\s*\2\s*(\d{4}|\d{2}))?(?![\d/.\-:])',
);

/// `12 Jan 2027`, `12th & 13th January`, `12-Jan-27`, `12,13 jan`.
const _dayList = r'(?:\d{1,2}(?!\d)(?:st|nd|rd|th)?\s*(?:,|&|and|\+|to)?\s*)';

final _dayMonth = RegExp(
  '\\b($_dayList+?)(?:of\\s+)?[\\s\\-.]*\\b($_monthAlt)\\b\\.?'
  r'(?:[\s,\-.]*\x27?(\d{4}|\d{2})\b)?',
  caseSensitive: false,
);

/// `Jan 12 2027`, `January 12th, 2027`, `Jan 12 & 13`.
final _monthDay = RegExp(
  '\\b($_monthAlt)\\b\\.?\\s*($_dayList+)'
  r'(?:[\s,]*(\d{4})\b)?',
  caseSensitive: false,
);

List<DateTime> _datesIn(String v, DateTime now) {
  final found = <(int, DateTime)>[]; // (position, date) so they stay in written order

  void add(int pos, int d, int m, int? y) {
    final date = _mkDate(d, m, y, now);
    if (date != null && !found.any((f) => f.$2 == date)) found.add((pos, date));
  }

  var rest = v;
  for (final m in _dayMonth.allMatches(v)) {
    final month = _months[m.group(2)!.toLowerCase()]!;
    final y = _year(m.group(3));
    for (final d in RegExp(r'\d{1,2}').allMatches(m.group(1)!)) {
      add(m.start + d.start, int.parse(d.group(0)!), month, y);
    }
    rest = rest.replaceRange(m.start, m.end, ' ' * (m.end - m.start));
  }
  for (final m in _monthDay.allMatches(rest)) {
    final month = _months[m.group(1)!.toLowerCase()]!;
    final y = _year(m.group(3));
    for (final d in RegExp(r'\d{1,2}').allMatches(m.group(2)!)) {
      add(m.start + d.start, int.parse(d.group(0)!), month, y);
    }
    rest = rest.replaceRange(m.start, m.end, ' ' * (m.end - m.start));
  }
  for (final m in _numDate.allMatches(rest)) {
    final y = m.group(4);
    if ((y == null || y.isEmpty) && m.group(2) == '.') continue; // 10.30 = a time
    var d = int.parse(m.group(1)!), mo = int.parse(m.group(3)!);
    if (mo > 12 && d <= 12) (d, mo) = (mo, d); // written month-first
    add(m.start, d, mo, _year(y));
  }
  found.sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final f in found) f.$2];
}

String _stripDates(String v) =>
    v.replaceAll(_dayMonth, ' ').replaceAll(_monthDay, ' ').replaceAll(_numDate, ' ');

int? _year(String? y) {
  if (y == null || y.isEmpty) return null;
  final n = int.parse(y);
  return n < 100 ? 2000 + n : n;
}

/// A real calendar date; no year = the next time that day comes round.
DateTime? _mkDate(int d, int m, int? y, DateTime now) {
  if (m < 1 || m > 12 || d < 1 || d > 31) return null;
  final today = DateTime(now.year, now.month, now.day);
  var year = y ?? now.year;
  if (year < 2000 || year > now.year + 5) return null;
  var date = DateTime(year, m, d);
  if (date.month != m || date.day != d) return null; // 31 Feb etc.
  if (y == null && date.isBefore(today)) {
    year++;
    date = DateTime(year, m, d);
    if (date.month != m) return null;
  }
  return date;
}

// ─────────────────────────────────────────────────────────────────────────
//  Event
// ─────────────────────────────────────────────────────────────────────────
const _eventWords = <String, String>{
  'save the date': 'Save the date',
  'reception': 'Reception',
  'engagement': 'Engagement',
  'nikah': 'Nikah',
  'nikkah': 'Nikah',
  'haldi': 'Haldi / Mehendi',
  'mehendi': 'Haldi / Mehendi',
  'mehandi': 'Haldi / Mehendi',
  'mehndi': 'Haldi / Mehendi',
  'wedding': 'Wedding',
  'marriage': 'Wedding',
  'kalyanam': 'Wedding',
};

String _eventIn(String v) {
  final s = ' ${_norm(v)} ';
  for (final e in _eventWords.entries) {
    if (s.contains(' ${e.key} ')) return e.value;
  }
  return '';
}

// ─────────────────────────────────────────────────────────────────────────
//  District
// ─────────────────────────────────────────────────────────────────────────

/// Other ways people write each Kerala district (all lower case, no spaces).
const _districtGroups = [
  ['thiruvananthapuram', 'trivandrum', 'tvm', 'tvpm', 'thiruvanathapuram', 'trivandram'],
  ['kollam', 'quilon', 'klm'],
  ['pathanamthitta', 'pathanamthita', 'pta', 'pathanamtitta'],
  ['alappuzha', 'alleppey', 'alapuzha', 'alappey', 'alpy', 'alappuza'],
  ['kottayam', 'ktm', 'kotayam'],
  ['idukki', 'idduki', 'iduki'],
  ['ernakulam', 'kochi', 'cochin', 'ekm', 'ernakulum', 'eranakulam'],
  ['thrissur', 'trichur', 'tcr', 'trissur', 'thrisur', 'thrishur'],
  ['palakkad', 'palghat', 'pkd', 'palakad'],
  ['malappuram', 'mlp', 'malapuram', 'malappuam'],
  ['kozhikode', 'calicut', 'clt', 'kozhikkode', 'kozikode', 'kozhicode'],
  ['wayanad', 'wayanadu', 'wynd', 'waynad'],
  ['kannur', 'cannanore', 'knr', 'kanur'],
  ['kasaragod', 'kasargod', 'kasaragode', 'kasarkode', 'ksd', 'kasargode'],
  ['bengaluru', 'bangalore', 'blr', 'banglore'],
  ['chennai', 'madras'],
  ['coimbatore', 'kovai', 'cbe'],
];

String _key(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');

DistrictRef? _matchDistrict(String value, List<DistrictRef> districts) {
  if (districts.isEmpty) return null;
  final words = _norm(value).split(' ').where((w) => w.isNotEmpty && !RegExp(r'\d').hasMatch(w)).toList();
  if (words.isEmpty) return null;
  final tries = <String>{
    words.join(),
    ...words,
    for (var i = 0; i + 1 < words.length; i++) words[i] + words[i + 1],
  }.where((t) => t.length >= 3).toList();

  // Spellings each district answers to: its own name plus its group's.
  final keyed = <(DistrictRef, Set<String>)>[];
  for (final d in districts) {
    final own = _key(d.name);
    final keys = {own};
    for (final g in _districtGroups) {
      if (g.any((s) => s == own || _close(s, own))) keys.addAll(g);
    }
    keyed.add((d, keys));
  }

  for (final t in tries) {
    for (final (d, keys) in keyed) {
      if (keys.contains(t)) return d;
    }
  }
  // Small typos ("Ernakulm", "Kozhicod").
  for (final t in tries) {
    if (t.length < 5) continue;
    for (final (d, keys) in keyed) {
      if (keys.any((k) => k.length >= 5 && _close(k, t))) return d;
    }
  }
  return null;
}

/// Edit distance ≤ 1 for short words, ≤ 2 for long ones.
bool _close(String a, String b) {
  final limit = max2(a.length, b.length) >= 9 ? 2 : 1;
  if ((a.length - b.length).abs() > limit) return false;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
    var rowMin = cur[0];
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      cur[j] = min3(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost);
      if (cur[j] < rowMin) rowMin = cur[j];
    }
    if (rowMin > limit) return false;
    prev = cur;
  }
  return prev[b.length] <= limit;
}

int max2(int a, int b) => a > b ? a : b;
int min3(int a, int b, int c) => a < b ? (a < c ? a : c) : (b < c ? b : c);
