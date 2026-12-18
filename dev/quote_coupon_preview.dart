// DEV ONLY — a stand-alone preview of Quotes and Services → Coupons with
// made-up sample data: no backend, no login, nothing is saved or sent.
//   flutter build web -t dev/quote_coupon_preview.dart -o build/quote_coupon_preview
//   node dev/serve_static.mjs build/quote_coupon_preview 5193
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/core/models/addon_service.dart';
import 'package:nizan_crm/core/models/district.dart';
import 'package:nizan_crm/core/models/service_package.dart';
import 'package:nizan_crm/core/theme/app_theme.dart';
import 'package:nizan_crm/features/sales/presentation/screens/quote_builder_tab.dart';
import 'package:nizan_crm/presentation/screens/coupons_management_screen.dart';
import 'package:nizan_crm/services/addon_service_service.dart';
import 'package:nizan_crm/services/coupon_service.dart';
import 'package:nizan_crm/services/district_service.dart';
import 'package:nizan_crm/services/package_service.dart';

class _FakeCoupons extends CouponService {
  _FakeCoupons() : super(Dio());
  final _items = <Coupon>[
    const Coupon(id: 'c1', code: 'TEAMN10', percent: 10, description: 'December wedding offer'),
    const Coupon(id: 'c3', code: 'ROYAL20', percent: 20, packageIds: ['aaaaaaaaaaaaaaaaaaaaaaa1']),
    const Coupon(id: 'c2', code: 'OLDDEAL', percent: 15, status: 'inactive'),
  ];

  @override
  Future<List<Coupon>> list({bool activeOnly = false}) async =>
      activeOnly ? _items.where((c) => c.active).toList() : List.of(_items);

  @override
  Future<Coupon> save({
    String? id,
    required String code,
    required double percent,
    required String description,
    required String status,
    List<String> packageIds = const [],
  }) async {
    final c = Coupon(id: id ?? 'n${_items.length}', code: code, percent: percent, description: description, status: status, packageIds: packageIds);
    _items.removeWhere((x) => x.id == c.id);
    _items.insert(0, c);
    return c;
  }

  @override
  Future<void> delete(String id) async => _items.removeWhere((x) => x.id == id);
}

final _packages = [
  ServicePackage.fromJson({'_id': 'aaaaaaaaaaaaaaaaaaaaaaa1', 'name': 'Team N Royal', 'price': 50000, 'advanceAmount': 10000, 'description': 'Signature bridal look'}),
  ServicePackage.fromJson({'_id': 'aaaaaaaaaaaaaaaaaaaaaaa2', 'name': 'Airbrush', 'price': 35000, 'advanceAmount': 5000, 'description': 'HD airbrush finish'}),
];

void main() {
  runApp(ProviderScope(
    overrides: [
      couponServiceProvider.overrideWithValue(_FakeCoupons()),
      packagesProvider.overrideWith((ref) async => _packages),
      addonServicesProvider.overrideWith((ref) async => const <AddonService>[]),
      districtsProvider.overrideWith((ref) async => [District.fromJson({'_id': 'd1', 'name': 'Ernakulam'})]),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const _Preview(),
    ),
  ));
}

class _Preview extends StatelessWidget {
  const _Preview();

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('PREVIEW · sample data only'),
            bottom: const TabBar(tabs: [Tab(text: 'Quotes'), Tab(text: 'Services → Coupons')]),
          ),
          body: TabBarView(children: [
            QuoteBuilderTab(onCreateInvoice: (_, _, _, _) {}),
            const Padding(padding: EdgeInsets.all(24), child: CouponsManagementScreen()),
          ]),
        ),
      );
}
