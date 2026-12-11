// Marketing / Competitor Intelligence models (Phase 1).

/// A weekly reading for a competitor. Numeric fields feed the master DB; the
/// boolean flags drive the deterministic 1-25 Weekly Growth Score.
class CompetitorSnapshot {
  final String id;
  final String competitorId;
  final DateTime weekOf;
  final double followers;
  final double weeklyGrowthPct;
  final double engagementRate;
  final int adCampaigns;
  final int offers;
  final int newServicesCount;
  final int postingFrequency;
  final int seoScore;
  final int reviews;
  final int collaborations;
  final String contentThemes;
  final bool newCampaign;
  final bool viralContent;
  final bool qualityCreative;
  final bool followerGrowth;
  final bool engagementIncrease;
  final bool newService;
  final bool newPartnership;
  final int score;
  final String notes;
  final Map<String, String> signalEvidence;

  /// Reel / post / ad URL per signal that was manually scored.
  final Map<String, String> signalLinks;

  const CompetitorSnapshot({
    this.id = '',
    this.competitorId = '',
    required this.weekOf,
    this.followers = 0,
    this.weeklyGrowthPct = 0,
    this.engagementRate = 0,
    this.adCampaigns = 0,
    this.offers = 0,
    this.newServicesCount = 0,
    this.postingFrequency = 0,
    this.seoScore = 0,
    this.reviews = 0,
    this.collaborations = 0,
    this.contentThemes = '',
    this.newCampaign = false,
    this.viralContent = false,
    this.qualityCreative = false,
    this.followerGrowth = false,
    this.engagementIncrease = false,
    this.newService = false,
    this.newPartnership = false,
    this.score = 0,
    this.notes = '',
    this.signalEvidence = const {},
    this.signalLinks = const {},
  });

  /// Score breakdown for display: label → points contributed.
  Map<String, int> get breakdown => {
    if (newCampaign) 'New campaign': 6,
    if (viralContent) 'Viral content': 5,
    if (qualityCreative) 'Quality creative': 5,
    if (followerGrowth) 'Follower growth': 3,
    if (engagementIncrease) 'Engagement increase': 3,
    if (newService) 'New service': 2,
    if (newPartnership) 'New partnership': 2,
  };

  factory CompetitorSnapshot.fromJson(Map<String, dynamic> json) {
    String cid(dynamic v) =>
        (v is Map) ? (v['_id'] ?? '').toString() : (v ?? '').toString();
    int i(dynamic v) => (v as num?)?.toInt() ?? 0;
    double d(dynamic v) => (v as num?)?.toDouble() ?? 0;
    bool b(dynamic v) => v == true;
    return CompetitorSnapshot(
      id: json['_id'] as String? ?? json['id'] as String? ?? '',
      competitorId: cid(json['competitor']),
      weekOf:
          DateTime.tryParse(json['weekOf'] as String? ?? '') ?? DateTime.now(),
      followers: d(json['followers']),
      weeklyGrowthPct: d(json['weeklyGrowthPct']),
      engagementRate: d(json['engagementRate']),
      adCampaigns: i(json['adCampaigns']),
      offers: i(json['offers']),
      newServicesCount: i(json['newServicesCount']),
      postingFrequency: i(json['postingFrequency']),
      seoScore: i(json['seoScore']),
      reviews: i(json['reviews']),
      collaborations: i(json['collaborations']),
      contentThemes: json['contentThemes'] as String? ?? '',
      newCampaign: b(json['newCampaign']),
      viralContent: b(json['viralContent']),
      qualityCreative: b(json['qualityCreative']),
      followerGrowth: b(json['followerGrowth']),
      engagementIncrease: b(json['engagementIncrease']),
      newService: b(json['newService']),
      newPartnership: b(json['newPartnership']),
      score: i(json['score']),
      notes: json['notes'] as String? ?? '',
      signalEvidence: (json['signalEvidence'] is Map)
          ? (json['signalEvidence'] as Map).map(
              (k, v) => MapEntry(k.toString(), v?.toString() ?? ''),
            )
          : const {},
      signalLinks: (json['signalLinks'] is Map)
          ? (json['signalLinks'] as Map).map(
              (k, v) => MapEntry(k.toString(), v?.toString() ?? ''),
            )
          : const {},
    );
  }
}

class Competitor {
  final String id;
  final String name;
  final String city;

  /// Our own geographics region this competitor operates in. [regionId] is the
  /// reference; [region] the resolved name for display.
  final String regionId;
  final String region;
  final String website;
  final String category; // Bridal / Party / Academy (older free-text values are kept)
  final String tier; // direct / aspirational / emerging — the "Type"; '' = not set
  final String instagram;
  final String facebook;
  final String youtube;
  final String linkedin;
  final bool active;
  final String notes;
  final CompetitorSnapshot? latestSnapshot;

  /// The newest Competitor watch from a Daily EOD (null when nobody has watched it yet).
  final CompetitorLatestWatch? latestWatch;

  const Competitor({
    required this.id,
    required this.name,
    this.city = '',
    this.regionId = '',
    this.region = '',
    this.website = '',
    this.category = '',
    this.tier = '',
    this.instagram = '',
    this.facebook = '',
    this.youtube = '',
    this.linkedin = '',
    this.active = true,
    this.notes = '',
    this.latestSnapshot,
    this.latestWatch,
  });

  int get score => latestSnapshot?.score ?? 0;
  double get followers => latestSnapshot?.followers ?? 0;

  factory Competitor.fromJson(Map<String, dynamic> json) {
    final snap = json['latestSnapshot'];
    return Competitor(
      id: json['_id'] as String? ?? json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      city: json['city'] as String? ?? '',
      regionId: json['regionId'] is Map
          ? (json['regionId']['_id'] as String? ?? '')
          : (json['regionId'] as String? ?? ''),
      region: json['region'] as String? ?? '',
      website: json['website'] as String? ?? '',
      category: json['category'] as String? ?? '',
      tier: json['tier'] as String? ?? '',
      instagram: json['instagram'] as String? ?? '',
      facebook: json['facebook'] as String? ?? '',
      youtube: json['youtube'] as String? ?? '',
      linkedin: json['linkedin'] as String? ?? '',
      active: json['active'] as bool? ?? true,
      notes: json['notes'] as String? ?? '',
      latestSnapshot: (snap is Map<String, dynamic>)
          ? CompetitorSnapshot.fromJson(snap)
          : null,
      latestWatch: json['latestWatch'] is Map ? CompetitorLatestWatch.fromJson((json['latestWatch'] as Map).cast<String, dynamic>()) : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'city': city,
    'regionId': regionId,
    'region': region,
    'website': website,
    'category': category,
    'tier': tier,
    'instagram': instagram,
    'facebook': facebook,
    'youtube': youtube,
    'linkedin': linkedin,
    'active': active,
    'notes': notes,
  };
}

/// The newest Competitor watch on a competitor (GET /marketing/competitors → latestWatch).
class CompetitorLatestWatch {
  const CompetitorLatestWatch({
    required this.id,
    required this.date,
    this.authorName = '',
    this.followers,
    this.postsPerWeek,
    this.engagementRate,
    this.reviewCount,
    this.googleRating,
  });
  final String id;
  final String date; // YYYY-MM-DD
  final String authorName;
  final num? followers, postsPerWeek, engagementRate, reviewCount, googleRating;

  factory CompetitorLatestWatch.fromJson(Map<String, dynamic> j) => CompetitorLatestWatch(
    id: j['id']?.toString() ?? '',
    date: j['date']?.toString() ?? '',
    authorName: j['authorName']?.toString() ?? '',
    followers: j['followers'] as num?,
    postsPerWeek: j['postsPerWeek'] as num?,
    engagementRate: j['engagementRate'] as num?,
    reviewCount: j['reviewCount'] as num?,
    googleRating: j['googleRating'] as num?,
  );
}

/// One row of the Weekly Growth Score ranking board.
class CompetitorRanking {
  final int rank;
  final String competitorId;
  final String name;
  final String city;
  final String category;
  final String instagram;
  final int score;
  final int? previousScore;
  final int? movement; // score - previousScore
  final List<ScoreSignal> signals;

  const CompetitorRanking({
    required this.rank,
    required this.competitorId,
    required this.name,
    this.city = '',
    this.category = '',
    this.instagram = '',
    this.score = 0,
    this.previousScore,
    this.movement,
    this.signals = const [],
  });

  factory CompetitorRanking.fromJson(Map<String, dynamic> json) =>
      CompetitorRanking(
        rank: (json['rank'] as num?)?.toInt() ?? 0,
        competitorId: json['competitorId']?.toString() ?? '',
        name: json['name'] as String? ?? '',
        city: json['city'] as String? ?? '',
        category: json['category'] as String? ?? '',
        instagram: json['instagram'] as String? ?? '',
        score: (json['score'] as num?)?.toInt() ?? 0,
        previousScore: (json['previousScore'] as num?)?.toInt(),
        movement: (json['movement'] as num?)?.toInt(),
        signals: ((json['signals'] as List?) ?? const [])
            .map((e) => ScoreSignal.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

/// One triggered Growth-Score signal with its evidence (FR-2.2).
class ScoreSignal {
  final String key;
  final String label;
  final int points;
  final String evidence;

  /// Reel / post / ad URL that was scored, if attached.
  final String link;
  const ScoreSignal({
    required this.key,
    required this.label,
    required this.points,
    this.evidence = '',
    this.link = '',
  });

  factory ScoreSignal.fromJson(Map<String, dynamic> j) => ScoreSignal(
    key: j['key'] as String? ?? '',
    label: j['label'] as String? ?? '',
    points: (j['points'] as num?)?.toInt() ?? 0,
    evidence: j['evidence'] as String? ?? '',
    link: j['link'] as String? ?? '',
  );
}

/// A row in a sub-leaderboard (Top Reels / Websites / Collaborations).
class LeaderboardEntry {
  final int rank;
  final String competitorId;
  final String name;
  final String city;
  final double metric;
  final int score;
  const LeaderboardEntry({
    required this.rank,
    required this.competitorId,
    required this.name,
    this.city = '',
    this.metric = 0,
    this.score = 0,
  });

  factory LeaderboardEntry.fromJson(Map<String, dynamic> j) => LeaderboardEntry(
    rank: (j['rank'] as num?)?.toInt() ?? 0,
    competitorId: j['competitorId']?.toString() ?? '',
    name: j['name'] as String? ?? '',
    city: j['city'] as String? ?? '',
    metric: (j['metric'] as num?)?.toDouble() ?? 0,
    score: (j['score'] as num?)?.toInt() ?? 0,
  );
}

/// Versioned Growth-Score weights (FR-2.3).
class ScoringConfig {
  final int version;
  final Map<String, int> weights;
  final Map<String, String> labels;
  final Map<String, int> defaults;
  const ScoringConfig({
    this.version = 1,
    this.weights = const {},
    this.labels = const {},
    this.defaults = const {},
  });

  factory ScoringConfig.fromJson(Map<String, dynamic> j) {
    Map<String, int> ints(dynamic m) => (m is Map)
        ? m.map((k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0))
        : {};
    Map<String, String> strs(dynamic m) => (m is Map)
        ? m.map((k, v) => MapEntry(k.toString(), v?.toString() ?? ''))
        : {};
    return ScoringConfig(
      version: (j['version'] as num?)?.toInt() ?? 1,
      weights: ints(j['weights']),
      labels: strs(j['labels']),
      defaults: ints(j['defaults']),
    );
  }
}

class RankingBoard {
  final DateTime weekOf;
  final List<CompetitorRanking> rankings;
  final List<LeaderboardEntry> reels;
  final List<LeaderboardEntry> websites;
  final List<LeaderboardEntry> collaborations;
  const RankingBoard({
    required this.weekOf,
    required this.rankings,
    this.reels = const [],
    this.websites = const [],
    this.collaborations = const [],
  });

  factory RankingBoard.fromJson(Map<String, dynamic> json) {
    List<LeaderboardEntry> board(String key) =>
        (((json['leaderboards'] as Map?) ?? const {})[key] as List? ?? const [])
            .map((e) => LeaderboardEntry.fromJson(e as Map<String, dynamic>))
            .toList();
    return RankingBoard(
      weekOf:
          DateTime.tryParse(json['weekOf'] as String? ?? '') ?? DateTime.now(),
      rankings: ((json['rankings'] as List?) ?? const [])
          .map((e) => CompetitorRanking.fromJson(e as Map<String, dynamic>))
          .toList(),
      reels: board('reels'),
      websites: board('websites'),
      collaborations: board('collaborations'),
    );
  }
}
