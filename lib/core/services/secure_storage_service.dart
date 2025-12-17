import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Service for securely storing sensitive data like master keys
class SecureStorageService {
  static const _masterKeyKey = 'master_key';
  static const _userIdKey = 'user_id';

  // Modern API with encrypted shared preferences (v9.x)
  final FlutterSecureStorage _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  /// Store the user's master key securely
  Future<void> storeMasterKey(String masterKey) async {
    await _storage.write(key: _masterKeyKey, value: masterKey);
  }

  /// Retrieve the user's master key
  Future<String?> getMasterKey(String userId) async {
    return await _storage.read(key: _masterKeyKey);
  }

  /// Store the current user ID
  Future<void> storeUserId(String userId) async {
    await _storage.write(key: _userIdKey, value: userId);
  }

  /// Get the stored user ID
  Future<String?> getUserId() async {
    return await _storage.read(key: _userIdKey);
  }

  /// Delete the user's master key (on logout)
  Future<void> deleteMasterKey(String userId) async {
    await _storage.delete(key: _masterKeyKey);
  }

  /// Delete all stored keys
  Future<void> clearAll() async {
    await _storage.deleteAll();
  }
}
