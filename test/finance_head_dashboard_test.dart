import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/accounts/controllers/admin_expense_controller.dart';
import 'package:nizan_crm/features/accounts/controllers/collection_controller.dart';
import 'package:nizan_crm/features/accounts/controllers/expense_controller.dart';
import 'package:nizan_crm/features/finance/data/finance_head.dart';
import 'package:nizan_crm/features/finance/data/month_end.dart';
import 'package:nizan_crm/features/finance/presentation/screens/finance_head_dashboard_screen.dart';
import 'package:nizan_crm/features/finance/presentation/widgets/finance_head_widgets.dart';
import 'package:nizan_crm/features/finance/services/bank_account_service.dart';
import 'package:nizan_crm/features/finance/services/finance_head_service.dart';
import 'package:nizan_crm/features/finance/services/month_end_service.dart';
import 'package:nizan_crm/features/finance/services/tax_filing_service.dart';
import 'package:nizan_crm/features/it/services/it_service.dart' show pendingProjectCostsProvider;
import 'package:nizan_crm/features/marketing/services/shoot_cost_service.dart' show pendingShootCostsProvider;

// The Finance Head dashboard laid out after the user's mockup (2026-12-07): the 4 cards against last month, Revenue vs Expenses over
// the financial year (monthly / quarterly), Sales Overview and Receivables each with its own Daily / Weekly / Monthly, and
// Department-wise Expenses for a day, a week, the month or a range picked on the calendar. The cards that were on the screen before
// stay underneath. "Custom range" (2026-12-15) puts the cards, Sales, Receivables and Departments on days of the user's own.

final _today = DateTime(2026, 12, 9); // a Wednesday

Map<String, dynamic> _summaryJson(String month, {int missing = 0}) => {
      'month': month,
      'anchor': month == '2026-12' ? '2026-12-09' : '2026-11-30',
      'current': month == '2026-12',
      'cards': {
        'bank': {'value': -635000, 'previous': -500000},
        'cash': {'value': 764000, 'previous': 700000},
        'revenue': {'value': 3090000, 'previous': 2710000},
        'expenses': {'value': 1840000, 'previous': 1735000},
        'accountsMissing': missing,
        'accounts': 3,
      },
      'trend': {
        'fy': {'label': 'FY 2026-27', 'from': '2026-04-01', 'to': '2027-03-31'},
        'months': [
          for (final (i, k) in ['2026-04', '2026-05', '2026-06', '2026-07', '2026-08', '2026-09', '2026-10', '2026-11', '2026-12', '2027-01', '2027-02', '2027-03'].indexed)
            {'key': k, 'label': ['Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec', 'Jan', 'Feb', 'Mar'][i], 'revenue': i < 9 ? 1000000 + i * 50000 : 0, 'expense': i < 9 ? 600000 : 0, 'future': i >= 9},
        ],
        'quarters': [
          {'key': 'Q1', 'label': 'Q1', 'span': 'Apr–Jun', 'revenue': 3150000, 'expense': 1800000, 'future': false},
          {'key': 'Q2', 'label': 'Q2', 'span': 'Jul–Sep', 'revenue': 3600000, 'expense': 1800000, 'future': false},
          {'key': 'Q3', 'label': 'Q3', 'span': 'Oct–Dec', 'revenue': 4050000, 'expense': 1800000, 'future': false},
          {'key': 'Q4', 'label': 'Q4', 'span': 'Jan–Mar', 'revenue': 0, 'expense': 0, 'future': true},
        ],
        'totals': {'revenue': 10800000, 'expense': 5400000},
      },
    };

Map<String, dynamic> _activityJson(String view) {
  final compare = {'daily': 'last week', 'weekly': 'last month', 'monthly': 'last year'}[view]!;
  final labels = view == 'daily' ? ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'] : view == 'weekly' ? ['1–7 Dec', '8–14 Dec', '15–21 Dec', '22–28 Dec', '29–31 Dec'] : ['Apr', 'May', 'Jun'];
  return {
    'view': view,
    'compare': compare,
    'buckets': [
      for (final (i, l) in labels.indexed) {'label': l, 'from': '', 'to': '', 'future': i > 2, 'customers': i > 2 ? null : 10 + i * 5, 'collected': i > 2 ? null : 300000.0 + i * 100000},
    ],
    'sales': {
      'current': {'customers': 24, 'advance': 480000, 'packageAmount': 1260000, 'balance': 780000},
      'previous': {'customers': 22, 'advance': 413800, 'packageAmount': 1135000, 'balance': 742800},
    },
    'receivables': {
      'current': {'customers': 18, 'collected': 320000, 'balance': 940000},
      'previous': {'customers': 17, 'collected': 285700, 'balance': 878500},
    },
  };
}

const _departments = {
  'total': 1600000,
  'rows': [
    {'department': 'Artist', 'amount': 520000, 'pct': 32.5},
    {'department': 'Operations', 'amount': 380000, 'pct': 23.8},
    {'department': 'Marketing', 'amount': 260000, 'pct': 16.3},
    {'department': 'Fleet', 'amount': 210000, 'pct': 13.1},
    {'department': 'General', 'amount': 140000, 'pct': 8.8},
    {'department': 'HR', 'amount': 90000, 'pct': 5.6},
  ],
};

late List<String> months;
late List<String> views;
late List<String> ranges;
late List<String> customs; // the header's custom ranges asked (summary and activity)

// a custom range: its days, what they are set against, and (activity) a line by day
Map<String, dynamic> _rangeSummaryJson(String from, String to) {
  final last30 = from == '2026-11-10';
  return {
    ..._summaryJson('2026-12'),
    'custom': true,
    'from': from,
    'to': to,
    'anchor': to,
    'compare': last30 ? 'previous 30 days' : 'last month',
    'opening': last30 ? '2026-11-09' : '2026-10-31',
  };
}

Map<String, dynamic> _rangeActivityJson(String from, String to) {
  final start = DateTime.parse(from);
  final n = DateTime.parse(to).difference(start).inDays + 1;
  const mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return {
    ..._activityJson('daily'),
    'view': 'custom',
    'unit': 'day',
    'compare': from == '2026-11-10' ? 'previous 30 days' : 'last month',
    'buckets': [
      for (var i = 0; i < n; i++)
        {
          'label': '${start.add(Duration(days: i)).day} ${mon[start.add(Duration(days: i)).month - 1]}',
          'future': false,
          'customers': i % 3,
          'collected': 10000.0 * i,
        },
    ],
  };
}


Future<void> _pump(WidgetTester t, {Size size = const Size(1440, 3000), int missing = 0, bool noDepartments = false}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  months = [];
  views = [];
  ranges = [];
  customs = [];
  final overrides = <Override>[
    fhSummaryProvider.overrideWith((ref, month) async {
      months.add(month);
      return FhSummary.fromJson(_summaryJson(month, missing: missing));
    }),
    fhActivityProvider.overrideWith((ref, q) async {
      views.add(q.view);
      return FhActivity.fromJson(_activityJson(q.view));
    }),
    fhSummaryRangeProvider.overrideWith((ref, q) async {
      customs.add('summary ${q.from}..${q.to}');
      return FhSummary.fromJson(_rangeSummaryJson(q.from, q.to));
    }),
    fhActivityRangeProvider.overrideWith((ref, q) async {
      customs.add('activity ${q.from}..${q.to}');
      return FhActivity.fromJson(_rangeActivityJson(q.from, q.to));
    }),
    fhDepartmentsProvider.overrideWith((ref, q) async {
      ranges.add('${q.from}..${q.to}');
      return FhDepartments.fromJson(noDepartments ? const {'total': 0, 'rows': []} : _departments);
    }),
    // the cards from before, underneath
    monthEndReviewProvider.overrideWith((ref, key) async => MonthEndReview.fromJson(const {})),
    bankAccountsProvider.overrideWith((ref) async => const BankAccountsResult(accounts: [], totalBalance: 0)),
    collectionsProvider.overrideWith((ref) async => const []),
    expensesProvider.overrideWith((ref) async => const []),
    adminExpenseStatsProvider.overrideWith((ref) async => throw Exception('not in this test')),
    taxFilingBoardProvider.overrideWith((ref, key) async => throw Exception('not in this test')),
    openDecisionsProvider.overrideWith((ref) async => const []),
    pendingProjectCostsProvider.overrideWith((ref) async => const []),
    pendingShootCostsProvider.overrideWith((ref) async => const []),
  ];
  await t.pumpWidget(ProviderScope(overrides: overrides, child: MaterialApp(theme: AppTheme.lightTheme, home: FinanceHeadDashboardScreen(now: _today))));
  await t.pumpAndSettle();
}

String _texts(WidgetTester t, Finder f) =>
    t.widgetList<Text>(find.descendant(of: f, matching: find.byType(Text))).map((x) => x.data ?? x.textSpan?.toPlainText() ?? '').join(' | ');

Color? _changeColor(WidgetTester t, String cardKey) =>
    t.widget<Text>(find.descendant(of: find.descendant(of: find.byKey(Key(cardKey)), matching: find.byType(FhChange)), matching: find.byType(Text))).style?.color;

void main() {
  test('money the mockup\'s way, and a change read against the size of the figure before', () {
    expect(fhMoney(3090000), '₹30.9L');
    expect(fhMoney(764000), '₹7.64L');
    expect(fhMoney(-635000), '₹-6.35L');
    expect(fhMoney(480000), '₹4.8L');
    expect(fhMoney(12500000), '₹1.25Cr');
    expect(fhMoney(48500), '₹48.5k');
    expect(fhMoney(900), '₹900');
    expect(changePct(-635000, -500000)!.round(), -27, reason: 'further overdrawn is a fall');
    expect(changePct(3090000, 2710000)!.toStringAsFixed(1), '14.0');
    expect(changePct(5, null), isNull);
    expect(changePct(5, 0), isNull);
    expect(fhScale(1349999), (1500000.0, 500000.0));
    expect(fhAxis(1000000, 1500000), '10L');
  });

  testWidgets('the 4 cards: the month\'s figures against last month, a rise in expenses read as bad', (t) async {
    await _pump(t);
    expect(months, ['2026-12']);
    expect(find.text('Finance Head Dashboard'), findsOneWidget);
    expect(find.text('Financial performance at a glance'), findsOneWidget);
    expect(_texts(t, find.byKey(const Key('fh_month'))), contains('December 2026'));
    expect(_texts(t, find.byKey(const Key('fh_card_bank'))), allOf(contains('Bank Balance'), contains('₹-6.35L'), contains('27% vs last month')));
    expect(_texts(t, find.byKey(const Key('fh_card_cash'))), allOf(contains('Cash in Hand'), contains('₹7.64L'), contains('9.1% vs last month')));
    expect(_texts(t, find.byKey(const Key('fh_card_revenue'))), allOf(contains('₹30.9L'), contains('14% vs last month')));
    expect(_texts(t, find.byKey(const Key('fh_card_expenses'))), allOf(contains('₹18.4L'), contains('6.1% vs last month')));
    expect(_changeColor(t, 'fh_card_bank'), fhBad, reason: 'the bank went further below zero');
    expect(_changeColor(t, 'fh_card_revenue'), fhGreen);
    expect(_changeColor(t, 'fh_card_expenses'), fhBad, reason: 'spending more is not good news');
  });

  testWidgets('the 4 cards share one row on a laptop beside the sidebar (~1,140 px of screen), two to a row on a phone', (t) async {
    double top(String k) => t.getTopLeft(find.byKey(Key(k))).dy;
    await _pump(t, size: const Size(1140, 3000));
    expect({top('fh_card_bank'), top('fh_card_cash'), top('fh_card_revenue'), top('fh_card_expenses')}.length, 1);
    await _pump(t, size: const Size(390, 3000));
    expect(top('fh_card_cash'), top('fh_card_bank'));
    expect(top('fh_card_revenue'), greaterThan(top('fh_card_bank')));
    // the Sales tiles, two to a phone's row: a label gets two lines, and tiles in a row stay the same height
    expect(t.widget<Text>(find.text('Total Package Amount')).maxLines, 2);
    double h(String k) => t.getSize(find.byKey(Key(k))).height;
    expect(top('fh_sales_advance'), top('fh_sales_customers'));
    expect(h('fh_sales_advance'), h('fh_sales_customers'));
    expect(h('fh_sales_balance'), h('fh_sales_package'));
  });

  testWidgets('a month whose accounts had no balance yet says so on the Bank card', (t) async {
    await _pump(t, missing: 1);
    expect(_texts(t, find.byKey(const Key('fh_card_bank'))), contains('1 account had no balance then'));
  });

  testWidgets('Revenue vs Expenses: the financial year so far; monthly bars Apr–Mar (months ahead empty), quarterly Q1–Q4', (t) async {
    await _pump(t);
    expect(_texts(t, find.byKey(const Key('fh_trend_totals'))), allOf(contains('₹1.08Cr'), contains('₹54L'), contains('FY 2026-27 so far')));
    BarChartData data() => t.widget<BarChart>(find.byType(BarChart)).data;
    expect(data().barGroups.length, 12);
    expect(data().barGroups[8].barRods.map((r) => r.toY), [1400000, 600000], reason: 'December');
    expect(data().barGroups[9].barRods, isEmpty, reason: 'January has not come yet');
    await t.tap(find.byKey(const Key('fh_trend_quarterly')));
    await t.pumpAndSettle();
    expect(data().barGroups.length, 4);
    expect(data().barGroups[3].barRods, isEmpty);
  });

  testWidgets('Sales Overview and Receivables: their figures, and each card\'s own Daily / Weekly / Monthly', (t) async {
    await _pump(t);
    expect(views, ['daily'], reason: 'both cards start on Daily and share the one request');
    expect(_texts(t, find.byKey(const Key('fh_sales_customers'))), allOf(contains('24'), contains('9.1% vs last week')));
    expect(_texts(t, find.byKey(const Key('fh_sales_advance'))), contains('₹4.8L'));
    expect(_texts(t, find.byKey(const Key('fh_sales_package'))), contains('₹12.6L'));
    expect(_texts(t, find.byKey(const Key('fh_sales_balance'))), contains('₹7.8L'));
    expect(_texts(t, find.byKey(const Key('fh_recv_collected'))), contains('₹3.2L'));
    expect(_texts(t, find.byKey(const Key('fh_recv_balance'))), contains('₹9.4L'));
    final line = t.widget<LineChart>(find.descendant(of: find.byKey(const Key('fh_sales_line')), matching: find.byType(LineChart)));
    expect(line.data.lineBarsData.single.spots.length, 3, reason: 'Thu–Sun are still to come');

    await t.tap(find.byKey(const Key('fh_sales_weekly')));
    await t.pumpAndSettle();
    expect(views.last, 'weekly');
    expect(_texts(t, find.byKey(const Key('fh_sales_customers'))), contains('vs last month'));
    expect(_texts(t, find.byKey(const Key('fh_recv_customers'))), contains('vs last week'), reason: 'Receivables keeps its own view');
    await t.tap(find.byKey(const Key('fh_recv_monthly')));
    await t.pumpAndSettle();
    expect(views.last, 'monthly');
    expect(_texts(t, find.byKey(const Key('fh_recv_customers'))), contains('vs last year'));
  });

  testWidgets('Department-wise Expenses: the month by default (its total = Total Expenses), then a day, a week or a picked range', (t) async {
    await _pump(t);
    expect(ranges, ['2026-12-01..2026-12-31']);
    expect(_texts(t, find.byKey(const Key('fh_dept_range'))), contains('Dec 01, 2026 – Dec 31, 2026'));
    expect(_texts(t, find.byKey(const Key('fh_dept_row_Artist'))), allOf(contains('Artist'), contains('₹5.2L'), contains('32.5%')));
    expect(_texts(t, find.byKey(const Key('fh_dept_total'))), contains('₹16L'));
    expect(find.byKey(const Key('fh_dept_bar_HR')), findsOneWidget);

    await t.tap(find.byKey(const Key('fh_dept_daily')));
    await t.pumpAndSettle();
    expect(ranges.last, '2026-12-09..2026-12-09');
    await t.tap(find.byKey(const Key('fh_dept_weekly')));
    await t.pumpAndSettle();
    expect(ranges.last, '2026-12-07..2026-12-09', reason: 'Monday to today');

    await t.tap(find.byKey(const Key('fh_dept_range')));
    await t.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget, reason: 'the range calendar');
  });

  testWidgets('no expenses in the days chosen says so', (t) async {
    await _pump(t, noDepartments: true);
    expect(find.byKey(const Key('fh_dept_empty')), findsOneWidget);
  });

  testWidgets('another month is picked from the month button', (t) async {
    await _pump(t);
    await t.tap(find.byKey(const Key('fh_month')));
    await t.pumpAndSettle();
    await t.tap(find.text('Nov').last);
    await t.pumpAndSettle();
    expect(months.last, '2026-11');
    expect(_texts(t, find.byKey(const Key('fh_month'))), contains('November 2026'));
    expect(ranges.last, '2026-11-01..2026-11-30');
  });

  testWidgets('the cards from before are still under the mockup', (t) async {
    await _pump(t);
    await t.scrollUntilVisible(find.text('Shortcuts'), 400, scrollable: find.descendant(of: find.byKey(const Key('fh_list')), matching: find.byType(Scrollable)).first);
    expect(find.text('Needs your attention'), findsOneWidget);
    expect(find.text('Bank balances'), findsOneWidget);
    expect(find.text('Shortcuts'), findsOneWidget);
  });

  // ── Custom range (2026-12-15) ───────────────────────────────────────────────────────────────────────────────────────────────
  Future<void> pickRange(WidgetTester t, String shortcut) async {
    await t.tap(find.byKey(const Key('fh_custom')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(Key('rangeCalShortcut_$shortcut')).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('rangeCalApply')));
    await t.pumpAndSettle();
  }

  testWidgets('Custom range: the cards, Sales, Receivables and Departments read the days picked, each against the period before', (
    t,
  ) async {
    await _pump(t);
    expect(_texts(t, find.byKey(const Key('fh_custom'))), contains('Custom range'));
    expect(find.byKey(const Key('fh_custom_clear')), findsNothing);
    await pickRange(t, 'last30');

    expect(customs.toSet(), {
      'summary 2026-11-10..2026-12-09',
      'activity 2026-11-10..2026-12-09',
    }, reason: 'Sales and Receivables share one request');
    expect(_texts(t, find.byKey(const Key('fh_custom'))), contains('10 Nov – 9 Dec 2026'));
    expect(_texts(t, find.byKey(const Key('fh_card_revenue'))), allOf(contains('₹30.9L'), contains('14% vs previous 30 days')));
    expect(_texts(t, find.byKey(const Key('fh_card_expenses'))), contains('vs previous 30 days'));
    expect(
      _texts(t, find.byKey(const Key('fh_card_bank'))),
      contains('27% vs 9 Nov'),
      reason: 'the balance the day before the range began',
    );
    expect(_texts(t, find.byKey(const Key('fh_card_cash'))), contains('vs 9 Nov'));
    // Sales / Receivables: no Daily / Weekly / Monthly — the line is by day over the 30 days
    expect(find.byKey(const Key('fh_sales_daily')), findsNothing);
    expect(t.widget<Text>(find.byKey(const Key('fh_sales_unit'))).data, 'By day');
    expect(t.widget<Text>(find.byKey(const Key('fh_recv_unit'))).data, 'By day');
    expect(_texts(t, find.byKey(const Key('fh_sales_customers'))), contains('vs previous 30 days'));
    final line = t.widget<LineChart>(find.descendant(of: find.byKey(const Key('fh_sales_line')), matching: find.byType(LineChart)));
    expect(line.data.lineBarsData.single.spots.length, 30);
    // Departments start on the range; the cards underneath stay on the month and say so
    expect(ranges.last, '2026-11-10..2026-12-09');
    expect(find.byKey(const Key('fh_dept_monthly')), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const Key('fh_below_month'))).data, 'The cards below are for December 2026.');
    expect(months, ['2026-12'], reason: 'the month was not asked again');

    // × goes back to the month
    final before = views.length;
    await t.tap(find.byKey(const Key('fh_custom_clear')));
    await t.pumpAndSettle();
    expect(_texts(t, find.byKey(const Key('fh_card_revenue'))), contains('vs last month'));
    expect(find.byKey(const Key('fh_sales_daily')), findsOneWidget);
    expect(ranges.last, '2026-12-01..2026-12-31');
    expect(find.byKey(const Key('fh_below_month')), findsNothing);
    expect(views.length, greaterThanOrEqualTo(before));
  });

  testWidgets('Custom range: a whole month is set against last month; picking a month goes back to months', (t) async {
    await _pump(t);
    await pickRange(t, 'lastMonth');
    expect(customs.toSet(), {'summary 2026-11-01..2026-11-30', 'activity 2026-11-01..2026-11-30'});
    expect(_texts(t, find.byKey(const Key('fh_card_revenue'))), contains('vs last month'));
    expect(_texts(t, find.byKey(const Key('fh_card_bank'))), contains('vs 31 Oct'));
    expect(_texts(t, find.byKey(const Key('fh_custom'))), contains('1 Nov – 30 Nov 2026'));

    await t.tap(find.byKey(const Key('fh_month')));
    await t.pumpAndSettle();
    await t.tap(find.text('Oct').last);
    await t.pumpAndSettle();
    expect(months.last, '2026-10');
    expect(find.byKey(const Key('fh_custom_clear')), findsNothing);
    expect(_texts(t, find.byKey(const Key('fh_custom'))), contains('Custom range'));
    expect(ranges.last, '2026-10-01..2026-10-31');
  });

  testWidgets('a custom range\'s line shows as many day labels as fit', (t) async {
    final labels = [for (var i = 1; i <= 31; i++) '$i Dec'];
    Future<int> shown(double width, {required bool fit}) async {
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: width,
                child: FhLineChart(labels: labels, values: [for (var i = 0; i < 31; i++) i.toDouble()], fit: fit),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      return labels.where((l) => find.text(l).evaluate().isNotEmpty).length;
    }

    expect(await shown(320, fit: true), lessThanOrEqualTo(8));
    expect(await shown(900, fit: true), greaterThan(await shown(320, fit: true)));
    expect(await shown(900, fit: true), lessThanOrEqualTo(22));
    expect(t.takeException(), isNull);
  });

  for (final size in const [Size(1440, 3000), Size(390, 4200)]) {
    testWidgets('a custom range lays out without overflow at ${size.width.toInt()} wide', (t) async {
      await _pump(t, size: size);
      await pickRange(t, 'lastMonth'); // (a phone's shortcuts are a sideways row: the first ones are in view)
      expect(t.takeException(), isNull);
      double h(String k) => t.getSize(find.byKey(Key(k))).height;
      expect(h('fh_sales_advance'), h('fh_sales_customers'), reason: 'a row of tiles stays even');
      expect(h('fh_card_cash'), h('fh_card_bank'));
      expect(h('fh_card_expenses'), h('fh_card_revenue'));
      expect(find.byKey(const Key('fh_custom_clear')), findsOneWidget);
      expect(find.byKey(const Key('fh_card_expenses')), findsOneWidget);
    });
  }

  for (final size in const [Size(1440, 3000), Size(390, 4200)]) {
    testWidgets('lays out without overflow at ${size.width.toInt()} wide', (t) async {
      await _pump(t, size: size);
      expect(t.takeException(), isNull);
      expect(find.byKey(const Key('fh_card_expenses')), findsOneWidget);
      await t.tap(find.byKey(const Key('fh_trend_quarterly')));
      await t.tap(find.byKey(const Key('fh_sales_monthly')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
}
