/// 本地聊天消息。
///
/// 与 `core/gateways/gateway_models.dart` 的 [ChatMessage] 分开：那一套是
/// Poka / Agora RTM 的传输模型，字段由服务端决定；这一套只服务「本地先能用」。
///
/// ## 为什么现在只有本地
///
/// 1.2.0 的 IM 传输依赖声网 RTM，token 与消息服务都还没到位（见
/// `docs/1.2.0_开发计划.md` §10）。这一层先把「写得进去、看得见、重启还在」
/// 做出来，等 `ImGateway` 的真实实现接上，只需把这里换成远端消息源，
/// 气泡、输入栏、滚动这些界面代码不用动。
library;

enum LocalChatKind { text, image }

class LocalChat {
  const LocalChat({
    required this.id,
    required this.friendId,
    required this.mine,
    required this.kind,
    required this.sentAt,
    this.text = '',
    this.failed = false,
  });

  final String id;
  final String friendId;

  /// 是不是自己发的。气泡靠它决定左右和配色。
  final bool mine;
  final LocalChatKind kind;
  final DateTime sentAt;

  /// 文本内容；图片消息里放的是 `data:image/...;base64,...`。
  ///
  /// 图片存 data URI 而不是文件路径：Web 端选图拿到的是 blob 地址，
  /// 刷新后就失效了；Android 的缓存路径也会被系统清理。聊天记录要能
  /// 跨重启留下来，只能把字节本身存进本地。
  final String text;

  /// 发送失败标记（当前本地链路不会失败，预留给接远端后使用）。
  final bool failed;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'friendId': friendId,
        'mine': mine,
        'kind': kind.name,
        'sentAt': sentAt.toIso8601String(),
        'text': text,
        if (failed) 'failed': true,
      };

  static LocalChat? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final Object? id = raw['id'];
    final Object? friendId = raw['friendId'];
    final Object? sentAt = raw['sentAt'];
    if (id is! String || friendId is! String || sentAt is! String) return null;
    final DateTime? at = DateTime.tryParse(sentAt);
    if (at == null) return null;
    final String kindName = raw['kind'] is String ? raw['kind'] as String : '';
    return LocalChat(
      id: id,
      friendId: friendId,
      mine: raw['mine'] == true,
      kind: LocalChatKind.values.firstWhere(
        (k) => k.name == kindName,
        orElse: () => LocalChatKind.text,
      ),
      sentAt: at,
      text: raw['text'] is String ? raw['text'] as String : '',
      failed: raw['failed'] == true,
    );
  }
}
