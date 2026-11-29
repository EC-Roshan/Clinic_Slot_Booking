import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  // Hosted Supabase default configuration constants (can be overridden via environment)
  static const String defaultUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://placeholder-project.supabase.co',
  );

  static const String defaultAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'placeholder-anon-key',
  );

  static bool _isInitialized = false;
  static bool get isInitialized => _isInitialized;

  static SupabaseClient? get client {
    if (_isInitialized) {
      try {
        return Supabase.instance.client;
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  static Future<void> initialize({String? url, String? anonKey}) async {
    final finalUrl = url ?? defaultUrl;
    final finalKey = anonKey ?? defaultAnonKey;

    if (finalUrl.contains('placeholder')) {
      debugPrint('Hosted Supabase URL not provided. Running in Demo / Integrated mode.');
      _isInitialized = false;
      return;
    }

    try {
      await Supabase.initialize(
        url: finalUrl,
        // ignore: deprecated_member_use
        anonKey: finalKey,
      );
      _isInitialized = true;
      debugPrint('Connected to hosted Supabase at $finalUrl');
    } catch (e) {
      debugPrint('Supabase initialization failed: $e');
      _isInitialized = false;
    }
  }
}
