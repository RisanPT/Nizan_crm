import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/models/employee.dart';
import '../core/models/salary_increment.dart';
import '../core/models/list_page_params.dart';
import '../core/models/paginated_list_response.dart';
import '../providers/dio_provider.dart';

import '../core/auth/app_role.dart';
import '../core/providers/auth_provider.dart';
import 'package:nizan_crm/core/error/errors.dart';

final employeeServiceProvider = Provider<EmployeeService>((ref) {
  return EmployeeService(ref.watch(dioProvider));
});

final employeesProvider = FutureProvider<List<Employee>>((ref) async {
  return ref.watch(employeeServiceProvider).getEmployees();
});

final employeeByIdProvider =
    FutureProvider.family.autoDispose<Employee, String>((ref, id) async {
  return ref.watch(employeeServiceProvider).getEmployeeById(id);
});

final paginatedEmployeesProvider =
    FutureProvider.family<PaginatedListResponse<Employee>, ListPageParams>((
      ref,
      params,
    ) async {
      final authSession = ref.watch(authSessionProvider);
      final role = AppRole.fromString(authSession?.role);
      
      var zoneId = params.zoneId;
      var stateId = params.stateId;
      var regionId = params.regionId;
      var districtId = params.districtId;
      var pincodeId = params.pincodeId;

      if (!role.isFullAccess) {
        if (authSession != null) {
          if (authSession.zoneId.isNotEmpty) zoneId = authSession.zoneId;
          if (authSession.stateId.isNotEmpty) stateId = authSession.stateId;
          if (authSession.regionId.isNotEmpty) regionId = authSession.regionId;
          if (authSession.districtId.isNotEmpty) districtId = authSession.districtId;
          if (authSession.pincodeId.isNotEmpty) pincodeId = authSession.pincodeId;
        }
      }

      return ref.watch(employeeServiceProvider).getPaginatedEmployees(
            page: params.page,
            limit: params.limit,
            category: params.category,
            department: params.department,
            artistRole: params.artistRole,
            timeboxStatus: params.timeboxStatus,
            search: params.search,
            zoneId: zoneId,
            stateId: stateId,
            regionId: regionId,
            districtId: districtId,
            pincodeId: pincodeId,
          );
    });

class EmployeeService {
  final Dio _dio;

  EmployeeService(this._dio);

  Future<List<Employee>> getEmployees() async {
    try {
      final response = await _dio.get('/employees');
      final data = response.data;
      
      List employeesList;
      if (data is Map) {
        employeesList = (data['data'] ?? data['items'] ?? data['employees'] ?? []) as List;
      } else if (data is List) {
        employeesList = data;
      } else {
        employeesList = [];
      }
      
      return employeesList
          .map((item) => Employee.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw AppException(e, action: 'load employees');
    }
  }

  Future<Employee> getEmployeeById(String id) async {
    try {
      final response = await _dio.get('/employees/$id');
      return Employee.fromJson(response.data as Map<String, dynamic>);
    } catch (e) {
      throw AppException(e, action: 'load employee');
    }
  }

  Future<PaginatedListResponse<Employee>> getPaginatedEmployees({
    int page = 1,
    int limit = 20,
    String? category,
    String? department,
    String? artistRole,
    String? timeboxStatus,
    String? search,
    String? zoneId,
    String? stateId,
    String? regionId,
    String? districtId,
    String? pincodeId,
  }) async {
    try {
      final Map<String, dynamic> queryParams = {
        'page': page,
        'limit': limit,
        if (category != null && category.isNotEmpty) 'category': category,
        if (department != null && department.isNotEmpty && department != 'All') 'department': department,
        if (artistRole != null && artistRole.isNotEmpty && artistRole != 'All') 'artistRole': artistRole,
        if (timeboxStatus != null && timeboxStatus.isNotEmpty && timeboxStatus != 'All') 'timeboxStatus': timeboxStatus,
        if (search != null && search.isNotEmpty) 'search': search,
        if (zoneId != null && zoneId.isNotEmpty) 'zoneId': zoneId,
        if (stateId != null && stateId.isNotEmpty) 'stateId': stateId,
        if (regionId != null && regionId.isNotEmpty) 'regionId': regionId,
        if (districtId != null && districtId.isNotEmpty) 'districtId': districtId,
        if (pincodeId != null && pincodeId.isNotEmpty) 'pincodeId': pincodeId,
      };
      final response = await _dio.get(
        '/employees',
        queryParameters: queryParams,
      );
      return PaginatedListResponse.fromJson(
        response.data as Map<String, dynamic>,
        Employee.fromJson,
      );
    } catch (e) {
      throw AppException(e, action: 'load employees');
    }
  }

  Future<Employee> saveEmployee({
    String? id,
    required String name,
    required String email,
    required String type,
    required String artistRole,
    required String specialization,
    required String phone,
    required String status,
    required String regionId,
    required String category,
    String? department,
    String? role,
    List<String>? works,
    String? profileImage,
    String? zoneId,
    String? stateId,
    String? districtId,
    String? pincodeId,
    String? salaryType,
    double? baseSalary,
    double? allowances,
    double? deductions,
    double? hra,
    int? hraDay,
    String? bankName,
    String? accountNumber,
    String? ifscCode,
    String? upiId,
    String? panNumber,
    String? employeeCode,
    DateTime? dateOfBirth,
    DateTime? dateOfJoining,
    DateTime? probationEndDate,
    String? employmentStatus,
    String? currentGrade,
    double? overtimeRate,
    String? departmentId,
    String? reportingManagerId,
    String? designationId,
    String? emergencyContactName,
    String? emergencyContactRelation,
    String? emergencyContactPhone,
    bool? isAssociate,
    bool? epfApplicable,
    bool? esiApplicable,
    String? uan,
    String? esiNumber,
    int? timeboxEmployeeId,
    String? timeboxName,
    // true (the full employee form): reportingManagerId, designationId and the
    // Timebox link are always sent, so null / '' clears them on the server.
    // Other callers leave it false so fields they don't edit stay untouched.
    bool sendClearableLinks = false,
  }) async {
    // Date-only fields go as UTC midnight of the picked calendar day, so the
    // day never shifts with the browser's time zone.
    String dayIso(DateTime d) => DateTime.utc(d.year, d.month, d.day).toIso8601String();
    try {
      final payload = {
        'name': name,
        'email': email,
        'type': type,
        'artistRole': artistRole,
        'specialization': specialization,
        'phone': phone,
        'status': status,
        'regionId': regionId,
        'category': category,
        if (department != null && department.isNotEmpty) 'department': department,
        if (departmentId != null && departmentId.isNotEmpty) 'departmentId': departmentId,
        if (role != null && role.isNotEmpty) 'role': role,
        if (sendClearableLinks)
          'reportingManagerId': (reportingManagerId != null && reportingManagerId.isNotEmpty) ? reportingManagerId : null
        else if (reportingManagerId != null && reportingManagerId.isNotEmpty)
          'reportingManagerId': reportingManagerId,
        if (sendClearableLinks)
          'designationId': (designationId != null && designationId.isNotEmpty) ? designationId : null
        else if (designationId != null && designationId.isNotEmpty)
          'designationId': designationId,
        'works': ?works,
        if (zoneId != null && zoneId.isNotEmpty) 'zoneId': zoneId,
        if (stateId != null && stateId.isNotEmpty) 'stateId': stateId,
        if (districtId != null && districtId.isNotEmpty) 'districtId': districtId,
        if (pincodeId != null && pincodeId.isNotEmpty) 'pincodeId': pincodeId,
        'salaryType': ?salaryType,
        'baseSalary': ?baseSalary,
        'allowances': ?allowances,
        'deductions': ?deductions,
        'hra': ?hra,
        'hraDay': ?hraDay,
        'bankName': ?bankName,
        'accountNumber': ?accountNumber,
        'ifscCode': ?ifscCode,
        'upiId': ?upiId,
        'panNumber': ?panNumber,
        if (employeeCode != null && employeeCode.isNotEmpty) 'employeeCode': employeeCode,
        if (dateOfBirth != null) 'dateOfBirth': dayIso(dateOfBirth),
        if (dateOfJoining != null) 'dateOfJoining': dayIso(dateOfJoining),
        if (probationEndDate != null) 'probationEndDate': dayIso(probationEndDate),
        if (employmentStatus != null && employmentStatus.isNotEmpty) 'employmentStatus': employmentStatus,
        if (currentGrade != null && currentGrade.isNotEmpty) 'currentGrade': currentGrade,
        'overtimeRate': ?overtimeRate,
        if (emergencyContactName != null || emergencyContactRelation != null || emergencyContactPhone != null)
          'emergencyContact': {
            'name': emergencyContactName ?? '',
            'relation': emergencyContactRelation ?? '',
            'phone': emergencyContactPhone ?? '',
          },
        if (epfApplicable != null || esiApplicable != null || uan != null || esiNumber != null)
          'statutoryApplicability': {
            'epf': epfApplicable ?? false,
            'esi': esiApplicable ?? false,
            'uan': uan ?? '',
            'esiNumber': esiNumber ?? '',
          },
        if (sendClearableLinks) 'timeboxEmployeeId': timeboxEmployeeId else 'timeboxEmployeeId': ?timeboxEmployeeId,
        if (sendClearableLinks) 'timeboxName': timeboxName ?? '' else 'timeboxName': ?timeboxName,
        'isAssociate': ?isAssociate,
      };

      if (profileImage != null) {
        payload['profileImage'] = profileImage;
      }

      final response = id != null && id.isNotEmpty
          ? await _dio.put('/employees/$id', data: payload)
          : await _dio.post('/employees', data: payload);

      return Employee.fromJson(response.data as Map<String, dynamic>);
    } catch (e) {
      throw AppException(e, action: 'save employee');
    }
  }

  /// Adds an outside associate artist while assigning a work (Operations) — or finds the one already on that phone number.
  /// POST /employees/associates: creates an outsource artist with no login and no payroll. [existing] = the number was already an associate.
  Future<({Employee employee, bool existing})> addAssociate({required String name, String phone = '', String specialization = ''}) async {
    try {
      final response = await _dio.post('/employees/associates', data: {
        'name': name.trim(),
        if (phone.trim().isNotEmpty) 'phone': phone.trim(),
        if (specialization.trim().isNotEmpty) 'specialization': specialization.trim(),
      });
      final body = Map<String, dynamic>.from(response.data as Map);
      return (employee: Employee.fromJson(Map<String, dynamic>.from(body['employee'] as Map)), existing: body['existing'] == true);
    } catch (e) {
      throw AppException(e, action: 'add the associate');
    }
  }

  Future<Employee> linkTimebox(String employeeId, {int? timeboxEmployeeId, String? timeboxName}) async {
    try {
      final response = await _dio.put('/employees/$employeeId/timebox-link', data: {
        'timeboxEmployeeId': timeboxEmployeeId,
        'timeboxName': timeboxName,
      });
      return Employee.fromJson(response.data as Map<String, dynamic>);
    } catch (e) {
      throw AppException(e, action: 'link Timebox profile');
    }
  }

  /// What deleting would do, without changing anything (2026-12-02):
  /// {canDelete, message, loginsRemoved: [..], reportsMoved, newManager, departmentsCleared: [..]}.
  Future<Map<String, dynamic>> previewDeleteEmployee(String id) async {
    try {
      final response = await _dio.delete('/employees/$id', queryParameters: {'preview': 'true'});
      return response.data is Map<String, dynamic> ? response.data as Map<String, dynamic> : {};
    } catch (e) {
      throw AppException(e, action: 'check employee delete');
    }
  }

  Future<void> deleteEmployee(String id) async {
    try {
      await _dio.delete('/employees/$id');
    } catch (e) {
      throw AppException(e, action: 'delete employee');
    }
  }

  Future<List<SalaryIncrement>> getIncrements(String employeeId) async {
    try {
      final response = await _dio.get('/employees/$employeeId/increments');
      final data = response.data as List;
      return data.map((item) => SalaryIncrement.fromJson(item as Map<String, dynamic>)).toList();
    } catch (e) {
      throw AppException(e, action: 'load increments');
    }
  }

  Future<SalaryIncrement> addIncrement(String employeeId, {required double newSalary, required String reason, DateTime? effectiveDate}) async {
    try {
      final response = await _dio.post('/employees/$employeeId/increments', data: {
        'newSalary': newSalary,
        'reason': reason,
        if (effectiveDate != null) 'effectiveDate': effectiveDate.toIso8601String(),
      });
      return SalaryIncrement.fromJson(response.data as Map<String, dynamic>);
    } catch (e) {
      throw AppException(e, action: 'add increment');
    }
  }
}
