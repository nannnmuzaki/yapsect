import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Core constants for the Yapsect app
/// Sensitive config (Supabase) is loaded from .env file
class AppConstants {
  // Supabase Configuration (loaded from .env)
  static String get supabaseUrl => dotenv.env['SUPABASE_URL'] ?? '';
  static String get supabasePublishableKey =>
      dotenv.env['SUPABASE_PUBLISHABLE_KEY'] ?? '';

  // Encryption
  static const int aesKeyLength = 32; // 256 bits
  static const int ivLength = 16; // 128 bits

  // UI
  static const String appName = 'Yapsect';
  static const String privacyMessage =
      'End-to-end encrypted. Your messages are secure.';
}
