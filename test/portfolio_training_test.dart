// Uploading into the artists' portfolio and photos / videos REJECTED FOR TRAINING (lib/features/portfolio/services/media_upload.dart,
// presentation/item_rejection_widgets.dart, presentation/training_screen.dart): files go in pieces; her raw videos from her work; the
// Creative Director's Decision (Approved / Rejected — for training) on links and on uploaded edits; the heads reject a gallery item or
// put it back; the Training list; and her own rejected items, marked, with why.
import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/auth/app_role.dart';
import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/marketing/data/footage_models.dart';
import 'package:nizan_crm/features/marketing/services/footage_service.dart';
import 'package:nizan_crm/features/portfolio/data/portfolio_models.dart';
import 'package:nizan_crm/features/portfolio/presentation/artist_gallery_screen.dart';
import 'package:nizan_crm/features/portfolio/presentation/head_reviews_screen.dart';
import 'package:nizan_crm/features/portfolio/presentation/portfolio_screen.dart';
import 'package:nizan_crm/features/portfolio/presentation/training_screen.dart';
import 'package:nizan_crm/features/portfolio/presentation/work_detail_sheet.dart';
import 'package:nizan_crm/features/portfolio/services/media_upload.dart';
import 'package:nizan_crm/features/portfolio/services/portfolio_service.dart';

Access _a(String role, {bool cd = false}) => Access(
  AppRole.fromString(role),
  const {},
  creativeDirector: cd,
  roleKey: role,
);

Map<String, dynamic> _why(List<String> keys, {String note = ''}) => {
  'reasons': [
    for (final k in keys)
      {
        'key': k,
        'label': kItemRejectionReasons.firstWhere((r) => r.$1 == k).$2,
      },
  ],
  'note': note,
  'byName': 'Cyra CD',
  'at': '2026-12-06T05:00:00.000Z',
};

Map<String, dynamic> _post(
  String id, {
  String booking = 'b1',
  String file = 'Amina.jpg',
  String title = '',
  Map<String, dynamic>? rejection,
}) => {
  'id': id,
  'contentType': 'image',
  'mediaType': 'image',
  'picture': '',
  'permalink': 'https://www.dropbox.com/scl/fi/x/$file?rlkey=k',
  'link': 'https://www.dropbox.com/scl/fi/x/$file?rlkey=k',
  'publishedDay': '2026-12-05',
  'tags': ['bridal'],
  'artists': [
    {'id': 'e1', 'name': 'Nihala'},
  ],
  'source': 'dropbox',
  'fileName': file,
  'bookingId': booking,
  'title': title,
  'workDay': '2026-12-05',
  'client': 'Amina K',
  if (rejection != null) ...{
    'rejected': true,
    'rejection': rejection,
    'status': 'rejected',
  },
};

final _works = [
  {
    'bookingId': 'b1',
    'day': '2026-12-05',
    'bookingNumber': 'BK-1',
    'client': 'Amina K',
    'packages': ['Bridal'],
    'district': 'Kozhikode',
    'dayIndex': 1,
    'dayCount': 1,
    'otherDays': [],
    'artists': [
      {'id': 'e1', 'name': 'Nihala', 'role': 'Lead Artist'},
    ],
    'gallery': {'videos': 0, 'photos': 0, 'instagram': 0, 'files': []},
  },
];

class _Fake extends PortfolioService {
  _Fake() : super(Dio(BaseOptions(baseUrl: 'https://api.test/api')));
  final calls = <String>[];
  ItemOutcome? lastOutcome;
  final pieces = <(String, int, int)>[];
  int chunk = 4;

  @override
  Future<OthersPage> others(OthersQuery q) async => OthersPage.fromJson({
    'page': 1,
    'pageSize': 24,
    'total': 1,
    'posts': [_post('d1')],
  });
  Map<String, dynamic> meJson = const {'today': '2026-12-07', 'works': []};
  @override
  Future<PortfolioMe> me(String month) async => PortfolioMe.fromJson(meJson);
  @override
  Future<PortfolioFilters> filters() async => const PortfolioFilters();
  @override
  Future<List<PortfolioArtist>> artists() async => [
    const PortfolioArtist(id: 'e1', name: 'Nihala'),
    const PortfolioArtist(id: 'e3', name: 'Fida'),
  ];
  @override
  Future<GalleryWorkPage> galleryWorks(GalleryWorkQuery q) async =>
      GalleryWorkPage.fromJson({
        'page': 1,
        'pageSize': 30,
        'total': 1,
        'from': '2026-11-01',
        'to': '2026-12-07',
        'works': _works,
      });
  @override
  Future<List<HeadQueueItem>> headQueue() async => const [];

  /// The work as the server has it after something was added (null: as if the server could not say — the sheet keeps what it showed).
  Map<String, dynamic>? workAfter;
  @override
  Future<PortfolioWork> work(String bookingId) async {
    calls.add('work:$bookingId');
    final w = workAfter;
    if (w == null) throw StateError('no work');
    return PortfolioWork.fromJson(w);
  }
  @override
  Future<RawFiles> raw(String bookingId, String day) async => RawFiles.fromJson(
    {'day': day, 'dropbox': true, 'files': [], 'links': []},
  );

  @override
  Future<DropboxAddResult> addDropbox(
    String bookingId,
    List<({String link, String title})> links, {
    String day = '',
    String title = '',
    ItemOutcome outcome = ItemOutcome.approved,
    List<Credit>? credits,
  }) async {
    calls.add('dropbox:$bookingId:$day:${links.length}');
    lastOutcome = outcome;
    return DropboxAddResult.fromJson({
      'work': '#BK-1 · Amina K',
      'day': day,
      'artists': ['Nihala'],
      'added': [
        {
          'id': 'n1',
          'fileName': 'teaser.mp4',
          'mediaType': 'video',
          'title': '',
          'rejected': outcome.rejected,
        },
      ],
      'skipped': [],
    });
  }

  @override
  Future<UploadTicket> startRawVideo(
    String bookingId,
    String day, {
    required String name,
    required int size,
    String itemId = '',
  }) async {
    calls.add('raw:$bookingId:$day:$name:$size');
    return UploadTicket(id: 'u-$name', size: size, chunkBytes: chunk);
  }

  @override
  Future<UploadTicket> startEditedUpload(
    String bookingId, {
    String day = '',
    required String name,
    required int size,
    String title = '',
    ItemOutcome outcome = ItemOutcome.approved,
    List<Credit>? credits,
  }) async {
    calls.add('edited:$bookingId:$day:$name:$size');
    lastOutcome = outcome;
    return UploadTicket(id: 'u-$name', size: size, chunkBytes: chunk);
  }

  /// what the server does with a piece (the tests put their own trouble here)
  Future<int> Function(String id, int offset, Uint8List bytes)? onPiece;
  @override
  Future<int> putUploadPiece(String id, int offset, Uint8List bytes) async {
    pieces.add((id, offset, bytes.length));
    if (onPiece != null) return onPiece!(id, offset, bytes);
    return offset + bytes.length;
  }

  @override
  Future<Map<String, dynamic>> finishUpload(String id) async {
    calls.add('finish:$id');
    return id.endsWith('.mp4') && id.contains('IMG')
        ? {'kind': 'raw', 'day': '2026-12-05', 'name': 'Video …'}
        : {
            'kind': 'edited',
            'added': [
              {
                'id': 'n2',
                'fileName': id.substring(2),
                'mediaType': 'image',
                'title': '',
                'rejected': lastOutcome?.rejected ?? false,
              },
            ],
            'skipped': [],
          };
  }

  @override
  Future<void> cancelUpload(String id) async => calls.add('cancel:$id');

  @override
  Future<OthersPost> setItemOutcome(String id, ItemOutcome outcome) async {
    calls.add(
      'outcome:$id:${outcome.rejected ? 'rejected:${outcome.reasons.join(',')}' : 'approved'}',
    );
    return OthersPost.fromJson(
      _post(id, rejection: outcome.rejected ? _why(outcome.reasons) : null),
    );
  }

  final trainingQueries = <TrainingQuery>[];
  @override
  Future<TrainingPage> training(TrainingQuery q) async {
    trainingQueries.add(q);
    final items =
        [
              _post(
                't1',
                title: 'Reel v1',
                rejection: _why([
                  'look_finish',
                  'editing',
                ], note: 'Base patchy'),
              ),
              _post('t2', file: 'close.jpg', rejection: _why(['quality'])),
            ]
            .where(
              (x) =>
                  q.reason.isEmpty ||
                  ((x['rejection'] as Map)['reasons'] as List).any(
                    (r) => r['key'] == q.reason,
                  ),
            )
            .toList();
    return TrainingPage.fromJson({
      'page': q.page,
      'pageSize': 24,
      'total': items.length,
      'reasons': [
        for (final (k, l) in kItemRejectionReasons)
          {
            'key': k,
            'label': l,
            'count': k == 'quality' || k == 'look_finish' || k == 'editing'
                ? 1
                : 0,
          },
      ],
      'items': items,
    });
  }
}

class _NoFootage extends FootageService {
  _NoFootage() : super(Dio());
  @override
  Future<BookingFootage> booking(String bookingId) async =>
      throw Exception('no footage in this test');
}

/// A file as the picker gives it: [size] bytes, read in odd-sized bits.
PickedMedia _file(String name, int size) => (
  name: name,
  size: size,
  read: () => Stream<List<int>>.fromIterable([
    for (var i = 0; i < size; i += 3)
      List<int>.filled(i + 3 > size ? size - i : 3, 7),
  ]),
);

Future<_Fake> _pump(
  WidgetTester t,
  Widget child, {
  Access? access,
  Size size = const Size(1440, 1400),
  List<PickedMedia> files = const [],
  _Fake? fake,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({});
  final f = fake ?? _Fake();
  await t.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        portfolioServiceProvider.overrideWithValue(f),
        footageServiceProvider.overrideWithValue(_NoFootage()),
        effectiveAccessProvider.overrideWithValue(
          access ?? _a('artist', cd: true),
        ),
        portfolioLinkOpenerProvider.overrideWithValue((u) async => true),
        portfolioMediaPickerProvider.overrideWithValue(({
          bool videosOnly = false,
        }) async {
          f.calls.add('pick:${videosOnly ? 'videos' : 'media'}');
          return files;
        }),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(body: child),
      ),
    ),
  );
  await t.pumpAndSettle();
  return f;
}

Future<void> _tap(WidgetTester t, Finder f) async {
  // a lazy list builds only what is on screen: scroll down to it first
  if (f.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      f,
      200,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  group('in pieces', () {
    test(
      'each piece full-size but the last, where the last ended; then finished',
      () async {
        final f = _Fake();
        final progress = <double>[];
        final r = await sendInPieces(
          f,
          file: _file('IMG_1.mp4', 10),
          start: () =>
              f.startRawVideo('b1', '2026-12-05', name: 'IMG_1.mp4', size: 10),
          onProgress: progress.add,
        );
        expect(f.pieces.map((p) => (p.$2, p.$3)), [(0, 4), (4, 4), (8, 2)]);
        expect(progress, [0.4, 0.8, 1.0]);
        expect(r['kind'], 'raw');
        expect(f.calls.last, 'finish:u-IMG_1.mp4');
      },
    );

    test(
      'a lost answer is not sent twice; a network failure is tried again; out of step → send it again',
      () async {
        final f = _Fake();
        var failedOnce = false;
        f.onPiece = (id, offset, bytes) async {
          // the piece got there, its answer did not
          if (offset == 4) throw const UploadOutOfStep(8);
          if (offset == 8 && !failedOnce) {
            failedOnce = true;
            throw DioException(
              requestOptions: RequestOptions(),
              type: DioExceptionType.connectionError,
            );
          }
          return offset + bytes.length;
        };
        await sendInPieces(
          f,
          file: _file('a.jpg', 10),
          start: () => f.startEditedUpload('b1', name: 'a.jpg', size: 10),
          backoff: (_) => Duration.zero,
        );
        expect(f.pieces.map((p) => p.$2), [
          0,
          4,
          8,
          8,
        ], reason: 'the third piece twice (a retry), the second once');
        f.pieces.clear();
        f.onPiece = (id, offset, bytes) async => offset == 4
            ? throw const UploadOutOfStep(0)
            : offset + bytes.length;
        await expectLater(
          sendInPieces(
            f,
            file: _file('b.jpg', 10),
            start: () => f.startEditedUpload('b1', name: 'b.jpg', size: 10),
          ),
          throwsA(isA<UploadProblem>()),
        );
        // the server REFUSED it (not a video, too big, not hers): said at once, never sent again
        f.pieces.clear();
        f.onPiece = (id, offset, bytes) async => throw AppException(
          DioException(
            requestOptions: RequestOptions(),
            response: Response(
              requestOptions: RequestOptions(),
              statusCode: 415,
              data: {'message': 'That file is not a video.'},
            ),
            type: DioExceptionType.badResponse,
          ),
          action: 'send the file',
        );
        await expectLater(
          sendInPieces(
            f,
            file: _file('c.mp4', 10),
            start: () => f.startRawVideo('b1', 'd', name: 'c.mp4', size: 10),
            backoff: (_) => Duration.zero,
          ),
          throwsA(isA<AppException>()),
        );
        expect(f.pieces.length, 1, reason: 'a refusal is not tried again');
      },
    );

    test('stopped half-way: the server is told, nothing is finished', () async {
      final f = _Fake();
      var stop = false;
      f.onPiece = (id, offset, bytes) async {
        stop = true;
        return offset + bytes.length;
      };
      await expectLater(
        sendInPieces(
          f,
          file: _file('c.mp4', 10),
          start: () => f.startRawVideo('b1', 'd', name: 'c.mp4', size: 10),
          cancelled: () => stop,
        ),
        throwsA(isA<UploadCancelled>()),
      );
      expect(f.calls, ['raw:b1:d:c.mp4:10', 'cancel:u-c.mp4']);
    });

    test(
      'the decision: Approved says nothing more; Rejected needs a reason, "Something else" a note',
      () {
        expect(ItemOutcome.approved.body, {'outcome': 'approved'});
        expect(ItemOutcome.approved.problem, isNull);
        expect(
          const ItemOutcome(rejected: true).problem,
          startsWith('Pick at least one reason'),
        );
        expect(
          const ItemOutcome(rejected: true, reasons: ['other']).problem,
          contains('needs a note'),
        );
        expect(
          const ItemOutcome(
            rejected: true,
            reasons: ['quality'],
            note: ' Dark ',
          ).body,
          {
            'outcome': 'rejected',
            'reasons': ['quality'],
            'note': 'Dark',
          },
        );
        final post = MyPost.fromJson({
          'id': 'x',
          'rejected': true,
          'rejection': _why(['angles'], note: 'Cut off'),
        });
        expect(
          [post.rejected, post.rejection!.reasonsText, post.rejection!.note],
          [true, 'Bad framing or angles', 'Cut off'],
        );
        expect(
          const UploadTicket(id: 'u', size: 3).chunkBytes,
          4 * 1024 * 1024,
        );
        expect(sizeText(5 * 1024 * 1024), '5.0 MB');
        expect(sizeText(3 * 1024 * 1024 * 1024 ~/ 2), '1.5 GB');
      },
    );
  });

  group('her work', () {
    Map<String, dynamic> workJson() => {
      'bookingId': 'b1',
      'client': 'Amina K',
      'services': ['Bridal Makeup'],
      'place': 'Kozhikode',
      'status': 'confirmed',
      'days': [
        {
          'day': '2026-12-05',
          'folderName': 'x',
          'state': 'received',
          'photosDue': false,
          'files': 0,
          'links': 0,
        },
      ],
      'team': [
        {'id': 'e1', 'name': 'Nihala P T', 'role': 'Lead Artist'},
      ],
      'posts': [
        {
          'id': 'ok1',
          'title': 'Final look',
          'contentType': 'image',
          'mediaType': 'image',
          'picture': '',
          'permalink': '',
          'publishedDay': '2026-12-05',
          'source': 'dropbox',
        },
        {
          'id': 'no1',
          'title': 'Reel v1',
          'contentType': 'video',
          'mediaType': 'image',
          'picture': '',
          'permalink': '',
          'publishedDay': '2026-12-05',
          'source': 'dropbox',
          'rejected': true,
          'rejection': _why([
            'look_finish',
            'editing',
          ], note: 'Base patchy in the close-up'),
        },
      ],
      'clientReview': null,
      'headReview': null,
      'rejection': null,
    };
    PortfolioWork work() => PortfolioWork.fromJson(workJson());

    testWidgets(
      'her portfolio grid: a rejected one is tagged Rejected and opens the work (never played as finished work)',
      (t) async {
        final f = _Fake()
          ..meJson = {
            'employeeId': 'e1',
            'name': 'Nihala P T',
            'today': '2026-12-07',
            'works': [workJson()],
          };
        await _pump(
          t,
          const ArtistPortfolioScreen(initialTab: 3),
          access: _a('artist'),
          fake: f,
        );
        Finder badgeOf(String id) => find.descendant(
          of: find.byKey(Key('portfolio_post_$id')),
          matching: find.byKey(const Key('feed_badge')),
        );
        expect(
          find.descendant(of: badgeOf('no1'), matching: find.text('Rejected')),
          findsOneWidget,
        );
        expect(badgeOf('ok1'), findsNothing);
        await _tap(t, find.byKey(const Key('portfolio_post_no1')));
        expect(
          find.byKey(const Key('work_detail')),
          findsOneWidget,
          reason: 'the work, where it says why — not the player',
        );
        // only a rejected one on a work: still to add
        final onlyRejected = {
          ...workJson(),
          'posts': [(workJson()['posts'] as List)[1]],
        };
        final me = PortfolioMe.fromJson({
          'today': '2026-12-07',
          'works': [onlyRejected, workJson()],
        });
        expect(stillToAdd(me).map((w) => w.posts.length), [1]);
        expect(t.takeException(), isNull);
      },
    );

    testWidgets(
      'her rejected photo / video: apart from the gallery ones, marked, each with why and who',
      (t) async {
        await _pump(t, WorkDetail(work: work()), access: _a('artist'));
        final kept = find.byKey(const Key('work_rejected_items'));
        expect(kept, findsOneWidget);
        expect(
          find.descendant(
            of: kept,
            matching: find.text('Rejected — for training (1)'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: kept,
            matching: find.byKey(const Key('work_post_no1')),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: kept,
            matching: find.byKey(const Key('work_post_ok1')),
          ),
          findsNothing,
          reason: 'the approved one is in Finished work',
        );
        expect(find.byKey(const Key('work_rejected_why_no1')), findsOneWidget);
        expect(
          find.text(
            'The look is not finished to our standard · Editing (colour, cuts, music)',
          ),
          findsOneWidget,
        );
        expect(find.text('"Base patchy in the close-up"'), findsOneWidget);
        expect(find.textContaining('Rejected by Cyra CD'), findsOneWidget);
      },
    );

    for (final size in const [Size(1440, 1400), Size(390, 844)]) {
      testWidgets(
        'raw videos from her phone at ${size.width.toInt()}: each in pieces into the day\'s folder, with its bar',
        (t) async {
          final f = await _pump(
            t,
            WorkDetail(work: work()),
            access: _a('artist'),
            size: size,
            files: [_file('IMG_4410.mp4', 10), _file('IMG_4411.mp4', 6)],
          );
          await _tap(t, find.byKey(const Key('work_add_videos')));
          expect(
            f.calls.where(
              (c) =>
                  c.startsWith('pick') ||
                  c.startsWith('raw') ||
                  c.startsWith('finish'),
            ),
            [
              'pick:videos',
              'raw:b1:2026-12-05:IMG_4410.mp4:10',
              'finish:u-IMG_4410.mp4',
              'raw:b1:2026-12-05:IMG_4411.mp4:6',
              'finish:u-IMG_4411.mp4',
            ],
          );
          expect(find.byKey(const Key('work_video_uploads')), findsOneWidget);
          expect(find.text('Done'), findsNWidgets(2));
          expect(
            find.text('2 videos added to the work\'s Dropbox.'),
            findsOneWidget,
          );
          expect(t.takeException(), isNull);
        },
      );
    }

    // the 2026-12-15 audit: the sheet showed the work as it was opened — her new files and a sent video did not show, and she could
    // send the same video twice
    testWidgets('after her videos are in, the sheet shows the work as it is now (not as it was opened)', (t) async {
      final f = await _pump(t, WorkDetail(work: work()), access: _a('artist'), files: [_file('IMG_9.mp4', 4)]);
      final now = workJson();
      f.workAfter = {
        ...now,
        'posts': [
          ...(now['posts'] as List),
          {'id': 'fresh1', 'title': 'New look', 'contentType': 'image', 'mediaType': 'image', 'picture': '', 'permalink': '', 'publishedDay': '2026-12-05', 'source': 'dropbox'},
        ],
      };
      expect(find.byKey(const Key('work_post_fresh1')), findsNothing);
      await _tap(t, find.byKey(const Key('work_add_videos')));
      expect(f.calls, contains('work:b1'));
      expect(find.byKey(const Key('work_post_fresh1')), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('a video that fails says why; the others still go', (t) async {
      final f = await _pump(
        t,
        WorkDetail(work: work()),
        access: _a('artist'),
        files: [_file('bad.mp4', 4), _file('IMG_2.mp4', 4)],
      );
      f.onPiece = (id, offset, bytes) async => id == 'u-bad.mp4'
          ? throw const UploadProblem('That file is not a video.')
          : offset + bytes.length;
      await _tap(t, find.byKey(const Key('work_add_videos')));
      expect(find.byKey(const Key('upload_error_0')), findsOneWidget);
      expect(find.text('That file is not a video.'), findsOneWidget);
      expect(f.calls, contains('finish:u-IMG_2.mp4'));
      expect(f.calls, isNot(contains('finish:u-bad.mp4')));
    });
  });

  group('the Creative Director adds', () {
    Future<_Fake> openAdd(
      WidgetTester t,
      String how, {
      List<PickedMedia> files = const [],
      Size size = const Size(1440, 1400),
    }) async {
      final f = await _pump(
        t,
        const ArtistGalleryScreen(),
        files: files,
        size: size,
      );
      await _tap(t, find.byKey(const Key('gallery_add')));
      await _tap(t, find.byKey(Key('gallery_add_$how')));
      await _tap(t, find.byKey(const Key('dbx_pick_work')));
      await _tap(t, find.byKey(const Key('work_row_b1_2026-12-05')));
      return f;
    }

    testWidgets(
      'a link marked Rejected — for training: a reason first, then it is kept out, saying so',
      (t) async {
        final f = await openAdd(t, 'dropbox');
        await t.enterText(
          find.byKey(const Key('dbx_link_0')),
          'https://www.dropbox.com/scl/fi/a/teaser.mp4?rlkey=1',
        );
        await t.pumpAndSettle();
        await _tap(t, find.byKey(const Key('outcome_rejected')));
        expect(find.text('Keep out as Rejected'), findsOneWidget);
        await _tap(t, find.byKey(const Key('dbx_add')));
        expect(find.byKey(const Key('dbx_outcome_error')), findsOneWidget);
        expect(
          f.calls.where((c) => c.startsWith('dropbox')),
          isEmpty,
          reason: 'nothing sent without a reason',
        );
        await _tap(t, find.byKey(const Key('outcome_reason_editing')));
        await _tap(t, find.byKey(const Key('dbx_add')));
        expect(f.calls.last, 'dropbox:b1:2026-12-05:1');
        expect(
          [f.lastOutcome!.rejected, f.lastOutcome!.reasons],
          [
            true,
            ['editing'],
          ],
        );
        expect(
          find.text('Kept out as Rejected 1 of Amina K · #BK-1 · 5 Dec'),
          findsOneWidget,
        );
        expect(
          find.textContaining('For training: Nihala sees it in the portfolio'),
          findsOneWidget,
        );
      },
    );

    for (final size in const [Size(1440, 1400), Size(390, 844)]) {
      testWidgets(
        'edited files uploaded at ${size.width.toInt()}: the work, the decision, then each file in pieces into the gallery',
        (t) async {
          final f = await openAdd(
            t,
            'upload',
            files: [_file('Amina final.jpg', 9)],
            size: size,
          );
          expect(find.byKey(const Key('dbx_upload_dialog')), findsOneWidget);
          await _tap(t, find.byKey(const Key('dbx_choose_files')));
          expect(f.calls.where((c) => !c.startsWith('dropbox')), [
            'pick:media',
            'edited:b1:2026-12-05:Amina final.jpg:9',
            'finish:u-Amina final.jpg',
          ]);
          expect(f.lastOutcome!.rejected, isFalse);
          expect(f.pieces.map((p) => p.$3), [4, 4, 1]);
          expect(
            find.text('Added 1 to Amina K · #BK-1 · 5 Dec'),
            findsOneWidget,
          );
          expect(t.takeException(), isNull);
        },
      );
    }
  });

  group('the heads judge a gallery photo', () {
    testWidgets(
      'the Artist Head rejects it — with why — and it leaves; Marketing has no button',
      (t) async {
        final f = await _pump(
          t,
          const ArtistGalleryScreen(),
          access: _a('artist_head'),
        );
        await _tap(t, find.byKey(const Key('gallery_post_d1')));
        await _tap(t, find.byKey(const Key('gallery_reject_item')));
        expect(find.byKey(const Key('reject_item_dialog')), findsOneWidget);
        await _tap(t, find.byKey(const Key('reject_item_confirm')));
        expect(find.byKey(const Key('reject_item_error')), findsOneWidget);
        await _tap(t, find.byKey(const Key('outcome_reason_quality')));
        await _tap(t, find.byKey(const Key('reject_item_confirm')));
        expect(f.calls.last, 'outcome:d1:rejected:quality');
        expect(find.byKey(const Key('gallery_work_dialog')), findsNothing);
        expect(find.textContaining('Kept out as Rejected'), findsOneWidget);
        // the artists are not told of a reject — HR is, and the artist hears of it when HR assigns the training (2026-12-08)
        expect(find.textContaining('HR is told to assign a training'), findsOneWidget);
        expect(find.textContaining('artists are told'), findsNothing);
        await _pump(
          t,
          const ArtistGalleryScreen(),
          access: _a('marketing_admin'),
        );
        await _tap(t, find.byKey(const Key('gallery_post_d1')));
        expect(find.byKey(const Key('gallery_reject_item')), findsNothing);
        expect(find.byKey(const Key('gallery_training')), findsNothing);
      },
    );
  });

  group('Training', () {
    for (final size in const [Size(1440, 1400), Size(390, 844)]) {
      testWidgets(
        'at ${size.width.toInt()}: every rejected one with why; filter by reason and type; put one back',
        (t) async {
          final f = await _pump(t, const TrainingScreen(), size: size);
          expect(find.byKey(const Key('training_item_t1')), findsOneWidget);
          expect(find.byKey(const Key('training_item_t2')), findsOneWidget);
          expect(find.text('2 rejected'), findsOneWidget);
          expect(find.text('Blurry, dark or badly lit (1)'), findsOneWidget);
          await _tap(t, find.byKey(const Key('training_reason_quality')));
          expect(f.trainingQueries.last.reason, 'quality');
          expect(find.byKey(const Key('training_item_t1')), findsNothing);
          await _tap(t, find.text('Videos'));
          expect(
            [f.trainingQueries.last.reason, f.trainingQueries.last.type],
            ['quality', 'video'],
          );
          await _tap(t, find.byKey(const Key('training_reason_all')));
          // open one: why in full, then back into the gallery
          await _tap(t, find.byKey(const Key('training_item_t1')));
          expect(
            find.byKey(const Key('gallery_item_rejection')),
            findsOneWidget,
          );
          expect(find.text('"Base patchy"'), findsOneWidget);
          await _tap(t, find.byKey(const Key('gallery_put_back')));
          expect(f.calls.last, 'outcome:t1:approved');
          expect(t.takeException(), isNull);
        },
      );
    }

    testWidgets('opened from the head\'s reviews and from the gallery', (
      t,
    ) async {
      await _pump(t, const HeadReviewsScreen(), access: _a('artist_head'));
      await _tap(t, find.byKey(const Key('head_training')));
      expect(find.byKey(const Key('training_screen')), findsOneWidget);
      await _pump(t, const ArtistGalleryScreen(), access: _a('artist_head'));
      await _tap(t, find.byKey(const Key('gallery_training')));
      expect(find.byKey(const Key('training_screen')), findsOneWidget);
    });
  });
}
