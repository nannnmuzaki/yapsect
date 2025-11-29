import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/auth_service.dart';
import '../services/database_service.dart';
import '../services/encryption_service.dart';
import '../services/secure_storage_service.dart';

// Supabase client provider
final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

// Service providers
final encryptionServiceProvider = Provider<EncryptionService>((ref) {
  return EncryptionService();
});

final secureStorageServiceProvider = Provider<SecureStorageService>((ref) {
  return SecureStorageService();
});

final authServiceProvider = Provider<AuthService>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  final encryption = ref.watch(encryptionServiceProvider);
  final secureStorage = ref.watch(secureStorageServiceProvider);
  return AuthService(supabase, encryption, secureStorage);
});

final databaseServiceProvider = Provider<DatabaseService>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  final encryption = ref.watch(encryptionServiceProvider);
  final secureStorage = ref.watch(secureStorageServiceProvider);
  return DatabaseService(supabase, encryption, secureStorage);
});

// Auth state provider
final authStateProvider = StreamProvider<AuthState>((ref) {
  final authService = ref.watch(authServiceProvider);
  return authService.authStateChanges;
});

// Current user provider
final currentUserProvider = Provider<User?>((ref) {
  final authState = ref.watch(authStateProvider);
  return authState.whenData((state) => state.session?.user).value;
});

// Current user ID provider (String, easier to compare for changes)
final currentUserIdProvider = Provider<String?>((ref) {
  final user = ref.watch(currentUserProvider);
  return user?.id;
});

// Is authenticated provider
final isAuthenticatedProvider = Provider<bool>((ref) {
  final user = ref.watch(currentUserProvider);
  return user != null;
});
