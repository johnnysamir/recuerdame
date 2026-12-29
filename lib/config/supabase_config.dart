import 'package:shared_preferences/shared_preferences.dart';

class SupabaseConfig {
  static const String _prefUrlKey = 'supabase_url';
  static const String _prefAnonKey = 'supabase_anon_key';

  // Pueden inyectarse al compilar el APK:
  // flutter build apk --release --dart-define=SUPABASE_URL=https://xxx.supabase.co --dart-define=SUPABASE_ANON_KEY=xxx
  static const String envUrl = String.fromEnvironment('SUPABASE_URL');
  static const String envAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  final String url;
  final String anonKey;

  const SupabaseConfig({required this.url, required this.anonKey});

  bool get isValid =>
      url.trim().startsWith('https://') && anonKey.trim().length > 20;

  static Future<SupabaseConfig?> load() async {
    if (envUrl.isNotEmpty && envAnonKey.isNotEmpty) {
      return const SupabaseConfig(url: envUrl, anonKey: envAnonKey);
    }
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString(_prefUrlKey) ?? '';
    final savedKey = prefs.getString(_prefAnonKey) ?? '';
    final cfg = SupabaseConfig(url: savedUrl, anonKey: savedKey);
    return cfg.isValid ? cfg : null;
  }

  static Future<void> save(String url, String anonKey) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefUrlKey, url.trim());
    await prefs.setString(_prefAnonKey, anonKey.trim());
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefUrlKey);
    await prefs.remove(_prefAnonKey);
  }
}
