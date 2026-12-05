import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/time/app_time.dart';

class AttendanceRepository {
  AttendanceRepository(this._client);

  final SupabaseClient _client;

  Future<Map<String, dynamic>?> todayRecord() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return null;
    final today = AppTime.dateKey(AppTime.now());
    return await _client
        .from('attendance')
        .select()
        .eq('user_id', userId)
        .eq('work_date', today)
        .maybeSingle();
  }

  Future<void> clockIn() async {
    await _client.rpc('clock_in');
  }

  Future<void> clockOut() async {
    await _client.rpc('clock_out');
  }

  Future<List<Map<String, dynamic>>> recordsBetween({
    required String userId,
    required DateTime start,
    required DateTime end,
  }) async {
    final data = await _client
        .from('attendance')
        .select()
        .eq('user_id', userId)
        .gte('work_date', AppTime.dateKey(start))
        .lte('work_date', AppTime.dateKey(end))
        .order('work_date', ascending: false);
    return List<Map<String, dynamic>>.from(data);
  }
}
