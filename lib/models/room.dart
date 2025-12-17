import 'package:flutter/foundation.dart';

@immutable
class Room {
  final String id;
  final String name;
  final String createdBy; // ADD THIS - needed for ownership check
  final DateTime createdAt;
  final String? roomKey; // AES key for this user (only available after joining)

  const Room({
    required this.id,
    required this.name,
    required this.createdBy,
    required this.createdAt,
    this.roomKey,
  });

  factory Room.fromJson(Map<String, dynamic> json) {
    return Room(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'Unnamed Room',
      createdBy: json['created_by'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      roomKey: json['room_key'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'created_by': createdBy,
      'created_at': createdAt.toIso8601String(),
      if (roomKey != null) 'room_key': roomKey,
    };
  }

  Room copyWith({
    String? id,
    String? name,
    String? createdBy,
    DateTime? createdAt,
    String? roomKey,
  }) {
    return Room(
      id: id ?? this.id,
      name: name ?? this.name,
      createdBy: createdBy ?? this.createdBy,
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
        other.createdBy == createdBy &&
        other.createdAt == createdAt &&
        other.roomKey == roomKey;
  }

  @override
  int get hashCode {
    return Object.hash(id, name, createdBy, createdAt, roomKey);
  }

  @override
  String toString() {
    return 'Room(id: $id, name: $name, createdBy: $createdBy, createdAt: $createdAt)';
  }
}
