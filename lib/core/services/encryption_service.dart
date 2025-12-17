import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:encrypt/encrypt.dart';
import 'package:crypto/crypto.dart';
import 'package:pointycastle/export.dart';

/// Service for handling AES encryption and decryption of messages
class EncryptionService {
  /// Derive a master key from user password using PBKDF2
  /// This is the key that encrypts all room keys
  String deriveMasterKey(String password, String userId) {
    // Use userId as salt (unique per user)
    final salt = utf8.encode(userId);

    final derivator = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64));
    derivator.init(Pbkdf2Parameters(salt, 100000, 32)); // 100k iterations

    final key = derivator.process(utf8.encode(password));
    return base64Url.encode(key);
  }

  /// Encrypt a room key with the user's master key
  /// This is what gets stored in the database
  String encryptRoomKey(String roomKey, String masterKey) {
    try {
      final key = Key(base64Url.decode(masterKey));
      final iv = _generateIV();
      final encrypter = Encrypter(AES(key, mode: AESMode.cbc));

      final encrypted = encrypter.encrypt(roomKey, iv: iv);
      return '${base64Url.encode(iv.bytes)}:${encrypted.base64}';
    } catch (e) {
      throw Exception('Room key encryption failed: $e');
    }
  }

  /// Decrypt a room key using the user's master key
  /// Retrieves the actual room key for message encryption
  String decryptRoomKey(String encryptedRoomKey, String masterKey) {
    try {
      final parts = encryptedRoomKey.split(':');
      if (parts.length != 2) {
        throw Exception('Invalid encrypted room key format');
      }

      final key = Key(base64Url.decode(masterKey));
      final iv = IV(base64Url.decode(parts[0]));
      final encrypter = Encrypter(AES(key, mode: AESMode.cbc));

      final encrypted = Encrypted.fromBase64(parts[1]);
      return encrypter.decrypt(encrypted, iv: iv);
    } catch (e) {
      throw Exception('Room key decryption failed: $e');
    }
  }

  /// Generate a room fingerprint for verification
  /// Users can compare this to ensure they have the correct room
  String getRoomFingerprint(String roomId, String creatorId) {
    final data = '$roomId:$creatorId';
    final hash = sha256.convert(utf8.encode(data)).toString();
    return hash.substring(0, 8).toUpperCase(); // First 8 chars
  }

  /// Generate a random AES-256 key
  String generateAESKey() {
    final random = Random.secure();
    final keyBytes = List<int>.generate(32, (_) => random.nextInt(256));
    return base64Url.encode(keyBytes);
  }

  /// Generate a random IV (Initialization Vector)
  IV _generateIV() {
    final random = Random.secure();
    final ivBytes = List<int>.generate(16, (_) => random.nextInt(256));
    return IV(Uint8List.fromList(ivBytes));
  }

  /// Encrypt a plain text message using the provided AES key
  /// Returns: base64 encoded string in format "iv:encryptedData"
  String encryptMessage(String plainText, String base64Key) {
    try {
      final key = Key(base64Url.decode(base64Key));
      final iv = _generateIV();
      final encrypter = Encrypter(AES(key, mode: AESMode.cbc));

      final encrypted = encrypter.encrypt(plainText, iv: iv);

      // Combine IV and encrypted data for storage
      return '${base64Url.encode(iv.bytes)}:${encrypted.base64}';
    } catch (e) {
      throw Exception('Encryption failed: $e');
    }
  }

  /// Decrypt an encrypted message using the provided AES key
  /// Expects input in format "iv:encryptedData"
  String decryptMessage(String encryptedText, String base64Key) {
    try {
      final parts = encryptedText.split(':');
      if (parts.length != 2) {
        throw Exception('Invalid encrypted message format');
      }

      final key = Key(base64Url.decode(base64Key));
      final iv = IV(base64Url.decode(parts[0]));
      final encrypter = Encrypter(AES(key, mode: AESMode.cbc));

      final encrypted = Encrypted.fromBase64(parts[1]);
      return encrypter.decrypt(encrypted, iv: iv);
    } catch (e) {
      throw Exception('Decryption failed: $e');
    }
  }

  /// Hash a string using SHA-256 (useful for room IDs)
  String hashString(String input) {
    final bytes = utf8.encode(input);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  /// Generate a shareable room ID (8 characters, alphanumeric)
  String generateRoomId() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random.secure();
    return List.generate(8, (_) => chars[random.nextInt(chars.length)]).join();
  }
}
