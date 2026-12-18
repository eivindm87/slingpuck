import 'package:flutter/foundation.dart';

class AppConfig {
  AppConfig._();

  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get isConfigured =>
      supabaseUrl.trim().isNotEmpty && supabaseAnonKey.trim().isNotEmpty;

  static String get authRedirectUrl {
    if (kIsWeb) return Uri.base.origin;
    return 'slingpuck://login-callback';
  }
}
