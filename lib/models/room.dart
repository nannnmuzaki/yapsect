import 'package:flutter/foundation.dart';

@immutable
class Room {
  final String id;
  final String name;
  final DateTime createdAt;
  final String? roomKey; // AES key for this user (only available after joining)

  const Room({
    required this.id,
    required this.name,
    required this.createdAt,
    this.roomKey,
  });

  factory Room.fromJson(Map<String, dynamic> json) {
    return Room(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'Unnamed Room',
      createdAt: DateTime.parse(json['created_at'] as String),
      roomKey: json['room_key'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'created_at': createdAt.toIso8601String(),
      if (roomKey != null) 'room_key': roomKey,
    };
  }

  Room copyWith({
    String? id,
    String? name,
    DateTime? createdAt,
    String? roomKey,
  }) {
    return Room(
      id: id ?? this.id,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      roomKey: roomKey ?? this.roomKey,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is Room &&
        other.id == id &&
        other.name == name &&
        other.createdAt == createdAt &&
        other.roomKey == roomKey;
  }

  @override
  int get hashCode {
    return Object.hash(id, name, createdAt, roomKey);
  }

  @override
  String toString() {
    return 'Room(id: $id, name: $name, createdAt: $createdAt)';
  }
}
