import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_chat_ui/flutter_chat_ui.dart';
import 'package:flutter_chat_core/flutter_chat_core.dart' as core;
import '../../../models/room.dart' as app_models;
import '../../../core/providers/providers.dart';
import '../providers/chat_providers.dart';
import '../widgets/share_room_dialog.dart';
import 'room_info_screen.dart';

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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _lastUserId = ref.read(currentUserIdProvider);
    });
  }

  void _invalidateChatProviders() {
    ref.invalidate(chatControllerProvider(widget.room.id));
    ref.invalidate(messageListenerProvider(widget.room.id));
    ref.invalidate(messageAuthorProfilesProvider(widget.room.id));
  }

  Future<void> _handleMessageAction(core.Message message) async {
    final currentUserId = ref.read(currentUserIdProvider);
    final isOwnMessage = message.authorId == currentUserId;

    if (!mounted) return;

    // FIX: Show action sheet for all messages, but different options
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.copy),
              title: const Text('Copy Message'),
              onTap: () => Navigator.pop(context, 'copy'),
            ),
            // FIX: Only show delete option for own messages
            if (isOwnMessage)
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text(
                  'Delete Message',
                  style: TextStyle(color: Colors.red),
                ),
                onTap: () => Navigator.pop(context, 'delete'),
              ),
            ListTile(
              leading: const Icon(Icons.close),
              title: const Text('Cancel'),
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );

    if (action == null || !mounted) return;

    if (action == 'copy') {
      if (message is core.TextMessage) {
        await Clipboard.setData(ClipboardData(text: message.text));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Message copied to clipboard'),
              duration: Duration(seconds: 2),
            ),
          );
        }
      }
    } else if (action == 'delete') {
      if (!mounted) return;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Delete Message?'),
          content: const Text(
            'This message will be permanently deleted. This action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text('Delete'),
            ),
          ],
        ),
      );

      if (confirmed == true && mounted) {
        try {
          await ref.read(deleteMessageProvider)(message.id);
          // Message will be removed via Realtime subscription
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Message deleted'),
                duration: Duration(seconds: 2),
              ),
            );
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Failed to delete message: $e'),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = ref.watch(currentUserIdProvider);

    if (_lastUserId != null && _lastUserId != currentUserId) {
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
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => RoomInfoScreen(room: widget.room),
                ),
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

          final profilesAsync = ref.watch(
            messageAuthorProfilesProvider(widget.room.id),
          );

          return profilesAsync.when(
            data: (profiles) {
              return Chat(
                currentUserId: currentUserId,
                resolveUser: (String userId) async {
                  return profiles[userId] ??
                      core.User(id: userId, name: 'Deleted User');
                },
                chatController: chatController,
                onMessageSend: (String text) async {
                  await ref.read(sendMessageProvider(widget.room.id))(text);
                },
                builders: core.Builders(
                  chatMessageBuilder:
                      (
                        context,
                        message,
                        index,
                        animation,
                        child, {
                        bool? isRemoved,
                        required bool isSentByMe,
                        core.MessageGroupStatus? groupStatus,
                      }) {
                        final shouldShowUsername =
                            (groupStatus?.isFirst ?? true) &&
                            !isSentByMe &&
                            isRemoved != true;

                        // Wrap the actual message bubble (child) with GestureDetector
                        final wrappedChild = GestureDetector(
                          onLongPress: () => _handleMessageAction(message),
                          behavior: HitTestBehavior.opaque,
                          child: child,
                        );

                        return ChatMessage(
                          message: message,
                          index: index,
                          animation: animation,
                          isRemoved: isRemoved,
                          groupStatus: groupStatus,
                          topWidget: shouldShowUsername
                              ? Padding(
                                  padding: const EdgeInsets.only(
                                    left: 12,
                                    bottom: 4,
                                    top: 4,
                                  ),
                                  child: Username(userId: message.authorId),
                                )
                              : null,
                          child: wrappedChild,
                        );
                      },
                ),
                theme: core.ChatTheme.fromThemeData(Theme.of(context)),
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stack) =>
                Center(child: Text('Error loading profiles: $error')),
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
                  ref.invalidate(messageAuthorProfilesProvider(widget.room.id));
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
