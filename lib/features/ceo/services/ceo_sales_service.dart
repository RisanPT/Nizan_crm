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

  /// The reports over [range] (null = the server's default: the last six months), narrowed by [filter].
  Future<CeoSalesReports> reports({ReportRange? range, SalesFilter filter = const SalesFilter()}) async {
    try {
      final from = range?.from, to = range?.to;
      return CeoSalesReports.fromJson(
        _map(
          await _dio.get(
            '/ceo/sales/reports',
            queryParameters: {
              'from': ?(from == null ? null : _ymd.format(from)),
              'to': ?(to == null ? null : _ymd.format(to)),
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

/// The Overview's period (this week until the CEO picks another).
final ceoSalesPeriodProvider = StateProvider<SalesPeriod>((ref) => SalesPeriod.week);

final ceoSalesOverviewProvider = FutureProvider.autoDispose<CeoSalesOverview>(
  (ref) =>
      ref.watch(ceoSalesServiceProvider).overview(filter: ref.watch(ceoSalesFilterProvider), period: ref.watch(ceoSalesPeriodProvider)),
  retry: (_, _) => null,
);

final ceoSalesOptionsProvider = FutureProvider.autoDispose<SalesFilterOptions>(
  (ref) => ref.watch(ceoSalesServiceProvider).options(),
  retry: (_, _) => null,
);

/// The dates the Reports tab is for (null = the last six months, the server's default).
final ceoSalesRangeProvider = StateProvider<ReportRange?>((ref) => null);

final ceoSalesReportsProvider = FutureProvider.autoDispose<CeoSalesReports>(
  (ref) => ref.watch(ceoSalesServiceProvider).reports(range: ref.watch(ceoSalesRangeProvider), filter: ref.watch(ceoSalesFilterProvider)),
  retry: (_, _) => null,
);
