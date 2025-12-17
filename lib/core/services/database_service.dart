import 'package:supabase_flutter/supabase_flutter.dart';
import 'encryption_service.dart';
import 'secure_storage_service.dart';

/// Service for database operations (Rooms, Messages, Participants)
class DatabaseService {
  final SupabaseClient _supabase;
  final EncryptionService _encryptionService;
  final SecureStorageService _secureStorage;

  DatabaseService(this._supabase, this._encryptionService, this._secureStorage);

  String? get currentUserId => _supabase.auth.currentUser?.id;

  // ==================== ROOMS ====================

  /// Create a new room atomically (Safe from network errors)
  Future<Map<String, dynamic>> createRoom({
    required String name,
    required String roomKey,
  }) async {
    if (currentUserId == null) throw Exception('User not authenticated');

    try {
      final masterKey = await _secureStorage.getMasterKey(currentUserId!);
      if (masterKey == null) throw Exception('Master key not found');

      final encryptedRoomKey = _encryptionService.encryptRoomKey(
        roomKey,
        masterKey,
      );

      final response = await _supabase.rpc(
        'create_room_atomic',
        params: {'room_name': name, 'encrypted_room_key': encryptedRoomKey},
      );

      return response as Map<String, dynamic>;
    } catch (e) {
      throw Exception('Failed to create room: $e');
    }
  }

  /// Get all rooms for current user (with decrypted room keys)
  Future<List<Map<String, dynamic>>> getUserRooms() async {
    if (currentUserId == null) throw Exception('User not authenticated');

    try {
      final masterKey = await _secureStorage.getMasterKey(currentUserId!);
      if (masterKey == null) throw Exception('Master key not found');

      final response = await _supabase
          .from('room_participants')
          .select('room_id, room_key, rooms(id, name, created_by, created_at)')
          .eq('user_id', currentUserId!);

      return (response as List).map((item) {
        final roomData = item['rooms'] as Map<String, dynamic>;
        final encryptedRoomKey = item['room_key'] as String;

        try {
          final decryptedRoomKey = _encryptionService.decryptRoomKey(
            encryptedRoomKey,
            masterKey,
          );

          return {...roomData, 'roomKey': decryptedRoomKey};
        } catch (e) {
          throw Exception('Failed to decrypt room key: $e');
        }
      }).toList();
    } catch (e) {
      throw Exception('Failed to fetch rooms: $e');
    }
  }

  /// Get room details by ID
  Future<Map<String, dynamic>?> getRoom(String roomId) async {
    try {
      final response = await _supabase
          .from('rooms')
          .select()
          .eq('id', roomId)
          .maybeSingle();

      return response;
    } catch (e) {
      throw Exception('Failed to fetch room: $e');
    }
  }

  /// Delete a room (only creator can do this via RLS)
  Future<void> deleteRoom(String roomId) async {
    try {
      await _supabase.from('rooms').delete().eq('id', roomId);
    } catch (e) {
      throw Exception('Failed to delete room: $e');
    }
  }

  // ==================== PARTICIPANTS ====================

  /// Add a participant to a room
  Future<void> addParticipant({
    required String roomId,
    required String userId,
    required String roomKey,
  }) async {
    try {
      final masterKey = await _secureStorage.getMasterKey(currentUserId!);
      if (masterKey == null) throw Exception('Master key not found');

      final encryptedRoomKey = _encryptionService.encryptRoomKey(
        roomKey,
        masterKey,
      );

      await _supabase.from('room_participants').insert({
        'room_id': roomId,
        'user_id': userId,
        'room_key': encryptedRoomKey,
      });
    } catch (e) {
      throw Exception('Failed to add participant: $e');
    }
  }

  /// Get room key for current user in a specific room (decrypted)
  Future<String?> getRoomKey(String roomId) async {
    if (currentUserId == null) throw Exception('User not authenticated');

    try {
      final response = await _supabase
          .from('room_participants')
          .select('room_key')
          .eq('room_id', roomId)
          .eq('user_id', currentUserId!)
          .maybeSingle();

      if (response == null || response['room_key'] == null) return null;

      final masterKey = await _secureStorage.getMasterKey(currentUserId!);
      if (masterKey == null) throw Exception('Master key not found');

      final encryptedRoomKey = response['room_key'] as String;
      return _encryptionService.decryptRoomKey(encryptedRoomKey, masterKey);
    } catch (e) {
      throw Exception('Failed to fetch room key: $e');
    }
  }

  /// Get all participants in a room
  Future<List<Map<String, dynamic>>> getRoomParticipants(String roomId) async {
    try {
      final participantData = await _supabase
          .from('room_participants')
          .select('user_id')
          .eq('room_id', roomId);

      final userIds = (participantData as List)
          .map((p) => p['user_id'] as String)
          .toList();

      if (userIds.isEmpty) return [];

      final profilesData = await _supabase
          .from('profiles')
          .select('id, username, avatar_url')
          .inFilter('id', userIds);

      return userIds.map((userId) {
        final profile = (profilesData as List).firstWhere(
          (p) => p['id'] == userId,
          orElse: () => {'id': userId, 'username': null, 'avatar_url': null},
        );

        return {
          'user_id': userId,
          'profiles': {
            'username': profile['username'],
            'avatar_url': profile['avatar_url'],
          },
        };
      }).toList();
    } catch (e) {
      throw Exception('Failed to fetch participants: $e');
    }
  }

  /// Leave a room
  Future<void> leaveRoom(String roomId) async {
    if (currentUserId == null) throw Exception('User not authenticated');

    try {
      await _supabase
          .from('room_participants')
          .delete()
          .eq('room_id', roomId)
          .eq('user_id', currentUserId!);
    } catch (e) {
      throw Exception('Failed to leave room: $e');
    }
  }

  /// Kick a user from a room (owner only via RLS)
  Future<void> kickUser(String roomId, String userId) async {
    try {
      await _supabase
          .from('room_participants')
          .delete()
          .eq('room_id', roomId)
          .eq('user_id', userId);
    } catch (e) {
      throw Exception('Failed to kick user: $e');
    }
  }

  // ==================== MESSAGES ====================

  /// Send a message to a room (content should be pre-encrypted)
  Future<Map<String, dynamic>> sendMessage({
    required String roomId,
    required String encryptedContent,
  }) async {
    if (currentUserId == null) throw Exception('User not authenticated');

    try {
      final response = await _supabase
          .from('messages')
          .insert({
            'room_id': roomId,
            'user_id': currentUserId,
            'content': encryptedContent,
          })
          .select()
          .single();

      return response;
    } catch (e) {
      throw Exception('Failed to send message: $e');
    }
  }

  /// Get messages for a room
  Future<List<Map<String, dynamic>>> getRoomMessages(String roomId) async {
    try {
      final response = await _supabase
          .from('messages')
          .select(
            'id, content, created_at, user_id, profiles(username, avatar_url)',
          )
          .eq('room_id', roomId)
          .order('created_at', ascending: true);

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      throw Exception('Failed to fetch messages: $e');
    }
  }

  /// Listen to new messages in a room (Realtime with DELETE events)
  Stream<List<Map<String, dynamic>>> watchRoomMessages(String roomId) {
    return _supabase
        .from('messages')
        .stream(primaryKey: ['id']) // Enable DELETE event tracking
        .eq('room_id', roomId)
        .order('created_at')
        .asyncMap((messages) async {
          final userIds = messages.map((m) => m['user_id'] as String).toSet();

          final profilesResponse = await _supabase
              .from('profiles')
              .select('id, username, avatar_url')
              .inFilter('id', userIds.toList());

          final profileMap = <String, Map<String, dynamic>>{};
          for (final profile in profilesResponse) {
            profileMap[profile['id']] = profile;
          }

          return messages.map((message) {
            final userId = message['user_id'] as String;
            final profile = profileMap[userId];

            return {
              ...message,
              'profiles': {
                'username': profile?['username'],
                'avatar_url': profile?['avatar_url'],
              },
            };
          }).toList();
        });
  }

  /// Update room name (owner only via RLS)
Future<void> updateRoomName(String roomId, String newName) async {
  try {
    await _supabase
        .from('rooms')
        .update({'name': newName})
        .eq('id', roomId);
  } catch (e) {
    throw Exception('Failed to update room name: $e');
  }
}


  /// Delete a message
  Future<void> deleteMessage(String messageId) async {
    try {
      await _supabase.from('messages').delete().eq('id', messageId);
    } catch (e) {
      throw Exception('Failed to delete message: $e');
    }
  }
}
