import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/providers.dart';
import '../../../models/room.dart';

/// Provider for fetching user's rooms
final userRoomsProvider = FutureProvider<List<Room>>((ref) async {
  final dbService = ref.watch(databaseServiceProvider);
  final roomsData = await dbService.getUserRooms();

  return roomsData.map((data) {
    return Room.fromJson({
      'id': data['id'],
      'name': data['name'],
      'created_at': data['created_at'],
      'room_key': data['roomKey'],
    });
  }).toList();
});

/// Provider for creating a new room
final createRoomProvider = Provider((ref) {
  return (String roomName) async {
    final dbService = ref.read(databaseServiceProvider);
    final encryptionService = ref.read(encryptionServiceProvider);

    // Generate encryption key for this room
    final roomKey = encryptionService.generateAESKey();

    // Create room and add creator as participant
    await dbService.createRoom(name: roomName, roomKey: roomKey);

    // Refresh the rooms list
    ref.invalidate(userRoomsProvider);
  };
});

/// Provider for joining a room via QR code
final joinRoomProvider = Provider((ref) {
  return (String roomId, String roomKey) async {
    final dbService = ref.read(databaseServiceProvider);
    final userId = dbService.currentUserId;

    if (userId == null) throw Exception('User not authenticated');

    // Add user as participant with the shared room key
    await dbService.addParticipant(
      roomId: roomId,
      userId: userId,
      roomKey: roomKey,
    );

    // Refresh the rooms list
    ref.invalidate(userRoomsProvider);
  };
});
