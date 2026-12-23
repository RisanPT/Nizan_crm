import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/bookings/presentation/widgets/bridal_details_card.dart';
import 'package:nizan_crm/features/bookings/services/bridal_details_service.dart';

// The bride's details: the CRM card (approve) and the artist card (approved only, "I have checked this"). No network.
class _Fake implements BridalDetailsService {
  int? approvedRev;
  int? checked;
  Map<String, dynamic> crm = {
    'submittedAt': '2026-12-22T05:00:00Z', 'rev': 3, 'waiting': true, 'answersWaiting': true, 'canWrite': true,
    'missing': ['photos'],
    'answers': [{'title': 'Wed 30 Dec 2026', 'rows': [{'label': 'Outfit', 'value': 'Saree'}]}],
    'requests': [{'kind': 'change', 'note': 'one day later', 'caseId': 'c1'}],
    'days': [{'day': '2026-12-30', 'label': 'Wed 30 Dec 2026'}, {'day': '2026-12-31', 'label': 'Thu 31 Dec 2026'}],
    'checks': [{'name': 'Anu', 'current': false}],
  };
  Map<String, dynamic> work = {'version': 0};

  @override
  Future<BridalDetails> details(String id) async => BridalDetails.fromJson(crm);
  @override
  Future<BridalDetails> approve(String id, {required int rev, required List<String> photoIds}) async {
    approvedRev = rev;
    crm = {...crm, 'waiting': false, 'answersWaiting': false, 'approvedAt': '2026-12-22T06:00:00Z', 'approvedByName': 'Asha', 'extraPhone': '9847012345'};
    return BridalDetails.fromJson(crm);
  }

  @override
  Future<BridalWorkDetails> workDetails(String id) async => BridalWorkDetails.fromJson(work);
  @override
  Future<void> check(String id, int version) async {
    checked = version;
    work = {...work, 'checkedAt': '2026-12-22T07:00:00Z'};
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Future<void> _pump(WidgetTester t, _Fake f, Widget card) async {
  t.view.physicalSize = const Size(390, 1600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: [bridalDetailsServiceProvider.overrideWithValue(f)],
    child: MaterialApp(theme: AppTheme.lightTheme, home: Scaffold(body: SingleChildScrollView(child: card))),
  ));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('CRM: sees what waits, approves exactly that revision, her extra number is handed on', (t) async {
    final f = _Fake();
    String? extra;
    await _pump(t, f, BridalDetailsCard(bookingId: 'b', onExtraPhone: (p) => extra = p));
    expect(t.takeException(), isNull);
    expect(find.textContaining('Waiting for your approval'), findsOneWidget);
    expect(find.text('Still missing: photos'), findsOneWidget);
    expect(find.text('Change: one day later'), findsOneWidget);
    expect(find.textContaining('must check again'), findsOneWidget);
    expect(find.byKey(const Key('recordVoice')), findsOneWidget);
    await t.tap(find.byKey(const Key('approveBridalDetails')));
    await t.pumpAndSettle();
    expect(f.approvedRev, 3);
    expect(extra, '9847012345');
    expect(find.byKey(const Key('approveBridalDetails')), findsNothing);
    expect(find.textContaining('Approved by Asha'), findsOneWidget);
  });

  testWidgets('leadership reads only: no approve, no recording', (t) async {
    final f = _Fake()..crm['canWrite'] = false;
    await _pump(t, f, const BridalDetailsCard(bookingId: 'b'));
    expect(find.byKey(const Key('approveBridalDetails')), findsNothing);
    expect(find.byKey(const Key('recordVoice')), findsNothing);
  });

  testWidgets('artist: nothing until approved, then checks it once', (t) async {
    final f = _Fake();
    await _pump(t, f, const BridalWorkCard(bookingId: 'b'));
    expect(find.byKey(const Key('bridalWorkCard')), findsNothing);
    await t.pumpWidget(const SizedBox());
    f.work = {
      'version': 2, 'canCheck': true,
      'answers': [{'title': 'Wed 30 Dec 2026', 'rows': [{'label': 'Outfit', 'value': 'Saree'}]}],
    };
    await _pump(t, f, const BridalWorkCard(bookingId: 'b'));
    expect(find.text('Saree'), findsOneWidget);
    await t.tap(find.byKey(const Key('checkBridalDetails')));
    await t.pumpAndSettle();
    expect(f.checked, 2);
    expect(find.byKey(const Key('checkBridalDetails')), findsNothing);
    expect(find.textContaining('You checked this'), findsOneWidget);
  });
}
