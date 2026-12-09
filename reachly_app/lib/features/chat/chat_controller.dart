import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/models/local_chat.dart';

/// 与某个好友的本地会话。
///
/// 存储是「一个好友一个 key」而不是整张表：聊天记录会长，混在一份 JSON 里
/// 每次发消息都要整份重写；分开之后单个会话的读写互不影响，删好友也能直接清掉。
class ChatThreadController extends FamilyAsyncNotifier<List<LocalChat>, String> {
  static const String _prefix = 'reachly.chat.v1.';

  String _keyFor(String friendId) => '$_prefix$friendId';

  @override
  Future<List<LocalChat>> build(String friendId) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_keyFor(friendId));
    if (raw == null || raw.isEmpty) return const <LocalChat>[];

    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) return const <LocalChat>[];
      return decoded
          .map(LocalChat.tryParse)
          .whereType<LocalChat>()
          .toList(growable: false);
    } on FormatException {
      // 数据损坏时当作空会话，而不是让整个页面崩掉。
      return const <LocalChat>[];
    }
  }

  Future<void> _persist(List<LocalChat> items) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyFor(arg),
      jsonEncode(items.map((m) => m.toJson()).toList()),
    );
  }

  /// 追加一条文本消息。
  Future<void> sendText(String text) async {
    final String trimmed = text.trim();
    if (trimmed.isEmpty) return;
    await _append(
      LocalChat(
        id: _newId(),
        friendId: arg,
        mine: true,
        kind: LocalChatKind.text,
        sentAt: DateTime.now(),
        text: trimmed,
      ),
    );
  }

  /// 追加一条图片消息。[dataUri] 形如 `data:image/jpeg;base64,...`。
  Future<void> sendImage(String dataUri) async {
    if (dataUri.isEmpty) return;
    await _append(
      LocalChat(
        id: _newId(),
        friendId: arg,
        mine: true,
        kind: LocalChatKind.image,
        sentAt: DateTime.now(),
        text: dataUri,
      ),
    );
  }

  Future<void> _append(LocalChat message) async {
    final List<LocalChat> current = state.valueOrNull ?? const <LocalChat>[];
    final List<LocalChat> next = <LocalChat>[...current, message];
    state = AsyncData<List<LocalChat>>(next);
    await _persist(next);
    // 首页那条「最近消息」条要跟着更新，否则发完消息回首页看不到变化。
    ref.invalidate(recentChatProvider);
  }

  /// 清空与某人的聊天记录（长按消息或设置里调用）。
  Future<void> clear() async {
    state = const AsyncData<List<LocalChat>>(<LocalChat>[]);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyFor(arg));
  }

  String _newId() =>
      '${DateTime.now().microsecondsSinceEpoch}-${arg.hashCode.abs()}';
}

final AsyncNotifierProviderFamily<ChatThreadController, List<LocalChat>, String>
    chatThreadProvider =
    AsyncNotifierProvider.family<ChatThreadController, List<LocalChat>, String>(
  ChatThreadController.new,
);

/// 全部会话里最近的一条消息。
///
/// 首页要用它渲染「最近消息」那一条入口 —— 1.2.0 还没有会话列表页，
/// 首页这条是用户回到上次对话的最短路径。没有聊过就返回 null，
/// 那条入口整个不出现（不拿假数据占位）。
final FutureProvider<LocalChat?> recentChatProvider =
    FutureProvider<LocalChat?>((Ref ref) async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  const String prefix = ChatThreadController._prefix;

  LocalChat? latest;
  for (final String key in prefs.getKeys()) {
    if (!key.startsWith(prefix)) continue;
    final String? raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) continue;
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List || decoded.isEmpty) continue;
      final LocalChat? last = LocalChat.tryParse(decoded.last);
      if (last == null) continue;
      if (latest == null || last.sentAt.isAfter(latest.sentAt)) latest = last;
    } on FormatException {
      continue;
    }
  }
  return latest;
});
