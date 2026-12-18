// The bride's own photos and videos (lib/features/client_media): the Manage Booking button, its window (her upload link — ask on
// WhatsApp / copy — and her files), and the Client photos list. flutter test test/client_media_test.dart
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/client_media/data/client_media.dart';
import 'package:nizan_crm/features/client_media/presentation/client_media_screen.dart';
import 'package:nizan_crm/features/client_media/presentation/client_media_widgets.dart';
import 'package:nizan_crm/features/client_media/services/client_media_service.dart';

const _url = 'https://www.dropbox.com/request/fr1';

Map<String, dynamic> _view({
  bool dropbox = true,
  String url = _url,
  List<Map<String, dynamic>> files = const [],
  int sentCount = 0,
  bool maySend = true,
  String consent = 'unknown',
  String problem = '',
}) => {
  'dropbox': dropbox,
  'url': url,
  'files': files,
  'counts': {
    'photos': files.where((f) => f['kind'] == 'picture').length,
    'videos': files.where((f) => f['kind'] == 'video').length,
    'other': files.where((f) => f['kind'] == 'other').length,
  },
  'checkedAt': '2026-12-15T05:00:00Z',
  'sentCount': sentCount,
  'lastSentAt': sentCount > 0 ? '2026-12-15T04:00:00Z' : null,
  'lastSentByName': sentCount > 0 ? 'Riya Sales' : '',
  'consent': consent,
  'maySend': maySend,
  'problem': problem,
};

const _files = [
  {'name': 'first-look.mp4', 'sizeLabel': '80 MB', 'kind': 'video', 'showable': true},
  {'name': 'IMG_002.jpg', 'sizeLabel': '2 MB', 'kind': 'picture', 'showable': true},
  {'name': 'DSC_10.heic', 'sizeLabel': '3 MB', 'kind': 'picture', 'showable': false},
];

class _Svc extends ClientMediaService {
  _Svc(this.data, {this.forbidden = false}) : super(Dio());
  Map<String, dynamic> data;
  final bool forbidden;
  final calls = <String>[];
  ClientMediaPage list = const ClientMediaPage();

  @override
  Future<ClientMedia> get(String bookingId, {bool fresh = false}) async {
    calls.add('get${fresh ? ' fresh' : ''}');
    if (forbidden) {
      throw DioException(
        requestOptions: RequestOptions(),
        response: Response(requestOptions: RequestOptions(), statusCode: 403),
      );
    }
    return ClientMedia.fromJson(data);
  }

  @override
  Future<ClientMedia> link(String bookingId, {bool sent = false}) async {
    calls.add('link${sent ? ' sent' : ''}');
    data = {...data, 'url': _url, if (sent) 'sentCount': (data['sentCount'] as int) + 1, if (sent) 'lastSentAt': '2026-12-15T06:00:00Z'};
    return ClientMedia.fromJson(data);
  }

  @override
  Future<String> fileUrl(String bookingId, String name) async {
    calls.add('file $name');
    return 'https://dl.dropboxusercontent.com/tmp/$name';
  }

  @override
  Future<ClientMediaPage> recent({int page = 1}) async {
    calls.add('recent $page');
    return list;
  }
}

Future<({_Svc svc, List<String> chats, List<Uri> opened})> _pump(
  WidgetTester tester,
  Map<String, dynamic> data, {
  bool forbidden = false,
  String phone = '9876543210',
  Size size = const Size(1440, 900),
  Widget? home,
  ClientMediaPage? list,
  bool whatsAppFails = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final svc = _Svc(data, forbidden: forbidden);
  if (list != null) svc.list = list;
  final chats = <String>[];
  final opened = <Uri>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        clientMediaServiceProvider.overrideWithValue(svc),
        clientMediaWhatsAppProvider.overrideWithValue((p, m) async {
          if (whatsAppFails) throw 'Could not launch WhatsApp';
          chats.add('$p|$m');
        }),
        clientMediaOpenerProvider.overrideWithValue((u) async {
          opened.add(u);
          return true;
        }),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body:
              home ??
              Center(
                child: ClientPhotosButton(bookingId: 'b1', customerName: 'Amina K', phone: phone),
              ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (svc: svc, chats: chats, opened: opened);
}

Future<void> _openDialog(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('client_photos_button')));
  await tester.pumpAndSettle();
  expect(find.byKey(const Key('client_media_dialog')), findsOneWidget);
}

void main() {
  group('data', () {
    test('counts as words; the WhatsApp message carries her name and the link', () {
      expect(const ClientMediaCounts(photos: 3, videos: 1).label, '3 photos · 1 video');
      expect(const ClientMediaCounts(photos: 1, other: 2).label, '1 photo · 2 other files');
      expect(const ClientMediaCounts().label, '');
      final m = clientMediaMessage('Amina K', _url);
      expect(m, contains('*Amina K*'));
      expect(m, contains(_url));
      expect(m, contains('Team N Makeovers'));
      expect(clientMediaMessage('  ', _url), startsWith('Hi,'));
    });

    test('a view from the server', () {
      final v = ClientMedia.fromJson(_view(files: _files, sentCount: 2, consent: 'yes'));
      expect(v.files.map((f) => f.name), ['first-look.mp4', 'IMG_002.jpg', 'DSC_10.heic']);
      expect([v.counts.photos, v.counts.videos, v.sentCount, v.consent, v.maySend], [2, 1, 2, 'yes', true]);
      expect(v.files.last.showable, isFalse);
      expect(clientPhotosLabel(v), 'Client photos (3)');
      expect(clientPhotosLabel(null), 'Client photos…');
    });
  });

  group('Manage Booking button', () {
    testWidgets('hidden for a login the server refuses', (tester) async {
      await _pump(tester, _view(), forbidden: true);
      expect(find.byKey(const Key('client_photos_button')), findsNothing);
    });

    testWidgets('shows how many files she sent', (tester) async {
      await _pump(tester, _view(files: _files));
      expect(find.text('Client photos (3)'), findsOneWidget);
    });
  });

  group('the window', () {
    testWidgets('Dropbox off: says so, nothing to send', (tester) async {
      await _pump(tester, _view(dropbox: false, url: ''));
      await _openDialog(tester);
      expect(find.byKey(const Key('client_media_no_dropbox')), findsOneWidget);
      expect(find.byKey(const Key('client_media_ask')), findsNothing);
      expect(find.byKey(const Key('client_media_check')), findsNothing);
    });

    testWidgets('no link yet → Ask on WhatsApp makes it, opens WhatsApp to her with it, then counts it sent', (tester) async {
      final r = await _pump(tester, _view(url: ''));
      await _openDialog(tester);
      expect(find.text('No link made yet.'), findsOneWidget);
      expect(find.text('Nothing yet. Send her the link first.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('client_media_ask')));
      await tester.pumpAndSettle();
      expect(r.chats, hasLength(1));
      expect(r.chats.single, startsWith('9876543210|'));
      expect(r.chats.single, contains(_url));
      expect(r.svc.calls.where((c) => c.startsWith('link')), ['link', 'link sent']);
      expect(find.textContaining('WhatsApp opened with her upload link'), findsOneWidget);
      expect(find.text('Ask again on WhatsApp'), findsOneWidget);
      expect(find.textContaining('Sent once'), findsOneWidget);
    });

    testWidgets('WhatsApp would not open → not counted as sent, says what to do', (tester) async {
      final r = await _pump(tester, _view(), whatsAppFails: true);
      await _openDialog(tester);
      await tester.tap(find.byKey(const Key('client_media_ask')));
      await tester.pumpAndSettle();
      expect(r.svc.calls.contains('link sent'), isFalse);
      expect(find.textContaining('WhatsApp could not be opened'), findsOneWidget);
    });

    testWidgets('no phone on the booking → never opens WhatsApp; Copy link puts the link on the clipboard', (tester) async {
      String? clip;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') clip = (call.arguments as Map)['text'] as String?;
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final r = await _pump(tester, _view(), phone: '');
      await _openDialog(tester);
      await tester.tap(find.byKey(const Key('client_media_ask')));
      await tester.pumpAndSettle();
      expect(r.chats, isEmpty);
      expect(find.textContaining('no phone number'), findsOneWidget);
      await tester.tap(find.byKey(const Key('client_media_copy')));
      await tester.pumpAndSettle();
      expect(clip, _url);
    });

    testWidgets('Marketing (may not send): sees the link and files, no Ask / Copy', (tester) async {
      await _pump(tester, _view(files: _files, maySend: false, consent: 'yes'));
      await _openDialog(tester);
      expect(find.byKey(const Key('client_media_ask')), findsNothing);
      expect(find.byKey(const Key('client_media_copy')), findsNothing);
      expect(find.byKey(const Key('consent_chip_yes')), findsOneWidget);
      expect(find.text('From her · 2 photos · 1 video'), findsOneWidget);
    });

    testWidgets('her files: a HEIC downloads; Check again reads Dropbox now; a problem is shown', (tester) async {
      final r = await _pump(tester, _view(files: _files, problem: 'Dropbox could not list the folder (x).'));
      await _openDialog(tester);
      expect(find.text('Dropbox could not list the folder (x).'), findsOneWidget);
      expect(find.byKey(const Key('client_file_first-look.mp4')), findsOneWidget);
      await tester.tap(find.byKey(const Key('client_file_DSC_10.heic')));
      await tester.pumpAndSettle();
      expect(r.opened.single.toString(), 'https://dl.dropboxusercontent.com/tmp/DSC_10.heic');
      await tester.tap(find.byKey(const Key('client_media_check')));
      await tester.pumpAndSettle();
      expect(r.svc.calls, contains('get fresh'));
    });

    testWidgets('a photo opens in the viewer', (tester) async {
      final r = await _pump(tester, _view(files: _files));
      await _openDialog(tester);
      await tester.tap(find.byKey(const Key('client_file_IMG_002.jpg')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(r.svc.calls, contains('file IMG_002.jpg'));
      expect(find.byKey(const Key('client_photo_view')), findsOneWidget);
    });

    for (final size in const [Size(390, 844), Size(1440, 900)]) {
      testWidgets('no overflow at ${size.width.toInt()} px', (tester) async {
        await _pump(tester, _view(files: _files, sentCount: 3), size: size);
        await _openDialog(tester);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Client photos list', () {
    testWidgets('empty', (tester) async {
      await _pump(tester, _view(), home: const ClientMediaScreen(), list: const ClientMediaPage());
      expect(find.byKey(const Key('client_media_list_empty')), findsOneWidget);
    });

    testWidgets('rows with what came and her "OK to post"; a row opens her files', (tester) async {
      final page = ClientMediaPage.fromJson({
        'page': 1,
        'total': 1,
        'hasMore': false,
        'items': [
          {
            'bookingId': 'b1',
            'bookingNumber': 'BK-1',
            'client': 'Amina K',
            'service': 'Bridal',
            'day': '2026-12-05',
            'counts': {'photos': 2, 'videos': 1, 'other': 0},
            'lastFileAt': '2026-12-10T10:00:00Z',
            'consent': 'no',
          },
        ],
      });
      final r = await _pump(
        tester,
        _view(files: _files, maySend: false),
        home: const ClientMediaScreen(),
        list: page,
      );
      expect(find.text('Amina K'), findsOneWidget);
      expect(find.text('#BK-1 · Bridal · 5 Dec 2026'), findsOneWidget);
      expect(find.text('2 photos · 1 video'), findsOneWidget);
      expect(find.byKey(const Key('consent_chip_no')), findsOneWidget);
      await tester.tap(find.byKey(const Key('client_media_row_b1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('client_media_dialog')), findsOneWidget);
      expect(r.svc.calls, contains('get'));
    });

    testWidgets('no overflow on a phone', (tester) async {
      final page = ClientMediaPage.fromJson({
        'page': 1,
        'total': 30,
        'hasMore': true,
        'items': [
          for (var i = 0; i < 3; i++)
            {
              'bookingId': 'b$i',
              'bookingNumber': 'BK-$i',
              'client': 'A very long bride name number $i',
              'service': 'Bridal makeup and hair',
              'day': '2026-12-05',
              'counts': {'photos': 12, 'videos': 4, 'other': 1},
              'consent': 'unknown',
            },
        ],
      });
      await _pump(tester, _view(), home: const ClientMediaScreen(), list: page, size: const Size(390, 844));
      expect(tester.takeException(), isNull);
      expect(find.text('Page 1 · 30 brides'), findsOneWidget);
    });
  });
}
