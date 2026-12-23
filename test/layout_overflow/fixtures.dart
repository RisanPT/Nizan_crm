// Fake API answers for the phone layout audit: long Kerala names, lakh-sized
// ₹ amounts and long place names, so text that can overflow does.
import 'package:dio/dio.dart';

// ── Words ─────────────────────────────────────────────────────────────────────

const clientNames = [
  'Sreelakshmi Unnikrishnan Nair',
  'Fathima Nasreen Abdul Rahman',
  'Anjali Krishnakumar Menon Pillai',
  'Aiswarya Gopalakrishnan Namboothiri',
  'Mariya Thresia Kunjumon Varghese',
  'Haritha Balachandran Kurup',
];

const artistNames = [
  'Fathimathul Shifana Kunhimoideen',
  'Devika Radhakrishnan Warrier',
  'Ayisha Nourin Puthanpurayil',
];

const places = [
  'Thiruvananthapuram (Kazhakkoottam Technopark Phase III)',
  'Kodungallur, Thrissur – Sree Kurumba Bhagavathy Temple Auditorium',
  'Perinthalmanna, Malappuram – Al Saj Convention Centre',
  'Kanjirappally, Kottayam – St. Dominic\'s Cathedral Parish Hall',
];

const services = [
  'Premium HD Bridal Makeup with Saree Draping & Hairdo',
  'Airbrush Muhurtham + Reception Look (Two Looks Package)',
  'Engagement / Mehendi Party Makeup – Signature',
];

// ── Dates ─────────────────────────────────────────────────────────────────────

final _now = DateTime.now();
DateTime _day(int offset) => DateTime(_now.year, _now.month, _now.day + offset);
String ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String iso(int dayOffset, {int hour = 9, int minute = 30}) {
  final d = _day(dayOffset);
  return DateTime(
    d.year,
    d.month,
    d.day,
    hour,
    minute,
  ).toUtc().toIso8601String();
}

String _month() => '${_now.year}-${_now.month.toString().padLeft(2, '0')}';

// ── Shared records ────────────────────────────────────────────────────────────

Map<String, dynamic> employee(int i) => {
  '_id': 'e$i',
  'name': i == 1
      ? 'Sreelakshmi Unnikrishnan Nair'
      : artistNames[i % artistNames.length],
  'email': 'artist$i.longaddress@teamnmakeovers.com',
  'phone': '+91 98470 1234$i',
  'type': 'artist',
  'artistRole': i.isEven ? 'artist' : 'assistant',
  'specialization': 'Senior Bridal MUA & Hairstylist (Airbrush, HD)',
  'role': 'Senior Bridal Makeup Artist & Trainer',
  'department': 'Bridal Styling & Makeup Operations',
  'status': 'active',
  'works': ['Airbrush', 'HD', 'Saree draping', 'Hairdo'],
  'regionName': 'Malabar (Kozhikode – Kannur – Kasaragod)',
  'employeeCode': 'NZ-10$i',
  'dateOfJoining': '2023-06-1${i % 9}T00:00:00.000Z',
  'profileImage': '',
};

List<Map<String, dynamic>> employees() => [
  for (var i = 1; i <= 4; i++) employee(i),
];

Map<String, dynamic> staff(int i) => {
  'employeeId': 'e$i',
  'artistName': artistNames[i % artistNames.length],
  'role': i == 1 ? 'Lead Artist' : 'Assistant',
  'roleType': i == 1 ? 'lead' : 'assistant',
  'specialization': 'Senior Bridal MUA',
  'works': ['Makeup', 'Hair', 'Draping'],
  'phone': '+91 98470 1234$i',
  'type': 'artist',
};

const _statuses = [
  'confirmed',
  'pending',
  'completed',
  'cancelled',
  'confirmed',
  'pending',
];

Map<String, dynamic> booking(int i, {int dayOffset = 0, String? status}) {
  final day = ymd(_day(dayOffset));
  final service = services[i % services.length];
  return {
    '_id': 'b$i',
    'bookingNumber': 'TNM-2026-12-${1040 + i}',
    'customerName': clientNames[i % clientNames.length],
    'phone': '+91 98470 5${i}5${i}5',
    'secondaryContact': '+91 94470 0000$i',
    'email': 'bride$i.longaddress@gmail.com',
    'status': status ?? _statuses[i % _statuses.length],
    'service': service,
    'packageId': 'p${i % 3}',
    'totalPrice': 125000 + i * 17500,
    'advanceAmount': 18750,
    'collectedAmount': 62500,
    'discountAmount': 5000,
    'selectedDates': [day],
    'bookingDate': iso(dayOffset),
    'serviceStart': iso(dayOffset, hour: 5, minute: 30),
    'serviceEnd': iso(dayOffset, hour: 11),
    'createdAt': iso(-10 - i),
    'address': places[i % places.length],
    'mapUrl': 'https://maps.app.goo.gl/teamNvenue$i',
    'district': 'Thiruvananthapuram',
    'districtId': 'd1',
    'region': 'South Kerala (Thiruvananthapuram – Kollam)',
    'regionId': 'r1',
    'pincode': '695582',
    'eventSlot': 'Muhurtham 10:30 AM – Reception 7:00 PM',
    'workType': 'client',
    'culture': 'Hindu (Nair) – Kerala Kasavu Saree',
    'paymentMode': 'upi',
    'advanceStatus': 'verified',
    'createdByName': 'Fathima Nasreen Abdul Rahman',
    'salesPersonId': 'u1',
    'assignedStaff': [staff(1), staff(2)],
    'bookingItems': [
      {
        'packageId': 'p${i % 3}',
        'service': service,
        'eventSlot': 'Muhurtham 10:30 AM',
        'selectedDates': [day],
        'totalPrice': 125000 + i * 17500,
        'advanceAmount': 18750,
        'startTime': '05:30',
        'endTime': '11:00',
        'districtId': 'd1',
        'regionId': 'r1',
        'mapUrl': '',
        'outfitDetails':
            'Red & gold Kanjeevaram silk saree with temple jewellery',
        'staffInstructions':
            'Reach the bride\'s home by 5:15 AM; parking near the temple pond',
        'assignedStaff': [staff(1), staff(2)],
        'addons': [
          {
            'addonServiceId': 'a1',
            'service': 'Extra hairdo for bride\'s sister',
            'amount': 3500,
            'persons': 2,
          },
        ],
      },
    ],
    'addons': [
      {
        'addonServiceId': 'a1',
        'service': 'Extra hairdo for bride\'s sister',
        'amount': 3500,
        'persons': 2,
      },
    ],
  };
}

List<Map<String, dynamic>> bookings() => [
  for (var i = 0; i < 12; i++) booking(i, dayOffset: (i % 6) - 1),
];

Map<String, dynamic> lead(int i) => {
  '_id': 'l$i',
  'name': clientNames[i % clientNames.length],
  'phone': '+91 98470 6${i}6${i}6',
  'whatsapp': '+91 98470 6${i}6${i}6',
  'email': 'bride$i.longaddress@gmail.com',
  'source': ['Instagram', 'WhatsApp', 'Profile Awareness', 'Meta Ad'][i % 4],
  'status': [
    'New',
    'Contacted',
    'Follow Up',
    'Quotation Sent',
    'Booked',
    'Lost',
  ][i % 6],
  'priority': ['Hot', 'Warm', 'Cold'][i % 3],
  'eventType': 'Wedding (Muhurtham + Reception)',
  'eventDate': iso(30 + i),
  'enquiryDate': iso(-i),
  'leadDate': iso(-i),
  'followUpDate': iso(i - 2, hour: 15),
  'followUpCount': i,
  'location': places[i % places.length],
  'district': 'Thiruvananthapuram',
  'city': 'Kazhakkoottam',
  'budget': 125000,
  'budgetCurrency': 'INR',
  'remarks':
      'Wants airbrush for the muhurtham and a softer HD look for the reception; asked for a trial at the Kochi studio before confirming.',
  'createdByName': 'Fathima Nasreen Abdul Rahman',
  'assignedTo': 'u1',
  'createdAt': iso(-i),
  'updatedAt': iso(-i),
};

Map<String, dynamic> page(List<Object?> items) => {
  'items': items,
  'page': 1,
  'limit': 20,
  'totalItems': items.length,
  'totalPages': 1,
};

List<Map<String, dynamic>> packages() => [
  for (var i = 0; i < 3; i++)
    {
      '_id': 'p$i',
      'name': services[i],
      'price': 125000 + i * 25000,
      'advanceAmount': 18750,
      'description':
          'Includes trial, saree draping, hairdo with fresh flowers and touch-ups till the reception.',
    },
];

List<Map<String, dynamic>> districts() => [
  {
    '_id': 'd1',
    'name': 'Thiruvananthapuram',
    'status': 'active',
    'region': {'_id': 'r1', 'name': 'South Kerala'},
  },
  {
    '_id': 'd2',
    'name': 'Malappuram',
    'status': 'active',
    'region': {'_id': 'r2', 'name': 'Malabar'},
  },
];

List<Map<String, dynamic>> trials() => [
  for (var i = 0; i < 3; i++)
    {
      '_id': 't$i',
      'trialNumber': 'TR-2026-${300 + i}',
      'clientName': clientNames[(i + 2) % clientNames.length],
      'phone': '+91 98470 7${i}7${i}7',
      'trialDate': iso(i),
      'startTime': '14:30',
      'endTime': '16:00',
      'status': 'scheduled',
      'notes': 'Bride prefers a dewy finish; bring the airbrush kit',
      'assignedStaff': [staff(1)],
      'trialItems': [
        {
          'packageName': services[i],
          'lookLabel': 'Muhurtham look',
          'price': 3500,
        },
      ],
    },
];

Map<String, dynamic> collection(int i) => {
  '_id': 'c$i',
  'amount': 62500 + i * 1000,
  'status': ['pending', 'verified', 'rejected'][i % 3],
  'paymentMode': i.isEven ? 'upi' : 'cash',
  'date': iso(-i),
  'createdAt': iso(-i),
  'notes': 'Balance collected at the reception venue from the bride\'s father',
  'bookingId': {
    '_id': 'b$i',
    'bookingNumber': 'TNM-2026-12-${1040 + i}',
    'customerName': clientNames[i % clientNames.length],
    'service': services[i % services.length],
  },
  'employeeId': {'_id': 'e1', 'name': artistNames[i % artistNames.length]},
};

Map<String, dynamic> expense(int i) => {
  '_id': 'x$i',
  'amount': 1450 + i * 10,
  'status': ['pending', 'verified', 'rejected'][i % 3],
  'category': ['food', 'travel', 'accommodation'][i % 3],
  'workType': 'bridal',
  'date': iso(-i),
  'eventDate': iso(-i),
  'createdAt': iso(-i),
  'notes':
      'Auto rickshaw from Kazhakkoottam to the auditorium and back after the reception',
  'bookingId': {
    '_id': 'b$i',
    'bookingNumber': 'TNM-2026-12-${1040 + i}',
    'customerName': clientNames[i % clientNames.length],
  },
  'employeeId': {'_id': 'e1', 'name': artistNames[i % artistNames.length]},
};

Map<String, dynamic> financePage(
  List<Map<String, dynamic>> items, {
  String group = 'mode',
}) => {
  ...page(items),
  'summary': {
    'byStatus': {
      'pending': {'count': 4, 'amount': 250000},
      'verified': {'count': 26, 'amount': 1625000},
      'rejected': {'count': 2, 'amount': 125000},
    },
    'shown': {'count': items.length, 'amount': 2000000},
    'byMode': [
      {'mode': 'upi', 'count': 20, 'amount': 1250000},
      {'mode': 'cash', 'count': 12, 'amount': 750000},
    ],
    'byCategory': [
      {'category': 'food', 'count': 15, 'amount': 21750},
      {'category': 'travel', 'count': 15, 'amount': 18250},
    ],
    'byArtist': [
      {
        'employeeId': 'e1',
        'name': artistNames[0],
        'count': 32,
        'amount': 2000000,
      },
    ],
  },
};

Map<String, dynamic> myWorks() => {
  'items': [
    for (var i = 0; i < 6; i++)
      {
        'booking': booking(i, dayOffset: i ~/ 2, status: 'confirmed'),
        'day': ymd(_day(i ~/ 2)),
        'dayIndex': 1 + i % 2,
        'dayCount': 2,
        'start': '05:30',
        'end': '11:00',
      },
  ],
  'page': 1,
  'limit': 30,
  'totalItems': 6,
  'totalPages': 1,
  'today': ymd(_now),
  'summary': {
    'next': {'day': ymd(_now), 'start': '05:30', 'bookingId': 'b0'},
    'today': 2,
    'tomorrow': 2,
    'thisWeek': 6,
    'thisMonth': 18,
    'total': 142,
    'done': 120,
    'bookingValue': 2875000,
  },
};

Map<String, dynamic> portfolioMe() => {
  'employeeId': 'e1',
  'name': artistNames[0],
  'photo': '',
  'instagram': 'fathimathul.shifana.bridal.makeover',
  'artistRole': 'artist',
  'month': _month(),
  'today': ymd(_now),
  'dropbox': true,
  'totals': {
    'works': 142,
    'posts': 37,
    'clientReviews': 96,
    'avgClientScore': 4.8,
  },
  'works': [
    for (var i = 0; i < 3; i++)
      {
        'bookingId': 'b$i',
        'client': clientNames[i],
        'services': [services[i], 'Reception Look'],
        'place': places[i],
        'status': 'confirmed',
        'days': [
          {
            'day': ymd(_day(-1 - i)),
            'folderName': 'x',
            'state': 'waiting',
            'photosDue': true,
            'files': 0,
            'links': 0,
          },
        ],
        'team': [
          {'id': 'e1', 'name': artistNames[0], 'role': 'Lead Artist'},
          {'id': 'e2', 'name': artistNames[1], 'role': 'Team member'},
        ],
        'posts': [
          {
            'id': 'p$i',
            'title': '${clientNames[i]} – muhurtham reel',
            'contentType': 'reel',
            'mediaType': 'video',
            'picture': '',
            'permalink': '',
            'publishedDay': ymd(_day(-i)),
            'likes': 12400,
            'views': 185000,
          },
        ],
        'clientReview': {
          'status': 'submitted',
          'score': 5,
          'testimonial': 'Loved my look',
          'areas': [],
        },
      },
  ],
};

Map<String, dynamic> othersPage() => {
  'page': 1,
  'pageSize': 24,
  'total': 4,
  'posts': [
    for (var i = 0; i < 4; i++)
      {
        'id': 'op$i',
        'contentType': 'reel',
        'mediaType': 'video',
        'picture': '',
        'permalink': '',
        'publishedDay': ymd(_day(-3 - i)),
        'likes': 4000 + i,
        'views': 90000 + i,
        'tags': ['party', 'malappuram'],
        'artists': [
          {'id': 'e${i + 2}', 'name': artistNames[i % artistNames.length]},
        ],
        'myReviews': [],
      },
  ],
};

Map<String, dynamic> accountsSummary() {
  Map<String, dynamic> line(
    String key,
    String label,
    num amount, [
    int count = 0,
  ]) => {'key': key, 'label': label, 'amount': amount, 'count': count};
  Map<String, dynamic> party(String name, num overdue, int days) => {
    'name': name,
    'phone': '',
    'outstanding': overdue,
    'overdue': overdue,
    'oldestDays': days,
  };
  return {
    'from': ymd(DateTime(_now.year, _now.month)),
    'to': ymd(_now),
    'income': {
      'total': 18750000,
      'items': [
        line('collections', 'Booking collections', 12500000, 214),
        line('advances', 'Booking advances', 6250000, 96),
        line('trial_fees', 'Trial fees', 0),
        line('other_income', 'Other income (Cash In)', 0),
      ],
    },
    'expense': {
      'total': 9876543,
      'items': [
        line('salaries', 'Salaries', 4500000, 62),
        line('admin_expenses', 'Office & admin expenses', 1500000, 30),
        line('artist_expenses', 'Artist expenses', 1203000, 140),
        line('fleet', 'Fleet & fuel', 873543, 88),
        line('subscriptions', 'Subscriptions', 1800000, 3),
      ],
    },
    'net': 8873457,
    'pending': {
      'total': 1371500,
      'items': [
        line('collections', 'Collections to verify', 1272500, 15),
        line('fleet', 'Fleet expenses to approve', 99000, 6),
      ],
    },
    'cashBank': {'total': 14100000, 'bank': 13000000, 'cash': 1100000},
    'receivables': {
      'totalOutstanding': 236345000,
      'totalOverdue': 95755000,
      'totalNotYetDue': 140590000,
      'buckets': {
        'current': 8960000,
        'days30': 3590000,
        'days60': 12855000,
        'days90': 70350000,
      },
      'partyCount': 40,
      'top': [
        for (var i = 0; i < 5; i++)
          party(clientNames[i], 1290000 - i * 10000, 208 - i),
      ],
    },
    'payables': {
      'totalOutstanding': 0,
      'totalOverdue': 0,
      'totalNotYetDue': 0,
      'buckets': {'current': 0, 'days30': 0, 'days60': 0, 'days90': 0},
      'partyCount': 0,
      'top': [],
    },
    'series': [
      for (var d = 1; d <= _now.day; d++)
        {
          'date': ymd(DateTime(_now.year, _now.month, d)),
          'income': d.isEven ? 1250000 : 0,
          'incomeCount': d.isEven ? 4 : 0,
          'expense': d % 3 == 0 ? 870000 : 0,
          'expenseCount': d % 3 == 0 ? 5 : 0,
        },
    ],
  };
}

List<Map<String, dynamic>> driverJobs() => [
  for (var i = 0; i < 3; i++)
    {
      '_id': 'j$i',
      'bookingNumber': 'TNM-2026-12-${1040 + i}',
      'tripStatus': ['pending', 'started', 'completed'][i],
      'customerName': clientNames[i],
      'address': places[i],
      'service': services[i],
      'eventSlot': 'Muhurtham 10:30 AM – Reception 7:00 PM',
      'serviceStart': iso(0, hour: 5 + i * 3),
      'serviceEnd': iso(0, hour: 7 + i * 3),
      'pocName': 'Thomas Kuruvilla Kunnumpurathu',
      'pocPhone': '+91 98765 43210',
      'vehicleId': {
        '_id': 'v1',
        'type': 'Toyota Innova Crysta 2.8 ZX AT',
        'registrationNumber': 'KL-07-CX-1234',
        'currentKm': 45230.5,
      },
      'assignedStaff': [
        {'name': artistNames[0], 'role': 'artist'},
        {'name': artistNames[1], 'role': 'assistant'},
      ],
      if (i > 0) 'tripStartedAt': iso(0, hour: 5 + i * 3),
      if (i > 0) 'startKm': 45230.5,
      if (i == 2) 'endKm': 45312.0,
      if (i == 2) 'tripCompletedAt': iso(0, hour: 7 + i * 3),
    },
];

List<Map<String, dynamic>> vehicles() => [
  for (var i = 0; i < 3; i++)
    {
      '_id': 'v$i',
      'name': 'Innova Crysta ${i + 1}',
      'type': 'Toyota Innova Crysta 2.8 ZX AT (7 seater)',
      'brand': 'Toyota',
      'registrationNumber': 'KL-07-CX-12$i$i',
      'category': 'suv',
      'seats': 7,
      'fuelType': 'diesel',
      'status': 'active',
      'ownershipType': 'company',
      'ratedMileage': 11.5,
    },
];

List<Map<String, dynamic>> leaveBalances() => [
  {
    'leaveTypeId': 'lt1',
    'name': 'Casual Leave (Paid, Monthly Credit)',
    'allocated': 12,
    'used': 3.5,
    'available': 4.5,
    'credited': 9,
    'carriedForward': 2,
    'pending': 1,
  },
  {
    'leaveTypeId': 'lt2',
    'name': 'Loss of Pay',
    'paid': false,
    'used': 2,
    'pending': 1,
  },
  {
    'leaveTypeId': 'lt3',
    'name': 'Sick Leave (Medical certificate after 2 days)',
    'allocated': 6,
    'used': 8,
    'available': -2,
  },
];

List<Map<String, dynamic>> inventoryProducts() => [
  for (var i = 0; i < 6; i++)
    {
      '_id': 'ip$i',
      'name':
          'Huda Beauty #FauxFilter Luminous Matte Foundation – ${['Vanilla 100G', 'Toasted Coconut 250N', 'Chai 300G'][i % 3]}',
      'brand': 'Huda Beauty (Imported, Dubai)',
      'shade': ['Vanilla 100G', 'Toasted Coconut 250N', 'Chai 300G'][i % 3],
      'category': ['Base', 'Eye', 'Prep'][i % 3],
      'quantity': [0, 2, 48, 120, 1, 9][i],
      'lowStockThreshold': 5,
      'price': 4250 + i * 100,
      'expiry': iso(30 + i * 40),
      'owner': 'studio',
      'productType': 'consumable',
      'barcode': '6291106030${i}12',
      'createdAt': iso(-i),
      'updatedAt': iso(-i),
    },
];

Map<String, dynamic> ceoBooks() {
  final fy = _now.month >= 4 ? _now.year : _now.year - 1;
  final months = [for (var i = 0; i < 12; i++) DateTime(fy, 4 + i)];
  String key(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';
  const names = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  var bal = 1244147.85;
  final ins = [
    33837100.0,
    24000000,
    5000000,
    8000000,
    29384040.5,
    17000000,
    910000,
    0,
    0,
    0,
    0,
    0,
  ];
  final outs = [
    18957370.13,
    16000000,
    14000000,
    15000000,
    24000000,
    24000000,
    11887870,
    0,
    0,
    0,
    0,
    0,
  ];
  final rows = <Map<String, dynamic>>[];
  for (var i = 0; i < 12; i++) {
    final o = bal;
    bal = bal + ins[i] - outs[i];
    rows.add({
      'key': key(months[i]),
      'label': '${names[months[i].month - 1]} ${months[i].year}',
      'opening': o,
      'in': ins[i],
      'out': outs[i],
      'closing': bal,
    });
  }
  final ie = [
    for (var i = 0; i < 12; i++)
      {
        'key': key(months[i]),
        'label': rows[i]['label'],
        'income': ins[i],
        'expense': outs[i],
      },
  ];
  return {
    'companyName': 'Nizan Beauty Ventures Private Limited (Team N Makeovers)',
    'fy': {
      'fy': fy,
      'from': '$fy-04-01',
      'to': '${fy + 1}-03-31',
      'label': 'FY $fy-${(fy + 1) % 100}',
      'locked': true,
      'current': true,
    },
    'fyOptions': [
      {
        'fy': fy,
        'from': '$fy-04-01',
        'to': '${fy + 1}-03-31',
        'label': 'FY $fy-${(fy + 1) % 100}',
      },
    ],
    'sections': {
      'receivables': true,
      'quickCreate': true,
      'cashFlow': true,
      'incomeExpense': true,
      'topExpenses': true,
      'banking': true,
    },
    'receivables': {
      'total': 23070000.5,
      'overdue': 15000000,
      'notYetDue': 8070000.5,
      'overdueCount': 41,
      'buckets': {
        'current': 9000000,
        'days30': 3000000,
        'days60': 2000000,
        'days90': 1000000,
      },
    },
    'payables': {
      'total': 0,
      'overdue': 0,
      'notYetDue': 0,
      'overdueCount': 0,
      'buckets': {},
    },
    'cashFlow': {
      'from': '$fy-04-01',
      'to': '${fy + 1}-03-31',
      'asOn': ymd(_now),
      'opening': 1244147.85,
      'incoming': 124760020.0,
      'outgoing': 137536349.99,
      'closing': bal,
      'months': rows,
    },
    'incomeExpense': {
      'accrual': {
        'income': 117104772.26,
        'expense': 121363350.09,
        'months': ie,
      },
      'cash': {'income': 124760020.0, 'expense': 137536349.99, 'months': ie},
    },
    'topExpenses': {
      'total': 121363350.09,
      'items': [
        {
          'name': 'SALARY AND ALLOWANCES (ARTISTS, ASSISTANTS & STUDIO STAFF)',
          'amount': 55604755.5,
          'share': 45.82,
        },
        {'name': 'RENT OFFICE EXPENSE', 'amount': 14931270.0, 'share': 12.30},
        {'name': 'Transportation Expense', 'amount': 9238355.5, 'share': 7.61},
        {
          'name': 'Others',
          'amount': 27009260.09,
          'share': 22.25,
          'others': true,
        },
      ],
    },
    'banking': {'bank': -2418026.64, 'cash': 2083175.5, 'total': -334851.14},
    'canSetup': true,
  };
}

Map<String, dynamic> _consultation(int i, DateTime start) => {
  '_id': 'cn$i',
  'consultationNo': 'CN-2026-${400 + i}',
  'leadId': {
    '_id': 'l$i',
    'name': clientNames[i % clientNames.length],
    'phone': '+91 98470 6${i}6${i}6',
  },
  'stylistId': {'_id': 's1', 'name': artistNames[0]},
  'scheduledAt': start.toUtc().toIso8601String(),
  'endsAt': start.add(const Duration(minutes: 45)).toUtc().toIso8601String(),
  'durationMins': 45,
  'status': 'Scheduled',
  'mode': 'Video call (Google Meet)',
};

Map<String, dynamic> consultationSummary() => {
  'range': {'from': ymd(DateTime(_now.year, _now.month)), 'to': ymd(_now)},
  'scope': 'own',
  'activeClients': 24,
  'statusCounts': {
    'total': 36,
    'Scheduled': 12,
    'Completed': 20,
    'Cancelled': 2,
    'No-show': 2,
  },
  'perStylist': [
    {
      'stylistId': 's1',
      'name': artistNames[0],
      'total': 36,
      'scheduled': 12,
      'completed': 20,
      'cancelled': 2,
      'noShow': 2,
      'attendedRate': 0.83,
    },
  ],
  'enquiryStatus': {
    'New': 14,
    'Contacted': 12,
    'Consultation Scheduled': 8,
    'Follow-up Required': 5,
    'Appointment Confirmed': 13,
  },
  'today': [_consultation(0, DateTime(_now.year, _now.month, _now.day, 11))],
  'upcoming': [_consultation(1, _day(3).add(const Duration(hours: 15)))],
  'needsOutcome': [_consultation(2, _day(-1).add(const Duration(hours: 16)))],
  'followUps': {
    'count': 1,
    'items': [
      {
        'leadId': 'l9',
        'name': clientNames[3],
        'phone': '+91 98470 69696',
        'followUpDate': _now
            .subtract(const Duration(hours: 2))
            .toUtc()
            .toIso8601String(),
        'overdue': true,
      },
    ],
  },
};

List<Map<String, dynamic>> stylistClients() => [
  for (var i = 0; i < 3; i++)
    {
      '_id': 'sc$i',
      'company': i.isEven ? 'Team N Makeovers' : 'Nizan Royal Bridal Studio',
      'name': clientNames[i],
      'eventType': 'Wedding (Muhurtham + Reception)',
      'requiredCalls': 4,
      'progress': {'done': 2, 'required': 4, 'booked': 1, 'nextCallAt': iso(2)},
    },
];

Map<String, dynamic> notifications() => {
  'items': [
    for (var i = 0; i < 8; i++)
      {
        '_id': 'n$i',
        'title': [
          'New booking TNM-2026-12-104$i confirmed for ${clientNames[i % clientNames.length]}',
          'Follow-up overdue: ${clientNames[i % clientNames.length]} (Instagram lead)',
          'Collection of ₹1,25,000 awaiting verification',
        ][i % 3],
        'body':
            'Muhurtham at ${places[i % places.length]} on ${ymd(_day(i))}; lead artist ${artistNames[i % artistNames.length]}.',
        'type': ['booking', 'lead', 'collection'][i % 3],
        'read': i > 3,
        'createdAt': _now
            .subtract(Duration(hours: i * 5))
            .toUtc()
            .toIso8601String(),
        'link': '/booking/manage/b$i',
      },
  ],
  'page': 1,
  'totalPages': 1,
  'unreadCount': 4,
};

// ── Router ────────────────────────────────────────────────────────────────────

/// Answers the calls the audited screens make; null = not handled.
Object? fakeApi(RequestOptions r) {
  final path = r.path;
  final q = r.queryParameters;
  if (r.method != 'GET') return {};
  switch (path) {
    // people and places
    case '/employees':
      return employees();
    case '/auth/users':
      return [
        for (var i = 1; i <= 3; i++)
          {
            '_id': 'u$i',
            'name': clientNames[i],
            'email': 'sales$i@teamnmakeovers.com',
            'role': 'sales',
            'active': true,
          },
      ];
    case '/packages':
      return packages();
    case '/districts':
      return districts();
    case '/addon-services':
      return [
        {
          '_id': 'a1',
          'name': 'Extra hairdo for bride\'s sister',
          'price': 3500,
          'status': 'active',
        },
      ];
    case '/coupons':
      return [
        {
          '_id': 'k1',
          'code': 'ONAM2026BRIDAL',
          'description': 'Onam bridal offer',
          'percent': 10,
          'status': 'active',
        },
      ];
    // sales
    case '/leads':
      return {
        ...page([for (var i = 0; i < 8; i++) lead(i)]),
        'stats': {
          'All': 12846,
          'New': 1284,
          'Follow-up': 3421,
          'Closed': 2468,
          'Missed': 937,
          'followUpsToday': 128,
          'followUpsPending': 342,
          'followUpsCompleted': 1205,
          'followUpsOverdue': 97,
        },
      };
    case '/leads/clusters':
      return {'clusters': <Object>[]};
    case '/notifications/unread-count':
      return {'count': 128};
    case '/sales-targets/me':
      return {
        'month': _now.month,
        'year': _now.year,
        'daysInMonth': 31,
        'daysLeft': 13,
        'target': {
          'salesTarget': 2500000,
          'bookingsTarget': 20,
          'setByName': 'Fathima Nasreen Abdul Rahman',
        },
        'achieved': {
          'salesValue': 1875000,
          'bookings': 14,
          'daily': [125000, 0, 250000, 175000],
        },
      };
    case '/sales-targets/combined':
      return {'targets': <Object>[]};
    case '/enquiry-counts/day':
      return {
        'date': ymd(_now),
        'channels': ['Instagram', 'WhatsApp', 'Profile Awareness', 'Meta Ad'],
        'counts': {
          'Instagram': 120,
          'WhatsApp': 85,
          'Profile Awareness': 12,
          'Meta Ad': 240,
        },
        'entered': true,
        'canEdit': true,
        'updatedByName': 'Fathima Nasreen Abdul Rahman',
      };
    case '/enquiry-counts/verification':
      return {
        'from': ymd(_day(-6)),
        'to': ymd(_now),
        'channels': [
          {'channel': 'Instagram', 'enquiries': 120, 'leads': 96, 'gap': 24},
          {'channel': 'Meta Ad', 'enquiries': 240, 'leads': 180, 'gap': 60},
        ],
        'totals': {'enquiries': 360, 'leads': 276, 'gap': 84},
        'daysEntered': 6,
      };
    // bookings
    case '/bookings':
      return bookings();
    case '/bookings/paged':
      return {
        ...page(bookings()),
        'summary': {
          'totalSales': 18750000,
          'totalAdvance': 2812500,
          'completedCount': 42,
          'cancelledCount': 3,
        },
      };
    case '/bookings/sales-excluded-creators':
      return {'creatorIds': <Object>[]};
    case '/trials':
      return trials();
    case '/crm/me':
      return {
        'viewer': 'member',
        'userId': 'u1',
        'name': clientNames[0],
        'canWrite': true,
        'onTeam': true,
        'settings': {},
      };
    case '/customers':
      return q.containsKey('page')
          ? {
              ...page([
                for (var i = 0; i < 6; i++)
                  {
                    '_id': 'cu$i',
                    'name': clientNames[i],
                    'email': 'bride$i.longaddress@gmail.com',
                    'phone': '+91 98470 5${i}5${i}5',
                    'address': places[i % places.length],
                    'eventDate': ymd(_day(20 + i)),
                    'status': ['Active', 'Prospect', 'Inactive'][i % 3],
                    'createdAt': iso(-i),
                    'teamLine':
                        'Lead: ${artistNames[0]} · Assistant: ${artistNames[1]}',
                  },
              ]),
              'counts': {
                'All': 1284,
                'Active': 1032,
                'Inactive': 187,
                'Prospect': 65,
              },
            }
          : [
              for (var i = 0; i < 6; i++)
                {
                  '_id': 'cu$i',
                  'name': clientNames[i],
                  'email': 'bride$i@gmail.com',
                  'phone': '+91 98470 5${i}5${i}5',
                },
            ];
    case '/customers/stats':
      return {
        'total': 1284,
        'active': 1032,
        'inactive': 187,
        'prospect': 65,
        'upcomingEvents': 214,
        'eventsNext30Days': 48,
        'addedThisMonth': 36,
      };
    case '/collections':
      final items = [for (var i = 0; i < 8; i++) collection(i)];
      return q.containsKey('page') ? financePage(items) : items;
    case '/expenses':
      final items = [for (var i = 0; i < 8; i++) expense(i)];
      return q.containsKey('page') ? financePage(items) : items;
    case '/crm/queue':
      return <String, dynamic>{};
    case '/calendar-marks':
      return {
        'leave': [
          {
            'id': 'lv1',
            'employeeId': 'e2',
            'name': artistNames[1],
            'from': ymd(_day(1)),
            'to': ymd(_day(2)),
            'role': 'Lead Artist',
            'leaveType': 'Casual Leave',
            'reason': 'Sister\'s wedding at Guruvayur',
          },
        ],
      };
    // artist
    case '/bookings/my-works':
      return myWorks();
    case '/artist-portfolio/me':
      return portfolioMe();
    case '/artist-portfolio/others':
      return othersPage();
    case '/artist-portfolio/reviews':
      // her Reviews tab (Phase 3): the averages only, no single review
      return {
        'averages': {'client': 4.8},
      };
    case '/artist-portfolio/stories':
      return {'rings': <Object>[], 'canPost': true};
    case '/employees/e1':
      return employee(1);
    // accounts
    case '/accounting/dashboard-summary':
      return accountsSummary();
    // fleet
    case '/fleet/driver/jobs':
      return driverJobs();
    case '/vehicles':
      return q.containsKey('page') ? page(vehicles()) : vehicles();
    case '/leave-cover/fleet':
      return {'cases': <Object>[], 'counts': <String, dynamic>{}};
    // HR, inventory, CEO, stylist, notifications
    case '/leave/balances':
      return leaveBalances();
    case '/inventory/products':
      return inventoryProducts();
    case '/inventory/kits':
      return [
        {
          '_id': 'k1',
          'name': 'Bridal kit – ${artistNames[0]}',
          'employeeId': 'e1',
          'items': [
            {'productId': 'ip2', 'quantity': 2},
          ],
        },
      ];
    case '/inventory/categories':
      return [
        for (final c in [
          'Prep',
          'Eye',
          'Base',
          'Highlighting & Contour',
          'Lips',
          'Hair Accessories',
        ])
          {'id': c, 'name': c, 'productCount': 12, 'source': 'builtin'},
      ];
    case '/ceo-books':
      return ceoBooks();
    case '/consultations/summary':
      return consultationSummary();
    case '/stylist-clients':
      return stylistClients();
    case '/notifications':
      return notifications();
  }
  if (path.startsWith('/bookings/b')) {
    return booking(1, dayOffset: 2, status: 'confirmed');
  }
  // Answers that are objects (an empty one is "nothing yet").
  const objects = [
    '/mail/linked',
    '/bride-record/',
    '/booking-form/booking/',
    '/crm/care/',
    '/allocation/',
    '/bookings/next-work',
    '/leave-cover/mine',
  ];
  if (objects.any(path.startsWith)) return <String, dynamic>{};
  return null;
}

String get thisMonth => _month();
