/// Poka 侧的领域模型。
///
/// 与 Reachly 现有 `Friend` 分开：Poka 的用户、会话、消息字段不同，
/// 后续接真实接口时只在这里做映射，不污染现有社交模型。
library;

enum UserPresence { online, busy, inCall, offline }

class UserProfile {
  const UserProfile({
    required this.id,
    required this.displayName,
    this.avatarUrl = '',
    this.gender = '',
    this.presence = UserPresence.offline,
    this.tags = const <String>[],
    this.bio = '',
  });

  final String id;
  final String displayName;
  final String avatarUrl;
  final String gender;
  final UserPresence presence;
  final List<String> tags;
  final String bio;
}

enum MessageType { text, image, system }

enum MessageStatus { sending, sent, failed }

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.type,
    required this.createdAt,
    this.text = '',
    this.imageUrl = '',
    this.status = MessageStatus.sent,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final MessageType type;
  final DateTime createdAt;
  final String text;
  final String imageUrl;
  final MessageStatus status;

  bool isMine(String selfId) => senderId == selfId;

  ChatMessage copyWith({MessageStatus? status}) {
    return ChatMessage(
      id: id,
      conversationId: conversationId,
      senderId: senderId,
      type: type,
      createdAt: createdAt,
      text: text,
      imageUrl: imageUrl,
      status: status ?? this.status,
    );
  }
}

class ConversationSummary {
  const ConversationSummary({
    required this.id,
    required this.peer,
    required this.updatedAt,
    this.lastMessage = '',
    this.unreadCount = 0,
    this.pinned = false,
  });

  final String id;
  final UserProfile peer;
  final DateTime updatedAt;
  final String lastMessage;
  final int unreadCount;
  final bool pinned;

  ConversationSummary copyWith({
    String? lastMessage,
    int? unreadCount,
    DateTime? updatedAt,
    bool? pinned,
  }) {
    return ConversationSummary(
      id: id,
      peer: peer,
      updatedAt: updatedAt ?? this.updatedAt,
      lastMessage: lastMessage ?? this.lastMessage,
      unreadCount: unreadCount ?? this.unreadCount,
      pinned: pinned ?? this.pinned,
    );
  }
}

enum CallMedia { audio, video }

enum CallDirection { incoming, outgoing }

enum CallStatus { ringing, connecting, connected, declined, ended }

class CallInvite {
  const CallInvite({
    required this.id,
    required this.peer,
    required this.media,
    required this.direction,
    required this.status,
    required this.createdAt,
    this.channelId = '',
  });

  final String id;
  final UserProfile peer;
  final CallMedia media;
  final CallDirection direction;
  final CallStatus status;
  final DateTime createdAt;
  final String channelId;

  CallInvite copyWith({CallStatus? status, String? channelId}) {
    return CallInvite(
      id: id,
      peer: peer,
      media: media,
      direction: direction,
      status: status ?? this.status,
      createdAt: createdAt,
      channelId: channelId ?? this.channelId,
    );
  }
}
