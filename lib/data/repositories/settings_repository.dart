import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/app_settings.dart';

class SettingsRepository {
  SettingsRepository(this._client);

  final SupabaseClient _client;

  Future<AppSettings> fetch() async {
    final data = await _client
        .from('settings')
        .select()
        .eq('id', 1)
        .maybeSingle();
    if (data == null) return AppSettings.defaults();
    return AppSettings.fromMap(data);
  }

  Future<void> save(AppSettings settings) async {
    await _client.from('settings').upsert(settings.toMap());
  }
}
