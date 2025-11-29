import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_chat_core/flutter_chat_core.dart' as core;
import '../../../core/providers/providers.dart';
import '../../../models/message.dart' as app_models;

/// Provider for fetching user profiles in a room
final roomUserProfilesProvider =
    FutureProvider.family<Map<String, core.User>, String>((ref, roomId) async {
      final dbService = ref.watch(databaseServiceProvider);
      final participants = await dbService.getRoomParticipants(roomId);

      final profiles = <String, core.User>{};
      for (final participant in participants) {
        profiles[participant['user_id']] = core.User(
          id: participant['user_id'],
          name: participant['username'] ?? 'Unknown',
          imageSource: participant['avatar_url'],
        );
      }

      return profiles;
    });

/// Provider for the ChatController for a specific room
final chatControllerProvider =
    Provider.family<core.InMemoryChatController, String>((ref, roomId) {
      final controller = core.InMemoryChatController();

      // Dispose when provider is destroyed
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

  // Get the room key for decryption
  final roomKey = await dbService.getRoomKey(roomId);
  if (roomKey == null) {
    throw Exception('Room key not found - cannot decrypt messages');
  }

  // Stream messages from database
  await for (final messagesData in dbService.watchRoomMessages(roomId)) {
    final decryptedMessages = <core.Message>[];

    for (final messageData in messagesData) {
      try {
        final message = app_models.Message.fromJson(messageData);

        // Decrypt the message content
        final decryptedContent = encryptionService.decryptMessage(
          message.content,
          roomKey,
        );

        // Convert to flutter_chat_core format
        decryptedMessages.add(
          core.TextMessage(
            id: message.id,
            authorId: message.userId,
            text: decryptedContent,
            createdAt: message.createdAt,
          ),
        );
      } catch (e) {
        // Skip messages that fail to decrypt
        print('Failed to decrypt message: $e');
      }
    }

    // Sort by timestamp (oldest first, ChatController expects this)
    decryptedMessages.sort((a, b) {
      final aTime = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bTime = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return aTime.compareTo(bTime);
    });

    // Update the ChatController
    await chatController.setMessages(decryptedMessages);

    yield null; // Just signal that update happened
  }
});

/// Provider for sending messages
final sendMessageProvider =
    Provider.family<Future<void> Function(String), String>((ref, roomId) {
      return (String messageText) async {
        final dbService = ref.read(databaseServiceProvider);
        final encryptionService = ref.read(encryptionServiceProvider);

        // Get the room key for encryption
        final roomKey = await dbService.getRoomKey(roomId);
        if (roomKey == null) {
          throw Exception('Room key not found - cannot encrypt message');
        }

        // Encrypt the message
        final encryptedContent = encryptionService.encryptMessage(
          messageText,
          roomKey,
        );

        // Send to database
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
