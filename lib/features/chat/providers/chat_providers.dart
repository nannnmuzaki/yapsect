import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_chat_core/flutter_chat_core.dart' as core;
import '../../../core/providers/providers.dart';
import '../../../models/message.dart' as app_models;

/// Provider for fetching user profiles for ALL message authors in a room
/// (including users who are no longer participants)
final messageAuthorProfilesProvider =
    FutureProvider.family<Map<String, core.User>, String>((ref, roomId) async {
      final supabase = ref.watch(supabaseClientProvider);

      // Get all unique author IDs from messages in this room
      final messagesData = await supabase
          .from('messages')
          .select('user_id')
          .eq('room_id', roomId);

      final authorIds = (messagesData as List)
          .map((m) => m['user_id'] as String)
          .toSet() // Remove duplicates
          .toList();

      if (authorIds.isEmpty) return {};

      // Fetch profiles for all authors
      final profilesData = await supabase
          .from('profiles')
          .select('id, username, avatar_url')
          .inFilter('id', authorIds);

      final profiles = <String, core.User>{};
      for (final profileData in profilesData as List) {
        profiles[profileData['id']] = core.User(
          id: profileData['id'],
          name: profileData['username'] ?? 'Unknown User',
          imageSource: profileData['avatar_url'],
        );
      }

      return profiles;
    });

/// Provider for fetching current room participants (for Room Info screen)
final roomUserProfilesProvider =
    FutureProvider.family<Map<String, core.User>, String>((ref, roomId) async {
      final dbService = ref.watch(databaseServiceProvider);
      final participants = await dbService.getRoomParticipants(roomId);

      final profiles = <String, core.User>{};
      for (final participant in participants) {
        final profileData = participant['profiles'] as Map<String, dynamic>?;

        profiles[participant['user_id']] = core.User(
          id: participant['user_id'],
          name: profileData?['username'] ?? 'Unknown User',
          imageSource: profileData?['avatar_url'],
        );
      }

      return profiles;
    });

/// Provider for the ChatController for a specific room
final chatControllerProvider =
    Provider.family<core.InMemoryChatController, String>((ref, roomId) {
      final controller = core.InMemoryChatController();

      ref.onDispose(() {
        controller.dispose();
      });

      return controller;
    });

/// Provider that listens to message stream and updates ChatController
final messageListenerProvider = StreamProvider.family<void, String>((
  ref,
  roomId,
) async* {
  final dbService = ref.watch(databaseServiceProvider);
  final encryptionService = ref.watch(encryptionServiceProvider);
  final chatController = ref.watch(chatControllerProvider(roomId));

  final roomKey = await dbService.getRoomKey(roomId);
  if (roomKey == null) {
    throw Exception('Room key not found - cannot decrypt messages');
  }

  await for (final messagesData in dbService.watchRoomMessages(roomId)) {
    final decryptedMessages = <core.Message>[];

    for (final messageData in messagesData) {
      try {
        final message = app_models.Message.fromJson(messageData);

        final decryptedContent = encryptionService.decryptMessage(
          message.content,
          roomKey,
        );

        decryptedMessages.add(
          core.TextMessage(
            id: message.id,
            authorId: message.userId,
            text: decryptedContent,
            createdAt: message.createdAt,
          ),
        );
      } catch (e) {
        print('Failed to decrypt message: $e');
      }
    }

    decryptedMessages.sort((a, b) {
      final aTime = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bTime = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return aTime.compareTo(bTime);
    });

    await chatController.setMessages(decryptedMessages);

    yield null;
  }
});

/// Provider for sending messages
final sendMessageProvider =
    Provider.family<Future<void> Function(String), String>((ref, roomId) {
      return (String messageText) async {
        final dbService = ref.read(databaseServiceProvider);
        final encryptionService = ref.read(encryptionServiceProvider);

        final roomKey = await dbService.getRoomKey(roomId);
        if (roomKey == null) {
          throw Exception('Room key not found - cannot encrypt message');
        }

        final encryptedContent = encryptionService.encryptMessage(
          messageText,
          roomKey,
        );

        await dbService.sendMessage(
          roomId: roomId,
          encryptedContent: encryptedContent,
        );
      };
    });

/// Provider for deleting messages
final deleteMessageProvider = Provider<Future<void> Function(String)>((ref) {
  return (String messageId) async {
    final dbService = ref.read(databaseServiceProvider);
    await dbService.deleteMessage(messageId);
  };
});
