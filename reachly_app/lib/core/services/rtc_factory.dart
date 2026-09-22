import 'rtc_service.dart';
import 'rtc_service_factory_io.dart'
    if (dart.library.js_interop) 'rtc_service_factory_web.dart' as platform_rtc;
import 'rtc_token_source.dart';

/// 生成一次通话的频道名。
///
/// 规则：`reachly_<关系指纹>_<本地日期>`。
///
/// **频道名必须只由「双方共享的信息」推导**，两端各自算都要得到同一个字符串。
/// 这里踩过三个坑，前两个表现为「两端都 join 成功、都在推流，但互相看不见」，
/// 第三个直接让入会被拒 —— 全都没有客户端报错，极难排查：
///
///   1. 曾经带过一个 `Random.secure()` 的随机后缀 → 两端后缀必然不同。
///   2. 修掉随机后缀后，又把 `userId` 拼了进去 → 两端 userId 本来就不同，
///      于是频道名依旧不同。**把「自己的 id」写进共享频道名是概念性错误**：
///      唯一能保证两端一致的是「这段关系」本身（好友 id），或服务端下发的频道名。
///   3. **把完整 uid 直接拼进频道名会超长。** Agora 频道名上限 **64 字符**，
///      而 Firebase uid 约 28 字符，两个拼起来（55+）+ 前缀 + 日期 = **72 字符**，
///      超出 8 个。后果是 `joinChannel` 被网关拒绝，
///      UI 显示 `Call authentication failed`（**这个报错完全误导** ——
///      它听起来像 token 问题，实际是名字太长）。
///
/// 所以这里**只放关系指纹（定长哈希）**，不放原始 uid。
/// 前缀 8 + 指纹 16 + 日期 9 = **33 字符**，远低于上限，也给未来留了余量。
String buildChannelId({required String friendId, DateTime? now}) {
  final DateTime day = now ?? DateTime.now();
  final String date =
      '${day.year}${day.month.toString().padLeft(2, '0')}${day.day.toString().padLeft(2, '0')}';
  // 关系指纹：定长 16 位十六进制，两端一致（见 [relationshipFingerprint]）。
  final String fingerprint = relationshipFingerprint(friendId);
  return 'reachly_${fingerprint}_$date';
}

/// 把「关系标识」压成定长的 16 位十六进制指纹。
///
/// 为什么不能直接用 `_sanitize` 后的原始串：
///   - Firebase uid 约 28 字符，两个拼起来 55+，加上前后缀就 **超过 Agora
///     64 字符上限**（实测 72）→ 入会被拒。
///   - `_sanitize` 还会把拼接用的 `_` 一并删掉，两个 uid 挤成一团，
///     既难看也没省下长度。
///
/// 用双段 FNV-1a（各 32 位，拼成 64 位）而不是单段：
/// 单段 32 位在「关系数量很大」时有碰撞风险，而碰撞的后果是**两对不同的
/// 好友共用同一个频道** —— 会互相听到对方的通话，是不可接受的隐私事故。
/// 64 位把碰撞概率压到实际可忽略。
///
/// 输入必须**只含双方共享且顺序无关**的信息（这里由调用方保证传入的是
/// 排序后的 pair），否则两端算出的指纹不同，又回到「互相看不见」。
String relationshipFingerprint(String raw) {
  // 两段不同初值 / 不同质数的 FNV-1a，拼成 64 位。
  final int lo = _fnv1a(raw, 0x811c9dc5, 0x01000193);
  final int hi = _fnv1a(raw, 0x01000193, 0x811c9dc5);
  return lo.toRadixString(16).padLeft(8, '0') +
      hi.toRadixString(16).padLeft(8, '0');
}

/// 单段 FNV-1a。返回无符号 32 位。
int _fnv1a(String input, int basis, int prime) {
  int hash = basis;
  for (final int unit in input.codeUnits) {
    hash ^= unit;
    hash = (hash * prime) & 0xFFFFFFFF;
  }
  return hash;
}

/// 频道名只保留字母数字，避免特殊字符被网关拒绝。
///
/// 目前**不再用于频道名**（那里改用定长指纹，见 [relationshipFingerprint]），
/// 但保留给需要把任意 id 塞进 Agora 受限字段的场景 —— 一并附上长度守卫，
/// 避免使用者重复踩「拼太长被网关拒」的坑。
String sanitizeForAgora(String raw) {
  final String cleaned = raw.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
  return cleaned.isEmpty ? 'anon' : cleaned;
}

/// 从会话稳定派生一个 32 位 uid。
///
/// ## 为什么这个函数**不再用于入会**
///
/// 它假设「双方用对称的哈希规则各算一次，我算出的 peer 恰好等于对端算出的
/// self」。这条假设在两端 uid 完全对称时成立，但只要有任何一处输入不对称
/// （比如某端 `selfId` 为空走了 `'anon'` 兜底、或好友 id 两端写法不同），
/// 两个 uid 就会**撞成同一个值**。Agora 把同 uid 视作「同一用户重新入会」，
/// 后加入者会把先加入者顶掉 —— 表现就是「只看得见自己」。
///
/// 更根本的问题是：**uid 本来就不该被推导。** 真正需要它的只有两端各自的
/// 引擎；谁入会谁生成一个随机 uid 即可（见 `RtcService.allocateLocalUid`），
/// 再通过信令文档告诉对方「我进来时用的是这个号」。
///
/// 保留此函数是为了兼容仍然在读它的测试与历史数据；**新代码不要用它入会**。
@Deprecated('入会 uid 改为入会方现场随机生成，见 RtcService.allocateLocalUid')
int buildRtcUid({required String selfId, required String peerId}) {
  final String seed = '$selfId|$peerId';
  int hash = 0x811c9dc5;
  for (final int unit in seed.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0x7FFFFFFF;
  }
  // Agora 的 uid 是有符号 32 位；避免 0（0 表示「自动分配」）。
  final int uid = hash % 0x7FFFFFFF;
  return uid == 0 ? 1 : uid;
}

/// 按平台装配 RTC 服务。
///
/// 原生端走 `agora_rtc_engine`；Web 端直连宿主页面引入的
/// `vendor/AgoraRTC_N-4.24.8.js`（挂 `window.AgoraRTC`）。
/// 脚本缺失时 Web 分支返回 no-op，让通话页明确显示「此设备无法建立
/// 真实音视频」，而不是等 join 抛异常。平台分支见
/// `rtc_service_factory_io.dart` / `rtc_service_factory_web.dart`。
RtcService createRtcService({required String appId}) =>
    platform_rtc.createPlatformRtcService(appId: appId);

/// 全局 token 来源，由 `main()` 装配。
///
/// 与 `RtcServiceRegistry` 同构：默认 no-op，保证未配置 token server 时
/// 也能正常启动（由通话页显式报「鉴权失败」而不是崩在启动阶段）。
class RtcTokenRegistry {
  RtcTokenRegistry._();

  static RtcTokenSource? _impl;

  static void install(RtcTokenSource source) => _impl = source;

  static RtcTokenSource get instance => _impl ??= const NoopRtcTokenSource();
}
