import 'ringtone_impl.dart';
// 默认（原生）走空实现；Web 走 `<audio>`。
// 注意默认项必须是**一个真的导出了 `createRingtoneImpl` 的文件** ——
// 只写接口文件的话，原生侧会在编译期报「函数不存在」。
import 'ringtone_impl_native.dart'
    if (dart.library.js_interop) 'ringtone_impl_web.dart' as impl;

/// 拨打中的回铃音。
///
/// ## 用在哪儿
///
/// **主叫的拨打页**（`CallerWaitingPage`）：点下「Call now」到对方接听
/// 之间，播放一个循环的回铃音。
///
/// ## 为什么这里能做、而 `IncomingRingOverlay` 那边当时没做
///
/// 来电侧（被叫）刻意没有铃声，理由写在 `call_overlay.dart` 上：
/// 「Web 上需要用户手势才能起播音频」。那条理由对**被叫**成立 ——
/// 来电页是被叫的设备上**自己弹出来**的，用户没点过任何东西，
/// 浏览器的自动播放策略会直接拦下 `play()`。
///
/// 但**主叫不是这个情况**：用户是点着「Call now」进来的，手势已经发生过。
/// 所以同一条限制在这里不适用，可以做。
///
/// ## 生命周期约定
///
/// 起播放在拨打页的 `initState`、停止放在 `dispose`。**停止只依赖 dispose
/// 是有意的** —— 拨打页的出口有六条以上（接听 / 拒接 / 超时 / 取消 /
/// 对方结束 / 手动返回），逐个分支去停必然会漏一条，而漏掉的表现是
/// 「人都进通话页了铃声还在响」。`dispose` 是所有出口的必经之路。
class RingtonePlayer {
  RingtonePlayer._(this._impl);

  /// 用不带前缀的 `RingtoneImpl`（来自上面那个直接 import）——
  /// 条件导入的文件只**导入**接口、并不 re-export，所以 `impl.RingtoneImpl`
  /// 取不到这个名字。
  final RingtoneImpl _impl;

  static RingtonePlayer create() => RingtonePlayer._(impl.createRingtoneImpl());

  Future<void> start() => _impl.start();

  Future<void> stop() => _impl.stop();
}
