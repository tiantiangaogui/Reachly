/// 「下次聊聊」备忘 —— 给下一次通话用的短话题小抄。
///
/// 只存本地（SharedPreferences），不上云：内容偏私人、体量小，
/// 也不该拖慢登录后的云端档案链路。
class TalkNextNote {
  const TalkNextNote({
    required this.id,
    required this.text,
    required this.createdAtMs,
    this.friendId = '',
    this.friendName = '',
  });

  final String id;

  /// 话题正文（已 trim）。
  final String text;

  final int createdAtMs;

  /// 可选：挂到某个好友。空 = 通用备忘。
  final String friendId;

  /// 创建时缓存的好友昵称，避免好友被删后只剩一串 uid。
  final String friendName;

  bool get hasFriend => friendId.isNotEmpty;

  TalkNextNote copyWith({
    String? text,
    String? friendId,
    String? friendName,
  }) {
    return TalkNextNote(
      id: id,
      text: text ?? this.text,
      createdAtMs: createdAtMs,
      friendId: friendId ?? this.friendId,
      friendName: friendName ?? this.friendName,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'text': text,
        'createdAtMs': createdAtMs,
        'friendId': friendId,
        'friendName': friendName,
      };

  static TalkNextNote? fromJson(Map<String, dynamic> json) {
    final String id = (json['id'] as String?)?.trim() ?? '';
    final String text = (json['text'] as String?)?.trim() ?? '';
    if (id.isEmpty || text.isEmpty) return null;
    return TalkNextNote(
      id: id,
      text: text,
      createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
      friendId: (json['friendId'] as String?)?.trim() ?? '',
      friendName: (json['friendName'] as String?)?.trim() ?? '',
    );
  }
}
