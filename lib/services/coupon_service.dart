import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nizan_crm/core/error/errors.dart';
import '../providers/dio_provider.dart';

/// A coupon made in Services → Coupons: a % off the package price, applied
/// by Sales in Quotes (add-ons and travel stay full price).
class Coupon {
  final String id;
  final String code;
  final double percent;
  final String description;
  final String status;

  const Coupon({
    required this.id,
    required this.code,
    required this.percent,
    this.description = '',
    this.status = 'active',
  });

  bool get active => status == 'active';

  /// "10%" / "12.5%"
  String get percentText =>
      '${percent == percent.roundToDouble() ? percent.round() : percent}%';

  factory Coupon.fromJson(Map<String, dynamic> j) => Coupon(
        id: (j['_id'] ?? j['id'] ?? '').toString(),
        code: (j['code'] ?? '').toString(),
        percent: (j['percent'] as num?)?.toDouble() ?? 0,
        description: (j['description'] ?? '').toString(),
        status: (j['status'] ?? 'active').toString(),
      );
}

final couponServiceProvider = Provider<CouponService>((ref) => CouponService(ref.watch(dioProvider)));

/// Every coupon (Services → Coupons).
final couponsProvider = FutureProvider.autoDispose<List<Coupon>>(
  (ref) => ref.watch(couponServiceProvider).list(),
);

/// Only the active ones (what Sales can apply in Quotes).
final activeCouponsProvider = FutureProvider.autoDispose<List<Coupon>>(
  (ref) => ref.watch(couponServiceProvider).list(activeOnly: true),
);

class CouponService {
  final Dio _dio;
  CouponService(this._dio);

  Future<List<Coupon>> list({bool activeOnly = false}) async {
    try {
      final res = await _dio.get('/coupons', queryParameters: {if (activeOnly) 'active': 1});
      return [
        for (final c in (res.data as List? ?? const [])) Coupon.fromJson((c as Map).cast<String, dynamic>()),
      ];
    } catch (e) {
      throw AppException(e, action: 'load coupons');
    }
  }

  Future<Coupon> save({
    String? id,
    required String code,
    required double percent,
    required String description,
    required String status,
  }) async {
    try {
      final data = {'code': code, 'percent': percent, 'description': description, 'status': status};
      final res = id == null || id.isEmpty
          ? await _dio.post('/coupons', data: data)
          : await _dio.put('/coupons/$id', data: data);
      return Coupon.fromJson((res.data as Map).cast<String, dynamic>());
    } catch (e) {
      throw AppException(e, action: 'save the coupon');
    }
  }

  Future<void> delete(String id) async {
    try {
      await _dio.delete('/coupons/$id');
    } catch (e) {
      throw AppException(e, action: 'delete the coupon');
    }
  }
}
