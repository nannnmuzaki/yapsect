import 'package:flutter/foundation.dart';

@immutable
class Message {
  final String id;
  final String roomId;
  final String userId;
  final String content; // Encrypted content (or decrypted after processing)
  final DateTime createdAt;
  final String? username;
  final String? avatarUrl;

  const Message({
    required this.id,
    required this.roomId,
    required this.userId,
    required this.content,
    required this.createdAt,
    this.username,
    this.avatarUrl,
  });

  factory Message.fromJson(Map<String, dynamic> json) {
    // Handle nested profile data
    final profiles = json['profiles'] as Map<String, dynamic>?;

    return Message(
      id: json['id'] as String,
      roomId: json['room_id'] as String,
      userId: json['user_id'] as String,
      content: json['content'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      username: profiles?['username'] as String?,
      avatarUrl: profiles?['avatar_url'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'room_id': roomId,
      'user_id': userId,
      'content': content,
      'created_at': createdAt.toIso8601String(),
      if (username != null || avatarUrl != null)
        'profiles': {
          if (username != null) 'username': username,
          if (avatarUrl != null) 'avatar_url': avatarUrl,
        },
    };
  }

  Message copyWith({
    String? id,
    String? roomId,
    String? userId,
    String? content,
    DateTime? createdAt,
    String? username,
    String? avatarUrl,
  }) {
    return Message(
      id: id ?? this.id,
      roomId: roomId ?? this.roomId,
      userId: userId ?? this.userId,
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
      username: username ?? this.username,
      avatarUrl: avatarUrl ?? this.avatarUrl,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is Message &&
        other.id == id &&
        other.roomId == roomId &&
        other.userId == userId &&
        other.content == content &&
        other.createdAt == createdAt &&
        other.username == username &&
        other.avatarUrl == avatarUrl;
  }

  @override
  int get hashCode {
    return Object.hash(
      id,
      roomId,
      userId,
      content,
      createdAt,
      username,
      avatarUrl,
    );
  }

  @override
  String toString() {
    return 'Message(id: $id, userId: $userId, content: ${content.substring(0, content.length > 20 ? 20 : content.length)}..., createdAt: $createdAt)';
  }
}
