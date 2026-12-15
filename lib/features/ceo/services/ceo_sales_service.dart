import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:intl/intl.dart';

import 'package:nizan_crm/core/error/errors.dart';
import 'package:nizan_crm/core/utils/report_range.dart';
import 'package:nizan_crm/features/ceo/data/ceo_sales_models.dart';
import 'package:nizan_crm/providers/dio_provider.dart';

/// The CEO's sales dashboard (backend /api/ceo/sales). Read-only.
class CeoSalesService {
  CeoSalesService(this._dio);
  final Dio _dio;

  static final _ymd = DateFormat('yyyy-MM-dd');

  Map<String, dynamic> _map(Response<dynamic> r) => Map<String, dynamic>.from(r.data as Map);

  // the filters go as repeated parameters (place[]=a&place[]=b), so a place with a comma in it stays one place
  static final _repeat = Options(listFormat: ListFormat.multi);

  /// The Overview for [period] (the server's default: this week), narrowed by [filter].
  Future<CeoSalesOverview> overview({SalesFilter filter = const SalesFilter(), SalesPeriod period = SalesPeriod.week}) async {
    try {
      return CeoSalesOverview.fromJson(
        _map(await _dio.get('/ceo/sales', queryParameters: {...period.toQuery(), ...filter.toQuery()}, options: _repeat)),
      );
    } catch (e) {
      throw AppException(e, action: 'load the sales dashboard');
    }
  }

  /// The Overview after the user's mockup (2026-12-08) for [period], narrowed by [filter].
  Future<CeoSalesSummary> summary({SalesFilter filter = const SalesFilter(), SalesPeriod period = SalesPeriod.month}) async {
    try {
      return CeoSalesSummary.fromJson(
        _map(await _dio.get('/ceo/sales/summary', queryParameters: {...period.toQuery(), ...filter.toQuery()}, options: _repeat)),
      );
    } catch (e) {
      throw AppException(e, action: 'load the sales overview');
    }
  }

  /// The reports for [period] (the dashboard's one period) — or over [range] (null = the server's default: the last six months) —
  /// narrowed by [filter].
  Future<CeoSalesReports> reports({SalesPeriod? period, ReportRange? range, SalesFilter filter = const SalesFilter()}) async {
    try {
      final from = range?.from, to = range?.to;
      return CeoSalesReports.fromJson(
        _map(
          await _dio.get(
            '/ceo/sales/reports',
            queryParameters: {
              if (period != null) ...period.toQuery(),
              if (period == null) 'from': ?(from == null ? null : _ymd.format(from)),
              if (period == null) 'to': ?(to == null ? null : _ymd.format(to)),
              ...filter.toQuery(),
            },
            options: _repeat,
          ),
        ),
      );
    } catch (e) {
      throw AppException(e, action: 'load the sales reports');
    }
  }

  /// What the filters can offer: places, sources, salespeople, event types, priorities.
  Future<SalesFilterOptions> options() async {
    try {
      return SalesFilterOptions.fromJson(_map(await _dio.get('/ceo/sales/options')));
    } catch (e) {
      throw AppException(e, action: 'load the filter choices');
    }
  }
}

final ceoSalesServiceProvider = Provider<CeoSalesService>((ref) => CeoSalesService(ref.watch(dioProvider)));

/// The CEO's filters — both tabs, kept while the app is open.
final ceoSalesFilterProvider = StateProvider<SalesFilter>((ref) => const SalesFilter());

/// The dashboard's period — one for all three tabs (this month until the CEO picks another, as the mockup).
final ceoSalesPeriodProvider = StateProvider<SalesPeriod>((ref) => SalesPeriod.month);

/// The Overview (the mockup): KPIs, leads vs conversions, revenue, the four lead sources, insights.
final ceoSalesSummaryProvider = FutureProvider.autoDispose<CeoSalesSummary>(
  (ref) =>
      ref.watch(ceoSalesServiceProvider).summary(filter: ref.watch(ceoSalesFilterProvider), period: ref.watch(ceoSalesPeriodProvider)),
  retry: (_, _) => null,
);

final ceoSalesOverviewProvider = FutureProvider.autoDispose<CeoSalesOverview>(
  (ref) =>
      ref.watch(ceoSalesServiceProvider).overview(filter: ref.watch(ceoSalesFilterProvider), period: ref.watch(ceoSalesPeriodProvider)),
  retry: (_, _) => null,
);

final ceoSalesOptionsProvider = FutureProvider.autoDispose<SalesFilterOptions>(
  (ref) => ref.watch(ceoSalesServiceProvider).options(),
  retry: (_, _) => null,
);

/// Lead Analytics' sources and lead times, Revenue Analytics' team, regions and event days — for the dashboard's period.
final ceoSalesReportsProvider = FutureProvider.autoDispose<CeoSalesReports>(
  (ref) => ref.watch(ceoSalesServiceProvider).reports(period: ref.watch(ceoSalesPeriodProvider), filter: ref.watch(ceoSalesFilterProvider)),
  retry: (_, _) => null,
);
