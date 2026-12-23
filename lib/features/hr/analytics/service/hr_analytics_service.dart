import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:nizan_crm/providers/dio_provider.dart';
import 'package:nizan_crm/core/error/errors.dart';

class DeptCount {
  final String department;
  final int count;
  const DeptCount(this.department, this.count);
}

class HrAnalyticsSummary {
  final int active;
  final int inactive;
  final int total;
  final List<DeptCount> byDepartment;
  final int newHiresThisMonth;
  final int onboardingInProgress;
  final int exitsInProgress;
  final int pendingApprovals;
  final int pendingLeave;
  final int openGrievances;

  const HrAnalyticsSummary({
    this.active = 0,
    this.inactive = 0,
    this.total = 0,
    this.byDepartment = const [],
    this.newHiresThisMonth = 0,
    this.onboardingInProgress = 0,
    this.exitsInProgress = 0,
    this.pendingApprovals = 0,
    this.pendingLeave = 0,
    this.openGrievances = 0,
  });

  factory HrAnalyticsSummary.fromJson(Map<String, dynamic> j) {
    int i(dynamic v) => (v as num?)?.toInt() ?? 0;
    final hc = (j['headcount'] as Map<String, dynamic>?) ?? const {};
    final depts = (j['byDepartment'] as List?) ?? const [];
    return HrAnalyticsSummary(
      active: i(hc['active']),
      inactive: i(hc['inactive']),
      total: i(hc['total']),
      byDepartment: depts
          .map((e) => DeptCount((e as Map)['department'] as String? ?? 'Unassigned', i(e['count'])))
          .toList(),
      newHiresThisMonth: i(j['newHiresThisMonth']),
      onboardingInProgress: i(j['onboardingInProgress']),
      exitsInProgress: i(j['exitsInProgress']),
      pendingApprovals: i(j['pendingApprovals']),
      pendingLeave: i(j['pendingLeave']),
      openGrievances: i(j['openGrievances']),
    );
  }
}

class HrAnalyticsService {
  final Dio _dio;
  HrAnalyticsService(this._dio);

  Future<HrAnalyticsSummary> getSummary() async {
    try {
      final res = await _dio.get('/hr-analytics/summary');
      return HrAnalyticsSummary.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw AppException(e, action: 'load HR analytics');
    }
  }
}

final hrAnalyticsServiceProvider =
    Provider<HrAnalyticsService>((ref) => HrAnalyticsService(ref.watch(dioProvider)));

final hrAnalyticsSummaryProvider =
    FutureProvider<HrAnalyticsSummary>((ref) => ref.watch(hrAnalyticsServiceProvider).getSummary());

// ── Recruitment & retention metrics (HR metrics guide v1.0) ──

class MetricRecord {
  final String name;
  final String detail;
  final String value;
  const MetricRecord(this.name, this.detail, this.value);
}

class HrMetric {
  final String key;
  final String label;
  final String unit;
  final double? value;
  final double? target;
  final String? better; // 'lower' | 'higher'
  final String status; // met | missed | nodata | info
  final int sample;
  final String note;
  final List<MetricRecord> records;

  const HrMetric({
    required this.key,
    required this.label,
    required this.unit,
    this.value,
    this.target,
    this.better,
    this.status = 'nodata',
    this.sample = 0,
    this.note = '',
    this.records = const [],
  });

  factory HrMetric.fromJson(Map<String, dynamic> j) {
    String s(dynamic v) => v?.toString() ?? '';
    return HrMetric(
      key: s(j['key']),
      label: s(j['label']),
      unit: s(j['unit']),
      value: (j['value'] as num?)?.toDouble(),
      target: (j['target'] as num?)?.toDouble(),
      better: j['better'] as String?,
      status: s(j['status']).isEmpty ? 'nodata' : s(j['status']),
      sample: (j['sample'] as num?)?.toInt() ?? 0,
      note: s(j['note']),
      records: ((j['records'] as List?) ?? const [])
          .map((r) => MetricRecord(s((r as Map)['name']), s(r['detail']), s(r['value'])))
          .toList(),
    );
  }
}

class HrMetricsQuery {
  final String period; // week | month | ytd
  final String department;
  const HrMetricsQuery({this.period = 'month', this.department = ''});

  @override
  bool operator ==(Object other) => other is HrMetricsQuery && other.period == period && other.department == department;
  @override
  int get hashCode => Object.hash(period, department);
}

extension HrMetricsApi on HrAnalyticsService {
  Future<List<HrMetric>> getMetrics(HrMetricsQuery q) async {
    try {
      final res = await _dio.get('/hr-analytics/metrics', queryParameters: {
        'period': q.period,
        if (q.department.isNotEmpty) 'department': q.department,
      });
      final list = ((res.data as Map<String, dynamic>)['metrics'] as List?) ?? const [];
      return list.map((e) => HrMetric.fromJson(e as Map<String, dynamic>)).toList();
    } catch (e) {
      throw AppException(e, action: 'load HR metrics');
    }
  }
}

final hrMetricsProvider = FutureProvider.family<List<HrMetric>, HrMetricsQuery>(
    (ref, q) => ref.watch(hrAnalyticsServiceProvider).getMetrics(q));

// ── Saved snapshots (weekly / monthly) and the two-period alert ──

class MetricFlag {
  final String key;
  final String label;
  final String unit;
  final double? value;
  final double? previousValue;
  const MetricFlag({required this.key, required this.label, required this.unit, this.value, this.previousValue});

  factory MetricFlag.fromJson(Map<String, dynamic> j) => MetricFlag(
        key: j['key']?.toString() ?? '',
        label: j['label']?.toString() ?? '',
        unit: j['unit']?.toString() ?? '',
        value: (j['value'] as num?)?.toDouble(),
        previousValue: (j['previousValue'] as num?)?.toDouble(),
      );
}

class MetricSnapshot {
  final String kind;
  final String periodKey;
  final String label;
  final List<HrMetric> metrics;
  final List<MetricFlag> flags;
  const MetricSnapshot({required this.kind, required this.periodKey, required this.label, this.metrics = const [], this.flags = const []});

  factory MetricSnapshot.fromJson(Map<String, dynamic> j) => MetricSnapshot(
        kind: j['kind']?.toString() ?? '',
        periodKey: j['periodKey']?.toString() ?? '',
        label: j['label']?.toString() ?? '',
        metrics: ((j['metrics'] as List?) ?? const []).map((e) => HrMetric.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
        flags: ((j['flags'] as List?) ?? const []).map((e) => MetricFlag.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      );
}

class MetricSnapshots {
  final List<MetricSnapshot> snapshots; // newest first
  final List<MetricFlag> flags; // of the newest
  const MetricSnapshots({this.snapshots = const [], this.flags = const []});
}

extension HrSnapshotsApi on HrAnalyticsService {
  Future<MetricSnapshots> getSnapshots({String kind = 'month'}) async {
    try {
      final res = await _dio.get('/hr-analytics/metrics/snapshots', queryParameters: {'kind': kind, 'limit': 12});
      final d = res.data as Map<String, dynamic>;
      return MetricSnapshots(
        snapshots: ((d['snapshots'] as List?) ?? const []).map((e) => MetricSnapshot.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
        flags: ((d['flags'] as List?) ?? const []).map((e) => MetricFlag.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      );
    } catch (e) {
      throw AppException(e, action: 'load saved HR metrics');
    }
  }

  /// Saves (or recalculates) the snapshot of the last complete week / month.
  Future<bool> saveSnapshot(String kind) async {
    try {
      final res = await _dio.post('/hr-analytics/metrics/snapshots', data: {'kind': kind});
      return (res.data as Map<String, dynamic>)['created'] == true;
    } catch (e) {
      throw AppException(e, action: 'save HR metrics');
    }
  }
}

final hrMetricSnapshotsProvider =
    FutureProvider.family<MetricSnapshots, String>((ref, kind) => ref.watch(hrAnalyticsServiceProvider).getSnapshots(kind: kind));
