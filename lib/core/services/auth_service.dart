import 'package:supabase_flutter/supabase_flutter.dart';
import 'encryption_service.dart';
import 'secure_storage_service.dart';

/// Service for handling authentication with Supabase
class AuthService {
  final SupabaseClient _supabase;
  final EncryptionService _encryptionService;
  final SecureStorageService _secureStorage;

  AuthService(this._supabase, this._encryptionService, this._secureStorage);

  /// Get current user
  User? get currentUser => _supabase.auth.currentUser;

  /// Get current user ID
  String? get currentUserId => _supabase.auth.currentUser?.id;

  /// Check if user is authenticated
  bool get isAuthenticated => _supabase.auth.currentUser != null;

  /// Sign up with email and password
  Future<AuthResponse> signUp({
    required String email,
    required String password,
    String? username,
  }) async {
    try {
      final response = await _supabase.auth.signUp(
        email: email,
        password: password,
        data: username != null ? {'username': username} : null,
      );

      // Create profile and master key if sign up successful
      if (response.user != null) {
        final userId = response.user!.id;

        // Create user profile
        if (username != null) {
          await _createUserProfile(userId, username);
        }

        // Generate and store master key
        await _generateAndStoreMasterKey(password, userId);
      }

      return response;
    } catch (e) {
      throw Exception('Sign up failed: $e');
    }
  }

  /// Sign in with email and password
  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );

      // Generate and store master key on login
      if (response.user != null) {
        await _generateAndStoreMasterKey(password, response.user!.id);
      }

      return response;
    } catch (e) {
      throw Exception('Sign in failed: $e');
    }
  }

  /// Sign out and clear stored master key
  Future<void> signOut() async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId != null) {
        await _secureStorage.deleteMasterKey(userId);
      }
      await _supabase.auth.signOut();
      await _secureStorage.clearAll();
    } catch (e) {
      throw Exception('Sign out failed: $e');
    }
  }

  /// Generate master key from password and store securely
  Future<void> _generateAndStoreMasterKey(
    String password,
    String userId,
  ) async {
    try {
      final masterKey = _encryptionService.deriveMasterKey(password, userId);
      await _secureStorage.storeMasterKey(masterKey);
      await _secureStorage.storeUserId(userId);
    } catch (e) {
      throw Exception('Failed to generate master key: $e');
    }
  }

  /// Listen to auth state changes
  Stream<AuthState> get authStateChanges => _supabase.auth.onAuthStateChange;

  /// Create user profile in the profiles table
  Future<void> _createUserProfile(String userId, String username) async {
    try {
      await _supabase.from('profiles').insert({
        'id': userId,
        'username': username,
        'avatar_url': null,
      });
    } catch (e) {
      // Profile creation failed, but user is still registered
      // Use debugPrint instead of print for production-safe logging
      throw Exception('Profile creation failed: $e');
    }
  }

  /// Update user profile
  Future<void> updateProfile({String? username, String? avatarUrl}) async {
    if (currentUserId == null) throw Exception('User not authenticated');

    try {
      final updates = <String, dynamic>{};
      if (username != null) updates['username'] = username;
      if (avatarUrl != null) updates['avatar_url'] = avatarUrl;

      await _supabase.from('profiles').update(updates).eq('id', currentUserId!);
    } catch (e) {
      throw Exception('Profile update failed: $e');
    }
  }

  /// Get user profile
  Future<Map<String, dynamic>?> getUserProfile(String userId) async {
    try {
      final response = await _supabase
          .from('profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();

      return response;
    } catch (e) {
      throw Exception('Failed to fetch profile: $e');
    }
  }
}
