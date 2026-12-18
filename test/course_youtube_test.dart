// Training course YouTube videos (2026-12-17): link parsing, thumbnails, the
// editor preview and the player pop-up. No network, no embedded browser.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/hr/lms/data/lms_models.dart';
import 'package:nizan_crm/features/hr/lms/data/youtube_link.dart';
import 'package:nizan_crm/features/hr/lms/presentation/widgets/training_lms.dart';
import 'package:nizan_crm/features/hr/lms/presentation/widgets/youtube_video_dialog.dart';
import 'package:nizan_crm/features/hr/lms/service/lms_service.dart';
import 'package:nizan_crm/features/marketing/presentation/media/media_stream.dart';

const _id = 'dQw4w9WgXcQ';

class _FakeLms extends LmsService {
  _FakeLms() : super(Dio());
  bool asked = false;
  @override
  Future<MediaStreamLink> moduleVideo(String courseId, int index) async {
    asked = true;
    throw StateError('YouTube must not go through the server stream');
  }
}

final _course = Course.fromJson({
  '_id': 'c1',
  'title': 'Saree Draping',
  'subject': 'Draping',
  'modules': [
    {'title': 'Intro', 'duration': '5m'},
    {'title': 'Pleats', 'duration': '12m', 'videoUrl': 'https://www.youtube.com/watch?v=$_id'},
  ],
});

Future<_FakeLms> _pump(WidgetTester tester, {bool canEdit = false}) async {
  tester.view.physicalSize = const Size(1300, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  debugYoutubePlaysInApp = false; // no embedded browser in tests
  addTearDown(() => debugYoutubePlaysInApp = null);
  final fake = _FakeLms();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      authSessionProvider.overrideWith((ref) => const AuthSession(token: 't', userId: 'u', name: 'S', email: 's@x.in', role: 'hr')),
      lmsServiceProvider.overrideWithValue(fake),
      coursesProvider.overrideWith((ref) async => [_course]),
    ],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: SingleChildScrollView(child: TrainingCoursesTab(crm: AppTheme.lightTheme.extension()!, canEdit: canEdit, canAssign: false)),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return fake;
}

void main() {
  test('every pasted form of a YouTube video link gives its id', () {
    for (final l in [
      'https://youtu.be/$_id?si=abc',
      'https://www.youtube.com/watch?v=$_id&t=30s',
      'https://m.youtube.com/watch?v=$_id',
      'https://youtube.com/shorts/$_id?feature=share',
      'https://www.youtube.com/embed/$_id',
      ' https://www.youtube.com/live/$_id ',
    ]) {
      expect(youtubeVideoId(l), _id, reason: l);
    }
    expect(youtubeVideoId('https://www.youtube.com/playlist?list=PL1'), '');
    expect(isYoutubeLink('https://www.youtube.com/playlist?list=PL1'), isTrue);
    expect(youtubeVideoId('https://www.dropbox.com/scl/fi/x/a.mp4'), '');
    expect(youtubeVideoId('https://evil.com/watch?v=$_id'), '');
    expect(youtubeThumbnailUrl(_id), 'https://i.ytimg.com/vi/$_id/hqdefault.jpg');
    expect(const CourseModule(title: 'x', videoUrl: 'https://youtu.be/$_id').youtubeId, _id);
  });

  testWidgets('a YouTube module shows its thumbnail and plays in the YouTube pop-up, not the server', (tester) async {
    final fake = await _pump(tester);
    expect(find.text('1 video'), findsOneWidget);
    await tester.tap(find.text('Saree Draping'));
    await tester.pumpAndSettle();
    final thumbs = find.byWidgetPredicate((w) => w is Image && w.image is NetworkImage && (w.image as NetworkImage).url.contains('i.ytimg.com/vi/$_id'));
    expect(thumbs, findsWidgets); // card cover + module thumbnail
    await tester.tap(find.byType(YoutubeThumb));
    await tester.pumpAndSettle();
    expect(find.byType(YoutubeVideoDialog), findsOneWidget);
    expect(find.text('Open in YouTube'), findsOneWidget);
    expect(fake.asked, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('editor: pasting a YouTube link shows its thumbnail; a playlist link warns', (tester) async {
    await _pump(tester, canEdit: true);
    await tester.tap(find.text('Saree Draping'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit course'));
    await tester.pumpAndSettle();
    expect(find.textContaining('YouTube video ✓'), findsOneWidget); // saved link already previewed
    final field = find.byWidgetPredicate((w) => w is TextField && w.controller?.text == 'https://www.youtube.com/watch?v=$_id');
    await tester.enterText(field, 'https://www.youtube.com/playlist?list=PL1');
    await tester.pumpAndSettle();
    expect(find.textContaining('YouTube video ✓'), findsNothing);
    expect(find.textContaining('not one video'), findsOneWidget);
    await tester.enterText(find.byWidgetPredicate((w) => w is TextField && w.controller?.text == 'https://www.youtube.com/playlist?list=PL1'),
        'https://youtu.be/$_id');
    await tester.pumpAndSettle();
    expect(find.textContaining('YouTube video ✓'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('if the YouTube player is not registered, the pop-up falls back to the thumbnail (no error screen)', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: YoutubeVideoDialog(videoId: _id, title: 'Pleats', playInApp: true))));
    await tester.pumpAndSettle();
    expect(find.textContaining('tap to watch on YouTube'), findsOneWidget);
    expect(find.text('Open in YouTube'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
