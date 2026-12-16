// The Quote's coupon box (2026-12-16): the active coupons from Services → Coupons as a dropdown you can search (code, % or
// description); picking one applies it. No coupons yet says so; when they can't be loaded, typing a code + Apply still works.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/core/models/addon_service.dart';
import 'package:nizan_crm/core/models/district.dart';
import 'package:nizan_crm/core/models/service_package.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/sales/presentation/screens/quote_builder_tab.dart';
import 'package:nizan_crm/services/addon_service_service.dart';
import 'package:nizan_crm/services/coupon_service.dart';
import 'package:nizan_crm/services/district_service.dart';
import 'package:nizan_crm/services/package_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _coupons = [
  Coupon(id: '1', code: 'TEAMN10', percent: 10, description: 'Wedding season'),
  Coupon(id: '2', code: 'BRIDE15', percent: 15, description: 'Bride referral'),
  Coupon(id: '3', code: 'FEST5', percent: 5, description: 'Festival offer'),
];

ServicePackage _pkg(String name, double price) => ServicePackage(
  id: name.toLowerCase(),
  name: name,
  price: price,
  advanceAmount: 0,
  description: '',
  regionPrices: const [],
  districtPrices: const [],
);

Future<void> _pump(WidgetTester t, {Future<List<Coupon>> Function()? coupons, Size size = const Size(1500, 2600)}) async {
  SharedPreferences.setMockInitialValues({});
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        packagesProvider.overrideWith((ref) async => [_pkg('Signature Bridal', 60000)]),
        addonServicesProvider.overrideWith((ref) async => const <AddonService>[]),
        districtsProvider.overrideWith((ref) async => const <District>[]),
        activeCouponsProvider.overrideWith((ref) => (coupons ?? () async => _coupons)()),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(body: QuoteBuilderTab(onCreateInvoice: (_, _, _, _) {})),
      ),
    ),
  );
  await t.pumpAndSettle();
}

Finder _option(String code) => find.byKey(Key('quoteCouponOption_$code'));

Future<void> _open(WidgetTester t) async {
  await t.ensureVisible(find.byKey(const Key('quoteCouponPicker')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('quoteCouponPicker')));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('tapping the coupon box drops down every active coupon, with its % and description', (t) async {
    await _pump(t);
    expect(find.byKey(const Key('quoteCouponInput')), findsNothing, reason: 'no typing a code blind');
    await _open(t);
    for (final c in _coupons) {
      expect(_option(c.code), findsOneWidget, reason: c.code);
    }
    expect(find.text('15% off'), findsOneWidget);
    expect(find.text('Bride referral'), findsOneWidget);
  });

  testWidgets('typing searches the list — by code, by description or by %', (t) async {
    await _pump(t);
    await _open(t);
    await t.enterText(find.byKey(const Key('quoteCouponPicker')), 'refer');
    await t.pumpAndSettle();
    expect(_option('BRIDE15'), findsOneWidget);
    expect(_option('TEAMN10'), findsNothing);
    expect(_option('FEST5'), findsNothing);

    await t.enterText(find.byKey(const Key('quoteCouponPicker')), 'teamn');
    await t.pumpAndSettle();
    expect(_option('TEAMN10'), findsOneWidget);
    expect(_option('BRIDE15'), findsNothing);

    await t.enterText(find.byKey(const Key('quoteCouponPicker')), '5%');
    await t.pumpAndSettle();
    expect(_option('BRIDE15'), findsOneWidget, reason: '15%');
    expect(_option('FEST5'), findsOneWidget, reason: '5%');
    expect(_option('TEAMN10'), findsNothing);
  });

  testWidgets('picking a coupon applies it to the quote; removing it brings the dropdown back', (t) async {
    await _pump(t);
    await _open(t);
    await t.tap(_option('BRIDE15'));
    await t.pumpAndSettle();
    final applied = find.byKey(const Key('quoteCouponApplied'));
    expect(applied, findsOneWidget);
    expect(find.descendant(of: applied, matching: find.textContaining('BRIDE15 · 15% off the package')), findsOneWidget);
    expect(find.textContaining('Coupon BRIDE15 applied'), findsOneWidget, reason: 'the toast');
    expect(find.byKey(const Key('quoteCouponPicker')), findsNothing);

    await t.tap(find.descendant(of: applied, matching: find.byIcon(Icons.close_rounded)));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('quoteCouponApplied')), findsNothing);
    expect(find.byKey(const Key('quoteCouponPicker')), findsOneWidget);
  });

  testWidgets('no active coupons yet says where to add them', (t) async {
    await _pump(t, coupons: () async => const []);
    expect(find.byKey(const Key('quoteCouponNone')), findsOneWidget);
    expect(find.text('No active coupons yet — add one in Services → Coupons'), findsOneWidget);
  });

  testWidgets('when the coupons cannot be loaded, typing a code + Apply is still there', (t) async {
    await _pump(t, coupons: () async => throw Exception('offline'));
    expect(find.byKey(const Key('quoteCouponPicker')), findsNothing);
    expect(find.byKey(const Key('quoteCouponInput')), findsOneWidget);
    expect(find.text('Apply'), findsOneWidget);
  });

  testWidgets('on a phone the dropdown fits and opens without overflow', (t) async {
    await _pump(t, size: const Size(390, 3400));
    expect(t.takeException(), isNull);
    await _open(t);
    expect(_option('FEST5'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
