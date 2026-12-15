import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hisaab_kitaab/app.dart';
import 'package:hisaab_kitaab/core/auth/secure_session_storage.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// DSN is injected at build time via --dart-define=SENTRY_DSN=https://...
// If not provided, Sentry runs in no-op mode (no events sent).
const _sentryDsn = String.fromEnvironment('SENTRY_DSN', defaultValue: '');

// Overrides the .env URL, e.g. http://127.0.0.1:54321 for a USB phone using the
// local Supabase through `adb reverse`.
const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load();

  final url = _supabaseUrl.isEmpty ? dotenv.env['SUPABASE_URL']! : _supabaseUrl;
  await Supabase.initialize(
    url: url,
    authOptions: FlutterAuthClientOptions(
      localStorage: SecureSessionStorage(url),
      detectSessionInUri: false,
    ),
    anonKey: _supabaseAnonKey.isEmpty
        ? dotenv.env['SUPABASE_ANON_KEY']!
        : _supabaseAnonKey,
  );

  GoogleFonts.config.allowRuntimeFetching = false;

  await SentryFlutter.init((options) {
    options.dsn = _sentryDsn;
    options.tracesSampleRate = 0.2;
  }, appRunner: () => runApp(const ProviderScope(child: HisaabKitaabApp())));
}
