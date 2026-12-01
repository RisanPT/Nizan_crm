// The booking advance (Bridal Quote, New booking, Edit booking — ServicePackage.bookingAdvance), worked out by itself: 15% of package +
// add-ons, never below ₹5,000 (the company's minimum), never above the amount; a programme adds its packages' advances up.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/addon_service.dart';
import 'package:nizan_crm/core/models/district.dart';
import 'package:nizan_crm/core/models/service_package.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/sales/presentation/screens/quote_builder_tab.dart';
import 'package:nizan_crm/services/addon_service_service.dart';
import 'package:nizan_crm/services/district_service.dart';
import 'package:nizan_crm/services/package_service.dart';

ServicePackage _pkg(String name, double price, {double advance = 0}) =>
    ServicePackage(id: name.toLowerCase(), name: name, price: price, advanceAmount: advance, description: '', regionPrices: const [], districtPrices: const []);

void main() {
  test('₹26,500: 15% is ₹3,975 — the advance is the ₹5,000 minimum', () {
    expect(advanceForAmount(26500), 5000);
    expect(_pkg('Silver', 26500).bookingAdvance(price: 26500), 5000);
  });

  test('a package\'s own advance below ₹5,000 no longer brings the advance under the minimum', () {
    final p = _pkg('Classic', 26500, advance: 3000);
    expect(p.bookingAdvance(price: 26500), 5000, reason: 'was ₹3,000');
    expect(p.bookingAdvance(price: 20000, addons: 6500), 5000, reason: 'was ₹3,975 (15% of 26,500)');
  });

  test('more than ₹33,333: 15% of the whole — add-ons count', () {
    expect(advanceForAmount(60000), 9000);
    expect(_pkg('Gold', 45000).bookingAdvance(price: 45000, addons: 15000), 9000);
    expect(_pkg('Gold', 45000).bookingAdvance(price: 45000), 6750);
  });

  test('a package\'s own "advance" setting does not change it; never more than the amount itself', () {
    expect(_pkg('Platinum', 30000, advance: 10000).bookingAdvance(price: 30000), 5000, reason: '15% is ₹4,500: the minimum');
    expect(_pkg('Platinum', 30000, advance: 10000).bookingAdvance(price: 30000, addons: 50000), 12000, reason: '15% of 80,000');
    expect(advanceForAmount(4000), 4000, reason: 'a small service: the whole amount, not ₹5,000');
    expect(advanceForAmount(0), 0);
  });

  test('a programme: its packages\' advances added up, at least 15% of it all and ₹5,000', () {
    expect(programmeAdvance(dayAdvances: [5000, 5000, 6000], total: 80000), 16000, reason: 'the sum beats 15% (12,000)');
    expect(programmeAdvance(dayAdvances: [5000], total: 90000), 13500, reason: '15% of the programme with its add-ons');
    expect(programmeAdvance(dayAdvances: const [], total: 26500), 5000, reason: 'custom-priced days only: the minimum');
    expect(programmeAdvance(dayAdvances: const [], total: 0), 0);
  });

  testWidgets('the Quote shows ₹5,000 on a ₹26,500 package whose own advance is ₹3,000', (t) async {
    t.view.physicalSize = const Size(1500, 2600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [
        packagesProvider.overrideWith((ref) async => [_pkg('Classic Bridal', 26500, advance: 3000), _pkg('Signature Bridal', 60000)]),
        addonServicesProvider.overrideWith((ref) async => const <AddonService>[]),
        districtsProvider.overrideWith((ref) async => const <District>[]),
      ],
      child: MaterialApp(theme: AppTheme.lightTheme, home: Scaffold(body: QuoteBuilderTab(onCreateInvoice: (_, _, _, _) {}))),
    ));
    await t.pumpAndSettle();
    expect(find.text('Advance ₹5,000'), findsWidgets, reason: 'Classic: not ₹3,000');
    expect(find.text('Advance ₹9,000'), findsWidgets, reason: 'Signature: 15% of ₹60,000');
    expect(find.text('Advance ₹3,000'), findsNothing);
    expect(find.text('Advance ₹3,975'), findsNothing);
  });

  testWidgets('ticking add-ons raises the advance by itself: 15% of package + add-ons, on the package and on the quote', (t) async {
    t.view.physicalSize = const Size(1500, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [
        packagesProvider.overrideWith((ref) async => [_pkg('Signature Bridal', 60000, advance: 20000)]),
        addonServicesProvider.overrideWith((ref) async => const <AddonService>[]),
        districtsProvider.overrideWith((ref) async => const <District>[]),
      ],
      child: MaterialApp(theme: AppTheme.lightTheme, home: Scaffold(body: QuoteBuilderTab(onCreateInvoice: (_, _, _, _) {}))),
    ));
    await t.pumpAndSettle();
    expect(find.text('Advance ₹9,000'), findsWidgets, reason: '15% of ₹60,000 — the ₹20,000 set on the package does not count');
    await t.tap(find.textContaining('Signature Bridal', findRichText: true).first);
    await t.pumpAndSettle();
    final addon = find.text('Bridesmaid / Party Makeup: Essential').first;
    await t.ensureVisible(addon);
    await t.tap(addon);
    await t.pumpAndSettle();
    expect(find.text('Advance ₹9,750'), findsWidgets, reason: '15% of ₹60,000 + ₹5,000');
    expect(find.textContaining('9,750'), findsWidgets, reason: 'the quote sheet asks the same');
    expect(find.text('Advance ₹9,000'), findsNothing);
  });
}
