// Community groups (lib/features/community): the screens against a fake API.
// flutter test test/community_test.dart
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/community/controllers/community_api_service.dart';
import 'package:nizan_crm/features/community/data/community_models.dart';
import 'package:nizan_crm/features/community/presentation/community_page.dart';
import 'package:nizan_crm/features/mail/data/mail_models.dart' show MailAttachment;

DateTime ago(Duration d) => DateTime.now().subtract(d);

CommunityMessage msg(String id, String text,
        {bool mine = false, String who = 'Binu Raj', Duration age = const Duration(minutes: 5), bool deleted = false, bool edited = false, CommunityQuote? replyTo, bool pinned = false, bool system = false}) =>
    CommunityMessage(
        id: id, text: text, isMine: mine, senderId: mine ? 'me' : who, senderName: mine ? 'Asha Menon' : who,
        at: ago(age), deleted: deleted, edited: edited, replyTo: replyTo, pinned: pinned, isSystem: system);

class FakeCommunityApi extends CommunityApiService {
  FakeCommunityApi({this.admin = false, this.canPost = true, this.team = 'Sales'}) : super(Dio());
  final bool admin;
  final bool canPost;
  final String team;
  final calls = <String>[];
  bool failSend = false;
  bool gone = false;
  final clientIds = <String>[];
  List<CommunityMessage> changes = [];
  late List<CommunityMessage> messages = [
    msg('m0', 'Binu Raj made this group', system: true, age: const Duration(hours: 1)),
    msg('m1', 'New price list from Monday', pinned: true, age: const Duration(minutes: 50)),
    msg('m2', 'Noted, thanks', mine: true, age: const Duration(minutes: 40), replyTo: const CommunityQuote(id: 'm1', senderName: 'Binu Raj', text: 'New price list from Monday')),
    msg('m3', 'Meeting at 5 today', mine: true, age: const Duration(minutes: 2)),
  ];

  @override
  Future<CommunityMe> getMe() async =>
      CommunityMe(team: team, canCreate: admin, teams: admin ? const [CommunityTeam(id: 'd1', name: 'Sales'), CommunityTeam(id: 'd2', name: 'HR', hasGroup: true)] : const []);
  @override
  Future<List<CommunityPerson>> getPeople() async => const [
        CommunityPerson(userId: 'me', name: 'Asha Menon', team: 'Sales', teamIds: ['d1']),
        CommunityPerson(userId: 'b', name: 'Binu Raj', team: 'Sales', teamIds: ['d1']),
        CommunityPerson(userId: 'c', name: 'Chitra K', team: 'HR', teamIds: ['d2']),
      ];
  @override
  Future<int> getUnreadCount() async => 0;
  @override
  Future<List<CommunityGroupItem>> getGroups() async => [
        CommunityGroupItem(id: 'g1', name: 'Sales Team', isTeam: true, unread: 3, lastSender: 'Binu Raj', lastText: 'New price list from Monday', lastAt: ago(const Duration(minutes: 5))),
        CommunityGroupItem(id: 'g2', name: 'Wedding expo crew', muted: true, lastSender: 'You', lastText: 'See you there', lastAt: ago(const Duration(days: 2))),
      ];
  @override
  Future<CommunityGroup> getGroup(String id) async => CommunityGroup(
        id: id, name: 'Sales Team', team: 'Sales', isAdmin: admin, canPost: canPost, onlyAdminsPost: !canPost,
        members: const [
          CommunityMember(userId: 'b', name: 'Binu Raj', team: 'Sales', admin: true, auto: true),
          CommunityMember(userId: 'me', name: 'Asha Menon', team: 'Sales', auto: true),
        ],
      );
  @override
  Future<String> createGroup({required String name, String description = '', String? departmentId, List<String> memberIds = const [], bool onlyAdminsPost = false}) async {
    calls.add('create:$name:$departmentId:${memberIds.join(',')}');
    return 'g1';
  }

  @override
  Future<CommunityMessagePage> getMessages(String id, {String? before, String? since, String? q, bool pinned = false}) async {
    if (gone) throw AppException(DioException(requestOptions: RequestOptions(), type: DioExceptionType.badResponse, response: Response(requestOptions: RequestOptions(), statusCode: 404)));
    if (pinned) return CommunityMessagePage(messages: messages.where((m) => m.pinned).toList());
    if (since != null) return CommunityMessagePage(messages: changes, now: 'later');
    if (q != null) return CommunityMessagePage(messages: messages.where((m) => m.text.toLowerCase().contains(q)).toList());
    return CommunityMessagePage(messages: messages, now: 'now');
  }

  @override
  Future<CommunityMessage> send(String id, {required String text, required String clientId, List<MailAttachment> attachments = const [], String? replyTo}) async {
    clientIds.add(clientId);
    if (failSend) throw const AppException(null, action: 'send your message');
    calls.add('send:$text:$replyTo');
    return msg('m9', text, mine: true, age: Duration.zero);
  }

  @override
  Future<CommunityMessage> edit(String id, String messageId, String text) async {
    calls.add('edit:$messageId:$text');
    return msg(messageId, text, mine: true, age: const Duration(minutes: 2), edited: true);
  }

  @override
  Future<CommunityMessage> deleteForEveryone(String id, String messageId) async {
    calls.add('delete-all:$messageId');
    return msg(messageId, '', mine: true, age: const Duration(minutes: 2), deleted: true);
  }

  @override
  Future<void> deleteForMe(String id, String messageId) async => calls.add('delete-me:$messageId');
  @override
  Future<void> markRead(String id, String messageId) async => calls.add('read:$messageId');
  @override
  Future<CommunitySeen> getSeen(String id, String messageId) async => (seen: ['Binu Raj'], notYet: ['Chitra K']);
}

Future<void> pump(WidgetTester tester, FakeCommunityApi api, {Size size = const Size(1400, 900), String at = '/community/g1'}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(initialLocation: at, routes: [
    GoRoute(path: '/community', builder: (_, _) => const CommunityPage()),
    GoRoute(path: '/community/:id', builder: (_, s) => CommunityPage(groupId: s.pathParameters['id'])),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      communityApiServiceProvider.overrideWithValue(api),
      authSessionProvider.overrideWithValue(const AuthSession(token: 't', userId: 'me', name: 'Asha Menon', email: 'a@x', role: 'sales')),
    ],
    child: MaterialApp.router(theme: AppTheme.lightTheme, routerConfig: router),
  ));
  await tester.pumpAndSettle();
}

Finder bubble(String id) => find.byKey(ValueKey(id));
Future<void> menu(WidgetTester tester, String id) async {
  await tester.tap(find.descendant(of: bubble(id), matching: find.byIcon(Icons.expand_more_rounded)));
  await tester.pumpAndSettle();
}

Future<void> close(WidgetTester tester) => tester.pumpWidget(const SizedBox());

void main() {
  testWidgets('computer: my team, my groups and the open chat side by side; opening marks it read', (tester) async {
    final api = FakeCommunityApi();
    await pump(tester, api);
    expect(find.text('Your team: Sales'), findsOneWidget);
    expect(find.text('Wedding expo crew'), findsOneWidget);
    expect(find.text('Meeting at 5 today'), findsOneWidget);
    expect(find.text('2 members'), findsOneWidget);
    expect(find.byKey(const Key('community_pinned')), findsOneWidget);
    expect(find.byKey(const Key('community_new')), findsNothing, reason: 'not a team head');
    expect(api.calls, contains('read:m3'));
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('phone: the list first, then the chat with a way back', (tester) async {
    await pump(tester, FakeCommunityApi(), size: const Size(380, 780), at: '/community');
    expect(find.byKey(const Key('community_input')), findsNothing);
    await tester.tap(find.text('Sales Team'));
    await tester.pumpAndSettle();
    expect(find.text('Meeting at 5 today'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Wedding expo crew'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('no department: told to ask HR', (tester) async {
    await pump(tester, FakeCommunityApi(team: ''), at: '/community');
    expect(find.textContaining('Your team is not set'), findsOneWidget);
    await close(tester);
  });

  testWidgets('send with Enter; a failed send keeps the text and retries under the same id', (tester) async {
    final api = FakeCommunityApi()..failSend = true;
    await pump(tester, api);
    await tester.enterText(find.byKey(const Key('community_input')), 'Hello team');
    await tester.tap(find.byKey(const Key('community_send')));
    await tester.pump();
    expect(find.text('Hello team'), findsOneWidget);
    api.failSend = false;
    await tester.tap(find.byKey(const Key('community_send')));
    await tester.pumpAndSettle();
    expect(api.calls, contains('send:Hello team:null'));
    expect(api.clientIds.toSet().length, 1);
    expect(find.descendant(of: bubble('m9'), matching: find.text('Hello team')), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const Key('community_input'))).controller!.text, isEmpty);

    await tester.enterText(find.byKey(const Key('community_input')), 'Second');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(api.calls, contains('send:Second:null'));
    expect(api.clientIds.toSet().length, 2);
    await close(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('edit is offered for 15 minutes on my own messages only, and shows "Edited"', (tester) async {
    final api = FakeCommunityApi();
    await pump(tester, api);
    await menu(tester, 'm1');
    expect(find.text('Edit'), findsNothing, reason: "someone else's");
    expect(find.text('Pin'), findsNothing);
    expect(find.text('Unpin'), findsNothing, reason: 'not a group admin');
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await menu(tester, 'm2');
    expect(find.text('Edit'), findsNothing, reason: '40 minutes old');
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await menu(tester, 'm3');
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Editing your message'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('community_input')), 'Meeting at 6 today');
    await tester.tap(find.byKey(const Key('community_send')));
    await tester.pumpAndSettle();
    expect(api.calls, contains('edit:m3:Meeting at 6 today'));
    expect(find.text('Meeting at 6 today'), findsOneWidget);
    expect(find.textContaining('Edited · '), findsOneWidget);
    await close(tester);
  });

  testWidgets("delete: for everyone on mine, only for me on someone else's", (tester) async {
    final api = FakeCommunityApi();
    await pump(tester, api);
    await menu(tester, 'm3');
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete for everyone'));
    await tester.pumpAndSettle();
    expect(api.calls, contains('delete-all:m3'));
    expect(find.text('This message was deleted'), findsOneWidget);
    await menu(tester, 'm1');
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete for everyone'), findsNothing);
    await tester.tap(find.text('Delete for me'));
    await tester.pumpAndSettle();
    expect(api.calls, contains('delete-me:m1'));
    expect(bubble('m1'), findsNothing);
    await close(tester);
  });

  testWidgets('changes from others arrive: a new message, and a deleted one also in its quote', (tester) async {
    final api = FakeCommunityApi();
    await pump(tester, api);
    api.changes = [msg('m1', '', deleted: true, age: const Duration(minutes: 50)), msg('m4', 'On my way', age: Duration.zero)];
    api.messages = [...api.messages.where((m) => m.id != 'm1')];
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('On my way'), findsOneWidget);
    expect(find.text('New price list from Monday'), findsNothing);
    expect(find.text('This message was deleted'), findsNWidgets(2));
    expect(api.calls, contains('read:m4'));
    await close(tester);
  });

  testWidgets('taken out of the group: the chat closes', (tester) async {
    final api = FakeCommunityApi();
    await pump(tester, api);
    api.gone = true;
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Meeting at 5 today'), findsNothing);
    expect(find.text('Choose a group'), findsOneWidget);
    await close(tester);
  });

  testWidgets('admins-only group: no box to write in; seen by; search', (tester) async {
    await pump(tester, FakeCommunityApi(canPost: false));
    expect(find.byKey(const Key('community_input')), findsNothing);
    expect(find.text('Only group admins can write here.'), findsOneWidget);
    await menu(tester, 'm3');
    expect(find.text('Reply'), findsNothing);
    await tester.tap(find.text('Seen by'));
    await tester.pumpAndSettle();
    expect(find.text('SEEN · 1'), findsOneWidget);
    expect(find.text('NOT YET · 1'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('community_search')), 'meeting');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(bubble('m3'), findsOneWidget);
    expect(bubble('m2'), findsNothing);
    await close(tester);
  });

  testWidgets('a team head makes the group for their team; teams with a group are not offered', (tester) async {
    final api = FakeCommunityApi(admin: true);
    await pump(tester, api, at: '/community');
    await tester.tap(find.byKey(const Key('community_new')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ChoiceChip, 'Sales'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'HR'), findsNothing);
    expect(find.text('Sales Team'), findsWidgets, reason: 'the name is filled in');
    await tester.ensureVisible(find.text('Chitra K'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(CheckboxListTile, 'Binu Raj'), findsNothing, reason: 'in through the team already');
    await tester.tap(find.text('Chitra K'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Make group'));
    await tester.pumpAndSettle();
    expect(api.calls, contains('create:Sales Team:d1:c'));
    expect(find.text('Meeting at 5 today'), findsOneWidget, reason: 'the new group opens');
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('group info lists the members and lets the admin run it', (tester) async {
    await pump(tester, FakeCommunityApi(admin: true), size: const Size(380, 780));
    await tester.tap(find.byTooltip('Group info'));
    await tester.pumpAndSettle();
    expect(find.text('Asha Menon (you)'), findsOneWidget);
    expect(find.text('Add people'), findsOneWidget);
    expect(find.text('Delete group'), findsOneWidget);
    expect(find.text('Leave group'), findsNothing, reason: 'in it through the team');
    expect(tester.takeException(), isNull);
    await close(tester);
  });
}
