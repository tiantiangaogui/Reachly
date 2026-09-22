import 'dart:js_interop';

import '../audio/ringback_tone.dart';
import 'ringtone_impl.dart';

/// 宿主页面的 `document.createElement`。
@JS('document.createElement')
external JSObject _createElement(String tag);

/// `document.body`，用来把 `<audio>` 挂进文档。
@JS('document.body')
external _BodyElement? get _documentBody;

/// `<audio>` 元素的最小绑定。
///
/// 只用 `dart:js_interop` 的 `@JS` 外部声明，不引 `package:web` ——
/// 与 `web_sdk_rtc/agora_web_bindings.dart` 同一套写法：面小、可编译、
/// 且不引入一个只为几行属性的依赖。
extension type _AudioElement(JSObject _) implements JSObject {
  external set src(String value);

  /// 原生循环。**不要用定时器自己重播** —— 定时器与音频时钟不同步，
  /// 每次循环都会累积几毫秒的缝隙，听感上是「节奏越来越乱」。
  external set loop(bool value);
  external JSPromise<JSAny?> play();
  external void pause();
  external void remove();
}

extension type _BodyElement(JSObject _) implements JSObject {
  external void appendChild(JSObject child);
}

RingtoneImpl createRingtoneImpl() => _WebRingtone();

class _WebRingtone implements RingtoneImpl {
  _AudioElement? _audio;

  /// data URI 只生成一次（合成 + base64 有几十毫秒），
  /// 同一进程里多次拨打复用同一条字符串。
  static String? _cachedUri;

  @override
  Future<void> start() async {
    if (_audio != null) return;
    late final _AudioElement audio;
    try {
      audio = _AudioElement(_createElement('audio'))
        ..src = _cachedUri ??= RingbackTone.dataUri()
        ..loop = true;
      // ⚠️ 必须挂进文档。`createElement` 出来的是**游离节点**：
      // 游离的 `<audio>` 其实也能播，但 `document.querySelectorAll('audio')`
      // 查不到它 —— 于是「到底有没有在响」变得无法从外部确认
      // （验收脚本曾因此误判成「没播」）。
      // 挂上去还有个实际好处：不依赖 JS 侧持有引用，不会被回收。
      _documentBody?.appendChild(audio);
      _audio = audio;
      // `play()` 返回的是一个 promise：**被浏览器自动播放策略拦下时
      // 只会 reject，不会抛**，不 catch 的话这里静默失败、
      // 用户听不到任何声音也没有任何线索。
      await audio.play().toDart;
    } on Object catch (e) {
      // 不往上抛：**没有铃声不该让拨打流程失败**。
      // 主叫能打通电话这件事远比听到回铃音重要。
      // ignore: avoid_print
      print('[Ringtone] 回铃音起播失败（不影响拨打）：$e');
      audio.remove();
    }
  }

  @override
  Future<void> stop() async {
    final _AudioElement? audio = _audio;
    _audio = null;
    if (audio == null) return;
    try {
      audio.pause();
      // 从文档里摘掉，释放解码缓冲。
      //
      // 不写 `audio.src = ''`：那会把 src 解析成**当前页面地址**，
      // 部分浏览器据此发起一次针对页面本身的请求（白跑一趟网络，
      // 而且在 DevTools 里看着像资源加载失败）。摘掉节点就够了。
      audio.remove();
    } on Object catch (_) {
      // 停不下来也不该抛：它只在页面销毁路径上被调用。
    }
  }
}
