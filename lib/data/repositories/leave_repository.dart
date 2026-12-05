import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/time/app_time.dart';

class LeaveRepository {
  LeaveRepository(this._client);

  final SupabaseClient _client;

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) {
      throw Exception('Not signed in.');
    }
    return id;
  }

  Future<List<Map<String, dynamic>>> myLeaves() async {
    final data = await _client
        .from('leave_requests')
        .select()
        .eq('user_id', _userId)
        .order('start_date', ascending: false);
    return List<Map<String, dynamic>>.from(data);
  }

  Future<List<Map<String, dynamic>>> allLeaves({String? status}) async {
    var query = _client
        .from('leave_requests')
        .select(
          '*, profiles!leave_requests_user_id_fkey(id, full_name, '
          'employee_code, position, department, '
          'avatar_path, role, is_active)',
        );
    if (status != null && status.isNotEmpty) {
      query = query.eq('status', status);
    }
    final data = await query.order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(data);
  }

  Future<List<Map<String, dynamic>>> approvedOn(DateTime date) async {
    final key = AppTime.dateKey(date);
    final data = await _client
        .from('leave_requests')
        .select()
        .eq('status', 'approved')
        .lte('start_date', key)
        .gte('end_date', key);
    return List<Map<String, dynamic>>.from(data);
  }

  Future<List<Map<String, dynamic>>> approvedBetween(
    DateTime start,
    DateTime end,
  ) async {
    final data = await _client
        .from('leave_requests')
        .select(
          '*, profiles!leave_requests_user_id_fkey(id, full_name, '
          'employee_code, position, department, '
          'avatar_path, role, is_active)',
        )
        .eq('status', 'approved')
        .lte('start_date', AppTime.dateKey(end))
        .gte('end_date', AppTime.dateKey(start))
        .order('start_date', ascending: true);
    return List<Map<String, dynamic>>.from(data);
  }

  Future<void> fileLeave({
    required DateTime start,
    required DateTime end,
    required String reason,
    String? note,
  }) async {
    final trimmed = note?.trim();
    await _client.from('leave_requests').insert({
      'user_id': _userId,
      'start_date': AppTime.dateKey(start),
      'end_date': AppTime.dateKey(end),
      'reason': reason,
      'note': trimmed == null || trimmed.isEmpty ? null : trimmed,
      'status': 'pending',
    });
  }

  Future<void> cancel(String id) async {
    await _client.rpc('cancel_leave', params: {'p_id': id});
  }

  Future<void> review({
    required String id,
    required String status,
    String? note,
  }) async {
    final trimmed = note?.trim();
    await _client.rpc(
      'review_leave',
      params: {
        'p_id': id,
        'p_status': status,
        'p_note': trimmed == null || trimmed.isEmpty ? null : trimmed,
      },
    );
  }
}
