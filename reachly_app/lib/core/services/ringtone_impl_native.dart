/// 原生（iOS / Android）端的回铃音实现：**目前是空实现**。
///
/// ## 为什么这里是空的，而不是「忘了做」
///
/// 主叫拨打时的回铃音在 Web 上可以直接用 `<audio>` 播放（用户刚点过
/// 「Call now」，手势已经存在，自动播放策略放行）。原生端不是同一件事：
///
///   1. 需要一个**可循环的音频资源**（或一个能合成的原生播放器），
///      本项目刻意不引入音频依赖（见 `pubspec.yaml` 里那条「不加音频包」
///      的取舍），也不想为 6 秒的铃声塞一个 .wav 进产物；
///   2. 更重要的是 **iOS 的音频会话归属**：通话期间 `AVAudioSession` 由
///      Agora 引擎持有，回铃音要用什么 category、会不会把对方的音频
///      路由改掉、挂断后要不要还原 —— 这些必须在**真机**上验证。
///      而我从这里既跑不了 iOS，也听不到声音。
///
/// 所以这一版只做 Web（也就是当前唯一能验收的通道），原生端保持静音，
/// 用一个显式的空实现把「未做」写在类型上，而不是让它悄悄不出声。
///
/// 接原生时的落点很明确：实现本文件里的两个方法，用
/// `AVAudioSession` + `AVAudioPlayer`（iOS）/ `MediaPlayer`（Android），
/// 并和 Agora 的音频会话协调一次。波形参数可以直接复用
/// `RingbackTone`（`wavBytes()` 产出的是标准 WAV，原生播放器能直接播）。
library;

import 'ringtone_impl.dart';

RingtoneImpl createRingtoneImpl() => _NoopRingtone();

class _NoopRingtone implements RingtoneImpl {
  @override
  Future<void> start() async {}

  @override
  Future<void> stop() async {}
}
