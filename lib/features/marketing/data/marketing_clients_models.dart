// Marketing → Clients: every live booking of the dates (by EVENT date) with the review form the client filled (backend
// utils/marketingClients.js, GET /api/marketing/clients). Phone and email come MASKED unless she ticked "You may contact me about offers and
// new looks" on the review form; her Instagram only with that tick or "You may tag my social media". No street address, no staff notes.

int _i(dynamic v) => (v as num?)?.toInt() ?? 0;
int? _in(dynamic v) => (v as num?)?.toInt();
double _d(dynamic v) => (v as num?)?.toDouble() ?? 0;
double? _dn(dynamic v) => (v as num?)?.toDouble();
String _s(dynamic v) => v?.toString() ?? '';
Map<String, dynamic> _m(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> _l(dynamic v) => ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
List<String> _ls(dynamic v) => ((v as List?) ?? const []).map(_s).toList();
DateTime? _dt(dynamic v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

const kClientReviewFilters = [('all', 'Any review'), ('submitted', 'Reviewed'), ('not_submitted', 'Sent, not filled'), ('not_sent', 'Not sent')];
const kClientRatingFilters = [('all', 'Any rating'), ('5', '5 stars'), ('4plus', '4 stars and up'), ('3minus', '3 stars or less')];
const kClientConsentFilters = [('all', 'Any consent'), ('contact', 'May contact'), ('use', 'May use review'), ('tag', 'May tag')];
const kClientCultureFilters = [('all', 'Any culture'), ('Hindu', 'Hindu'), ('Muslim', 'Muslim'), ('Christian', 'Christian'), ('Other', 'Other'), ('unknown', 'Not known')];
const kClientPageSizes = [10, 25, 50, 100];

/// The review form's answers in words.
const _answerWords = {
  'much_better': 'Much better than expected',
  'exactly': 'Exactly as expected',
  'mostly': 'Mostly as expected',
  'not': 'Not as expected',
  'definitely_yes': 'Definitely yes',
  'yes': 'Yes',
  'not_completely': 'Not completely',
  'maybe': 'Maybe',
  'no': 'No',
};
String clientAnswer(String v) => v.isEmpty ? '—' : (_answerWords[v] ?? v);

/// The review that speaks for the booking. state: submitted | not_submitted | not_sent. The answers are there only when submitted.
class ClientReview {
  const ClientReview({
    this.state = 'not_sent',
    this.sentAt,
    this.submittedAt,
    this.overall = 0,
    this.makeup = 0,
    this.hair = 0,
    this.saree = 0,
    this.score = 0,
    this.nps,
    this.lookMatch = '',
    this.comfortable = '',
    this.recommend = '',
    this.bookAgain = '',
    this.likedMost = '',
    this.couldBeBetter = '',
    this.testimonial = '',
    this.mayUse = false,
    this.mayTag = false,
    this.mayContact = false,
    this.instagram = '',
  });
  final String state, lookMatch, comfortable, recommend, bookAgain, likedMost, couldBeBetter, testimonial, instagram;
  final DateTime? sentAt, submittedAt;
  final int overall, makeup, hair, saree;
  final double score;
  final int? nps;
  final bool mayUse, mayTag, mayContact;
  bool get submitted => state == 'submitted';
  String get stateLabel => switch (state) { 'submitted' => 'Reviewed', 'not_submitted' => 'Sent, not filled', _ => 'Not sent' };
  factory ClientReview.fromJson(Map<String, dynamic> j) => ClientReview(
        state: _s(j['state']).isEmpty ? 'not_sent' : _s(j['state']),
        sentAt: _dt(j['sentAt']),
        submittedAt: _dt(j['submittedAt']),
        overall: _i(j['overall']),
        makeup: _i(j['makeup']),
        hair: _i(j['hair']),
        saree: _i(j['saree']),
        score: _d(j['score']),
        nps: _in(j['nps']),
        lookMatch: _s(j['lookMatch']),
        comfortable: _s(j['comfortable']),
        recommend: _s(j['recommend']),
        bookAgain: _s(j['bookAgain']),
        likedMost: _s(j['likedMost']),
        couldBeBetter: _s(j['couldBeBetter']),
        testimonial: _s(j['testimonial']),
        mayUse: j['mayUse'] == true,
        mayTag: j['mayTag'] == true,
        mayContact: j['mayContact'] == true,
        instagram: _s(j['instagram']),
      );
}

class ClientRow {
  const ClientRow({
    required this.id,
    this.bookingNumber = '',
    this.name = '',
    this.phone = '',
    this.email = '',
    this.contactShown = false,
    this.eventDate = '',
    this.days = 1,
    this.bookedOn = '',
    this.status = '',
    this.area = '',
    this.district = '',
    this.districtId = '',
    this.pincode = '',
    this.region = '',
    this.brand = 'main',
    this.culture = '',
    this.cultureSet = false,
    this.packageName = '',
    this.value = 0,
    this.artists = const [],
    this.source = '',
    this.campaign = '',
    this.review = const ClientReview(),
  });
  final String id, bookingNumber, name, phone, email, eventDate, bookedOn, status, area, district, districtId, pincode, region, brand, culture, packageName, source, campaign;

  /// True = the phone and email are in full (she agreed to be contacted); false = masked.
  final bool contactShown;

  /// False = the culture was read from what was booked, not set on the booking.
  final bool cultureSet;
  final int days;
  final double value;
  final List<String> artists;
  final ClientReview review;

  String get place => [area, district, pincode].where((s) => s.isNotEmpty).join(', ');

  factory ClientRow.fromJson(Map<String, dynamic> j) => ClientRow(
        id: _s(j['id']),
        bookingNumber: _s(j['bookingNumber']),
        name: _s(j['name']),
        phone: _s(j['phone']),
        email: _s(j['email']),
        contactShown: j['contactShown'] == true,
        eventDate: _s(j['eventDate']),
        days: _i(j['days']) < 1 ? 1 : _i(j['days']),
        bookedOn: _s(j['bookedOn']),
        status: _s(j['status']),
        area: _s(j['area']),
        district: _s(j['district']),
        districtId: _s(j['districtId']),
        pincode: _s(j['pincode']),
        region: _s(j['region']),
        brand: _s(j['brand']).isEmpty ? 'main' : _s(j['brand']),
        culture: _s(j['culture']),
        cultureSet: j['cultureSet'] == true,
        packageName: _s(j['packageName']),
        value: _d(j['value']),
        artists: _ls(j['artists']),
        source: _s(j['source']),
        campaign: _s(j['campaign']),
        review: ClientReview.fromJson(_m(j['review'])),
      );
}

class ClientKpis {
  const ClientKpis({this.clients = 0, this.reviewsSent = 0, this.reviewed = 0, this.responseRate, this.avgRating, this.nps, this.npsAnswers = 0, this.promoters = 0, this.detractors = 0, this.mayContact = 0, this.mayUse = 0, this.mayTag = 0});
  final int clients, reviewsSent, reviewed, npsAnswers, promoters, detractors, mayContact, mayUse, mayTag;
  final double? responseRate, avgRating;

  /// Promoters (9–10) minus detractors (0–6), of those who answered: −100…100.
  final int? nps;
  factory ClientKpis.fromJson(Map<String, dynamic> j) => ClientKpis(
        clients: _i(j['clients']),
        reviewsSent: _i(j['reviewsSent']),
        reviewed: _i(j['reviewed']),
        responseRate: _dn(j['responseRate']),
        avgRating: _dn(j['avgRating']),
        nps: _in(j['nps']),
        npsAnswers: _i(j['npsAnswers']),
        promoters: _i(j['promoters']),
        detractors: _i(j['detractors']),
        mayContact: _i(j['mayContact']),
        mayUse: _i(j['mayUse']),
        mayTag: _i(j['mayTag']),
      );
}

class ClientGroup {
  const ClientGroup({required this.key, this.label = '', this.clients = 0, this.reviewed = 0, this.avgRating});
  final String key, label;
  final int clients, reviewed;
  final double? avgRating;
  factory ClientGroup.fromJson(Map<String, dynamic> j) => ClientGroup(key: _s(j['key']), label: _s(j['label']), clients: _i(j['clients']), reviewed: _i(j['reviewed']), avgRating: _dn(j['avgRating']));
}

class ClientsPage {
  const ClientsPage({this.from = '', this.to = '', this.kpis = const ClientKpis(), this.cultures = const [], this.districts = const [], this.total = 0, this.page = 1, this.pageSize = 25, this.items = const [], this.exportCapped = false, this.truncated = false});
  final String from, to;
  final ClientKpis kpis;
  final List<ClientGroup> cultures, districts;
  final int total, page, pageSize;
  final List<ClientRow> items;

  /// The export holds the first 5,000 rows only.
  final bool exportCapped;

  /// The dates hold more bookings than one answer reads.
  final bool truncated;
  int get pages => pageSize <= 0 ? 1 : ((total + pageSize - 1) ~/ pageSize).clamp(1, 1 << 30);
  factory ClientsPage.fromJson(Map<String, dynamic> j) {
    final b = _m(j['breakdowns']);
    return ClientsPage(
      from: _s(j['from']),
      to: _s(j['to']),
      kpis: ClientKpis.fromJson(_m(j['kpis'])),
      cultures: _l(b['cultures']).map(ClientGroup.fromJson).toList(),
      districts: _l(b['districts']).map(ClientGroup.fromJson).toList(),
      total: _i(j['total']),
      page: _i(j['page']) < 1 ? 1 : _i(j['page']),
      pageSize: _i(j['pageSize']) < 1 ? 25 : _i(j['pageSize']),
      items: _l(j['items']).map(ClientRow.fromJson).toList(),
      exportCapped: j['exportCapped'] == true,
      truncated: j['truncated'] == true,
    );
  }
}

/// The list's own filters (the dates and brand are Marketing's shared ones).
class ClientsQuery {
  const ClientsQuery({this.district = 'all', this.culture = 'all', this.review = 'all', this.rating = 'all', this.consent = 'all', this.q = '', this.page = 1, this.size = 25});
  final String district, culture, review, rating, consent, q;
  final int page, size;

  ClientsQuery copyWith({String? district, String? culture, String? review, String? rating, String? consent, String? q, int? page, int? size}) => ClientsQuery(
        district: district ?? this.district,
        culture: culture ?? this.culture,
        review: review ?? this.review,
        rating: rating ?? this.rating,
        consent: consent ?? this.consent,
        q: q ?? this.q,
        // any filter but the page itself goes back to page 1
        page: page ?? (district != null || culture != null || review != null || rating != null || consent != null || q != null || size != null ? 1 : this.page),
        size: size ?? this.size,
      );

  Map<String, dynamic> toQuery() => {
        if (district != 'all') 'district': district,
        if (culture != 'all') 'culture': culture,
        if (review != 'all') 'review': review,
        if (rating != 'all') 'rating': rating,
        if (consent != 'all') 'consent': consent,
        if (q.trim().isNotEmpty) 'q': q.trim(),
        'page': page,
        'size': size,
      };

  bool get filtered => district != 'all' || culture != 'all' || review != 'all' || rating != 'all' || consent != 'all' || q.trim().isNotEmpty;

  @override
  bool operator ==(Object other) =>
      other is ClientsQuery && other.district == district && other.culture == culture && other.review == review && other.rating == rating && other.consent == consent && other.q == q && other.page == page && other.size == size;

  @override
  int get hashCode => Object.hash(district, culture, review, rating, consent, q, page, size);
}
