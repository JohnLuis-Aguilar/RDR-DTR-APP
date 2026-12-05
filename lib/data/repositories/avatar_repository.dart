import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

class AvatarRepository {
  AvatarRepository(this._client);

  final SupabaseClient _client;

  Future<String?> signedUrl(String path) async {
    if (path.trim().isEmpty) return null;
    try {
      return await _client.storage
          .from('avatars')
          .createSignedUrl(path, 3600);
    } catch (_) {
      return null;
    }
  }

  Future<String> upload({
    required String userId,
    required Uint8List bytes,
    required String extension,
    required String contentType,
  }) async {
    final path =
        '$userId/${DateTime.now().millisecondsSinceEpoch}.$extension';
    await _client.storage.from('avatars').uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(contentType: contentType, upsert: true),
    );
    return path;
  }

  Future<void> setMyAvatar(String? path) async {
    await _client.rpc('set_my_avatar', params: {'p_path': path});
  }

  Future<void> remove(String path) async {
    try {
      await _client.storage.from('avatars').remove([path]);
    } catch (_) {}
  }
}
