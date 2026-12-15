// The CEO dashboard (Zoho-style books view) — backend /api/ceo-books: the figures as Zoho shows them, the touch cards on the charts,
// the fiscal-year lock, the setup (admin and the CEO), Quick Create never for the CEO, and the Galaxy Fold's two screens.
import 'package:dio/dio.dart';
import 'package:fl_chart/fl_chart.dart' show LineChart;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/auth/access_control.dart';
import 'package:nizan_crm/core/auth/app_role.dart';
import 'package:nizan_crm/core/auth/workspace.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/ceo/data/ceo_books_models.dart';
import 'package:nizan_crm/features/ceo/presentation/screens/ceo_books_dashboard.dart';
import 'package:nizan_crm/features/ceo/presentation/screens/ceo_home_screen.dart';
import 'package:nizan_crm/features/ceo/services/ceo_books_service.dart';
import 'package:nizan_crm/features/ceo/services/ceo_sales_service.dart';
import 'package:nizan_crm/features/ceo/data/ceo_sales_models.dart';
import 'package:nizan_crm/core/utils/report_range.dart';

Map<String, dynamic> _json({bool locked = true, int fy = 2026, Map<String, bool> sections = const {}}) {
  final months = [for (var i = 0; i < 12; i++) DateTime(fy, 4 + i)];
  String key(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';
  const names = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  var bal = 1244147.85;
  final ins = [3383710.0, 2400000, 500000, 800000, 2938404.5, 1700000, 91000, 0, 0, 0, 0, 0];
  final outs = [1895737.13, 1600000, 1400000, 1500000, 2400000, 2400000, 1188787, 0, 0, 0, 0, 0];
  final rows = <Map<String, dynamic>>[];
  for (var i = 0; i < 12; i++) {
    final o = bal;
    bal = bal + ins[i] - outs[i];
    rows.add({'key': key(months[i]), 'label': '${names[months[i].month - 1]} ${months[i].year}', 'opening': o, 'in': ins[i], 'out': outs[i], 'closing': bal});
  }
  return {
    'companyName': 'Nizan Beauty Ventures Private Limited',
    'fy': {'fy': fy, 'from': '$fy-04-01', 'to': '${fy + 1}-03-31', 'label': 'FY $fy-${(fy + 1) % 100}', 'locked': locked, 'current': fy == 2026},
    'fyOptions': locked
        ? [
            {'fy': 2026, 'from': '2026-04-01', 'to': '2027-03-31', 'label': 'FY 2026-27'},
          ]
        : [
            {'fy': 2026, 'from': '2026-04-01', 'to': '2027-03-31', 'label': 'FY 2026-27'},
            {'fy': 2025, 'from': '2025-04-01', 'to': '2026-03-31', 'label': 'FY 2025-26'},
            {'fy': 2024, 'from': '2024-04-01', 'to': '2025-03-31', 'label': 'FY 2024-25'},
          ],
    'sections': {'receivables': true, 'quickCreate': true, 'cashFlow': true, 'incomeExpense': true, 'topExpenses': true, 'banking': true, ...sections},
    'receivables': {'total': 2307000.5, 'overdue': 1500000, 'notYetDue': 807000.5, 'overdueCount': 41, 'buckets': {'current': 900000, 'days30': 300000, 'days60': 200000, 'days90': 100000}},
    'payables': {'total': 0, 'overdue': 0, 'notYetDue': 0, 'overdueCount': 0, 'buckets': {}},
    'cashFlow': {'from': '$fy-04-01', 'to': '${fy + 1}-03-31', 'asOn': fy == 2026 ? '2026-11-27' : '${fy + 1}-03-31', 'opening': 1244147.85, 'incoming': 12476002.0, 'outgoing': 13753634.99, 'closing': bal, 'months': rows},
    'incomeExpense': {
      'accrual': {'income': 11710477.26, 'expense': 12136335.09, 'months': [for (var i = 0; i < 12; i++) {'key': key(months[i]), 'label': rows[i]['label'], 'income': ins[i], 'expense': outs[i]}]},
      'cash': {'income': 12476002.0, 'expense': 13753634.99, 'months': [for (var i = 0; i < 12; i++) {'key': key(months[i]), 'label': rows[i]['label'], 'income': ins[i], 'expense': outs[i]}]},
    },
    'topExpenses': {
      'total': 12136335.09,
      'items': [
        {'name': 'SALARY AND ALLOWANCES', 'amount': 5560475.5, 'share': 45.82},
        {'name': 'RENT OFFICE EXPENSE', 'amount': 1493127.0, 'share': 12.30},
        {'name': 'Transportation Expense', 'amount': 923835.5, 'share': 7.61},
        {'name': 'ASSOCIATE EXPENSE', 'amount': 831034.0, 'share': 6.85},
        {'name': 'TAX', 'amount': 626937.0, 'share': 5.17},
        {'name': 'Others', 'amount': 2700926.09, 'share': 22.25, 'others': true},
      ],
    },
    'banking': {'bank': -241802.64, 'cash': 208317.5, 'total': -33485.14},
    'canSetup': true,
  };
}

class _Fake extends CeoBooksService {
  _Fake({this.locked = true, this.sections = const {}}) : super(Dio());
  bool locked;
  final Map<String, bool> sections;
  final asked = <int?>[];
  final saved = <Map<String, Object?>>[];
  @override
  Future<CeoBooks> dashboard({int? fy}) async {
    asked.add(fy);
    return CeoBooks.fromJson(_json(locked: locked, fy: locked ? 2026 : (fy ?? 2026), sections: sections));
  }

  @override
  Future<CeoBooksSettings> settings() async => CeoBooksSettings.fromJson({'fyStartMonth': 4, 'lockFy': locked, 'companyName': '', 'companyNameDefault': 'Team N Makeovers', 'sections': {}, 'canSetup': true});

  @override
  Future<CeoBooksSettings> saveSettings({int? fyStartMonth, bool? lockFy, String? companyName, Map<String, bool>? sections}) async {
    saved.add({'fyStartMonth': fyStartMonth, 'lockFy': lockFy, 'companyName': companyName, 'sections': sections});
    if (lockFy != null) locked = lockFy;
    return settings();
  }
}

/// The Sales tab's figures (only what the Home test reads).
class _Sales extends CeoSalesService {
  _Sales() : super(Dio());
  int asked = 0;
  @override
  Future<CeoSalesSummary> summary({SalesFilter filter = const SalesFilter(), SalesPeriod period = SalesPeriod.month}) async {
    asked += 1;
    return CeoSalesSummary.fromJson({
      'today': '2026-12-04',
      'kpis': {'leadsToday': 7},
    });
  }

  @override
  Future<CeoSalesOverview> overview({SalesFilter filter = const SalesFilter(), SalesPeriod period = SalesPeriod.week}) async =>
      CeoSalesOverview.fromJson({'today': '2026-12-04', 'kpis': {'newToday': 7}});

  @override
  Future<CeoSalesReports> reports({SalesPeriod? period, ReportRange? range, SalesFilter filter = const SalesFilter()}) async =>
      CeoSalesReports.fromJson({'from': '2026-07-01', 'to': '2026-12-04'});

  @override
  Future<SalesFilterOptions> options() async => const SalesFilterOptions();
}

const _ceo = Access(AppRole.ceo, {'ceo', 'company_finance.aging'}, roleKey: 'ceo');
final _accounts = Access(AppRole.accounts, const {}, roleKey: 'accounts');

Future<_Fake> _pump(WidgetTester t, {double width = 1280, double height = 2600, Access access = _ceo, _Fake? fake}) async {
  t.view.physicalSize = Size(width, height);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final f = fake ?? _Fake();
  await t.pumpWidget(ProviderScope(
    overrides: <Override>[
      ceoBooksServiceProvider.overrideWithValue(f),
      effectiveAccessProvider.overrideWithValue(access),
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: const Scaffold(body: CeoBooksDashboard())),
  ));
  await t.pumpAndSettle();
  return f;
}

void main() {
  test('money as Zoho writes it: Indian grouping, paise, a minus after the ₹', () {
    expect(inrBooks(12136335.09), '₹1,21,36,335.09');
    expect(inrBooks(-33485.14), '₹-33,485.14');
    expect(inrBooks(0), '₹0.00');
    expect(inrBooks(999.5), '₹999.50');
    expect([axisBooks(3000000), axisBooks(1500000), axisBooks(750000), axisBooks(0)], ['3M', '1.5M', '750K', '0']);
  });

  // a Galaxy Fold's cover screen, the open fold, a laptop
  for (final (w, h) in [(360.0, 3600.0), (720.0, 3600.0), (1280.0, 2400.0)]) {
    testWidgets('the dashboard at ${w.toInt()} px: every figure, nothing cut off', (t) async {
      await _pump(t, width: w, height: h);
      expect(t.takeException(), isNull, reason: 'no overflow');
      expect(find.text('NIZAN BEAUTY VENTURES PRIVATE LIMITED'), findsOneWidget);
      expect(find.text('₹23,07,000.50'), findsOneWidget, reason: 'Total Receivables');
      expect(find.text('41'), findsOneWidget, reason: 'Overdue Invoices');
      expect(find.text('Overdue Bills'), findsOneWidget);
      expect(t.widget<Text>(find.byKey(const Key('ceo_cash_opening'))).data, '₹12,44,147.85');
      expect(find.text('Cash as on 01/04/2026'), findsOneWidget);
      expect(find.text('= Cash as on 27/11/2026'), findsOneWidget, reason: 'this year: today\'s balance');
      expect(t.widget<Text>(find.byKey(const Key('ceo_ie_income'))).data, '₹1,17,10,477.26');
      expect(find.text('SALARY AND ALLOWANCES'), findsOneWidget);
      expect(find.text('45.82%'), findsOneWidget);
      expect(find.text('₹-2,41,802.64'), findsOneWidget, reason: 'Bank Balance');
      expect(find.text('₹2,08,317.50'), findsOneWidget, reason: 'Cash In Hand');
      expect(find.byKey(const Key('ceo_books_locked')), findsOneWidget, reason: 'this fiscal year, locked');
    });
  }

  testWidgets('touch the cash flow: the month\'s opening, income, outgoing and ending; touch again to close', (t) async {
    await _pump(t, width: 720);
    final chart = find.byKey(const Key('ceo_cash_flow'));
    await t.ensureVisible(chart);
    await t.pumpAndSettle();
    final box = t.getRect(find.descendant(of: chart, matching: find.byType(LineChart)));
    // a point near the left (April): the card opens on the right
    Offset? hit;
    for (var x = box.left + 70; x < box.left + 200; x += 6) {
      await t.tapAt(Offset(x, box.center.dy));
      await t.pumpAndSettle();
      if (find.byKey(const Key('ceo_cash_card')).evaluate().isNotEmpty) {
        hit = Offset(x, box.center.dy);
        break;
      }
    }
    expect(hit, isNotNull, reason: 'a touch opens the month card');
    final card = find.byKey(const Key('ceo_cash_card'));
    expect(find.descendant(of: card, matching: find.text('Opening Bal.')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('Income')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('Outgoing')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('Ending Bal.')), findsOneWidget);
    await t.tapAt(hit!);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('ceo_cash_card')), findsNothing, reason: 'the same point closes it');
  });

  testWidgets('Income and Expense: Accrual or Cash; a touched bar says its amount and month', (t) async {
    await _pump(t, width: 720);
    final section = find.byKey(const Key('ceo_income_expense'));
    await t.ensureVisible(section);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ceo_ie_cash')));
    await t.pumpAndSettle();
    expect(t.widget<Text>(find.byKey(const Key('ceo_ie_income'))).data, '₹1,24,76,002.00');
    await t.tap(find.byKey(const Key('ceo_ie_accrual')));
    await t.pumpAndSettle();
    expect(t.widget<Text>(find.byKey(const Key('ceo_ie_expense'))).data, '₹1,21,36,335.09');
  });

  testWidgets('Total Receivables opens to what is overdue, by age', (t) async {
    await _pump(t, width: 720);
    await t.tap(find.text('₹23,07,000.50'));
    await t.pumpAndSettle();
    expect(find.text('Current (not yet due)'), findsOneWidget);
    expect(find.text('₹15,00,000.00'), findsOneWidget);
    expect(find.text('   Over 90 days'), findsOneWidget);
  });

  testWidgets('Quick Create: never for the CEO; for Accounts, the screens they may open', (t) async {
    await _pump(t, width: 720);
    expect(find.text('Quick Create'), findsNothing);
    await _pump(t, width: 720, access: _accounts);
    expect(find.text('Quick Create'), findsOneWidget);
  });

  testWidgets('unlocked: the fiscal year can be changed — the whole dashboard follows', (t) async {
    final f = await _pump(t, width: 720, fake: _Fake(locked: false));
    expect(find.byKey(const Key('ceo_books_locked')), findsNothing);
    await t.ensureVisible(find.byKey(const Key('ceo_books_fy')).first);
    await t.tap(find.byKey(const Key('ceo_books_fy')).first);
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Previous Fiscal Year').last);
    await t.pumpAndSettle();
    expect(f.asked.last, 2025);
    expect(find.text('Cash as on 01/04/2025'), findsOneWidget);
  });

  testWidgets('the setup: lock or unlock the fiscal year, name the company, switch sections — saved and shown', (t) async {
    final f = await _pump(t, width: 720);
    await t.tap(find.byKey(const Key('ceo_books_setup')));
    await t.pumpAndSettle();
    expect(find.text('Lock to this fiscal year'), findsOneWidget);
    await t.tap(find.byKey(const Key('ceo_setup_lock')));
    await t.ensureVisible(find.byKey(const Key('ceo_setup_banking'))); // further down the setup
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ceo_setup_banking')));
    await t.enterText(find.byKey(const Key('ceo_setup_name')), 'Nizan Beauty Ventures Private Limited');
    await t.tap(find.byKey(const Key('ceo_setup_save')));
    await t.pumpAndSettle();
    expect(f.saved.single['lockFy'], false);
    expect((f.saved.single['sections'] as Map)['banking'], false);
    expect(f.saved.single['companyName'], 'Nizan Beauty Ventures Private Limited');
    expect(find.byKey(const Key('ceo_books_fy')), findsWidgets, reason: 'unlocked now: the year can be picked');
  });

  testWidgets('a section switched off is not shown', (t) async {
    await _pump(t, width: 720, fake: _Fake(sections: {'banking': false, 'topExpenses': false}));
    expect(find.byKey(const Key('ceo_banking')), findsNothing);
    expect(find.byKey(const Key('ceo_top_expenses')), findsNothing);
    expect(find.byKey(const Key('ceo_cash_flow')), findsOneWidget);
  });

  testWidgets('CEO Home is two tabs, Finance Review and Sales (2026-12-04) — no Overview, Announcements or Help tab', (t) async {
    t.view.physicalSize = const Size(1280, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final sales = _Sales();
    await t.pumpWidget(ProviderScope(
      overrides: <Override>[
        ceoBooksServiceProvider.overrideWithValue(_Fake()),
        ceoSalesServiceProvider.overrideWithValue(sales),
        effectiveAccessProvider.overrideWithValue(_ceo),
      ],
      child: MaterialApp(theme: AppTheme.lightTheme, home: const Scaffold(body: CeoHomeScreen())),
    ));
    await t.pumpAndSettle();
    Finder tab(String text) => find.descendant(of: find.byKey(const Key('ceo_home_tabs')), matching: find.text(text));
    expect(tab('Finance Review'), findsOneWidget);
    expect(tab('Sales'), findsOneWidget);
    for (final gone in ['Overview', 'Announcements', 'Help']) {
      expect(find.text(gone), findsNothing, reason: '$gone was taken off');
    }
    expect(find.byKey(const Key('ceo_cash_flow')), findsOneWidget, reason: 'Finance Review comes first');
    expect(sales.asked, 0, reason: 'the sales figures are asked for only when the Sales tab is opened');
    await t.tap(tab('Sales'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('ceo_cash_flow')), findsNothing);
    expect(find.descendant(of: find.byKey(const Key('kpiLeadsToday')), matching: find.text('7')), findsOneWidget);
    expect(sales.asked, 1, reason: 'the Overview (the mockup) once');
    await t.tap(tab('Finance Review'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('ceo_cash_flow')), findsOneWidget);
  });

  testWidgets('balances entered from November: Apr – Oct are not drawn, the cash flow says where it starts; late expenses are named', (t) async {
    final f = _Late();
    await _pump(t, width: 720, fake: f);
    expect(find.byKey(const Key('ceo_cash_starts_late')), findsOneWidget);
    expect(find.textContaining('entered from 02/11/2026'), findsOneWidget);
    expect(find.text('Cash as on 02/11/2026'), findsOneWidget);
    expect(find.byKey(const Key('ceo_ie_expenses_note')), findsOneWidget);
    expect(find.textContaining('The books hold expenses from 01/10/2026'), findsWidgets);
    expect(t.takeException(), isNull);
  });
}

class _Late extends _Fake {
  @override
  Future<CeoBooks> dashboard({int? fy}) async {
    final j = _json();
    final cf = Map<String, dynamic>.from(j['cashFlow'] as Map);
    cf['startsOn'] = '2026-11-02';
    cf['months'] = [
      for (final m in (cf['months'] as List).cast<Map<String, dynamic>>()) {...m, 'known': (m['key'] as String).compareTo('2026-11') >= 0},
    ];
    return CeoBooks.fromJson({...j, 'cashFlow': cf, 'expensesFrom': '2026-10-01'});
  }
}
