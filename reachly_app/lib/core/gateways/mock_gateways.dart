import 'dart:async';

import 'gateway_models.dart';
import 'gateways.dart';

/// Mock 数据统一放这里，保证首页、个人页、IM、通话看到的是同一批人。
const List<UserProfile> mockPokaUsers = <UserProfile>[
  UserProfile(
    id: 'u_10001',
    displayName: 'Aarav',
    gender: 'male',
    presence: UserPresence.online,
    tags: <String>['Travel', 'Music'],
    bio: 'Coffee and long calls.',
  ),
  UserProfile(
    id: 'u_10002',
    displayName: 'Ishita',
    gender: 'female',
    presence: UserPresence.online,
    tags: <String>['Movies', 'Dance'],
    bio: 'Let us talk about films.',
  ),
  UserProfile(
    id: 'u_10003',
    displayName: 'Rohan',
    gender: 'male',
    presence: UserPresence.busy,
    tags: <String>['Cricket', 'Food'],
    bio: 'Always up for a match.',
  ),
  UserProfile(
    id: 'u_10004',
    displayName: 'Meera',
    gender: 'female',
    presence: UserPresence.inCall,
    tags: <String>['Books', 'Art'],
    bio: 'Reading and sketching.',
  ),
  UserProfile(
    id: 'u_10005',
    displayName: 'Kabir',
    gender: 'male',
    presence: UserPresence.offline,
    tags: <String>['Gaming'],
    bio: 'See you online.',
  ),
  UserProfile(
    id: 'u_10006',
    displayName: 'Ananya',
    gender: 'female',
    presence: UserPresence.online,
    tags: <String>['Fitness', 'Travel'],
    bio: 'Morning runs and mountains.',
  ),
];

class MockAuthGateway implements AuthGateway {
  MockAuthGateway({UserProfile? user})
      : _current = user ?? _defaultUser;

  static const UserProfile _defaultUser = UserProfile(
    id: 'u_self',
    displayName: 'You',
    gender: 'female',
    presence: UserPresence.online,
    tags: <String>['Host'],
    bio: 'Mock session',
  );

  final StreamController<UserProfile?> _authController =
      StreamController<UserProfile?>.broadcast();

  UserProfile? _current;

  @override
  UserProfile? get currentUser => _current;

  @override
  Stream<UserProfile?> get authStateChanges => _authController.stream;

  @override
  Future<UserProfile?> restoreSession() async => _current;

  @override
  Future<void> logout() async {
    _current = null;
    _authController.add(null);
  }
}

class MockProfileGateway implements ProfileGateway {
  const MockProfileGateway();

  @override
  Future<List<UserProfile>> fetchUsers({int page = 0, int pageSize = 20}) async {
    final int start = page * pageSize;
    if (start >= mockPokaUsers.length) return const <UserProfile>[];
    return mockPokaUsers.skip(start).take(pageSize).toList(growable: false);
  }

  @override
  Future<UserProfile?> fetchUser(String id) async {
    for (final UserProfile user in mockPokaUsers) {
      if (user.id == id) return user;
    }
    return null;
  }
}

class MockImGateway implements ImGateway {
  MockImGateway({this.selfId = 'u_self'}) {
    _seed();
  }

  final String selfId;

  final StreamController<ChatMessage> _incoming =
      StreamController<ChatMessage>.broadcast();

  final Map<String, ConversationSummary> _conversations =
      <String, ConversationSummary>{};
  final Map<String, List<ChatMessage>> _messages =
      <String, List<ChatMessage>>{};

  int _nextId = 1;

  @override
  Stream<ChatMessage> get incomingMessages => _incoming.stream;

  void _seed() {
    final DateTime now = DateTime.now();
    for (int i = 0; i < 3; i++) {
      final UserProfile peer = mockPokaUsers[i];
      final String conversationId = 'c_${peer.id}';
      _conversations[conversationId] = ConversationSummary(
        id: conversationId,
        peer: peer,
        updatedAt: now.subtract(Duration(minutes: 12 * (i + 1))),
        lastMessage: i == 0 ? 'Hey, are you free to talk?' : 'See you soon',
        unreadCount: i == 0 ? 2 : 0,
      );
      _messages[conversationId] = <ChatMessage>[
        ChatMessage(
          id: 'm_${_nextId++}',
          conversationId: conversationId,
          senderId: peer.id,
          type: MessageType.text,
          createdAt: now.subtract(Duration(minutes: 15 * (i + 1))),
          text: i == 0 ? 'Hey, are you free to talk?' : 'See you soon',
        ),
      ];
    }
  }

  @override
  Future<List<ConversationSummary>> fetchConversations() async {
    final List<ConversationSummary> list = _conversations.values.toList();
    list.sort((ConversationSummary a, ConversationSummary b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return list;
  }

  @override
  Future<List<ChatMessage>> fetchMessages(
    String conversationId, {
    int limit = 30,
  }) async {
    final List<ChatMessage> list =
        _messages[conversationId] ?? const <ChatMessage>[];
    if (list.length <= limit) return List<ChatMessage>.from(list);
    return list.sublist(list.length - limit);
  }

  @override
  Future<ConversationSummary> ensureConversation(String peerId) async {
    final String conversationId = 'c_$peerId';
    final ConversationSummary? existing = _conversations[conversationId];
    if (existing != null) return existing;

    UserProfile? peer;
    for (final UserProfile user in mockPokaUsers) {
      if (user.id == peerId) {
        peer = user;
        break;
      }
    }
    peer ??= UserProfile(id: peerId, displayName: peerId);

    final ConversationSummary created = ConversationSummary(
      id: conversationId,
      peer: peer,
      updatedAt: DateTime.now(),
    );
    _conversations[conversationId] = created;
    _messages[conversationId] = <ChatMessage>[];
    return created;
  }

  @override
  Future<ChatMessage> sendText(String conversationId, String text) async {
    return _append(
      conversationId,
      type: MessageType.text,
      text: text,
    );
  }

  @override
  Future<ChatMessage> sendImage(String conversationId, String imagePath) async {
    return _append(
      conversationId,
      type: MessageType.image,
      imageUrl: imagePath,
    );
  }

  ChatMessage _append(
    String conversationId, {
    required MessageType type,
    String text = '',
    String imageUrl = '',
  }) {
    final ChatMessage message = ChatMessage(
      id: 'm_${_nextId++}',
      conversationId: conversationId,
      senderId: selfId,
      type: type,
      createdAt: DateTime.now(),
      text: text,
      imageUrl: imageUrl,
      status: MessageStatus.sent,
    );
    _messages.putIfAbsent(conversationId, () => <ChatMessage>[]).add(message);

    final ConversationSummary? current = _conversations[conversationId];
    if (current != null) {
      _conversations[conversationId] = current.copyWith(
        lastMessage: type == MessageType.image ? '[Photo]' : text,
        updatedAt: message.createdAt,
        unreadCount: 0,
      );
    }
    _incoming.add(message);
    return message;
  }

  @override
  Future<void> markRead(String conversationId) async {
    final ConversationSummary? current = _conversations[conversationId];
    if (current == null) return;
    _conversations[conversationId] = current.copyWith(unreadCount: 0);
  }
}

class MockCallGateway implements CallGateway {
  final StreamController<CallInvite> _incoming =
      StreamController<CallInvite>.broadcast();
  final Map<String, CallInvite> _calls = <String, CallInvite>{};
  int _nextId = 1;

  @override
  Stream<CallInvite> get incomingCalls => _incoming.stream;

  @override
  Future<CallInvite> startCall(
    String peerId, {
    CallMedia media = CallMedia.video,
  }) async {
    final UserProfile peer = _peer(peerId);
    final CallInvite invite = CallInvite(
      id: 'call_${_nextId++}',
      peer: peer,
      media: media,
      direction: CallDirection.outgoing,
      status: CallStatus.ringing,
      createdAt: DateTime.now(),
      channelId: 'mock_${peer.id}_${DateTime.now().millisecondsSinceEpoch}',
    );
    _calls[invite.id] = invite;
    return invite;
  }

  void simulateIncoming(String peerId, {CallMedia media = CallMedia.video}) {
    final UserProfile peer = _peer(peerId);
    final CallInvite invite = CallInvite(
      id: 'call_${_nextId++}',
      peer: peer,
      media: media,
      direction: CallDirection.incoming,
      status: CallStatus.ringing,
      createdAt: DateTime.now(),
      channelId: 'mock_${peer.id}_${DateTime.now().millisecondsSinceEpoch}',
    );
    _calls[invite.id] = invite;
    _incoming.add(invite);
  }

  UserProfile _peer(String peerId) {
    for (final UserProfile user in mockPokaUsers) {
      if (user.id == peerId) return user;
    }
    return UserProfile(id: peerId, displayName: peerId);
  }

  @override
  Future<void> accept(String callId) async {
    _update(callId, CallStatus.connecting);
  }

  @override
  Future<void> decline(String callId) async {
    _update(callId, CallStatus.declined);
  }

  @override
  Future<void> hangUp(String callId) async {
    _update(callId, CallStatus.ended);
  }

  void _update(String callId, CallStatus status) {
    final CallInvite? current = _calls[callId];
    if (current == null) return;
    final CallInvite next = current.copyWith(status: status);
    _calls[callId] = next;
    _incoming.add(next);
  }
}
