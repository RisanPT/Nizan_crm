// Test stand-ins for the marketing Daily EOD (backend /api/marketing/eod/daily-report…): payloads shaped like the server's,
// with long names and big numbers, and a service that records what the form sends.
import 'package:dio/dio.dart';
import 'package:nizan_crm/features/marketing/data/daily_report_models.dart';
import 'package:nizan_crm/features/marketing/services/marketing_eod_service.dart';

const kLongName = 'Anjali Krishnakumar Menon Pillai';
const kLongRole = 'Senior Performance Marketing & Social Media Executive';

Map<String, dynamic> dailyPrefillJson({bool ads = true}) => {
  'values': {
    'header': {'inTime': '09:30', 'outTime': '18:30', 'managerName': 'Mohammed Risan Abdul Rahman'},
    'social': {
      'pages': [
        {'brand': 'main', 'posts': 1, 'reels': 2, 'trialReels': 1, 'stories': 4, 'drafts': null, 'collab': 0},
        {'brand': 'kerala', 'posts': 0, 'reels': 1, 'trialReels': 0, 'stories': 2, 'drafts': null, 'collab': 0},
      ],
      'otherPlatforms': {'pinterest': 2, 'snapchat': 0, 'youtube': 1, 'facebook': 0},
      'leads': {'igMain': 1234, 'igKerala': 567, 'whatsapp': 89},
      if (ads)
        'ads': {
          'reported': true,
          'spend': 123456.5,
          'reach': 1234567,
          'clicks': 12345,
          'leads': 678,
          'bestAd': 'Bridal December — Reel #17: 5 results',
        },
    },
    'production': {
      'pipeline': {'plans': 2, 'storyboards': 1, 'shot': 12, 'uploaded': 9, 'assigned': 3},
      'editorLog': [
        {
          'video': 'Kerala bride — Christian wedding reel with a very long title',
          'editor': 'Fathima Liya Muhammed Kutty',
          'due': '2026-12-12',
          'status': 'Editing',
        },
      ],
      'shoot': {
        'when': '12 Dec 2026, 07:00 — Kerala bride shoot',
        'location': 'Kochi studio, MG Road',
        'props': 'pending',
        'shootId': 's1',
      },
    },
  },
  'sources': {
    'header.inTime': 'Timebox',
    'social.pages': 'Socials',
    'social.otherPlatforms': 'Socials',
    'social.leads': 'Sales enquiry counts',
    if (ads) 'social.ads': 'Meta ads',
    'production.pipeline': 'Shoot Planner',
    'production.editorLog': 'Footage',
    'production.shoot': 'Shoot Planner',
  },
  'notices': <String>[],
};

/// GET /marketing/eod/daily-report for [pages]; [report] = the saved report (null = nothing saved yet).
Map<String, dynamic> dailyPayloadJson({
  List<String> pages = const ['social'],
  Map<String, dynamic>? report,
  bool canEdit = true,
  bool self = true,
  bool ads = true,
  List<String> brands = const ['main', 'kerala'],
  List<Map<String, dynamic>>? creditMetrics,
}) => {
  'member': {'id': 'm0', 'name': kLongName, 'shortName': 'Anjali'},
  'self': self,
  'date': '2026-12-10',
  'today': '2026-12-10',
  'roleName': kLongRole,
  'pages': pages,
  'pagesSource': 'default',
  'brands': brands,
  'report': report,
  'prefill': dailyPrefillJson(ads: ads),
  'canEdit': canEdit,
  'reasonRequired': !self,
  'notice': '',
  'isManager': true,
  'canViewTeam': true,
  'members': [
    {'id': 'm0', 'name': kLongName, 'shortName': 'Anjali'},
  ],
  'competitors': [
    {
      'id': 'c1',
      'name': 'Glam Studio by Sruthi — Bridal & Party Makeovers',
      'category': 'Bridal',
      'tier': 'direct',
      'instagram': '@glamstudio',
      'city': 'Kochi',
    },
    {'id': 'c2', 'name': 'Party Faces', 'category': '', 'tier': '', 'instagram': '', 'city': ''},
  ],
  'credit': {
    'metrics':
        creditMetrics ??
        [
          {'code': 5, 'name': 'Reels posted', 'label': 'Reels + trial reels'},
          {'code': 6, 'name': 'Stories posted', 'label': 'Stories'},
          {'code': 7, 'name': 'Feed / carousel posts', 'label': 'Posts'},
          {'code': 18, 'name': 'Posts on other platforms', 'label': 'Other platforms'},
        ],
  },
};

/// A saved report as the server returns it (reportView).
Map<String, dynamic> savedReportJson({
  String status = 'submitted',
  List<String> pages = const ['social', 'production'],
  bool ads = false,
  bool watch = true,
}) => {
  'id': 'r1',
  'memberId': 'm0',
  'date': '2026-12-10',
  'pages': pages,
  'status': status,
  'submittedAt': status == 'submitted' ? '2026-12-10T13:05:00.000Z' : null,
  'header': {'inTime': '09:30', 'outTime': '18:30', 'managerName': 'Mohammed Risan Abdul Rahman'},
  'hours': 9,
  'social': {
    'pages': [
      {'brand': 'main', 'posts': 1, 'reels': 12345, 'trialReels': null, 'stories': 4, 'drafts': null, 'collab': null},
      {'brand': 'kerala', 'posts': null, 'reels': null, 'trialReels': null, 'stories': null, 'drafts': null, 'collab': null},
    ],
    'otherPlatforms': {'pinterest': null, 'snapchat': null, 'youtube': null, 'facebook': null},
    'leads': {'igMain': 7, 'igKerala': null, 'whatsapp': 3},
    'ads': ads
        ? {'reported': true, 'spend': 1500, 'reach': 9000, 'clicks': 140, 'leads': 6, 'bestAd': 'Reel #17'}
        : {'reported': false, 'spend': null, 'reach': null, 'clicks': null, 'leads': null, 'bestAd': ''},
  },
  'production': {
    'ideation': {
      'collectedFrom': 'Competitor reels',
      'ideas': [
        {'title': 'Before / after transition with the veil reveal', 'format': 'Reel', 'goal': 'Leads'},
      ],
      'bestHook': 'POV: your makeup artist says "trust me"',
    },
    'pipeline': {
      'plans': 2,
      'storyboards': null,
      'shot': 4,
      'uploaded': null,
      'assigned': 3,
      'stuck': '',
      'dropboxFolder': {'name': '', 'link': ''},
      'turnaroundHours': null,
      'nextOwner': '',
    },
    'editorLog': [
      {
        'video': 'Kerala bride — Christian wedding reel with a very long title',
        'storyboardLink': '',
        'dropboxLink': 'https://www.dropbox.com/x',
        'editor': 'Fathima Liya Muhammed Kutty',
        'due': '2026-12-12',
        'status': 'Draft received',
      },
    ],
    'shoot': {'when': '', 'location': '', 'artistModelConfirmed': null, 'props': '', 'permissions': ''},
    'afterShoot': {
      'rawBackedUp': true,
      'editedCut': '',
      'revisionRounds': null,
      'approvedBy': '',
      'approvedOn': '',
      'scheduledPlatform': '',
      'scheduledOn': '',
    },
  },
  'alsoDone': ['Replied to 40 DMs on the Kerala page and moved 6 to WhatsApp'],
  'priorities': ['Post the bridal reel'],
  'blockers': 'Waiting for the edited cut from the editor since Monday',
  'sources': {'social.pages': 'Socials'},
  'creditedValues': [
    {'metricId': 'k5', 'code': 5, 'value': 12345},
  ],
  'warnings': ['Saeeda also counted posts for Team N Makeovers today — check you are not counting the same posts.'],
  'competitorWatch': watch
      ? {
          'id': 'w1',
          'competitorId': 'c1',
          'competitorName': 'Glam Studio by Sruthi — Bridal & Party Makeovers',
          'category': 'Bridal',
          'tier': 'direct',
          'date': '2026-12-10',
          'status': 'submitted',
          'authorName': kLongName,
          'instagram': {'followers': 123456, 'postsPerWeek': 7, 'avgLikes': 380, 'avgComments': 20, 'engagementRate': 0.32},
          'contentMix': '60% reels, 30% carousels',
          'bestPost': {'link': 'https://instagram.com/reel/abc', 'views': 1234567, 'likes': 45678, 'commonThread': 'Transitions'},
          'hooksCaptions': '',
          'hashtagsAudio': {'hashtags': '#keralabride', 'trendingAudio': true},
          'highlights': {'pricing': '₹25,000 bridal', 'reviews': '', 'faqs': '', 'bookings': ''},
          'collaborations': '',
          'otherPlatforms': {'youtube': '', 'facebook': '', 'whatsappBusiness': ''},
          'paidAds': {
            'format': 'Reel ad',
            'offerHook': '10% off December',
            'cta': 'Send message',
            'runningSince': '2026-12-01',
            'daysLive': 9,
            'leadsGoTo': 'WhatsApp',
          },
          'onlinePresence': {'googleRating': 4.8, 'reviewCount': 321, 'replies': true, 'website': '', 'seoRank': '', 'socialProof': ''},
          'feedback': {'weakness': 'Slow replies', 'complaints': '', 'praise': '', 'sentiment': 'mixed'},
          'teamOps': {'teamSize': 12, 'academy': true, 'academyFee': '₹40,000', 'eventsPerDay': 3, 'branches': 'Kochi, Thrissur'},
          'takeaways': {'gap': 'No Kerala bridal trials', 'ideaToAdapt': 'Veil reveal', 'pricingMove': ''},
        }
      : null,
  'updatedAt': '2026-12-10T13:05:00.000Z',
};

Map<String, dynamic> teamDailyJson() => {
  'date': '2026-12-10',
  'today': '2026-12-10',
  'rows': [
    {
      'memberId': 'm0',
      'name': kLongName,
      'shortName': 'Anjali',
      'roleName': kLongRole,
      'pages': ['social'],
      'status': 'submitted',
      'inTime': '09:30',
      'outTime': '18:30',
      'hours': 9,
      'blockers': 'Waiting for the edited cut from the editor since Monday — the bridal reel cannot go out',
      'competitor': 'Glam Studio by Sruthi — Bridal & Party Makeovers',
      'warnings': ['Saeeda also counted posts for Team N Makeovers today — check you are not counting the same posts.'],
    },
    {
      'memberId': 'm1',
      'name': 'Mohammed Risan Abdul Rahman',
      'shortName': 'Risan',
      'roleName': 'Video Editing Head',
      'pages': ['production'],
      'status': 'draft',
      'inTime': '10:00',
      'outTime': '',
      'hours': null,
      'blockers': '',
      'competitor': '',
      'warnings': <String>[],
    },
    {
      'memberId': 'm2',
      'name': 'FATHIMA LIYA MUHAMMED KUTTY',
      'shortName': 'Liya',
      'roleName': 'Videographer',
      'pages': ['production'],
      'status': 'not_filed',
      'inTime': '',
      'outTime': '',
      'hours': null,
      'blockers': '',
      'competitor': '',
      'warnings': <String>[],
    },
    {
      'memberId': 'm3',
      'name': 'Marketing Manager',
      'shortName': 'Manager',
      'roleName': 'Marketing Manager',
      'pages': <String>[],
      'status': 'not_required',
      'inTime': '',
      'outTime': '',
      'hours': null,
      'blockers': '',
      'competitor': '',
      'warnings': <String>[],
    },
  ],
  'summary': {'submitted': 1, 'draft': 1, 'notFiled': 1, 'notRequired': 1, 'blockers': 1},
};

Map<String, dynamic> reportSetupJson({String? from = '2026-12-15'}) => {
  'roles': [
    {
      'id': 'r0',
      'name': 'Marketing Intern',
      'isActive': true,
      'set': false,
      'pages': ['social'],
      'defaultPages': ['social'],
    },
    {
      'id': 'r1',
      'name': 'Senior Video Editing Head & Post-production Lead',
      'isActive': true,
      'set': true,
      'pages': ['social', 'production'],
      'defaultPages': ['production'],
    },
    {'id': 'r2', 'name': 'Marketing Manager', 'isActive': true, 'set': false, 'pages': <String>[], 'defaultPages': <String>[]},
  ],
  'members': [
    {
      'id': 'm0',
      'name': kLongName,
      'shortName': 'Anjali',
      'roleName': kLongRole,
      'pages': ['social'],
      'pagesSource': 'default',
      'ownPages': null,
      'brands': ['main'],
    },
    {
      'id': 'm1',
      'name': 'Mohammed Risan Abdul Rahman',
      'shortName': 'Risan',
      'roleName': 'Video Editing Head',
      'pages': ['production'],
      'pagesSource': 'member',
      'ownPages': ['production'],
      'brands': null,
    },
  ],
  'dailyReportFrom': from,
};

/// Records what the form saves; answers with a submitted report.
class FakeDailyEodService extends MarketingEodService {
  FakeDailyEodService() : super(Dio());
  final saved = <Map<String, dynamic>>[];
  final setupSaves = <Map<String, dynamic>>[];

  @override
  Future<DailyReportSaveResult> saveDailyReport(Map<String, dynamic> body) async {
    saved.add(body);
    return DailyReportSaveResult.fromJson({
      'report': savedReportJson(status: body['action'] == 'submit' ? 'submitted' : 'draft'),
      'warnings': <String>[],
      'credited': <Map<String, dynamic>>[],
    });
  }

  @override
  Future<void> saveReportSetup(Map<String, dynamic> body) async => setupSaves.add(body);
}
