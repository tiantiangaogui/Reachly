/// 路由位置与 query 参数的**唯一契约**。
///
/// 为什么需要这个文件：本项目真实发生过「调用方传 `extra`、路由读
/// `queryParameters['code']`」的事故 —— 通道不匹配时参数被**静默丢弃**，
/// 页面悄悄退化成兜底分支（`/unlock` 的 code 恒为 null 就是这么来的），
/// 而测试当时还把那个缺陷冻成了「期望行为」。
///
/// 两件事因此固定在这里：
///   1. **通道**：这些页面一律走 query，不用 `extra`。
///      `extra` 只活在一次跳转的内存里，Web 刷新 / 链接直达时它就是 null，
///      于是同一页在「App 内点进去」和「刷新一下」表现不一致。
///   2. **键名与编码**：调用方拼 URL 时不许自己写字符串字面量 ——
///      写错一个字母不会报错，只会让参数悄悄丢掉。
///
/// `test/route_params_probe_test.dart` 会对着源码核对：
/// 每个调用点用的都是这里的构造器，且路由读的是同一个键。
class AppRoutes {
  const AppRoutes._();

  // ── query 参数键名（路由读取时用）─────────────────────────
  static const String kFriendId = 'friendId';
  static const String kTarget = 'target';
  static const String kCode = 'code';
  static const String kReportName = 'name';
  static const String kReportId = 'id';

  /// 对方显示名 / 头像。只在**对方还不是好友**时才需要带 ——
  /// 好友的资料从云端档案来，带了也不用（见 `Friend.guest`）。
  ///
  /// 为什么要带：点一个在线目录里的陌生人，本地没有任何他的资料，
  /// 页面只能显示「friend not found」或一个空标题。名字和头像就地传过去，
  /// 至少能让人知道自己在看谁、在和谁打电话。
  static const String kDisplayName = 'name';
  static const String kAvatar = 'avatar';

  // ── 位置构造器（调用方 push 时用）─────────────────────────

  /// 好友详情。`friendId` 是对方 uid。
  ///
  /// [name] / [avatar] 可选，仅用于非好友。
  static String friendDetail(
    String friendId, {
    String name = '',
    String avatar = '',
  }) => _personPath('/friends/detail', friendId, name, avatar);

  /// 与某个好友的私聊窗口。
  ///
  /// 1.2.0 还没有会话列表，聊天一律从「人」进入 —— 用户个人页的
  /// Message 按钮、用户列表卡片的消息按钮都走这里。
  static String chat(String friendId, {String name = '', String avatar = ''}) =>
      _personPath('/chat', friendId, name, avatar);

  /// 发起通话前的准备页。
  ///
  /// `target` 是呼叫目标，形如 `friend:<uid>`（找某人）
  /// 或 `quest:<questId>`（为某个任务找人 —— 任务链靠它才能推进）。
  ///
  /// [name] / [avatar] 只在目标是**非好友**时使用：`call_setup` 拿它
  /// 兜底构造一个临时资料，否则会停在「找不到人」的空态。
  static String callSetup(
    String target, {
    String name = '',
    String avatar = '',
  }) {
    final StringBuffer b = StringBuffer('/call/setup?$kTarget=')
      ..write(Uri.encodeQueryComponent(target));
    if (name.isNotEmpty) {
      b.write('&$kDisplayName=${Uri.encodeQueryComponent(name)}');
    }
    if (avatar.isNotEmpty) {
      b.write('&$kAvatar=${Uri.encodeQueryComponent(avatar)}');
    }
    return b.toString();
  }

  /// 「个人页 / 私聊」两条路由位置完全同构，拼一次省得改漏一处。
  static String _personPath(
    String path,
    String friendId,
    String name,
    String avatar,
  ) {
    final StringBuffer b = StringBuffer('$path?$kFriendId=')
      ..write(Uri.encodeQueryComponent(friendId));
    if (name.isNotEmpty) {
      b.write('&$kDisplayName=${Uri.encodeQueryComponent(name)}');
    }
    if (avatar.isNotEmpty) {
      b.write('&$kAvatar=${Uri.encodeQueryComponent(avatar)}');
    }
    return b.toString();
  }

  /// 成就详情。
  static String badge(String code) =>
      '/badge?$kCode=${Uri.encodeQueryComponent(code)}';

  /// 成就解锁动效页。与 [badge] 分开：这一页是「刚拿到这一枚」的庆祝，
  /// 必须知道是哪一枚，否则会退化成「最近解锁的那枚」。
  static String unlock(String code) =>
      '/unlock?$kCode=${Uri.encodeQueryComponent(code)}';

  /// 举报 / 拉黑页。
  ///
  /// `id`（uid）与 `name` 都要带上：`name` 用来拼「What happened with X?」，
  /// `id` 用来把对方加进屏蔽名单 —— 拦截按 uid 比对，只有名字的屏蔽位
  /// 永远不会命中。
  static String report({required String id, required String name}) =>
      '/report?$kReportId=${Uri.encodeQueryComponent(id)}'
      '&$kReportName=${Uri.encodeQueryComponent(name)}';
}
