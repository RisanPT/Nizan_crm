import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/models/crm_user.dart';
import '../core/models/list_page_params.dart';
import '../core/models/paginated_list_response.dart';
import '../providers/dio_provider.dart';
import 'package:nizan_crm/core/error/errors.dart';

final userServiceProvider = Provider<UserService>((ref) {
  return UserService(ref.watch(dioProvider));
});

final crmUsersProvider = FutureProvider<List<CrmUser>>((ref) async {
  return ref.watch(userServiceProvider).getUsers();
});

final paginatedCrmUsersProvider =
    FutureProvider.family<PaginatedListResponse<CrmUser>, ListPageParams>((
      ref,
      params,
    ) async {
      return ref.watch(userServiceProvider).getPaginatedUsers(
            page: params.page,
            limit: params.limit,
          );
    });

class UserService {
  UserService(this._dio);

  final Dio _dio;

  Future<List<CrmUser>> getUsers() async {
    try {
      final response = await _dio.get('/auth/users');
      final data = response.data as List;
      return data
          .map((item) => CrmUser.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw AppException(e, action: 'load users');
    }
  }

  Future<PaginatedListResponse<CrmUser>> getPaginatedUsers({
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final response = await _dio.get(
        '/auth/users',
        queryParameters: {'page': page, 'limit': limit},
      );
      return PaginatedListResponse.fromJson(
        response.data as Map<String, dynamic>,
        CrmUser.fromJson,
      );
    } catch (e) {
      throw AppException(e, action: 'load users');
    }
  }

  Future<CrmUser> createUser({
    required String name,
    required String email,
    required String password,
    required String role,
    required bool active,
    bool inventoryAccess = false,
    bool inventoryManage = false,
    bool isDepartmentHead = false,
    bool artistHead = false,
    // only sent when given: a save from a screen that does not show the switch (the Team screen) leaves it as it is
    bool? creativeDirector,
    bool countInSalesTotals = true,
    String? employeeId,
    String? zoneId,
    String? stateId,
    String? regionId,
    String? districtId,
    String? pincodeId,
  }) async {
    try {
      final response = await _dio.post(
        '/auth/users',
        data: {
          'name': name,
          'email': email,
          'password': password,
          'role': role,
          'active': active,
          'inventoryAccess': inventoryAccess,
          'inventoryManage': inventoryManage,
          'isDepartmentHead': isDepartmentHead,
          'artistHead': artistHead,
          'creativeDirector': ?creativeDirector,
          'countInSalesTotals': countInSalesTotals,
          if (employeeId != null && employeeId.isNotEmpty) 'employeeId': employeeId,
          if (zoneId != null && zoneId.isNotEmpty) 'zoneId': zoneId,
          if (stateId != null && stateId.isNotEmpty) 'stateId': stateId,
          if (regionId != null && regionId.isNotEmpty) 'regionId': regionId,
          if (districtId != null && districtId.isNotEmpty) 'districtId': districtId,
          if (pincodeId != null && pincodeId.isNotEmpty) 'pincodeId': pincodeId,
        },
      );

      return CrmUser.fromJson(response.data as Map<String, dynamic>);
    } catch (e) {
      throw AppException(e, action: 'create user');
    }
  }

  /// The login's flags (inventory, department head, Artist Head, Creative Director, sales totals) are sent ONLY when given: a screen
  /// that does not show a flag leaves it null, and the server keeps what the login has (the Team screen used to send them all as
  /// false and wipe them).
  Future<CrmUser> updateUser({
    required String id,
    required String name,
    required String email,
    required String role,
    required bool active,
    bool? inventoryAccess,
    bool? inventoryManage,
    bool? isDepartmentHead,
    bool? artistHead,
    bool? creativeDirector,
    bool? countInSalesTotals,
    String? password,
    String? employeeId,
    String? zoneId,
    String? stateId,
    String? regionId,
    String? districtId,
    String? pincodeId,
    // true: a null employee / place is left as the login has it (a screen that does not show them, e.g. the Team screen); '' clears
    bool keepUnsent = false,
  }) async {
    try {
      final response = await _dio.put(
        '/auth/users/$id',
        data: {
          'name': name,
          'email': email,
          'role': role,
          'active': active,
          'inventoryAccess': ?inventoryAccess,
          'inventoryManage': ?inventoryManage,
          'isDepartmentHead': ?isDepartmentHead,
          'artistHead': ?artistHead,
          'creativeDirector': ?creativeDirector,
          'countInSalesTotals': ?countInSalesTotals,
          if (password != null && password.trim().isNotEmpty) 'password': password,
          if (!keepUnsent || employeeId != null) 'employeeId': (employeeId != null && employeeId.isNotEmpty) ? employeeId : null,
          if (!keepUnsent || zoneId != null) 'zoneId': (zoneId != null && zoneId.isNotEmpty) ? zoneId : null,
          if (!keepUnsent || stateId != null) 'stateId': (stateId != null && stateId.isNotEmpty) ? stateId : null,
          if (!keepUnsent || regionId != null) 'regionId': (regionId != null && regionId.isNotEmpty) ? regionId : null,
          if (!keepUnsent || districtId != null) 'districtId': (districtId != null && districtId.isNotEmpty) ? districtId : null,
          if (!keepUnsent || pincodeId != null) 'pincodeId': (pincodeId != null && pincodeId.isNotEmpty) ? pincodeId : null,
        },
      );

      return CrmUser.fromJson(response.data as Map<String, dynamic>);
    } catch (e) {
      throw AppException(e, action: 'update user');
    }
  }

  Future<void> deleteUser(String id) async {
    try {
      await _dio.delete('/auth/users/$id');
    } catch (e) {
      throw AppException(e, action: 'delete user');
    }
  }

  /// Create or refresh a driver's login (upsert by email). Works for a new
  /// driver and for an existing driver whose email is already registered.
  ///
  /// [expiresOn] ('YYYY-MM-DD', valid through the end of that day) makes it a TEMPORARY
  /// login — for an outsourced driver; without it the login is permanent. A driver with no
  /// email can sign in with their mobile number: leave [email] empty and pass [phone].
  Future<void> grantDriverLogin({
    required String name,
    required String email,
    required String password,
    String? employeeId,
    String? phone,
    String? expiresOn,
  }) async {
    try {
      await _dio.post('/auth/users/driver-login', data: {
        'name': name,
        'email': email,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        'password': password,
        if (employeeId != null && employeeId.isNotEmpty) 'employeeId': employeeId,
        'expiresOn': ?expiresOn,
      });
    } catch (e) {
      throw AppException(e, action: 'grant login access');
    }
  }

  /// Renew, shorten, end or switch off an existing driver login without touching its
  /// password. [expiresOn] a day = valid through it; [permanent] = no end date;
  /// [active] false = off now, true = back on.
  Future<void> setDriverLoginAccess({
    required String employeeId,
    String? expiresOn,
    bool permanent = false,
    bool? active,
  }) async {
    try {
      await _dio.put('/auth/users/driver-login/$employeeId', data: {
        if (permanent) 'expiresOn': null else 'expiresOn': ?expiresOn,
        'active': ?active,
      });
    } catch (e) {
      throw AppException(e, action: 'change login access');
    }
  }

}
