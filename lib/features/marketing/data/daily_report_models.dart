// The marketing team's Daily EOD — the two-page template (Social Media / Production) and its Competitor watch.
// Server: /api/marketing/eod/daily-report (backend controllers/marketingDailyReportController.js). The form edits a [DailyReport]
// in place and sends [DailyReport.toJson]; blank numbers stay null and print as "–".

const kReportPages = ['social', 'production'];
const kReportPageLabel = {'social': 'Social Media', 'production': 'Production'};
const kBrands = ['main', 'kerala'];
const kBrandLabel = {'main': 'Team N Makeovers', 'kerala': 'Team N Kerala'};
const kOtherPlatforms = ['pinterest', 'snapchat', 'youtube', 'facebook'];
const kOtherPlatformLabel = {'pinterest': 'Pinterest', 'snapchat': 'Snapchat', 'youtube': 'YouTube', 'facebook': 'Facebook'};
const kEditorStatuses = ['Assigned', 'Editing', 'Draft received', 'Revision', 'Approved', 'Scheduled'];
const kCompetitorCategories = ['Bridal', 'Party', 'Academy'];
const kCompetitorTiers = ['direct', 'aspirational', 'emerging'];
const kTierLabel = {'direct': 'Direct', 'aspirational': 'Aspirational', 'emerging': 'Emerging'};
const kSentiments = ['positive', 'mixed', 'negative'];

/// The metric codes a report counts toward (backend utils/marketingDailyReport.js REPORT_METRIC_MAP).
const kPostingCodes = [5, 6, 7, 8, 18];

String tierLabel(String? t) => kTierLabel[t ?? ''] ?? '';

int? _int(dynamic v) => v == null ? null : (v is num ? v.toInt() : int.tryParse('$v'));
double? _num(dynamic v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse('$v'));
String _s(dynamic v) => v == null ? '' : '$v';
bool? _b(dynamic v) => v is bool ? v : null;
Map<String, dynamic> _m(dynamic v) => v is Map ? v.cast<String, dynamic>() : <String, dynamic>{};
List<dynamic> _l(dynamic v) => v is List ? v : const [];
String? _nz(String s) => s.trim().isEmpty ? null : s.trim();

/// "–" for a blank number, else the number (whole numbers without ".0").
String dash(num? n) {
  if (n == null) return '–';
  if (n is double && n == n.roundToDouble()) return n.toInt().toString();
  return '$n';
}

String yesNoDash(bool? v) => v == null ? '–' : (v ? 'Yes' : 'No');

// ── Social Media page ───────────────────────────────────────────────────────

class PageCounts {
  PageCounts(this.brand);
  final String brand;
  int? posts, reels, stories, trialReels, drafts, collab;

  factory PageCounts.fromJson(String brand, Map<String, dynamic> j) => PageCounts(brand)
    ..posts = _int(j['posts'])
    ..reels = _int(j['reels'])
    ..stories = _int(j['stories'])
    ..trialReels = _int(j['trialReels'])
    ..drafts = _int(j['drafts'])
    ..collab = _int(j['collab']);

  Map<String, dynamic> toJson() => {
    'brand': brand,
    'posts': posts,
    'reels': reels,
    'stories': stories,
    'trialReels': trialReels,
    'drafts': drafts,
    'collab': collab,
  };
}

class SocialPart {
  final pages = {for (final b in kBrands) b: PageCounts(b)};
  final otherPlatforms = <String, int?>{for (final p in kOtherPlatforms) p: null};
  int? igMain, igKerala, whatsapp;
  bool adsReported = false;
  double? spend;
  int? reach, clicks, adLeads;
  String bestAd = '';

  /// Totals across both pages ("Posted today, all pages combined").
  int total(int? Function(PageCounts) f) => pages.values.fold(0, (s, p) => s + (f(p) ?? 0));

  void applyJson(Map<String, dynamic> j, {bool pagesToo = true, bool other = true, bool leads = true, bool ads = true}) {
    if (pagesToo && j['pages'] is List) {
      for (final r in _l(j['pages'])) {
        final row = _m(r);
        final b = _s(row['brand']);
        if (pages.containsKey(b)) pages[b] = PageCounts.fromJson(b, row);
      }
    }
    if (other && j['otherPlatforms'] is Map) {
      final o = _m(j['otherPlatforms']);
      for (final p in kOtherPlatforms) {
        otherPlatforms[p] = _int(o[p]);
      }
    }
    if (leads && j['leads'] is Map) {
      final l = _m(j['leads']);
      igMain = _int(l['igMain']);
      igKerala = _int(l['igKerala']);
      whatsapp = _int(l['whatsapp']);
    }
    if (ads && j['ads'] is Map) {
      final a = _m(j['ads']);
      adsReported = a['reported'] == true;
      spend = _num(a['spend']);
      reach = _int(a['reach']);
      clicks = _int(a['clicks']);
      adLeads = _int(a['leads']);
      bestAd = _s(a['bestAd']);
    }
  }

  bool get adsFilled => spend != null || reach != null || clicks != null || adLeads != null || bestAd.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
    'pages': [for (final b in kBrands) pages[b]!.toJson()],
    'otherPlatforms': otherPlatforms,
    'leads': {'igMain': igMain, 'igKerala': igKerala, 'whatsapp': whatsapp},
    'ads': {'spend': spend, 'reach': reach, 'clicks': clicks, 'leads': adLeads, 'bestAd': bestAd},
  };
}

// ── Production page ─────────────────────────────────────────────────────────

class IdeaRow {
  IdeaRow({this.title = '', this.format = '', this.goal = ''});
  String title, format, goal;
  bool get isEmpty => title.trim().isEmpty && format.trim().isEmpty && goal.trim().isEmpty;
  Map<String, dynamic> toJson() => {'title': title, 'format': format, 'goal': goal};
}

class EditorRow {
  EditorRow({
    this.video = '',
    this.storyboardLink = '',
    this.dropboxLink = '',
    this.editor = '',
    this.due = '',
    this.status = '',
    this.footageId,
  });
  String video, storyboardLink, dropboxLink, editor, due, status;
  String? footageId;

  factory EditorRow.fromJson(Map<String, dynamic> j) => EditorRow(
    video: _s(j['video']),
    storyboardLink: _s(j['storyboardLink']),
    dropboxLink: _s(j['dropboxLink']),
    editor: _s(j['editor']),
    due: _s(j['due']),
    status: kEditorStatuses.contains(j['status']) ? _s(j['status']) : '',
    footageId: j['footageId'] == null ? null : _s(j['footageId']),
  );

  bool get isEmpty =>
      video.trim().isEmpty && storyboardLink.trim().isEmpty && dropboxLink.trim().isEmpty && editor.trim().isEmpty && due.isEmpty;

  Map<String, dynamic> toJson() => {
    'video': video,
    'storyboardLink': storyboardLink,
    'dropboxLink': dropboxLink,
    'editor': editor,
    'due': due,
    'status': status,
    'footageId': footageId,
  };
}

class ProductionPart {
  String collectedFrom = '';
  List<IdeaRow> ideas = [IdeaRow(), IdeaRow(), IdeaRow()];
  String bestHook = '';
  int? plans, storyboards, shot, uploaded, assigned;
  String stuck = '';
  String folderName = '', folderLink = '';
  double? turnaroundHours;
  String nextOwner = '';
  List<EditorRow> editorLog = [];
  String shootWhen = '', shootLocation = '';
  bool? artistModelConfirmed;
  String props = '', permissions = '';
  String? shootId;
  bool? rawBackedUp;
  String editedCut = '';
  int? revisionRounds;
  String approvedBy = '', approvedOn = '', scheduledPlatform = '', scheduledOn = '';

  void applyJson(Map<String, dynamic> j, {bool all = true}) {
    if (all && j['ideation'] is Map) {
      final i = _m(j['ideation']);
      collectedFrom = _s(i['collectedFrom']);
      final list = [
        for (final x in _l(i['ideas'])) IdeaRow(title: _s(_m(x)['title']), format: _s(_m(x)['format']), goal: _s(_m(x)['goal'])),
      ];
      ideas = [...list, for (var k = list.length; k < 3; k++) IdeaRow()].take(3).toList();
      bestHook = _s(i['bestHook']);
    }
    if (j['pipeline'] is Map) {
      final p = _m(j['pipeline']);
      plans = _int(p['plans']);
      storyboards = _int(p['storyboards']);
      shot = _int(p['shot']);
      uploaded = _int(p['uploaded']);
      assigned = _int(p['assigned']);
      if (all || p.containsKey('stuck')) stuck = _s(p['stuck']);
      final f = _m(p['dropboxFolder']);
      if (all || f.isNotEmpty) {
        folderName = _s(f['name']);
        folderLink = _s(f['link']);
      }
      if (all || p.containsKey('turnaroundHours')) turnaroundHours = _num(p['turnaroundHours']);
      if (all || p.containsKey('nextOwner')) nextOwner = _s(p['nextOwner']);
    }
    if (j['editorLog'] is List) editorLog = [for (final r in _l(j['editorLog'])) EditorRow.fromJson(_m(r))];
    if (j['shoot'] is Map) {
      final s = _m(j['shoot']);
      shootWhen = _s(s['when']);
      shootLocation = _s(s['location']);
      artistModelConfirmed = _b(s['artistModelConfirmed']);
      props = _s(s['props']);
      permissions = _s(s['permissions']);
      shootId = s['shootId'] == null ? null : _s(s['shootId']);
    }
    if (j['afterShoot'] is Map) {
      final a = _m(j['afterShoot']);
      rawBackedUp = _b(a['rawBackedUp']);
      editedCut = _s(a['editedCut']);
      revisionRounds = _int(a['revisionRounds']);
      approvedBy = _s(a['approvedBy']);
      approvedOn = _s(a['approvedOn']);
      scheduledPlatform = _s(a['scheduledPlatform']);
      scheduledOn = _s(a['scheduledOn']);
    }
  }

  Map<String, dynamic> toJson() => {
    'ideation': {
      'collectedFrom': collectedFrom,
      'ideas': [
        for (final i in ideas)
          if (!i.isEmpty) i.toJson(),
      ],
      'bestHook': bestHook,
    },
    'pipeline': {
      'plans': plans,
      'storyboards': storyboards,
      'shot': shot,
      'uploaded': uploaded,
      'assigned': assigned,
      'stuck': stuck,
      'dropboxFolder': {'name': folderName, 'link': folderLink},
      'turnaroundHours': turnaroundHours,
      'nextOwner': nextOwner,
    },
    'editorLog': [
      for (final r in editorLog)
        if (!r.isEmpty) r.toJson(),
    ],
    'shoot': {
      'when': shootWhen,
      'location': shootLocation,
      'artistModelConfirmed': artistModelConfirmed,
      'props': props,
      'permissions': permissions,
      'shootId': shootId,
    },
    'afterShoot': {
      'rawBackedUp': rawBackedUp,
      'editedCut': editedCut,
      'revisionRounds': revisionRounds,
      'approvedBy': approvedBy,
      'approvedOn': approvedOn,
      'scheduledPlatform': scheduledPlatform,
      'scheduledOn': scheduledOn,
    },
  };
}

// ── Competitor watch ────────────────────────────────────────────────────────

class CompetitorWatch {
  String? id;
  String? competitorId;
  String competitorName = '';
  String newName = '', newInstagram = '';
  String category = '', tier = '';
  String date = '', status = '', authorName = '';
  int? followers;
  double? postsPerWeek, avgLikes, avgComments, engagementRate;
  String contentMix = '';
  String bestPostLink = '';
  int? bestPostViews, bestPostLikes;
  String commonThread = '';
  String hooksCaptions = '';
  String hashtags = '';
  bool? trendingAudio;
  String pricing = '', reviews = '', faqs = '', bookings = '';
  String collaborations = '';
  String youtube = '', facebook = '', whatsappBusiness = '';
  String adFormat = '', offerHook = '', cta = '', runningSince = '', leadsGoTo = '';
  int? daysLive;
  double? googleRating;
  int? reviewCount;
  bool? replies;
  String website = '', seoRank = '', socialProof = '';
  String weakness = '', complaints = '', praise = '', sentiment = '';
  int? teamSize;
  bool? academy;
  String academyFee = '';
  double? eventsPerDay;
  String branches = '';
  String gap = '', ideaToAdapt = '', pricingMove = '';

  bool get hasCompetitor => competitorId != null || newName.trim().isNotEmpty;
  String get displayName => competitorName.isNotEmpty ? competitorName : newName;

  /// (avg likes + avg comments) ÷ followers × 100 — what the server works out too.
  double? get liveEngagementRate {
    final f = followers ?? 0;
    final sum = (avgLikes ?? 0) + (avgComments ?? 0);
    if (f <= 0 || sum <= 0) return null;
    return (sum / f * 10000).round() / 100;
  }

  factory CompetitorWatch.fromJson(Map<String, dynamic> j) {
    final ig = _m(j['instagram']);
    final bp = _m(j['bestPost']);
    final ha = _m(j['hashtagsAudio']);
    final hl = _m(j['highlights']);
    final op = _m(j['otherPlatforms']);
    final pa = _m(j['paidAds']);
    final on = _m(j['onlinePresence']);
    final fb = _m(j['feedback']);
    final to = _m(j['teamOps']);
    final tk = _m(j['takeaways']);
    final nc = _m(j['newCompetitor']);
    return CompetitorWatch()
      ..id = j['id'] == null ? null : _s(j['id'])
      ..competitorId = j['competitorId'] == null ? null : _s(j['competitorId'])
      ..competitorName = _s(j['competitorName'])
      ..newName = j['competitorId'] != null ? '' : (_s(nc['name']).isEmpty ? _s(j['competitorName']) : _s(nc['name']))
      ..newInstagram = _s(nc['instagram'])
      ..category = _s(j['category'])
      ..tier = _s(j['tier'])
      ..date = _s(j['date'])
      ..status = _s(j['status'])
      ..authorName = _s(j['authorName'])
      ..followers = _int(ig['followers'])
      ..postsPerWeek = _num(ig['postsPerWeek'])
      ..avgLikes = _num(ig['avgLikes'])
      ..avgComments = _num(ig['avgComments'])
      ..engagementRate = _num(ig['engagementRate'])
      ..contentMix = _s(j['contentMix'])
      ..bestPostLink = _s(bp['link'])
      ..bestPostViews = _int(bp['views'])
      ..bestPostLikes = _int(bp['likes'])
      ..commonThread = _s(bp['commonThread'])
      ..hooksCaptions = _s(j['hooksCaptions'])
      ..hashtags = _s(ha['hashtags'])
      ..trendingAudio = _b(ha['trendingAudio'])
      ..pricing = _s(hl['pricing'])
      ..reviews = _s(hl['reviews'])
      ..faqs = _s(hl['faqs'])
      ..bookings = _s(hl['bookings'])
      ..collaborations = _s(j['collaborations'])
      ..youtube = _s(op['youtube'])
      ..facebook = _s(op['facebook'])
      ..whatsappBusiness = _s(op['whatsappBusiness'])
      ..adFormat = _s(pa['format'])
      ..offerHook = _s(pa['offerHook'])
      ..cta = _s(pa['cta'])
      ..runningSince = _s(pa['runningSince'])
      ..daysLive = _int(pa['daysLive'])
      ..leadsGoTo = _s(pa['leadsGoTo'])
      ..googleRating = _num(on['googleRating'])
      ..reviewCount = _int(on['reviewCount'])
      ..replies = _b(on['replies'])
      ..website = _s(on['website'])
      ..seoRank = _s(on['seoRank'])
      ..socialProof = _s(on['socialProof'])
      ..weakness = _s(fb['weakness'])
      ..complaints = _s(fb['complaints'])
      ..praise = _s(fb['praise'])
      ..sentiment = _s(fb['sentiment'])
      ..teamSize = _int(to['teamSize'])
      ..academy = _b(to['academy'])
      ..academyFee = _s(to['academyFee'])
      ..eventsPerDay = _num(to['eventsPerDay'])
      ..branches = _s(to['branches'])
      ..gap = _s(tk['gap'])
      ..ideaToAdapt = _s(tk['ideaToAdapt'])
      ..pricingMove = _s(tk['pricingMove']);
  }

  CompetitorWatch();

  Map<String, dynamic>? toJson() {
    if (!hasCompetitor) return null;
    return {
      'competitorId': ?competitorId,
      if (competitorId == null) 'newCompetitor': {'name': newName.trim(), 'instagram': newInstagram.trim()},
      'category': category,
      'tier': tier,
      'instagram': {'followers': followers, 'postsPerWeek': postsPerWeek, 'avgLikes': avgLikes, 'avgComments': avgComments},
      'contentMix': contentMix,
      'bestPost': {'link': bestPostLink, 'views': bestPostViews, 'likes': bestPostLikes, 'commonThread': commonThread},
      'hooksCaptions': hooksCaptions,
      'hashtagsAudio': {'hashtags': hashtags, 'trendingAudio': trendingAudio},
      'highlights': {'pricing': pricing, 'reviews': reviews, 'faqs': faqs, 'bookings': bookings},
      'collaborations': collaborations,
      'otherPlatforms': {'youtube': youtube, 'facebook': facebook, 'whatsappBusiness': whatsappBusiness},
      'paidAds': {
        'format': adFormat,
        'offerHook': offerHook,
        'cta': cta,
        'runningSince': runningSince,
        'daysLive': daysLive,
        'leadsGoTo': leadsGoTo,
      },
      'onlinePresence': {
        'googleRating': googleRating,
        'reviewCount': reviewCount,
        'replies': replies,
        'website': website,
        'seoRank': seoRank,
        'socialProof': socialProof,
      },
      'feedback': {'weakness': weakness, 'complaints': complaints, 'praise': praise, 'sentiment': sentiment},
      'teamOps': {'teamSize': teamSize, 'academy': academy, 'academyFee': academyFee, 'eventsPerDay': eventsPerDay, 'branches': branches},
      'takeaways': {'gap': gap, 'ideaToAdapt': ideaToAdapt, 'pricingMove': pricingMove},
    };
  }
}

// ── the whole report ────────────────────────────────────────────────────────

class CreditedValue {
  const CreditedValue(this.code, this.value);
  final int code;
  final num value;
}

class DailyReport {
  DailyReport({required this.date, required this.pages});

  String? id;
  String date;
  List<String> pages;
  String status = 'new'; // new (not saved yet) / draft / submitted
  DateTime? submittedAt;
  String inTime = '', outTime = '', managerName = '';
  SocialPart? social;
  ProductionPart? production;
  List<String> alsoDone = List.filled(5, '');
  List<String> priorities = List.filled(3, '');
  String blockers = '';
  Map<String, String> sources = {};
  List<CreditedValue> credited = [];
  List<String> warnings = [];
  CompetitorWatch watch = CompetitorWatch();

  bool get isSubmitted => status == 'submitted';
  bool get hasSocial => pages.contains('social');
  bool get hasProduction => pages.contains('production');

  /// Out − In in hours (null unless both are set and Out is after In).
  double? get hours {
    int? mins(String t) {
      final m = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(t);
      if (m == null) return null;
      return int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
    }

    final a = mins(inTime), b = mins(outTime);
    if (a == null || b == null || b <= a) return null;
    return ((b - a) / 60 * 100).round() / 100;
  }

  /// A fresh report for [pages], with each page's parts ready to fill.
  factory DailyReport.blank(String date, List<String> pages) {
    final r = DailyReport(date: date, pages: [...pages]);
    if (r.hasSocial) r.social = SocialPart();
    if (r.hasProduction) r.production = ProductionPart();
    return r;
  }

  factory DailyReport.fromJson(Map<String, dynamic> j, {List<String>? pagesNow}) {
    final pages = [for (final p in _l(j['pages'])) _s(p)].where(kReportPages.contains).toList();
    final usePages = pagesNow ?? pages;
    final r = DailyReport.blank(_s(j['date']), usePages);
    r.id = _s(j['id']);
    r.status = _s(j['status']).isEmpty ? 'draft' : _s(j['status']);
    r.submittedAt = j['submittedAt'] == null ? null : DateTime.tryParse(_s(j['submittedAt']))?.toLocal();
    final h = _m(j['header']);
    r.inTime = _s(h['inTime']);
    r.outTime = _s(h['outTime']);
    r.managerName = _s(h['managerName']);
    if (r.social != null && j['social'] is Map) r.social!.applyJson(_m(j['social']));
    if (r.production != null && j['production'] is Map) r.production!.applyJson(_m(j['production']));
    final done = [for (final x in _l(j['alsoDone'])) _s(x)];
    r.alsoDone = [...done, ...List.filled(5, '')].take(5).toList();
    final pri = [for (final x in _l(j['priorities'])) _s(x)];
    r.priorities = [...pri, ...List.filled(3, '')].take(3).toList();
    r.blockers = _s(j['blockers']);
    r.sources = _m(j['sources']).map((k, v) => MapEntry(k, _s(v)));
    r.credited = [for (final c in _l(j['creditedValues'])) CreditedValue(_int(_m(c)['code']) ?? 0, _num(_m(c)['value']) ?? 0)];
    r.warnings = [for (final w in _l(j['warnings'])) _s(w)];
    if (j['competitorWatch'] is Map) r.watch = CompetitorWatch.fromJson(_m(j['competitorWatch']));
    return r;
  }

  /// Fill in what the server could work out for the day (prefill.values), recording where each part came from.
  /// [onlyBlank]: keep what is already typed (used for a saved draft's In / Out / Manager).
  void applyPrefill(Map<String, dynamic> values, Map<String, dynamic> prefillSources, {bool onlyBlank = false}) {
    final h = _m(values['header']);
    if (h['inTime'] != null && (!onlyBlank || inTime.isEmpty)) inTime = _s(h['inTime']);
    if (h['outTime'] != null && _s(h['outTime']).isNotEmpty && (!onlyBlank || outTime.isEmpty)) outTime = _s(h['outTime']);
    if (h['managerName'] != null && (!onlyBlank || managerName.isEmpty)) managerName = _s(h['managerName']);
    if (!onlyBlank) {
      if (social != null && values['social'] is Map) {
        final s = _m(values['social']);
        social!.applyJson(
          s,
          pagesToo: s.containsKey('pages'),
          other: s.containsKey('otherPlatforms'),
          leads: s.containsKey('leads'),
          ads: s.containsKey('ads'),
        );
      }
      if (production != null && values['production'] is Map) production!.applyJson(_m(values['production']), all: false);
    }
    for (final e in prefillSources.entries) {
      if (onlyBlank && !e.key.startsWith('header.')) continue;
      sources[e.key] = _s(e.value);
    }
  }

  Map<String, dynamic> toJson({required String action, String? memberId, String? overrideReason}) => {
    'date': date,
    'action': action,
    'memberId': ?memberId,
    'overrideReason': ?overrideReason,
    'header': {'inTime': inTime, 'outTime': outTime, 'managerName': managerName},
    if (social != null) 'social': social!.toJson(),
    if (production != null) 'production': production!.toJson(),
    'alsoDone': [
      for (final x in alsoDone)
        if (x.trim().isNotEmpty) x.trim(),
    ],
    'priorities': [
      for (final x in priorities)
        if (x.trim().isNotEmpty) x.trim(),
    ],
    'blockers': blockers,
    'competitorWatch': social != null ? watch.toJson() : null,
    'sources': sources,
  };
}

/// A metric the report counts toward for this member this month.
class CreditMetric {
  const CreditMetric(this.code, this.name, this.label);
  final int code;
  final String name, label;
}

/// What the report would count toward if submitted now (same rule as the server's creditedValues).
List<({String name, int value})> creditPreview(DailyReport r, List<CreditMetric> metrics, List<String> brands) {
  final out = <({String name, int value})>[];
  final handled = brands.isEmpty ? kBrands : brands;
  for (final m in metrics) {
    var v = 0;
    final s = r.social;
    final p = r.production;
    switch (m.code) {
      case 7:
        if (s != null) v = handled.fold(0, (a, b) => a + (s.pages[b]?.posts ?? 0));
      case 5:
        if (s != null) v = handled.fold(0, (a, b) => a + (s.pages[b]?.reels ?? 0) + (s.pages[b]?.trialReels ?? 0));
      case 6:
        if (s != null) v = handled.fold(0, (a, b) => a + (s.pages[b]?.stories ?? 0));
      case 8:
        if (s != null) v = handled.fold(0, (a, b) => a + (s.pages[b]?.collab ?? 0));
      case 18:
        if (s != null) v = s.otherPlatforms.values.fold(0, (a, b) => a + (b ?? 0));
      case 19:
        if (p != null) v = p.assigned ?? 0;
    }
    if (v > 0) out.add((name: m.name, value: v));
  }
  return out;
}

class ReportMember {
  const ReportMember(this.id, this.name, this.shortName);
  final String id, name, shortName;
  factory ReportMember.fromJson(Map<String, dynamic> j) =>
      ReportMember(_s(j['id']), _s(j['name']), _s(j['shortName']).isEmpty ? _s(j['name']) : _s(j['shortName']));
}

class CompetitorOption {
  const CompetitorOption(this.id, this.name, this.category, this.tier, this.instagram, this.city);
  final String id, name, category, tier, instagram, city;
  factory CompetitorOption.fromJson(Map<String, dynamic> j) =>
      CompetitorOption(_s(j['id']), _s(j['name']), _s(j['category']), _s(j['tier']), _s(j['instagram']), _s(j['city']));
}

/// GET /marketing/eod/daily-report — one member's day.
class DailyReportPayload {
  DailyReportPayload({
    required this.member,
    required this.self,
    required this.date,
    required this.today,
    required this.roleName,
    required this.pages,
    required this.pagesSource,
    required this.brands,
    required this.report,
    required this.prefillValues,
    required this.prefillSources,
    required this.notices,
    required this.canEdit,
    required this.reasonRequired,
    required this.notice,
    required this.isManager,
    required this.canViewTeam,
    required this.members,
    required this.competitors,
    required this.creditMetrics,
  });

  final ReportMember member;
  final bool self;
  final String date, today, roleName, pagesSource, notice;
  final List<String> pages, brands, notices;
  final Map<String, dynamic>? report;
  final Map<String, dynamic> prefillValues, prefillSources;
  final bool canEdit, reasonRequired, isManager, canViewTeam;
  final List<ReportMember> members;
  final List<CompetitorOption> competitors;
  final List<CreditMetric> creditMetrics;

  factory DailyReportPayload.fromJson(Map<String, dynamic> j) {
    final pre = _m(j['prefill']);
    return DailyReportPayload(
      member: ReportMember.fromJson(_m(j['member'])),
      self: j['self'] == true,
      date: _s(j['date']),
      today: _s(j['today']),
      roleName: _s(j['roleName']),
      pages: [for (final p in _l(j['pages'])) _s(p)].where(kReportPages.contains).toList(),
      pagesSource: _s(j['pagesSource']),
      brands: [for (final b in _l(j['brands'])) _s(b)],
      report: j['report'] is Map ? _m(j['report']) : null,
      prefillValues: _m(pre['values']),
      prefillSources: _m(pre['sources']),
      notices: [for (final n in _l(pre['notices'])) _s(n)],
      canEdit: j['canEdit'] == true,
      reasonRequired: j['reasonRequired'] == true,
      notice: _s(j['notice']),
      isManager: j['isManager'] == true,
      canViewTeam: j['canViewTeam'] == true,
      members: [for (final m in _l(j['members'])) ReportMember.fromJson(_m(m))],
      competitors: [for (final c in _l(j['competitors'])) CompetitorOption.fromJson(_m(c))],
      creditMetrics: [
        for (final c in _l(_m(j['credit'])['metrics'])) CreditMetric(_int(_m(c)['code']) ?? 0, _s(_m(c)['name']), _s(_m(c)['label'])),
      ],
    );
  }

  /// The report to show / edit: the saved one, else a blank one filled from the day's data.
  DailyReport draft() {
    final saved = report;
    if (saved != null) {
      final r = DailyReport.fromJson(saved, pagesNow: canEdit ? pages : null);
      if (canEdit && !r.isSubmitted) r.applyPrefill(prefillValues, prefillSources, onlyBlank: true);
      return r;
    }
    final r = DailyReport.blank(date, pages);
    r.status = 'new';
    r.applyPrefill(prefillValues, prefillSources);
    return r;
  }
}

/// The result of a save / submit.
class DailyReportSaveResult {
  DailyReportSaveResult(this.report, this.warnings, this.credited);
  final Map<String, dynamic> report;
  final List<String> warnings;
  final List<CreditedValue> credited;

  factory DailyReportSaveResult.fromJson(Map<String, dynamic> j) => DailyReportSaveResult(
    _m(j['report']),
    [for (final w in _l(j['warnings'])) _s(w)],
    [for (final c in _l(j['credited'])) CreditedValue(_int(_m(c)['code']) ?? 0, _num(_m(c)['value']) ?? 0)],
  );
}

/// GET /marketing/eod/daily-reports — the team's day.
class TeamDailyRow {
  const TeamDailyRow({
    required this.memberId,
    required this.name,
    required this.shortName,
    required this.roleName,
    required this.pages,
    required this.status,
    required this.inTime,
    required this.outTime,
    required this.hours,
    required this.blockers,
    required this.competitor,
    required this.warnings,
  });
  final String memberId, name, shortName, roleName, status, inTime, outTime, blockers, competitor;
  final List<String> pages, warnings;
  final double? hours;

  factory TeamDailyRow.fromJson(Map<String, dynamic> j) => TeamDailyRow(
    memberId: _s(j['memberId']),
    name: _s(j['name']),
    shortName: _s(j['shortName']),
    roleName: _s(j['roleName']),
    pages: [for (final p in _l(j['pages'])) _s(p)],
    status: _s(j['status']),
    inTime: _s(j['inTime']),
    outTime: _s(j['outTime']),
    hours: _num(j['hours']),
    blockers: _s(j['blockers']),
    competitor: _s(j['competitor']),
    warnings: [for (final w in _l(j['warnings'])) _s(w)],
  );
}

class TeamDailyReports {
  const TeamDailyReports(this.date, this.rows, this.submitted, this.draft, this.notFiled, this.blockers);
  final String date;
  final List<TeamDailyRow> rows;
  final int submitted, draft, notFiled, blockers;
  factory TeamDailyReports.fromJson(Map<String, dynamic> j) {
    final s = _m(j['summary']);
    return TeamDailyReports(
      _s(j['date']),
      [for (final r in _l(j['rows'])) TeamDailyRow.fromJson(_m(r))],
      _int(s['submitted']) ?? 0,
      _int(s['draft']) ?? 0,
      _int(s['notFiled']) ?? 0,
      _int(s['blockers']) ?? 0,
    );
  }
}

/// GET /marketing/eod/report-setup — pages per role / member.
class ReportSetupRole {
  const ReportSetupRole(this.id, this.name, this.pages, this.defaultPages, this.isSet);
  final String id, name;
  final List<String> pages, defaultPages;
  final bool isSet;
}

class ReportSetupMember {
  const ReportSetupMember(this.id, this.name, this.roleName, this.pages, this.pagesSource, this.ownPages, this.brands);
  final String id, name, roleName, pagesSource;
  final List<String> pages;
  final List<String>? ownPages, brands;
}

class ReportSetup {
  const ReportSetup(this.roles, this.members, this.dailyReportFrom);
  final List<ReportSetupRole> roles;
  final List<ReportSetupMember> members;
  final String? dailyReportFrom;

  factory ReportSetup.fromJson(Map<String, dynamic> j) {
    List<String> strs(dynamic v) => [for (final x in _l(v)) _s(x)];
    return ReportSetup(
      [
        for (final r in _l(j['roles']))
          ReportSetupRole(_s(_m(r)['id']), _s(_m(r)['name']), strs(_m(r)['pages']), strs(_m(r)['defaultPages']), _m(r)['set'] == true),
      ],
      [
        for (final m in _l(j['members']))
          ReportSetupMember(
            _s(_m(m)['id']),
            _s(_m(m)['name']),
            _s(_m(m)['roleName']),
            strs(_m(m)['pages']),
            _s(_m(m)['pagesSource']),
            _m(m)['ownPages'] == null ? null : strs(_m(m)['ownPages']),
            _m(m)['brands'] == null ? null : strs(_m(m)['brands']),
          ),
      ],
      _nz(_s(j['dailyReportFrom'])),
    );
  }
}
