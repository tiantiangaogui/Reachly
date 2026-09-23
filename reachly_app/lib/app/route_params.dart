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

  // ── 位置构造器（调用方 push 时用）─────────────────────────

  /// 好友详情。`friendId` 是对方 uid。
  static String friendDetail(String friendId) =>
      '/friends/detail?$kFriendId=${Uri.encodeQueryComponent(friendId)}';

  /// 发起通话前的准备页。
  ///
  /// `target` 是呼叫目标，形如 `friend:<uid>`（找某人）
  /// 或 `quest:<questId>`（为某个任务找人 —— 任务链靠它才能推进）。
  static String callSetup(String target) =>
      '/call/setup?$kTarget=${Uri.encodeQueryComponent(target)}';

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
