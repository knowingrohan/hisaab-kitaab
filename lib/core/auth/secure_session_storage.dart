import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show LocalStorage;

// Never silently wipe the PIN or the session on a transient Keystore error.
const deviceSecrets = FlutterSecureStorage(
  aOptions: AndroidOptions(resetOnError: false),
);

/// Retain Supabase's project-specific key to migrate sessions in place.
class SecureSessionStorage extends LocalStorage {
  SecureSessionStorage(String url)
    : _key = 'sb-${Uri.parse(url).host.split('.').first}-auth-token';

  final String _key;

  @override
  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final legacy = prefs.getString(_key);
    if (legacy == null) return;
    // A previous attempt may have completed the write before being interrupted.
    if (await accessToken() == null) await persistSession(legacy);
    if (!await prefs.remove(_key)) {
      throw StateError('Could not clear legacy authentication data');
    }
  }

  @override
  Future<String?> accessToken() => deviceSecrets.read(key: _key);

  @override
  Future<bool> hasAccessToken() => deviceSecrets.containsKey(key: _key);

  @override
  Future<void> persistSession(String persistSessionString) =>
      deviceSecrets.write(key: _key, value: persistSessionString);

  @override
  Future<void> removePersistedSession() => deviceSecrets.delete(key: _key);
}
