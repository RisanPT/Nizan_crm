// Rejecting an artist's work in the portfolio (lib/features/portfolio/presentation/rejection_widgets.dart): the Artist Head's queue
// (reject with the reasons, accept, "sent again" first), the artist's work (why, "Send again") and her grid (the badge, the pill).
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/auth/app_role.dart';
import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/marketing/data/footage_models.dart';
import 'package:nizan_crm/features/marketing/services/footage_service.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/head_reviews_screen.dart';
import 'package:nizan_crm/features/portfolio/presentation/portfolio_screen.dart';
import 'package:nizan_crm/features/portfolio/presentation/work_detail_sheet.dart';
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';

final _today = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
String _day(int add) {
  final d = _today.add(Duration(days: add));
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

Map<String, dynamic> _rejection(String state, {int round = 1, String resubmitNote = ''}) => {
      'state': state,
      'label': state,
      'open': state != 'accepted',
      'reasons': [
        {'key': 'photos_unclear', 'label': 'Photos blurry, dark or badly lit'},
        {'key': 'look_finish', 'label': 'The look is not finished to our standard'},
      ],
      'note': 'Too dark, base patchy',
      'byName': 'Hasna Head',
      'at': '${_day(-1)}T05:00:00.000Z',
      'round': round,
      'resubmittedAt': state == 'resubmitted' ? '${_day(0)}T04:00:00.000Z' : null,
      'resubmitNote': resubmitNote,
      'history': [],
    };

Map<String, dynamic> _work({Map<String, dynamic>? rejection, bool posts = true}) => {
      'bookingId': 'b1',
      'client': 'Amina K',
      'services': ['Bridal Makeup'],
      'place': 'Kozhikode',
      'status': 'confirmed',
      'days': [
        {'day': _day(-1), 'folderName': 'x', 'state': 'received', 'photosDue': false, 'files': 3, 'links': 0},
      ],
      'team': [
        {'id': 'e1', 'name': 'Nihala P T', 'role': 'Lead Artist'},
      ],
      'posts': posts
          ? [
              {'id': 'p1', 'title': 'Amina', 'contentType': 'image', 'mediaType': 'image', 'picture': '', 'permalink': '', 'publishedDay': _day(-1), 'source': 'dropbox'},
            ]
          : [],
      'clientReview': null,
      'headReview': null,
      'rejection': rejection,
    };

class _Fake extends PortfolioService {
  _Fake() : super(Dio());
  List<Map<String, dynamic>> works = [_work(rejection: _rejection('rejected'))];
  List<Map<String, dynamic>> queue = [];
  final rejects = <(String, String, List<String>, String)>[];
  final accepts = <(String, String)>[];
  final resubmits = <(String, String)>[];

  @override
  Future<PortfolioMe> me(String month) async => PortfolioMe.fromJson({'employeeId': 'e1', 'name': 'Nihala P T', 'today': _day(0), 'dropbox': true, 'works': works, 'totals': {}});
  @override
  Future<OthersPage> others(OthersQuery q) async => OthersPage.fromJson({'page': 1, 'pageSize': 24, 'total': 0, 'posts': []});
  @override
  Future<PortfolioFilters> filters() async => const PortfolioFilters();
  @override
  Future<List<PortfolioArtist>> artists() async => const [];
  @override
  Future<RawFiles> raw(String bookingId, String day) async => RawFiles.fromJson({'day': day, 'dropbox': true, 'files': [], 'links': []});
  @override
  Future<List<HeadQueueItem>> headQueue() async => [for (final q in queue) HeadQueueItem.fromJson(q)];
  @override
  Future<WorkRejection?> rejectWork(String bookingId, String artistId, {required List<String> reasons, String note = ''}) async {
    rejects.add((bookingId, artistId, reasons, note));
    return null;
  }

  @override
  Future<WorkRejection?> acceptWork(String bookingId, String artistId, {String note = ''}) async {
    accepts.add((bookingId, artistId));
    return null;
  }

  @override
  Future<WorkRejection?> resubmitWork(String bookingId, {String note = ''}) async {
    resubmits.add((bookingId, note));
    return null;
  }
}

class _NoFootage extends FootageService {
  _NoFootage() : super(Dio());
  @override
  Future<BookingFootage> booking(String bookingId) async => throw Exception('no footage in this test');
}

Future<_Fake> _pump(WidgetTester tester, Widget child, {Size size = const Size(1440, 1600), _Fake? fake}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final f = fake ?? _Fake();
  await tester.pumpWidget(ProviderScope(
    key: UniqueKey(),
    overrides: [
      portfolioServiceProvider.overrideWithValue(f),
      footageServiceProvider.overrideWithValue(_NoFootage()),
      effectiveAccessProvider.overrideWithValue(Access(AppRole.fromString('artist'), const {}, roleKey: 'artist')),
      portfolioPhotoPickerProvider.overrideWithValue(() async => [(name: 'IMG_1.jpg', bytes: Uint8List.fromList([0xff, 0xd8]))]),
      portfolioLinkOpenerProvider.overrideWithValue((u) async => true),
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: Scaffold(body: child)),
  ));
  await tester.pumpAndSettle();
  return f;
}

Map<String, dynamic> _queueItem({Map<String, dynamic>? e1, int resubmitted = 0, int rejected = 0}) => {
      'bookingId': 'b1',
      'client': 'Amina K',
      'services': ['Bridal Makeup'],
      'place': 'Kozhikode',
      'days': [_day(-1)],
      'rawOwed': [],
      'posts': 1,
      'resubmitted': resubmitted,
      'rejected': rejected,
      'artists': [
        {'id': 'e1', 'name': 'Nihala P T', 'role': 'Lead Artist', 'headReview': null, 'rejection': e1},
        {'id': 'e2', 'name': 'Anu', 'role': 'Team member', 'headReview': null, 'rejection': null},
      ],
    };

void main() {
  test('a rejection is read as the server sends it; a gallery post knows it was rejected', () {
    final r = WorkRejection.fromJson(_rejection('resubmitted', round: 2, resubmitNote: 'Retook'));
    expect([r.resubmitted, r.open, r.round, r.byName, r.resubmitNote], [true, true, 2, 'Hasna Head', 'Retook']);
    expect(r.reasons.map((x) => x.key), ['photos_unclear', 'look_finish']);
    expect(WorkRejection.maybe(null), isNull);
    expect(PortfolioWork.fromJson(_work()).rejection, isNull);
    expect(OthersPost.fromJson({'id': 'p1', 'rejected': true}).rejected, isTrue);
    expect(OthersPost.fromJson({'id': 'p1'}).rejected, isFalse);
    expect(kRejectionReasons.map((r) => r.$1), ['photos_unclear', 'photos_missing', 'look_finish', 'wrong_files', 'other']);
  });

  testWidgets('the head rejects with the reasons (at least one; "Something else" needs a note) — in the list\'s order', (tester) async {
    final fake = _Fake()..queue = [_queueItem()];
    await _pump(tester, const HeadReviewsScreen(), fake: fake);
    expect(find.byKey(const Key('head_accept_b1_e2')), findsNothing, reason: 'nothing to accept');
    await tester.tap(find.byKey(const Key('head_reject_b1_e2')));
    await tester.pumpAndSettle();
    expect(find.text('Reject Anu\'s work'), findsOneWidget);
    expect(find.textContaining('Her work for Amina K leaves the portfolio'), findsOneWidget);
    await tester.tap(find.byKey(const Key('reject_confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Pick at least one reason, so she knows what to change.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('reject_reason_other')));
    await tester.tap(find.byKey(const Key('reject_reason_photos_unclear')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('reject_confirm')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reject_error')), findsOneWidget);
    expect(fake.rejects, isEmpty);
    await tester.enterText(find.byKey(const Key('reject_note')), 'Wrong bride\'s photos');
    await tester.tap(find.byKey(const Key('reject_confirm')));
    await tester.pumpAndSettle();
    expect(fake.rejects, hasLength(1));
    final (bid, aid, reasons, note) = fake.rejects.single;
    expect([bid, aid, note], ['b1', 'e2', 'Wrong bride\'s photos']);
    expect(reasons, ['photos_unclear', 'other'], reason: 'in the list\'s order, whatever order she tapped');
    expect(find.byKey(const Key('reject_dialog')), findsNothing);
    expect(find.textContaining('Anu\'s work is rejected'), findsOneWidget);
  });

  testWidgets('a work sent again: marked first, her words shown; the head accepts it — or rejects it again', (tester) async {
    final fake = _Fake()..queue = [_queueItem(e1: _rejection('resubmitted', resubmitNote: 'Retook in daylight'), resubmitted: 1)];
    await _pump(tester, const HeadReviewsScreen(), fake: fake);
    expect(find.byKey(const Key('head_resubmitted_b1')), findsOneWidget);
    expect(find.text('Sent again — check it'), findsOneWidget);
    expect(find.text('She says: "Retook in daylight"'), findsOneWidget);
    expect(find.text('Reject again'), findsOneWidget);
    await tester.tap(find.byKey(const Key('head_accept_b1_e1')));
    await tester.pumpAndSettle();
    expect(fake.accepts, [('b1', 'e1')]);
    expect(find.textContaining('back in the portfolio'), findsOneWidget);
  });

  testWidgets('rejected and waiting for her: no second rejection, the head may still accept', (tester) async {
    final fake = _Fake()..queue = [_queueItem(e1: _rejection('rejected', round: 2), rejected: 1)];
    await _pump(tester, const HeadReviewsScreen(), fake: fake);
    expect(find.byKey(const Key('head_reject_b1_e1')), findsNothing);
    expect(find.byKey(const Key('head_accept_b1_e1')), findsOneWidget);
    expect(find.text('Rejected · waiting for the artist (2nd time)'), findsOneWidget);
    expect(find.text('Photos blurry, dark or badly lit · The look is not finished to our standard'), findsOneWidget);
  });

  testWidgets('her work: why it was rejected, and "Send again" with what she changed', (tester) async {
    final fake = await _pump(tester, WorkDetail(work: PortfolioWork.fromJson(_work(rejection: _rejection('rejected')))));
    expect(find.byKey(const Key('work_rejection')), findsOneWidget);
    expect(find.textContaining('Rejected by Hasna Head'), findsOneWidget);
    expect(find.text('• Photos blurry, dark or badly lit'), findsOneWidget);
    expect(find.text('"Too dark, base patchy"'), findsOneWidget);
    await tester.tap(find.byKey(const Key('work_send_again')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('resubmit_note')), 'Retook the close-ups');
    await tester.tap(find.byKey(const Key('resubmit_confirm')));
    await tester.pumpAndSettle();
    expect(fake.resubmits, [('b1', 'Retook the close-ups')]);
    expect(find.textContaining('Sent again — the Artist Head will check it.'), findsOneWidget);
  });

  testWidgets('sent again: it waits for the head — nothing to send; cancelling sends nothing', (tester) async {
    var fake = await _pump(tester, WorkDetail(work: PortfolioWork.fromJson(_work(rejection: _rejection('resubmitted', resubmitNote: 'Retook')))));
    expect(find.textContaining('waiting for the Artist Head'), findsOneWidget);
    expect(find.text('You said: "Retook"'), findsOneWidget);
    expect(find.byKey(const Key('work_send_again')), findsNothing);
    fake = await _pump(tester, WorkDetail(work: PortfolioWork.fromJson(_work(rejection: _rejection('rejected')))));
    await tester.tap(find.byKey(const Key('work_send_again')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(fake.resubmits, isEmpty);
    fake = await _pump(tester, WorkDetail(work: PortfolioWork.fromJson(_work())));
    expect(find.byKey(const Key('work_rejection')), findsNothing, reason: 'never rejected');
  });

  for (final size in const [Size(1440, 1200), Size(390, 844)]) {
    testWidgets('her grid at ${size.width.toInt()}: the work\'s tile says Rejected; the pill lists it with why', (tester) async {
      final fake = _Fake()
        ..works = [
          _work(rejection: _rejection('rejected')),
          {..._work(rejection: _rejection('resubmitted'), posts: false), 'bookingId': 'b2', 'client': 'Rasha'},
        ];
      await _pump(tester, const ArtistPortfolioScreen(), size: size, fake: fake);
      expect(tester.takeException(), isNull);
      expect(find.text('Rejected'), findsWidgets, reason: 'the badge on her tile');
      if (size.width < 600) {
        // a phone: her profile's To add tab lists it (the pill row is the wide screen's)
        await tester.tap(find.byKey(const Key('portfolio_tab_to_add')));
        await tester.pumpAndSettle();
      }
      final pill = find.byKey(const Key('portfolio_rejected_pill'));
      expect(pill, findsOneWidget);
      expect(find.descendant(of: pill, matching: find.text('Rejected (1)')), findsOneWidget, reason: 'one to redo; the other waits for the head');
      await tester.ensureVisible(pill);
      await tester.tap(pill);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('portfolio_rejected_b1')), findsOneWidget);
      expect(find.byKey(const Key('portfolio_rejected_b2')), findsOneWidget);
      expect(find.text('Rejected works (2)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
