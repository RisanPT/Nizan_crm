// The Leads screen with the Advanced filters and Most demanded: what is picked reaches the list's request, each filter shows as a
// removable chip, and a demand row filters the list to its event day. No overflow on a phone or a desktop.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/models/district.dart';
import 'package:nizan_crm/core/models/paginated_response.dart';
import 'package:nizan_crm/core/models/pincode_lookup.dart';
import 'package:nizan_crm/core/providers/auth_provider.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/marketing/data/campaign.dart';
import 'package:nizan_crm/features/marketing/data/market_models.dart';
import 'package:nizan_crm/features/marketing/services/campaign_service.dart';
import 'package:nizan_crm/features/marketing/services/market_service.dart';
import 'package:nizan_crm/features/sales/controllers/lead_controller.dart';
import 'package:nizan_crm/features/sales/data/lead.dart';
import 'package:nizan_crm/features/sales/presentation/screens/sales_leads_screen.dart';
import 'package:nizan_crm/features/sales/services/lead_service.dart';
import 'package:nizan_crm/features/sales/utils/lead_excel_export.dart';
import 'package:excel/excel.dart' show Excel;
import 'package:nizan_crm/providers/dio_provider.dart';
import 'package:nizan_crm/services/district_service.dart';
import 'package:nizan_crm/services/pincode_service.dart';
import 'package:nizan_crm/services/user_service.dart';

class _Quiet implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async =>
      ResponseBody.fromString(jsonEncode({}), 200, headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      });

  @override
  void close({bool force = false}) {}
}

class _Demand extends LeadService {
  _Demand() : super(Dio());
  final fetched = <LeadFilter>[];
  @override
  Future<PaginatedResponse<Lead>> getLeads(LeadFilter filter) async {
    fetched.add(filter);
    final items = [_lead('01', 'Aisha'), _lead('02', 'Bindu'), _lead('03', 'Chitra')];
    return PaginatedResponse<Lead>(items: items, totalItems: 3, totalPages: 1, page: 1, limit: filter.limit);
  }

  @override
  Future<LeadDemand> getLeadDemand(LeadFilter base, LeadDemandWindow window) async => LeadDemand.fromJson(const {
        'by': 'date',
        'rows': [
          {'key': '2026-12-14', 'label': 'Mon 14 Dec 2026', 'leads': 6, 'open': 4, 'hot': 2, 'works': 3},
        ],
      });
}

Lead _lead(String id, String name) => Lead.fromJson({'_id': id, 'name': name, 'phone': '98765432$id', 'source': 'Instagram', 'status': 'New', 'createdAt': '2026-11-20T05:00:00.000Z', 'updatedAt': '2026-11-20T05:00:00.000Z'});

final _service = <_Demand>[];
final _saved = <(String, List<int>)>[];

Future<List<LeadFilter>> _open(WidgetTester t, {double width = 1500}) async {
  final seen = <LeadFilter>[];
  _service
    ..clear()
    ..add(_Demand());
  _saved.clear();
  t.view.physicalSize = Size(width, 3600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: <Override>[
      dioProvider.overrideWithValue(Dio(BaseOptions(baseUrl: 'http://x/api'))..httpClientAdapter = _Quiet()),
      authSessionProvider.overrideWithValue(const AuthSession(token: 't', userId: 'u', name: 'Boss', email: 'b@x', role: 'admin')),
      leadServiceProvider.overrideWithValue(_service.single),
      leadXlsxSaverProvider.overrideWithValue((name, bytes) async => _saved.add((name, bytes))),
      paginatedLeadsProvider.overrideWith((ref, f) async {
        seen.add(f);
        final items = [_lead('01', 'Aisha'), _lead('02', 'Bindu')];
        return PaginatedResponse<Lead>(items: items, totalItems: items.length, totalPages: 1, page: 1, limit: 20);
      }),
      leadClustersProvider.overrideWith((ref) async => []),
      crmUsersProvider.overrideWith((ref) async => []),
      campaignOptionsProvider.overrideWith((ref) async => const <CampaignOption>[CampaignOption(id: 'c1', title: 'Kerala Nov')]),
      districtsProvider.overrideWith((ref) async => const <District>[District(id: 'd1', name: 'Kozhikode', regionId: 'r', regionName: 'Calicut', status: 'active')]),
      pincodeLookupProvider.overrideWith((ref, code) async => PincodeLookup.fromJson({'code': code, 'found': false, 'source': 'none'})),
      marketsProvider.overrideWith((ref) async => const MarketList(canManage: false, countries: [])),
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: const Scaffold(body: SalesLeadsScreen())),
  ));
  await t.pumpAndSettle();
  return seen;
}

void main() {
  for (final width in [390.0, 1500.0]) {
    testWidgets('pick Hot in Advanced filters: the list asks for it, a chip shows it, ✕ takes it off (${width.toInt()} px)', (t) async {
      final seen = await _open(t, width: width);
      expect(t.takeException(), isNull, reason: 'no overflow');
      expect(find.text('Advanced filters'), findsOneWidget);
      await t.ensureVisible(find.byKey(const Key('leads_advanced_button')));
      await t.tap(find.byKey(const Key('leads_advanced_button')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('adv_priority_Hot')));
      await t.ensureVisible(find.byKey(const Key('adv_booked_no'))); // further down the dialog
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('adv_booked_no')));
      await t.pump();
      await t.tap(find.byKey(const Key('adv_apply')));
      await t.pumpAndSettle();
      expect(seen.last.advanced.priorities, ['Hot']);
      expect(seen.last.advanced.booked, 'no');
      expect(seen.last.page, 1);
      expect(find.text('Advanced filters · 2'), findsOneWidget);
      expect(find.byKey(const Key('leads_filter_chip_priority')), findsOneWidget);
      expect(t.takeException(), isNull, reason: 'no overflow with the chips');
      t.widget<InputChip>(find.byKey(const Key('leads_filter_chip_booked'))).onDeleted!();
      await t.pumpAndSettle();
      expect(seen.last.advanced.booked, '');
      expect(seen.last.advanced.priorities, ['Hot'], reason: 'only that one came off');
    });
  }

  testWidgets('Most demanded: a date row filters the list to that event day', (t) async {
    final seen = await _open(t);
    await t.ensureVisible(find.byKey(const Key('leads_demand_button')));
    await t.tap(find.byKey(const Key('leads_demand_button')));
    await t.pumpAndSettle();
    expect(find.text('Most in Demand'), findsOneWidget);
    await t.tap(find.byKey(const Key('demand_row_2026-12-14')));
    await t.pumpAndSettle();
    expect([seen.last.advanced.eventFrom, seen.last.advanced.eventTo], [DateTime(2026, 12, 14), DateTime(2026, 12, 14)]);
    expect(find.text('Event: 14 Dec 2026'), findsOneWidget);
  });

  testWidgets('Advanced filters → Download → Excel: the list takes the filters, and EVERY matching lead is downloaded with them', (t) async {
    final seen = await _open(t);
    await t.ensureVisible(find.byKey(const Key('leads_advanced_button')));
    await t.tap(find.byKey(const Key('leads_advanced_button')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('adv_priority_Hot')));
    await t.pump();
    await t.tap(find.byKey(const Key('adv_download')));
    await t.pumpAndSettle();
    await t.tap(find.text('Excel (.xlsx)'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    expect(seen.last.advanced.priorities, ['Hot'], reason: 'the list shows them too');
    final fetched = _service.single.fetched.last;
    expect([fetched.limit, fetched.page, fetched.advanced.priorities], [10000, 1, ['Hot']], reason: 'all of them, not one page');
    expect(_saved.single.$1, matches(RegExp(r'^leads-filtered-\d{4}-\d{2}-\d{2}\.xlsx$')));
    final book = Excel.decodeBytes(_saved.single.$2);
    expect(book['Leads'].rows.length, 4, reason: 'the header and the three leads');
    expect(book['Filters'].rows.map((r) => r.map((c) => c?.value.toString() ?? '').join('|')).any((r) => r.contains('Hot')), isTrue);
    await t.pumpAndSettle();
  });
}
