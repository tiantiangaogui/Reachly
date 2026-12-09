/// Poka 能力的客户端契约。
///
/// 页面只依赖这四个接口。技术接入 Poka 后新增 Real 实现，
/// 替换 Provider 即可，不改页面与状态管理。
library;

import 'gateway_models.dart';

abstract class AuthGateway {
  UserProfile? get currentUser;

  Stream<UserProfile?> get authStateChanges;

  Future<UserProfile?> restoreSession();

  Future<void> logout();
}

abstract class ProfileGateway {
  Future<List<UserProfile>> fetchUsers({int page = 0, int pageSize = 20});

  Future<UserProfile?> fetchUser(String id);
}

abstract class ImGateway {
  Stream<ChatMessage> get incomingMessages;

  Future<List<ConversationSummary>> fetchConversations();

  Future<List<ChatMessage>> fetchMessages(
    String conversationId, {
    int limit = 30,
  });

  Future<ConversationSummary> ensureConversation(String peerId);

  Future<ChatMessage> sendText(String conversationId, String text);

  Future<ChatMessage> sendImage(String conversationId, String imagePath);

  Future<void> markRead(String conversationId);
}

abstract class CallGateway {
  Stream<CallInvite> get incomingCalls;

  Future<CallInvite> startCall(String peerId, {CallMedia media = CallMedia.video});

  Future<void> accept(String callId);

  Future<void> decline(String callId);

  Future<void> hangUp(String callId);
}
