// Fixed stand-ins for the artist portfolio (ArtistPortfolioScreen), shaped like test/artist_portfolio_test.dart's, with fixed dates.
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/features/marketing/services/footage_service.dart';
import 'package:nizan_crm/features/marketing/data/footage_models.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/data/story_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/work_detail_sheet.dart';
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';
import 'package:nizan_crm/features/portfolio/services/story_service.dart';

Map<String, dynamic> _review(String kind, int overall) => {
  'id': 'r-$kind',
  'kind': kind,
  'byName': 'Hasna Head',
  'ratings': {'overall': overall, 'lips': 3},
  'wentWell': 'Great skin prep',
  'improve': '',
  'work': {
    'client': 'Amina K',
    'day': '2026-11-14',
    'services': ['Bridal Makeup'],
  },
};

Map<String, dynamic> _post(String id, String title, String day, int views) => {
  'id': id,
  'title': title,
  'contentType': 'reel',
  'mediaType': 'video',
  'picture': '',
  'permalink': 'https://www.instagram.com/reel/$id/',
  'publishedDay': day,
  'likes': views ~/ 4,
  'views': views,
};

Map<String, dynamic> _work(String id, String client, String place, String day, List<Map<String, dynamic>> posts, {bool due = false}) => {
  'bookingId': id,
  'client': client,
  'services': ['Bridal Makeup', 'Reception Look'],
  'place': place,
  'status': 'completed',
  'days': [
    {'day': day, 'folderName': 'x', 'state': due ? 'waiting' : 'uploaded', 'photosDue': due, 'files': due ? 0 : 4, 'links': 0},
  ],
  'team': [
    {'id': 'e1', 'name': 'Nihala P T', 'role': 'Lead Artist'},
    {'id': 'e2', 'name': 'Anu', 'role': 'Team member'},
  ],
  'posts': posts,
  'clientReview': {'status': 'submitted', 'score': 5, 'testimonial': 'Loved my look', 'areas': []},
  'headReview': _review('head', 4),
};

final Map<String, dynamic> _meJson = {
  'employeeId': 'e1',
  'name': 'Nihala P T',
  'photo': '',
  'instagram': 'nihala.makeover',
  'artistRole': 'artist',
  'month': '2026-11',
  'today': '2026-11-20',
  'dropbox': true,
  'totals': {'works': 12, 'posts': 4, 'clientReviews': 3, 'avgClientScore': 4.8},
  'works': [
    _work('b1', 'Amina K', 'Kozhikode', '2026-11-14', [_post('p1', 'Amina reel', '2026-11-16', 5000)], due: true),
    _work('b2', 'Fathima Rinsha', 'Malappuram', '2026-11-08', [
      _post('p2', 'Rinsha nikah look', '2026-11-10', 12400),
      _post('p3', 'Rinsha reception', '2026-11-11', 860),
    ]),
    _work('b3', 'Sneha Joseph', 'Thrissur', '2026-10-30', [_post('p4', 'Church bride', '2026-11-02', 2300)]),
    _work('b4', 'Ashna', 'Wayanad', '2026-11-18', const []),
  ],
};

Map<String, dynamic> _other(String id, String day, int views, String artist) => {
  'id': id,
  'contentType': 'reel',
  'mediaType': 'video',
  'picture': '',
  'permalink': '',
  'publishedDay': day,
  'likes': views ~/ 5,
  'views': views,
  'tags': ['party', 'malappuram'],
  'artists': [
    {'id': 'e-$artist', 'name': artist},
  ],
  'myReviews': [],
};

class GoldenPortfolioService extends PortfolioService {
  GoldenPortfolioService() : super(Dio());

  @override
  Future<PortfolioMe> me(String month) async => PortfolioMe.fromJson(_meJson);

  @override
  Future<OthersPage> others(OthersQuery q) async => OthersPage.fromJson({
    'page': 1,
    'pageSize': 24,
    'total': 4,
    'posts': [
      _other('o1', '2026-11-19', 41000, 'Fida'),
      _other('o2', '2026-11-12', 900, 'Shahana'),
      _other('o3', '2026-11-06', 15300, 'Fida'),
      _other('o4', '2026-10-28', 7200, 'Rinu'),
    ],
  });

  @override
  Future<PortfolioFilters> filters() async => PortfolioFilters.fromJson({
    'looks': [
      {'value': 'party', 'posts': 4},
    ],
    'districts': [
      {'value': 'malappuram', 'posts': 4},
    ],
    'months': [
      {'value': '2026-11', 'posts': 4},
    ],
  });

  @override
  Future<List<PortfolioArtist>> artists() async => const [
    PortfolioArtist(id: 'e-Fida', name: 'Fida', posts: 2),
    PortfolioArtist(id: 'e-Rinu', name: 'Rinu', posts: 1),
  ];

  @override
  Future<ArtistReviews> myReviews() async => ArtistReviews.fromJson({
    'client': [
      {
        'bookingId': 'b1',
        'client': 'Amina K',
        'day': '2026-11-14',
        'score': 5,
        'review': {'status': 'submitted', 'score': 5, 'testimonial': 'Loved my look'},
      },
    ],
    'head': [_review('head', 4)],
    'averages': {
      'client': 5,
      'head': {'overall': 4, 'lips': 3},
    },
  });
}

class _NoFootage extends FootageService {
  _NoFootage() : super(Dio());
  @override
  Future<BookingFootage> booking(String bookingId) async => throw Exception('no footage in the goldens');
}

/// Her stories bar: her own circle and two colleagues' (no story ages are shown in the bar).
final _stories = StoriesFeed.fromJson({
  'me': {'employeeId': 'e1', 'name': 'Nihala P T', 'photo': ''},
  'canPost': true,
  'rings': [
    {'employeeId': 'e-Fida', 'name': 'Fida Fathima', 'photo': '', 'seen': false, 'stories': []},
    {'employeeId': 'e-Rinu', 'name': 'Rinu Raj', 'photo': '', 'seen': true, 'stories': []},
  ],
});

/// The artist's login.
const artistSession = AuthSession(
  token: 't',
  userId: 'u1',
  name: 'Nihala P T',
  email: 'nihala@example.com',
  role: 'artist',
  employeeId: 'e1',
);

/// The overrides for an artist opening her portfolio.
List<Override> portfolioOverrides() => [
  portfolioServiceProvider.overrideWithValue(GoldenPortfolioService()),
  footageServiceProvider.overrideWithValue(_NoFootage()),
  storiesProvider.overrideWith((ref) async => _stories),
  portfolioLinkOpenerProvider.overrideWithValue((u) async => true),
];
