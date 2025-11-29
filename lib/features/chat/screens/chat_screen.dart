import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_chat_ui/flutter_chat_ui.dart';
import 'package:flutter_chat_core/flutter_chat_core.dart' as core;
import '../../../models/room.dart' as app_models;
import '../../../core/providers/providers.dart';
import '../providers/chat_providers.dart';
import '../widgets/share_room_dialog.dart';

class ChatScreen extends ConsumerStatefulWidget {
  final app_models.Room room;

  const ChatScreen({required this.room, super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  String? _lastUserId;

  @override
  void initState() {
    super.initState();
    // Store initial user ID
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _lastUserId = ref.read(currentUserIdProvider);
    });
  }

  void _invalidateChatProviders() {
    ref.invalidate(chatControllerProvider(widget.room.id));
    ref.invalidate(messageListenerProvider(widget.room.id));
    ref.invalidate(roomUserProfilesProvider(widget.room.id));
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = ref.watch(currentUserIdProvider);

    // Check if user ID has changed
    if (_lastUserId != null && _lastUserId != currentUserId) {
      // User changed! Invalidate all chat data
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _invalidateChatProviders();
        setState(() => _lastUserId = currentUserId);
      });
    }

    final chatController = ref.watch(chatControllerProvider(widget.room.id));
    final messageListenerAsync = ref.watch(
      messageListenerProvider(widget.room.id),
    );
    final encryptionService = ref.watch(encryptionServiceProvider);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.room.name),
            Text(
              'End-to-end encrypted',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: Colors.grey),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: 'Share Room',
            onPressed: () {
              if (currentUserId == null) return;

              // Generate fingerprint
              final fingerprint = encryptionService.getRoomFingerprint(
                widget.room.id,
                currentUserId,
              );

              showDialog(
                context: context,
                builder: (context) => ShareRoomDialog(
                  room: widget.room,
                  roomFingerprint: fingerprint,
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.info_outline),
            tooltip: 'Room Info',
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Room info coming soon')),
              );
            },
          ),
        ],
      ),
      body: messageListenerAsync.when(
        data: (_) {
          if (currentUserId == null) {
            return const Center(child: Text('Not authenticated'));
          }

          return Chat(
            currentUserId: currentUserId,
            resolveUser: (String userId) async {
              final profiles = await ref.read(
                roomUserProfilesProvider(widget.room.id).future,
              );
              return profiles[userId];
            },
            chatController: chatController,
            onMessageSend: (String text) async {
              await ref.read(sendMessageProvider(widget.room.id))(text);
            },
            theme: core.ChatTheme.fromThemeData(Theme.of(context)),
          );
        },
        loading: () => const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Loading messages...'),
            ],
          ),
        ),
        error: (error, stack) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.red),
              const SizedBox(height: 16),
              Text('Error: $error'),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  ref.invalidate(messageListenerProvider(widget.room.id));
                },
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
