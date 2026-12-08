/// Km driven over a date range, from GET /fleet/manager/km-report.
class KmReport {
  final double totalKm;
  final int trips;

  /// Completed trips in the range without both odometer readings.
  final int untrackedTrips;
  final double avgKmPerTrip;
  final List<KmByDriver> drivers; // most km first
  final List<KmByVehicle> vehicles; // most km first
  final List<KmTrip> tripList; // newest first

  /// What the fleet spent in the same dates (approved bills; waiting ones apart).
  final KmExpenses expenses;

  const KmReport({
    required this.totalKm,
    required this.trips,
    required this.untrackedTrips,
    required this.avgKmPerTrip,
    required this.drivers,
    required this.vehicles,
    required this.tripList,
    this.expenses = const KmExpenses(),
  });

  factory KmReport.fromJson(Map<String, dynamic> json) {
    final t = json['totals'] as Map<String, dynamic>? ?? const {};
    List<T> list<T>(String key, T Function(Map<String, dynamic>) f) =>
        ((json[key] as List?) ?? const [])
            .map((e) => f(e as Map<String, dynamic>))
            .toList();
    return KmReport(
      totalKm: _d(t['km']),
      trips: (t['trips'] as num?)?.toInt() ?? 0,
      untrackedTrips: (t['untrackedTrips'] as num?)?.toInt() ?? 0,
      avgKmPerTrip: _d(t['avgKmPerTrip']),
      drivers: list('drivers', KmByDriver.fromJson),
      vehicles: list('vehicles', KmByVehicle.fromJson),
      tripList: list('trips', KmTrip.fromJson),
      expenses: KmExpenses.fromJson(t['expenses']),
    );
  }
}

/// The fleet's bills in the report's dates (backend utils/fleetExpenseTotals.js): approved ones count, as in the books; [pendingAmount]
/// is what still waits for approval (not in [total]); rejected bills never count.
class KmExpenses {
  final double total;
  final int count;

  /// ₹ per km driven (all approved bills ÷ km); null with no km or no spend.
  final double? perKm;
  final List<KmExpenseCategory> byCategory; // biggest first
  final double pendingAmount;
  final int pendingCount;
  const KmExpenses({this.total = 0, this.count = 0, this.perKm, this.byCategory = const [], this.pendingAmount = 0, this.pendingCount = 0});

  factory KmExpenses.fromJson(Object? raw) {
    if (raw is! Map) return const KmExpenses();
    final p = raw['pending'] is Map ? raw['pending'] as Map : const {};
    return KmExpenses(
      total: _d(raw['total']),
      count: (raw['count'] as num?)?.toInt() ?? 0,
      perKm: (raw['perKm'] as num?)?.toDouble(),
      byCategory: [
        for (final c in (raw['byCategory'] as List?) ?? const [])
          if (c is Map) KmExpenseCategory(c['category'] as String? ?? '', c['label'] as String? ?? '', _d(c['amount']), (c['count'] as num?)?.toInt() ?? 0, _d(c['pct'])),
      ],
      pendingAmount: _d(p['amount']),
      pendingCount: (p['count'] as num?)?.toInt() ?? 0,
    );
  }
}

class KmExpenseCategory {
  final String category;
  final String label;
  final double amount;
  final int count;
  final double pct;
  const KmExpenseCategory(this.category, this.label, this.amount, this.count, this.pct);
}

class KmByDriver {
  final String driverId;
  final String name;
  final int trips;
  final double km;

  /// The driver's approved bills in the range (fuel, food, toll…, an outsourced driver's pay).
  final double expenses;
  const KmByDriver(this.driverId, this.name, this.trips, this.km, [this.expenses = 0]);

  factory KmByDriver.fromJson(Map<String, dynamic> j) => KmByDriver(
        j['driverId'] as String? ?? '',
        j['name'] as String? ?? '',
        (j['trips'] as num?)?.toInt() ?? 0,
        _d(j['km']),
        _d(j['expenses']),
      );
}

class KmByVehicle {
  final String vehicleId;
  final String name;
  final String registrationNumber;
  final int trips;
  final double km;

  /// Fuel bought for this vehicle in the same range (approved bills), and ₹ per km from it.
  final double fuelSpend;
  final double? costPerKm;

  /// All the vehicle's approved bills in the range (fuel, service, toll…).
  final double expenses;
  const KmByVehicle(this.vehicleId, this.name, this.registrationNumber,
      this.trips, this.km, this.fuelSpend, this.costPerKm, [this.expenses = 0]);

  factory KmByVehicle.fromJson(Map<String, dynamic> j) => KmByVehicle(
        j['vehicleId'] as String? ?? '',
        j['name'] as String? ?? '',
        j['registrationNumber'] as String? ?? '',
        (j['trips'] as num?)?.toInt() ?? 0,
        _d(j['km']),
        _d(j['fuelSpend']),
        (j['costPerKm'] as num?)?.toDouble(),
        _d(j['expenses']),
      );
}

class KmTrip {
  final String bookingNumber;
  final String customerName;
  final String driverName;
  final String vehicleName;
  final String registrationNumber;
  final double startKm;
  final double endKm;
  final double km;
  final DateTime? completedAt;
  const KmTrip({
    required this.bookingNumber,
    required this.customerName,
    required this.driverName,
    required this.vehicleName,
    required this.registrationNumber,
    required this.startKm,
    required this.endKm,
    required this.km,
    this.completedAt,
  });

  factory KmTrip.fromJson(Map<String, dynamic> j) => KmTrip(
        bookingNumber: j['bookingNumber'] as String? ?? '',
        customerName: j['customerName'] as String? ?? '',
        driverName: j['driverName'] as String? ?? '',
        vehicleName: j['vehicleName'] as String? ?? '',
        registrationNumber: j['registrationNumber'] as String? ?? '',
        startKm: _d(j['startKm']),
        endKm: _d(j['endKm']),
        km: _d(j['km']),
        completedAt: j['completedAt'] is String
            ? DateTime.tryParse(j['completedAt'] as String)?.toLocal()
            : null,
      );
}

double _d(dynamic v) => (v as num?)?.toDouble() ?? 0;
