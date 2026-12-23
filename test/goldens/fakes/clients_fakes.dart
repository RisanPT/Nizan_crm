// Fixed stand-in data for the Clients directory golden (dated 2025, so nothing comes from the real clock).
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:nizan_crm/services/customer_service.dart';

const _names = [
  'Anjali Menon',
  'Fathima Rahman',
  'Sreenanda Prakash',
  'Nikhila Varma',
  'Aysha Basheer',
  'Devika Nair',
];
const _places = [
  'Kozhikode',
  'Kochi',
  'Thrissur',
  'Kannur',
  'Malappuram',
  'Kottayam',
];
const _statuses = ['Active', 'Prospect', 'Inactive'];

ClientPage _page() => ClientPage.fromJson({
  'items': [
    for (var i = 0; i < _names.length; i++)
      {
        '_id': 'cu$i',
        'name': _names[i],
        'email': 'bride$i@gmail.com',
        'phone': '+91 98470 5${i}5${i}5',
        'address': _places[i],
        'eventDate': '2025-11-${(10 + i * 3).toString().padLeft(2, '0')}',
        'status': _statuses[i % 3],
        'createdAt':
            '2025-10-${(2 + i * 4).toString().padLeft(2, '0')}T06:30:00.000Z',
        'teamLine': i.isEven ? 'Lead: Reshma K · Assistant: Nimisha P' : '',
      },
  ],
  'page': 1,
  'limit': 20,
  'totalItems': 6,
  'totalPages': 1,
  'counts': {'All': 1284, 'Active': 1032, 'Inactive': 187, 'Prospect': 65},
});

/// The Clients directory: one page of six clients and the summary figures.
List<Override> clientsOverrides() => [
  clientDirectoryProvider.overrideWith((ref, q) async => _page()),
  clientStatsProvider.overrideWith(
    (ref) async => const ClientStats(
      total: 1284,
      active: 1032,
      inactive: 187,
      prospect: 65,
      upcomingEvents: 214,
      eventsNext30Days: 48,
      addedThisMonth: 36,
    ),
  ),
];
