// Fixed people, logins and bookings shared by several desktop goldens. Every date is in November 2025 (or earlier), so a screen
// that compares dates with the real today always sees them as past. Times carry no "Z": they read as local time, so the goldens do
// not depend on the machine's time zone.
import 'dart:async';

import 'package:nizan_crm/core/models/auth_session.dart';
import 'package:nizan_crm/core/models/employee.dart';
import 'package:nizan_crm/features/bookings/controllers/booking_provider.dart';
import 'package:nizan_crm/features/bookings/data/booking.dart';
import 'package:nizan_crm/features/fleet/data/vehicle.dart';

/// The admin login (employee e0, so HR's "Me" tab shows too).
const adminSession = AuthSession(token: 't', userId: 'u0', name: 'Admin', email: 'admin@example.com', role: 'admin', employeeId: 'e0');
const accountsSession = AuthSession(
  token: 't',
  userId: 'u2',
  name: 'Accounts',
  email: 'accounts@example.com',
  role: 'accounts',
  employeeId: 'e9',
);

Employee goldenEmployee(String id, String name, {String role = 'artist', String type = 'in-house'}) => Employee.fromJson({
  '_id': id,
  'name': name,
  'artistRole': role,
  'type': type,
  'status': 'active',
  'phone': '9895000${id.codeUnits.last % 10}${id.length}1',
});

final goldenArtists = [
  goldenEmployee('a1', 'Nihala P T'),
  goldenEmployee('a2', 'Anu Krishna'),
  goldenEmployee('a3', 'Fida Fathima'),
  goldenEmployee('a4', 'Shahana K'),
];

final goldenDrivers = [goldenEmployee('d1', 'Ravi', role: 'driver'), goldenEmployee('d2', 'Suresh', role: 'driver')];

final goldenVehicles = [
  Vehicle.fromJson({
    '_id': 'v1',
    'name': 'Innova Crysta',
    'registrationNumber': 'KL 11 AB 1234',
    'fuelType': 'diesel',
    'status': 'running',
  }),
  Vehicle.fromJson({'_id': 'v2', 'name': 'Ertiga', 'registrationNumber': 'KL 10 CD 5678', 'fuelType': 'petrol', 'status': 'running'}),
];

Map<String, dynamic> _staff(String id, String name, String role) => {
  'employeeId': id,
  'artistName': name,
  'role': role == 'lead' ? 'Lead Artist' : 'Assistant',
  'roleType': role,
};

/// One booking on [day] (yyyy-MM-dd), [from]–[to] local time.
Booking goldenBooking(
  String id,
  String number,
  String customer,
  String day, {
  String from = '09:00',
  String to = '12:00',
  String status = 'confirmed',
  String service = 'Bridal Makeup',
  double total = 45000,
  double advance = 6750,
  String place = 'Kozhikode',
  String driverId = '',
  String vehicleId = '',
  List<Map<String, dynamic>> staff = const [],
}) => Booking.fromJson({
  '_id': id,
  'bookingNumber': number,
  'customerName': customer,
  'phone': '9895012345',
  'email': '${customer.split(' ').first.toLowerCase()}@example.com',
  'status': status,
  'service': service,
  'totalPrice': total,
  'advanceAmount': advance,
  'address': '$place, Kerala',
  'district': place,
  'region': place,
  'selectedDates': [day],
  'bookingDate': '${day}T$from:00',
  'serviceStart': '${day}T$from:00',
  'serviceEnd': '${day}T$to:00',
  'createdAt': '2025-08-12T11:30:00',
  'driverId': driverId,
  'vehicleId': vehicleId,
  'assignedStaff': staff,
  'bookingItems': [
    {
      'packageId': 'pk1',
      'service': service,
      'eventSlot': 'morning',
      'selectedDates': [day],
      'totalPrice': total,
      'advanceAmount': advance,
      'startTime': from,
      'endTime': to,
      'assignedStaff': staff,
    },
  ],
});

/// A month of works (November 2025) with artists, drivers and a few statuses.
final List<Booking> goldenBookings = [
  goldenBooking(
    'b1',
    'BK-1001',
    'Amina Kareem',
    '2025-11-17',
    staff: [_staff('a1', 'Nihala P T', 'lead'), _staff('a2', 'Anu Krishna', 'assistant')],
    driverId: 'd1',
    vehicleId: 'v1',
  ),
  goldenBooking(
    'b2',
    'BK-1002',
    'Fathima Rinsha',
    '2025-11-17',
    from: '14:00',
    to: '18:00',
    place: 'Malappuram',
    service: 'Reception Look',
    total: 28000,
    advance: 4200,
    staff: [_staff('a3', 'Fida Fathima', 'lead')],
  ),
  goldenBooking(
    'b3',
    'BK-1003',
    'Sneha Joseph',
    '2025-11-18',
    place: 'Thrissur',
    service: 'Christian Bridal',
    total: 52000,
    advance: 7800,
    staff: [_staff('a4', 'Shahana K', 'lead')],
    driverId: 'd2',
    vehicleId: 'v2',
  ),
  goldenBooking(
    'b4',
    'BK-1004',
    'Devika Nair',
    '2025-11-19',
    from: '06:00',
    to: '10:00',
    place: 'Kochi',
    service: 'Hindu Bridal',
    total: 61000,
    advance: 9150,
    status: 'pending',
  ),
  goldenBooking(
    'b5',
    'BK-1005',
    'Ashna Basheer',
    '2025-11-20',
    place: 'Wayanad',
    service: 'Engagement Look',
    total: 18000,
    advance: 2700,
    staff: [_staff('a1', 'Nihala P T', 'lead')],
  ),
  goldenBooking(
    'b6',
    'BK-1006',
    'Riya Thomas',
    '2025-11-22',
    from: '15:00',
    to: '19:00',
    place: 'Kottayam',
    service: 'Party Makeup',
    total: 9500,
    advance: 1425,
    status: 'completed',
    staff: [_staff('a2', 'Anu Krishna', 'lead')],
  ),
  goldenBooking(
    'b7',
    'BK-1007',
    'Meera Menon',
    '2025-11-23',
    place: 'Kannur',
    service: 'Hindu Bridal',
    total: 58000,
    advance: 8700,
    staff: [_staff('a3', 'Fida Fathima', 'lead'), _staff('a4', 'Shahana K', 'assistant')],
    driverId: 'd1',
    vehicleId: 'v1',
  ),
];

/// The bookings store with a fixed list (no server).
class GoldenBookings extends BookingNotifier {
  GoldenBookings([List<Booking>? list]) : list = list ?? goldenBookings;
  final List<Booking> list;
  @override
  FutureOr<List<Booking>> build() => list;
}
