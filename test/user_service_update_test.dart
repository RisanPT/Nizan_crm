// UserService.updateUser sends only what the screen shows: the Team screen (no flags, no place) must never wipe a login's Artist Head /
// inventory / department-head flags, its place (zone … pincode) or its employee link; Settings → Users still sends and clears them.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nizan_crm/services/user_service.dart';

class _Recorder implements HttpClientAdapter {
  final List<RequestOptions> calls = [];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    calls.add(options);
    return ResponseBody.fromString(jsonEncode({'_id': 'u1', 'name': 'Nihala', 'email': 'n@x', 'role': 'artist', 'active': true}), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _Recorder rec;
  late UserService svc;
  setUp(() {
    rec = _Recorder();
    svc = UserService(Dio(BaseOptions(baseUrl: 'http://x'))..httpClientAdapter = rec);
  });
  Map<String, dynamic> body() => (rec.calls.last.data as Map).cast<String, dynamic>();

  test('the Team screen\'s Active switch sends Active — never the flags, the place or the employee', () async {
    await svc.updateUser(id: 'u1', name: 'Nihala', email: 'n@x', role: 'artist', active: false, keepUnsent: true);
    final b = body();
    expect(b['active'], false);
    for (final k in ['inventoryAccess', 'inventoryManage', 'isDepartmentHead', 'artistHead', 'creativeDirector', 'countInSalesTotals', 'employeeId', 'zoneId', 'stateId', 'regionId', 'districtId', 'pincodeId']) {
      expect(b.containsKey(k), isFalse, reason: '$k would be wiped');
    }
  });

  test('the Team screen\'s edit form sends the employee it shows; an empty choice unlinks', () async {
    await svc.updateUser(id: 'u1', name: 'Nihala', email: 'n@x', role: 'artist', active: true, employeeId: 'e9', keepUnsent: true);
    expect(body()['employeeId'], 'e9');
    await svc.updateUser(id: 'u1', name: 'Nihala', email: 'n@x', role: 'artist', active: true, employeeId: '', keepUnsent: true);
    expect(body().containsKey('employeeId'), isTrue);
    expect(body()['employeeId'], isNull);
    expect(body().containsKey('zoneId'), isFalse);
  });

  test('Settings → Users sends every flag it shows, and clears an empty place', () async {
    await svc.updateUser(id: 'u1', name: 'Nihala', email: 'n@x', role: 'artist', active: true, inventoryAccess: true, inventoryManage: false, isDepartmentHead: false, artistHead: true, countInSalesTotals: false);
    final b = body();
    expect([b['inventoryAccess'], b['inventoryManage'], b['isDepartmentHead'], b['artistHead'], b['countInSalesTotals']], [true, false, false, true, false]);
    expect(b.containsKey('creativeDirector'), isFalse, reason: 'not shown to this user: left as it is');
    expect(b.containsKey('zoneId'), isTrue);
    expect(b['zoneId'], isNull);
  });
}
