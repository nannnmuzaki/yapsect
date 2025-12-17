import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/providers.dart';
import '../../../core/constants.dart';
import '../../../models/room.dart';
import '../providers/room_providers.dart';
import '../widgets/create_room_dialog.dart';
import '../../chat/screens/chat_screen.dart';
import 'scan_qr_screen.dart';
import '../../profile/screens/profile_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watch auth state to invalidate rooms when user changes
    ref.listen(currentUserProvider, (previous, next) {
      // When user changes (login/logout), refresh room list
      if (previous?.id != next?.id) {
        ref.invalidate(userRoomsProvider);
      }
    });

    final roomsAsync = ref.watch(userRoomsProvider);

    void _showRoomActionDialog(
  BuildContext context,
  WidgetRef ref,
  Room room,
) {
  final currentUserId = ref.read(databaseServiceProvider).currentUserId;
  final isOwner = room.createdBy == currentUserId;

  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(isOwner ? 'Hapus Group' : 'Keluar Group'),
      content: Text(
        isOwner
            ? 'Menghapus group akan menghapus semua pesan dan peserta.'
            : 'Apakah kamu yakin ingin keluar dari group ini?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: () async {
            if (isOwner) {
              await ref.read(deleteRoomProvider)(room.id);
            } else {
              await ref.read(leaveRoomProvider)(room.id);
            }
            Navigator.pop(context);
          },
          style: TextButton.styleFrom(foregroundColor: Colors.red),
          child: Text(isOwner ? 'Hapus' : 'Keluar'),
        ),
      ],
    ),
  );
}

    void _showDeleteRoomDialog(
  BuildContext context,
  WidgetRef ref,
  Room room,
) {
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Hapus Group'),
      content: Text(
        'Apakah kamu yakin ingin menghapus group "${room.name}"?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: () async {
            await ref.read(deleteRoomProvider)(room.id);
            Navigator.pop(context);
          },
          style: TextButton.styleFrom(foregroundColor: Colors.red),
          child: const Text('Hapus'),
        ),
      ],
    ),
  );
}




    return Scaffold(
      appBar: AppBar(
        title: const Text('Yapsect'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_outline),
            tooltip: 'Profile',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ProfileScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Logout'),
                  content: const Text('Are you sure you want to logout?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: TextButton.styleFrom(foregroundColor: Colors.red),
                      child: const Text('Logout'),
                    ),
                  ],
                ),
              );

              if (confirmed == true) {
                // Invalidate all providers before logout
                ref.invalidate(userRoomsProvider);

                final authService = ref.read(authServiceProvider);
                await authService.signOut();
              }
            },
          ),
        ],
      ),
      body: roomsAsync.when(
        data: (rooms) {
          if (rooms.isEmpty) {
            return _EmptyRoomsView(
              onCreateRoom: () => _showCreateRoomDialog(context, ref),
              onScanQR: () => _navigateToScanQR(context),
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(userRoomsProvider);
            },
            child: ListView.builder(  
              padding: const EdgeInsets.all(8),
              itemCount: rooms.length,
              itemBuilder: (context, index) {
                final room = rooms[index];
                return _RoomCard(
  room: room,
  onTap: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatScreen(room: room),
      ),
    );
  },
  onLongPress: () {
    _showRoomActionDialog(context, ref, room);
  },
);

              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.red),
              const SizedBox(height: 16),
              Text('Error loading rooms'),
              const SizedBox(height: 8),
              Text(
                error.toString(),
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => ref.invalidate(userRoomsProvider),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton(
            heroTag: 'scan',
            onPressed: () => _navigateToScanQR(context),
            tooltip: 'Scan QR Code',
            child: const Icon(Icons.qr_code_scanner),
          ),
          const SizedBox(height: 12),
          FloatingActionButton(
            heroTag: 'create',
            onPressed: () => _showCreateRoomDialog(context, ref),
            tooltip: 'Create Room',
            child: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }

  void _showCreateRoomDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => const CreateRoomDialog(),
    );
  }

  void _navigateToScanQR(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ScanQRScreen()),
    );
  }
}

class _EmptyRoomsView extends StatelessWidget {
  final VoidCallback onCreateRoom;
  final VoidCallback onScanQR;

  const _EmptyRoomsView({required this.onCreateRoom, required this.onScanQR});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.chat_bubble_outline, size: 80, color: Colors.grey),
            const SizedBox(height: 24),
            Text(
              'No Rooms Yet',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Create a new room or scan a QR code to join',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: Colors.grey),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: onCreateRoom,
                  icon: const Icon(Icons.add),
                  label: const Text('Create Room'),
                ),
                const SizedBox(width: 16),
                OutlinedButton.icon(
                  onPressed: onScanQR,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Scan QR'),
                ),
              ],
            ),
            const SizedBox(height: 48),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.deepPurple.withAlpha(25),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.lock_outline,
                    size: 20,
                    color: Colors.deepPurple,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      AppConstants.privacyMessage,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoomCard extends StatelessWidget {
  final Room room;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _RoomCard({
    required this.room,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.deepPurple,
          child: Text(
            room.name[0].toUpperCase(),
            style: const TextStyle(color: Colors.white),
          ),
        ),
        title: Text(room.name),
        subtitle: Text(
          'Created ${_formatDate(room.createdAt)}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
        onLongPress: onLongPress, // ⭐ INI PENTING
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays > 365) {
      return '${(difference.inDays / 365).floor()} year${difference.inDays ~/ 365 > 1 ? 's' : ''} ago';
    } else if (difference.inDays > 30) {
      return '${(difference.inDays / 30).floor()} month${difference.inDays ~/ 30 > 1 ? 's' : ''} ago';
    } else if (difference.inDays > 0) {
      return '${difference.inDays} day${difference.inDays > 1 ? 's' : ''} ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours} hour${difference.inHours > 1 ? 's' : ''} ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes} minute${difference.inMinutes > 1 ? 's' : ''} ago';
    } else {
      return 'just now';
    }
  }
}
