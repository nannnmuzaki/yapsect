import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../models/room.dart';
import '../../../core/providers/providers.dart';
import '../providers/chat_providers.dart';
import '../../home/providers/room_providers.dart';


class RoomInfoScreen extends ConsumerWidget {
  final Room room;

  RoomInfoScreen({required this.room, super.key});

  final TextEditingController _roomNameController = TextEditingController();


  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentUserId = ref.watch(currentUserIdProvider);
    final profilesAsync = ref.watch(roomUserProfilesProvider(room.id));
    final encryptionService = ref.watch(encryptionServiceProvider);

    // Check ownership using room.createdBy (no need for extra provider)
    final isOwner = currentUserId == room.createdBy;

    final fingerprint = currentUserId != null
        ? encryptionService.getRoomFingerprint(room.id, currentUserId)
        : 'N/A';

    return Scaffold(
      appBar: AppBar(title: const Text('Room Info')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Room Name
          Card(
  child: ListTile(
    leading: const Icon(Icons.chat_bubble),
    title: const Text('Room Name'),
    subtitle: Text(room.name),
    trailing: isOwner ? const Icon(Icons.edit) : null,
    onTap: isOwner
        ? () {
            _roomNameController.text = room.name;
            _showEditRoomNameDialog(
              context,
              ref,
              room.id,
              _roomNameController,
            );
          }
        : null,
  ),
),


          // Fingerprint
          Card(
            child: ListTile(
              leading: const Icon(Icons.fingerprint),
              title: const Text('Room Fingerprint'),
              subtitle: Text(
                fingerprint,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  letterSpacing: 2,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),

          // Created By
          Card(
            child: ListTile(
              leading: const Icon(Icons.person),
              title: const Text('Created By'),
              subtitle: Text(isOwner ? 'You' : 'Another user'),
            ),
          ),
          const SizedBox(height: 24),

          // Participants Section
          Text('Participants', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),

          profilesAsync.when(
            data: (profiles) => Column(
              children: profiles.entries.map((entry) {
                final userId = entry.key;
                final user = entry.value;
                final isCurrentUser = userId == currentUserId;
                final isAdmin = userId == room.createdBy;


                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Colors.deepPurple,
                      child: Text(
                        (user.name ?? 'U')[0].toUpperCase(),
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                    title: Row(
  children: [
    Text(user.name ?? 'Unknown'),
    if (isAdmin) ...[
      const SizedBox(width: 6),
      const Icon(
        Icons.verified,
        size: 16,
        color: Colors.amber,
      ),
    ],
  ],
),
subtitle: Text(
  isAdmin
      ? (isCurrentUser ? 'You • Admin' : 'Admin')
      : (isCurrentUser ? 'You' : 'Member'),
),

                    trailing: isOwner && !isCurrentUser
                        ? IconButton(
                            icon: const Icon(
                              Icons.person_remove,
                              color: Colors.red,
                            ),
                            tooltip: 'Kick',
                            onPressed: () => _confirmKickUser(
                              context,
                              ref,
                              userId,
                              user.name ?? 'User',
                            ),
                          )
                        : null,
                  ),
                );
              }).toList(),
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, s) => Text('Error: $e'),
          ),

          const SizedBox(height: 24),

          // Action Buttons
          if (!isOwner)
            ElevatedButton.icon(
              onPressed: () => _confirmLeaveRoom(context, ref),
              icon: const Icon(Icons.exit_to_app),
              label: const Text('Leave Room'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.all(16),
              ),
            ),

          if (isOwner)
            ElevatedButton.icon(
              onPressed: () => _confirmDeleteRoom(context, ref),
              icon: const Icon(Icons.delete_forever),
              label: const Text('Delete Room'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.all(16),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _confirmLeaveRoom(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave Room?'),
        content: Text('Are you sure you want to leave "${room.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            child: const Text('Leave'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      try {
        final dbService = ref.read(databaseServiceProvider);
        await dbService.leaveRoom(room.id);

        // INVALIDATE THE ROOM LIST
        ref.invalidate(userRoomsProvider);

        if (context.mounted) {
          Navigator.popUntil(context, (route) => route.isFirst);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Left room successfully')),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error: $e')));
        }
      }
    }
  }

  Future<void> _confirmDeleteRoom(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Room?'),
        content: Text(
          'Are you sure you want to delete "${room.name}"? This will remove all messages and kick all participants. This action cannot be undone.',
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

    if (confirmed == true && context.mounted) {
      try {
        final dbService = ref.read(databaseServiceProvider);
        await dbService.deleteRoom(room.id);

        // INVALIDATE THE ROOM LIST
        ref.invalidate(userRoomsProvider);

        if (context.mounted) {
          Navigator.popUntil(context, (route) => route.isFirst);
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Room deleted')));
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error: $e')));
        }
      }
    }
  }

  void _showEditRoomNameDialog(
  BuildContext context,
  WidgetRef ref,
  String roomId,
  TextEditingController controller,
) {
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Edit Room Name'),
      content: TextField(
        controller: controller,
        decoration: const InputDecoration(
          hintText: 'Enter new room name',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () async {
            final newName = controller.text.trim();
            if (newName.isEmpty) return;

            await ref.read(updateRoomNameProvider)(
              roomId,
              newName,
            );

            Navigator.pop(context); // close dialog
            Navigator.pop(context); // back to chat (refresh)

            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Room name updated')),
            );
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
}


  Future<void> _confirmKickUser(
    BuildContext context,
    WidgetRef ref,
    String userId,
    String userName,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kick User?'),
        content: Text('Remove $userName from this room?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Kick'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      try {
        final dbService = ref.read(databaseServiceProvider);
        await dbService.kickUser(room.id, userId);

        if (context.mounted) {
          ref.invalidate(roomUserProfilesProvider(room.id));
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('$userName has been removed')));
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error: $e')));
        }
      }
    }
  }
}
