import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/time/app_time.dart';

class AdminRepository {
  AdminRepository(this._client);

  final SupabaseClient _client;

  Future<FunctionResponse> _invoke(
    String name,
    Map<String, dynamic> body,
  ) async {
    try {
      return await _client.functions.invoke(name, body: body);
    } on FunctionException catch (error) {
      if (error.status == 0) {
        throw Exception(
          'Could not reach the server. Check your connection and try again.',
        );
      }
      final details = error.details;
      final message = details is Map && details['error'] != null
          ? details['error'].toString()
          : error.reasonPhrase ?? 'The server rejected the request.';
      throw Exception(message);
    }
  }

  Future<List<Map<String, dynamic>>> listEmployees() async {
    final data = await _client
        .from('profiles')
        .select()
        .order('full_name', ascending: true);
    return List<Map<String, dynamic>>.from(data);
  }

  Future<void> createEmployee({
    required String email,
    required String password,
    required String fullName,
    required String employeeCode,
    String? position,
    String? department,
    String role = 'employee',
  }) async {
    await _invoke('admin-create-user', {
      'email': email.trim(),
      'password': password,
      'fullName': fullName.trim(),
      'employeeCode': employeeCode.trim(),
      'position': position,
      'department': department,
      'role': role,
    });
  }

  Future<void> updateEmployee({
    required String id,
    required String fullName,
    required String employeeCode,
    String? position,
    String? department,
    String role = 'employee',
  }) async {
    await _client
        .from('profiles')
        .update({
          'full_name': fullName.trim(),
          'employee_code': employeeCode.trim(),
          'position': position,
          'department': department,
          'role': role,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', id);
  }

  Future<void> setActive({required String id, required bool active}) async {
    await _client
        .from('profiles')
        .update({
          'is_active': active,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', id);
  }

  Future<void> setTemporaryPassword({
    required String userId,
    required String password,
  }) async {
    await _invoke('admin-set-password', {
      'userId': userId,
      'password': password,
    });
  }

  Future<List<Map<String, dynamic>>> attendanceBetween({
    required DateTime start,
    required DateTime end,
  }) async {
    final data = await _client
        .from('attendance')
        .select(
          '*, profiles(id, full_name, employee_code, position, role, is_active)',
        )
        .gte('work_date', AppTime.dateKey(start))
        .lte('work_date', AppTime.dateKey(end))
        .order('work_date', ascending: false);
    return List<Map<String, dynamic>>.from(data);
  }

  Future<void> editAttendance({
    required String id,
    required DateTime timeIn,
    DateTime? timeOut,
    String? note,
  }) async {
    await _client.rpc(
      'admin_edit_attendance',
      params: {
        'p_id': id,
        'p_time_in': AppTime.toDbIso(timeIn),
        'p_time_out': timeOut == null ? null : AppTime.toDbIso(timeOut),
        'p_note': note,
      },
    );
  }
}
