// Audit row 59: on phones the marketing KPI cards (Overview, Competitors, Portfolio Management, …) were one a row —
// 5–6 full-width cards before any content. `MktKpiRow` now puts at least 2 a row on phones (same cards); wider screens
// keep their own count (desktop goldens unchanged). Creative Director's cards carry a sparkline, so it is checked too.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/features/marketing/presentation/creative/creative_director_screen.dart';
import 'package:nizan_crm/features/marketing/presentation/kit/mkt_kit.dart';
import 'package:nizan_crm/features/marketing/presentation/portfolio/portfolio_screen.dart';
import 'package:nizan_crm/features/marketing/presentation/screens/competitors_screen.dart';

import 'package:dio/dio.dart';

import '../layout_overflow/fixtures.dart' show fakeApi;
import '../layout_overflow/phone_harness.dart';
import '../layout_overflow/phone_screens.dart';

// the shoot planner and the Creative Director overview: every field has a default, so {} is a quiet week
Object? _api(RequestOptions r) =>
    r.path == '/marketing/portfolio/shoots' || r.path == '/creative/overview' ? <String, Object>{} : fakeApi(r);

// a busy week on Creative Director: big numbers, changes and a sparkline on every card
Map<String, Object> _kpi(num value, int change) => {
  'value': value,
  'change': change,
  'spark': [3, 5, 4, 8, 6, 9, 12],
};
Object? _busyApi(RequestOptions r) => r.path == '/creative/overview'
    ? {
        'kpis': {
          'activeProjects': _kpi(128, 240),
          'concepts': _kpi(46, -35),
          'approved': _kpi(1250, 12),
          'published': _kpi(980, 0),
          'reach': _kpi(12500000, 1450),
          'engagementRate': _kpi(4.75, -8),
        },
      }
    : _api(r);

List<PhoneScreen> _screens() => [
  phoneScreens().firstWhere((s) => s.name == 'marketing dashboard'),
  PhoneScreen(
    name: 'competitors',
    file: 'lib/features/marketing/presentation/screens/competitors_screen.dart',
    route: '/marketing/competitors',
    session: session('marketing_admin'),
    api: fakeApi,
    build: (_) => const CompetitorsScreen(),
  ),
  PhoneScreen(
    name: 'portfolio management',
    file: 'lib/features/marketing/presentation/portfolio/portfolio_screen.dart',
    route: '/marketing/portfolio',
    session: session('marketing_admin'),
    api: _api,
    build: (_) => const PortfolioScreen(),
  ),
  PhoneScreen(
    name: 'creative director',
    file: 'lib/features/marketing/presentation/creative/creative_director_screen.dart',
    route: '/marketing/creative',
    session: session('marketing_admin'),
    api: _api,
    build: (_) => const CreativeDirectorScreen(),
  ),
  PhoneScreen(
    name: 'creative director (busy week, sparklines)',
    file: 'lib/features/marketing/presentation/creative/creative_director_screen.dart',
    route: '/marketing/creative',
    session: session('marketing_admin'),
    api: _busyApi,
    build: (_) => const CreativeDirectorScreen(),
  ),
];

void main() {
  setUpAll(loadRealFonts);

  for (final config in const [phone360, phone360Large]) {
    for (final screen in _screens()) {
      testWidgets('${config.label}: ${screen.name} — KPI cards 2 a row, no label cut', (t) async {
        final tops = <double>[];
        final cut = <String>[];
        final run = await pumpPhoneScreen(
          t,
          screen,
          config,
          inspect: (t) async {
            final cards = find.byType(MktKpiCard);
            for (final e in cards.evaluate().take(2)) {
              tops.add((e.renderObject! as RenderBox).localToGlobal(Offset.zero).dy.roundToDouble());
            }
            for (final e in find.descendant(of: cards, matching: find.byType(RichText)).evaluate()) {
              if ((e.renderObject! as RenderParagraph).didExceedMaxLines) {
                cut.add((e.widget as RichText).text.toPlainText());
              }
            }
          },
        );
        expect(run.summaries, isEmpty);
        expect(tops, hasLength(2), reason: 'the screen shows its KPI cards');
        expect(tops.first, tops.last, reason: 'the first two cards share a row');
        expect(cut, isEmpty, reason: 'labels cut with "…"');
      });
    }
  }
}
