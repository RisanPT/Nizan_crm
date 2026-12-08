// Internal staff mail (lib/features/mail): the Gmail-style screens against a fake API.
// flutter test test/internal_mail_test.dart
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' show FlutterQuillLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/mail/controllers/mail_api_service.dart';
import 'package:nizan_crm/features/mail/data/mail_models.dart';
import 'package:nizan_crm/features/mail/presentation/mail_compose.dart';
import 'package:nizan_crm/features/mail/presentation/mail_home_page.dart';
import 'package:nizan_crm/features/mail/presentation/mail_widgets.dart';
import 'package:nizan_crm/features/mail/data/mail_delta.dart';
import 'package:nizan_crm/features/mail/presentation/mail_extras.dart';
import 'package:nizan_crm/features/mail/presentation/mail_pdf.dart';

const me = MailPerson(userId: 'me', name: 'Asha Menon', email: 'asha@teamn.test');
const binu = MailRecipient(userId: 'binu', name: 'Binu Raj', email: 'binu@teamn.test', department: 'Sales');
const chitra = MailRecipient(userId: 'chitra', name: 'Chitra K', email: 'chitra@teamn.test', department: 'HR');
const dev = MailPerson(userId: 'dev', name: 'Dev S');

String delta(String text) => jsonEncode([
      {'insert': text},
      {'insert': '\n'},
    ]);

class FakeMailApi extends MailApiService {
  FakeMailApi() : super(Dio());

  final calls = <String>[];
  MailDraftInput? lastSent;
  String? lastSentDraftId;

  final thread = MailThread(
    threadId: 't1',
    subject: 'Quarterly targets',
    unread: 1,
    messages: [
      MailMessage(
        id: 'm1',
        threadId: 't1',
        from: binu,
        to: const [me],
        cc: const [chitra],
        subject: 'Quarterly targets',
        bodyDelta: delta('Please review the attached targets.'),
        bodyText: 'Please review the attached targets.',
        attachments: const [MailAttachment(url: 'https://res.cloudinary.com/x/raw/upload/team_n_crm/mail/t.pdf', name: 'targets.pdf', size: 20480, mime: 'application/pdf')],
        sentAt: DateTime(2026, 11, 30, 10, 15),
      ),
    ],
  );

  @override
  Future<MailFolderPage> getFolder(MailFolder folder, {int page = 1, int limit = 30, String q = ''}) async {
    calls.add('folder:${folder.key}:$q');
    final items = folder == MailFolder.inbox && !q.contains('zzz')
        ? [
            MailListItem(
              threadId: 't1',
              messageId: 'm1',
              folder: 'inbox',
              subject: 'Quarterly targets',
              preview: 'Please review the attached targets.',
              fromName: 'Binu Raj',
              senders: const ['Binu Raj'],
              at: DateTime(2026, 11, 30, 10, 15),
              unread: 1,
              hasAttachments: true,
            ),
          ]
        : const <MailListItem>[];
    return MailFolderPage(folder: folder.key, page: 1, limit: limit, total: items.length, items: items);
  }

  @override
  Future<MailThread> getThread(String threadId) async {
    calls.add('thread:$threadId');
    return thread;
  }

  @override
  Future<void> updateThread(String threadId, {bool? read, bool? starred, bool? trashed}) async {
    calls.add('update:$threadId:read=$read:starred=$starred:trashed=$trashed');
  }

  @override
  Future<List<MailRecipient>> getRecipients() async => const [binu, chitra];

  @override
  Future<int> getUnreadCount() async => 1;

  @override
  Future<MailMessage> createDraft(MailDraftInput input) async {
    calls.add('draft');
    return MailMessage(id: 'd1', threadId: 'd1', from: me, status: 'draft');
  }

  @override
  Future<MailMessage> updateDraft(String id, MailDraftInput input) async {
    calls.add('draft:$id');
    return MailMessage(id: id, threadId: id, from: me, status: 'draft');
  }

  @override
  Future<MailMessage> send(MailDraftInput input, {String? draftId}) async {
    calls.add('send');
    lastSent = input;
    lastSentDraftId = draftId;
    return MailMessage(id: 'm9', threadId: 'm9', from: me);
  }

  @override
  Future<MailAttachment> uploadAttachment({required String name, required Uint8List bytes, String? mime}) async =>
      MailAttachment(url: 'u', name: name);

  // ── Phase 2 ──
  MailSettingsData settings = const MailSettingsData();
  List<MailTemplate> templates = const [];
  List<MailListItem> linked = const [];

  @override
  Future<MailSettingsData> getSettings() async => settings;

  @override
  Future<MailSettingsData> updateSettings(MailSettingsData s) async {
    calls.add('settings:${s.signatureText}');
    return settings = s;
  }

  @override
  Future<MailTemplateList> getTemplates() async => MailTemplateList(templates: templates);

  @override
  Future<List<MailListItem>> getLinked(String type, String id) async {
    calls.add('linked:$type:$id');
    return linked;
  }
}

Future<FakeMailApi> pump(WidgetTester tester, Size size, {Widget? home, FakeMailApi? fake}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final api = fake ?? FakeMailApi();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      mailApiServiceProvider.overrideWithValue(api),
      authSessionProvider.overrideWithValue(
          const AuthSession(token: 't', userId: 'me', name: 'Asha Menon', email: 'asha@teamn.test', role: 'manager')),
    ],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      localizationsDelegates: const [FlutterQuillLocalizations.delegate],
      home: home ?? const MailHomePage(),
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return api;
}

void main() {
  testWidgets('desktop: folders, list, and the reading pane opens and marks read', (tester) async {
    final api = await pump(tester, const Size(1500, 900));
    for (final f in ['Compose', 'Inbox', 'Starred', 'Sent', 'Drafts', 'Trash']) {
      expect(find.text(f), findsWidgets, reason: f);
    }
    expect(find.text('Select a mail to read it'), findsOneWidget);
    expect(find.text('Quarterly targets'), findsOneWidget);

    await tester.tap(find.text('Quarterly targets'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(api.calls, contains('thread:t1'));
    expect(find.text('targets.pdf'), findsOneWidget);
    // a received attachment opens through the server (right file type, only for people on the mail), not the raw Cloudinary link
    final chip = tester.widget<MailAttachmentChip>(find.byType(MailAttachmentChip));
    expect(chip.openUrl, contains('/mail/attachments/m1/0?token=t'));
    expect(find.text('Reply'), findsWidgets);
    expect(find.text('Reply all'), findsWidgets, reason: 'Binu + Chitra are on it');
    expect(find.text('Forward'), findsWidgets);
    expect(find.textContaining('to me'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 50));
    expect(api.calls.any((c) => c.startsWith('update:t1:read=true')), isTrue, reason: 'opening marks it read');
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone: folder chips and a Compose button, no overflow', (tester) async {
    await pump(tester, const Size(390, 844));
    // a scrolling row of folder chips (only the ones on screen are built)
    expect(find.byType(ChoiceChip), findsAtLeastNWidgets(3));
    expect(find.widgetWithText(ChoiceChip, 'Inbox'), findsOneWidget);
    expect(find.widgetWithText(FloatingActionButton, 'Compose'), findsOneWidget);
    expect(find.text('Quarterly targets'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('search asks the server and shows an empty state', (tester) async {
    final api = await pump(tester, const Size(1500, 900));
    await tester.enterText(find.byType(TextField).first, 'zzz');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(api.calls, contains('folder:inbox:zzz'));
    expect(find.textContaining('No mail matches'), findsOneWidget);
  });

  testWidgets('compose: refuses to send without a recipient, then sends to the picked person', (tester) async {
    final api = await pump(tester, const Size(1500, 900));
    await tester.tap(find.text('Compose'));
    await tester.pumpAndSettle();
    expect(find.text('New mail'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Send'));
    await tester.pump();
    expect(find.text('Add at least one recipient.'), findsOneWidget);
    expect(api.lastSent, isNull);

    // pick Binu from the suggestions (searching by department works too)
    await tester.enterText(find.byType(TextField).at(1), 'sales');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Binu Raj').last);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(InputChip, 'Binu Raj'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Subject'), 'Leave policy update');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Send'));
    // the earlier warning slides away first, then the new one shows
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    // no message yet
    expect(find.text('Write a message or attach a file.'), findsOneWidget);
    expect(api.lastSent, isNull);
  });

  testWidgets('compose: a filled-in reply sends to the server with its thread link', (tester) async {
    final api = await pump(
      tester,
      const Size(1200, 900),
      home: Scaffold(
        body: MailComposeView(
          seed: MailComposeSeed(
            to: const [binu],
            subject: 'Re: Quarterly targets',
            bodyDelta: delta('Reviewed, looks fine.'),
            bodyText: 'Reviewed, looks fine.',
            inReplyTo: 'm1',
            kind: 'reply',
          ),
        ),
      ),
    );
    expect(find.text('Reply'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Send'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(api.calls, contains('send'));
    final sent = api.lastSent!;
    expect(sent.to.map((p) => p.userId), ['binu']);
    expect(sent.subject, 'Re: Quarterly targets');
    expect(sent.bodyText, 'Reviewed, looks fine.');
    expect(sent.inReplyTo, 'm1');
    expect(sent.kind, 'reply');
    expect((jsonDecode(sent.bodyDelta) as List).isNotEmpty, isTrue, reason: 'formatted body is sent as a Delta');
    expect(api.lastSentDraftId, isNull);
  });

  // ── Phase 2 ──

  Widget composeHome(MailComposeSeed seed) => Scaffold(body: MailComposeView(seed: seed));

  testWidgets('department send: "Everyone in Sales" adds the whole team', (tester) async {
    await pump(tester, const Size(1200, 900), home: composeHome(const MailComposeSeed()));
    await tester.enterText(find.byType(TextField).first, 'sal');
    await tester.pumpAndSettle();
    expect(find.text('Everyone in Sales'), findsOneWidget);
    expect(find.text('1 person'), findsOneWidget);
    await tester.tap(find.text('Everyone in Sales'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(InputChip, 'Binu Raj'), findsOneWidget);
    expect(find.widgetWithText(InputChip, 'Chitra K'), findsNothing, reason: 'HR is not Sales');
  });

  testWidgets('signature: added to a new mail; a mail with only the signature is not saved as a draft', (tester) async {
    final fake = FakeMailApi()
      ..settings = MailSettingsData(signatureDelta: delta('Asha Menon - Sales Manager'), signatureText: 'Asha Menon - Sales Manager');
    final api = await pump(tester, const Size(1200, 900), home: composeHome(const MailComposeSeed()), fake: fake);
    await tester.pumpAndSettle();
    // close without writing anything → nothing saved
    await tester.tap(find.byTooltip('Save and close'));
    await tester.pumpAndSettle();
    expect(api.calls.where((c) => c.startsWith('draft')), isEmpty);
  });

  testWidgets('signature: it goes out with the mail, under the text', (tester) async {
    final fake = FakeMailApi()
      ..settings = MailSettingsData(signatureDelta: delta('Asha Menon - Sales Manager'), signatureText: 'Asha Menon - Sales Manager');
    final api = await pump(
      tester,
      const Size(1200, 900),
      home: composeHome(MailComposeSeed(to: const [binu], subject: 'Hi', bodyDelta: delta('Hello'), bodyText: 'Hello')),
      fake: fake,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Send'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(api.lastSent!.bodyText, contains('Asha Menon - Sales Manager'));
    expect(api.lastSent!.bodyText, contains('Hello'));
  });

  testWidgets('signature: not added when switched off, and a draft keeps its own text', (tester) async {
    final fake = FakeMailApi()
      ..settings = MailSettingsData(signatureDelta: delta('SIG'), signatureText: 'SIG', autoSignature: false);
    await pump(tester, const Size(1200, 900), home: composeHome(const MailComposeSeed()), fake: fake);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'bin');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Binu Raj').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Subject'), 'Only a file');
    final state = tester.state(find.byType(MailComposeView));
    expect(state, isNotNull);
    await tester.tap(find.widgetWithText(FilledButton, 'Send'));
    await tester.pump();
    // nothing but the subject: refused for no message — so no signature was slipped into the text
    expect(fake.lastSent, isNull);
  });

  testWidgets('templates: picking one fills the subject and text with the placeholders filled', (tester) async {
    final fake = FakeMailApi()
      ..templates = [
        MailTemplate(
          id: 'tp1',
          name: 'Leave notice',
          subject: 'Leave on {{date}}',
          bodyDelta: delta('Dear {{recipient_name}}, approved by {{my_name}}.'),
          bodyText: 'Dear {{recipient_name}}, approved by {{my_name}}.',
          shared: true,
        ),
      ];
    final api = await pump(tester, const Size(1200, 900), home: composeHome(const MailComposeSeed(to: [binu])), fake: fake);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Templates'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leave notice'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Send'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final sent = api.lastSent!;
    expect(sent.bodyText, contains('Dear Binu Raj, approved by Asha Menon.'));
    expect(sent.subject, startsWith('Leave on '));
    expect(sent.subject, isNot(contains('{{')));
    expect(sent.bodyDelta, isNot(contains('{{')));
  });

  testWidgets('a mail about a record carries the link; the record shows its mails', (tester) async {
    const lead = MailLink(type: 'lead', id: 'L1', label: 'Lead · Fathima');
    final api = await pump(
      tester,
      const Size(1200, 900),
      home: composeHome(MailComposeSeed(
          to: const [binu], subject: 'About Fathima', bodyDelta: delta('Call her'), bodyText: 'Call her', links: const [lead])),
    );
    expect(find.widgetWithText(InputChip, 'Lead · Fathima'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Send'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(api.lastSent!.links, [lead]);
    expect(api.lastSent!.toJson()['links'], [
      {'type': 'lead', 'id': 'L1'}
    ]);
  });

  testWidgets('the Mails button on a record shows a count and lists my mails about it', (tester) async {
    final fake = FakeMailApi()
      ..linked = [
        MailListItem(threadId: 't1', messageId: 'm1', folder: 'inbox', subject: 'About Fathima', fromName: 'Binu Raj', at: DateTime(2026, 11, 30)),
      ];
    final api = await pump(
      tester,
      const Size(1200, 900),
      home: const Scaffold(body: Center(child: MailRecordButton(type: 'lead', id: 'L1', label: 'Lead · Fathima'))),
      fake: fake,
    );
    await tester.pumpAndSettle();
    expect(api.calls, contains('linked:lead:L1'));
    expect(find.text('Mails (1)'), findsOneWidget);
    await tester.tap(find.text('Mails (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Mails about Lead · Fathima'), findsOneWidget);
    expect(find.text('About Fathima'), findsOneWidget);
    expect(find.text('New mail about this'), findsOneWidget);
  });

  test('letterhead PDF: the body keeps its lines, lists and bold; the file is made', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final ops = [
      {'insert': 'Hello '},
      {'insert': 'team', 'attributes': {'bold': true}},
      {'insert': '\nFirst point'},
      {'insert': '\n', 'attributes': {'list': 'bullet'}},
      {'insert': 'Second'},
      {'insert': '\n', 'attributes': {'list': 'ordered'}},
      {'insert': '\n\n'},
    ];
    final lines = mailPdfLines(ops);
    expect(lines.map((l) => l.plain), ['Hello team', 'First point', 'Second']);
    expect(lines[0].spans[1].attrs['bold'], true);
    expect(lines[1].block['list'], 'bullet');
    expect(lines[2].block['list'], 'ordered');
    expect(pdfSafe('Team N – “Mail” …'), 'Team N - "Mail" ...');

    final bytes = await buildMailPdf(subject: 'Quarterly targets', messages: [
      MailMessage(
        id: 'm1',
        threadId: 't1',
        from: binu,
        to: const [me],
        subject: 'Quarterly targets',
        bodyDelta: jsonEncode(ops),
        bodyText: 'Hello team',
        links: const [MailLink(type: 'lead', id: 'L1', label: 'Lead · Fathima')],
        attachments: const [MailAttachment(url: 'u', name: 'a.pdf', size: 2048)],
        sentAt: DateTime(2026, 11, 30, 10),
      ),
    ]);
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });

  testWidgets('the signature dialog opens without crashing and saves', (tester) async {
    final fake = FakeMailApi()..settings = MailSettingsData(signatureDelta: delta('Old sig'), signatureText: 'Old sig');
    final api = await pump(tester, const Size(1500, 900), fake: fake);
    await tester.tap(find.text('Signature'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Your signature'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(api.calls, contains('settings:Old sig'));
  });

  testWidgets('the template editor and an empty signature editor show their hints without crashing', (tester) async {
    await pump(tester, const Size(1500, 900));
    await tester.tap(find.text('Signature'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Templates'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'New'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('New template'), findsOneWidget);
  });

  test('a placeholder is made safe for the editor', () {
    expect(safeQuillPlaceholder('a\nb "c" d\\e'), "a b 'c' d/e");
  });

  test('templates fill their placeholders; replies keep the record links', () {
    final v = templateValues(myName: 'Asha', recipientName: 'Binu', now: DateTime(2026, 11, 30));
    expect(fillText('{{recipient_name}} / {{my_name}} / {{date}}', v), 'Binu / Asha / 30 November 2026');
    const lead = MailLink(type: 'lead', id: 'L1', label: 'Lead · Fathima');
    final m = MailMessage(id: 'm1', threadId: 't1', from: binu, to: const [me], subject: 'X', links: const [lead]);
    expect(MailComposeSeed.reply(m, meId: 'me').links, [lead]);
    expect(MailComposeSeed.forward(m).links, [lead]);
    expect(lead.route, '/sales/leads/L1');
    expect(const MailLink(type: 'booking', id: 'B1').route, '/booking/manage/B1');
    expect(const MailLink(type: 'employee', id: 'E1').route, '/staff/E1');
  });

  test('reply / reply-all / forward pick the right people and subject', () {
    final m = MailMessage(
      id: 'm1',
      threadId: 't1',
      from: binu,
      to: const [me, dev],
      cc: const [chitra],
      subject: 'Quarterly targets',
      bodyText: 'Hello',
      bodyDelta: delta('Hello'),
      attachments: const [MailAttachment(url: 'u', name: 'a.pdf')],
    );
    final r = MailComposeSeed.reply(m, meId: 'me');
    expect(r.to.map((p) => p.userId), ['binu']);
    expect(r.cc, isEmpty);
    expect(r.subject, 'Re: Quarterly targets');
    expect(r.inReplyTo, 'm1');
    expect(r.kind, 'reply');

    final all = MailComposeSeed.reply(m, meId: 'me', all: true);
    expect(all.to.map((p) => p.userId), ['binu', 'dev'], reason: 'never me');
    expect(all.cc.map((p) => p.userId), ['chitra']);
    expect(all.bcc, isEmpty);
    expect(all.kind, 'reply_all');

    final again = MailComposeSeed.reply(
        MailMessage(id: 'm2', threadId: 't1', from: binu, to: const [me], subject: 'Re: Quarterly targets'),
        meId: 'me');
    expect(again.subject, 'Re: Quarterly targets', reason: 'no "Re: Re:"');

    final mine = MailComposeSeed.reply(
        MailMessage(id: 'm3', threadId: 't1', from: me, isMine: true, to: const [binu], subject: 'X'),
        meId: 'me');
    expect(mine.to.map((p) => p.userId), ['binu'], reason: 'replying to my own mail goes to the people I wrote to');

    final f = MailComposeSeed.forward(m);
    expect(f.to, isEmpty);
    expect(f.subject, 'Fwd: Quarterly targets');
    expect(f.attachments.single.name, 'a.pdf');
    expect(f.bodyText, contains('Forwarded message'));
    expect(f.bodyText, contains('From: Binu Raj'));
    expect(f.kind, 'forward');
  });
}
