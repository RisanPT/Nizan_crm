// Course module videos from Dropbox (2026-12-04). Fake service and player —
// nothing is fetched from Dropbox.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/hr/lms/data/lms_models.dart';
import 'package:nizan_crm/features/hr/lms/presentation/widgets/training_lms.dart';
import 'package:nizan_crm/features/hr/lms/service/lms_service.dart';
import 'package:nizan_crm/features/marketing/presentation/media/clip_player.dart';
import 'package:nizan_crm/features/marketing/presentation/media/media_stream.dart';

class _FakeLms extends LmsService {
  _FakeLms(this.link) : super(Dio());
  final MediaStreamLink link;
  int? asked;
  @override
  Future<MediaStreamLink> moduleVideo(String courseId, int index) async {
    asked = index;
    return link;
  }
}

class _FakeClip extends ClipPlayer {
  _FakeClip(this.uri);
  final Uri uri;
  bool playing = false;
  @override
  Future<void> initialize() async {}
  @override
  bool get isReady => true;
  @override
  bool get isPlaying => playing;
  @override
  bool get isMuted => false;
  @override
  Duration get position => Duration.zero;
  @override
  Duration get duration => const Duration(minutes: 3);
  @override
  double get aspectRatio => 16 / 9;
  @override
  String? get errorText => null;
  @override
  Future<void> play() async {
    playing = true;
    notifyListeners();
  }
  @override
  Future<void> pause() async {
    playing = false;
    notifyListeners();
  }
  @override
  Future<void> setMuted(bool muted) async {}
  @override
  Future<void> seekTo(Duration to) async {}
  @override
  Widget buildView() => Container(color: Colors.grey, child: Text('VIDEO ${uri.host}'));
}

final _course = Course.fromJson({
  '_id': 'c1',
  'title': 'Face Makeup Fundamentals',
  'subject': 'Face Makeup',
  'modules': [
    {'title': 'Brand standards', 'duration': '18m'},
    {'title': 'Skin prep and base matching', 'duration': '45m', 'videoUrl': 'https://www.dropbox.com/scl/fi/x/base.mp4?rlkey=1&dl=0'},
  ],
});

Future<_FakeLms> _pump(WidgetTester tester, MediaStreamLink link, List<Uri> opened) async {
  tester.view.physicalSize = const Size(1300, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fake = _FakeLms(link);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      authSessionProvider.overrideWith((ref) => const AuthSession(token: 't', userId: 'u', name: 'S', email: 's@x.in', role: 'employee')),
      lmsServiceProvider.overrideWithValue(fake),
      coursesProvider.overrideWith((ref) async => [_course]),
      clipPlayerFactoryProvider.overrideWithValue((uri) {
        opened.add(uri);
        return _FakeClip(uri);
      }),
    ],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: SingleChildScrollView(child: TrainingCoursesTab(crm: AppTheme.lightTheme.extension()!, canEdit: false, canAssign: false)),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return fake;
}

void main() {
  testWidgets('a module with a video has a Play button that plays it from Dropbox', (tester) async {
    final opened = <Uri>[];
    final fake = await _pump(tester, const MediaStreamLink(directUrl: 'https://dl.dropboxusercontent.com/base.mp4', url: 'https://api.x/marketing/media/stream/T'), opened);
    expect(find.text('1 video'), findsOneWidget); // badge on the card
    await tester.tap(find.text('Face Makeup Fundamentals'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Play video'), findsOneWidget); // only the module with a video
    await tester.tap(find.byTooltip('Play video'));
    await tester.pumpAndSettle();
    expect(fake.asked, 1);
    expect(opened.first.host, 'dl.dropboxusercontent.com'); // straight from Dropbox first
    expect(find.text('VIDEO dl.dropboxusercontent.com'), findsOneWidget);
    expect(find.byTooltip('Pause'), findsOneWidget); // started playing
    expect(tester.takeException(), isNull);
  });

  testWidgets('when Dropbox refuses, the reason and Open in Dropbox are shown', (tester) async {
    final opened = <Uri>[];
    await _pump(tester, const MediaStreamLink(ok: false, message: 'Dropbox is limiting this link right now.'), opened);
    await tester.tap(find.text('Face Makeup Fundamentals'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Play video'));
    await tester.pumpAndSettle();
    expect(find.text('Dropbox is limiting this link right now.'), findsOneWidget);
    expect(find.text('Open in Dropbox'), findsOneWidget);
    expect(opened, isEmpty);
  });
}
