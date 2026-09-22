import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

/// 回铃音（ringback tone）的**纯 Dart 合成**。
///
/// ## 为什么自己合成，而不是塞一个 .wav 资源
///
/// 1. **零资源**：产物里不增一个文件、Web 首屏不多一次请求；
/// 2. **可测**：这是一个纯函数，`test/ringback_tone_probe_test.dart` 能直接
///    断言采样点 —— 音频这种东西「听起来对」很难自动化，但「第 3 秒必须
///    是静音、第 1 秒必须有声」是可以断言的；
/// 3. **改参数不用找素材**：频率/节奏就是几个常量。
///
/// ## 参数取自哪
///
/// Reachly 的目标市场是**美国**，所以用北美制式的回铃音：
/// **440 Hz + 480 Hz 双音，响 2 秒、停 4 秒**（合计 6 秒一个周期）。
/// 采样率用 8 kHz —— 电话带宽本来就是 3.4 kHz 以内，8 kHz 既够用又让
/// 数据量只有 44.1 kHz 的 1/5（6 秒单声道 16 位 = 96 KB，
/// base64 后约 128 KB，运行时生成、不落盘）。
class RingbackTone {
  const RingbackTone._();

  /// 采样率（Hz）。8 kHz 是电话带宽，回铃音够用。
  static const int sampleRate = 8000;

  /// 双音的两个频率（Hz）。
  static const double toneFreqA = 440;
  static const double toneFreqB = 480;

  /// 「响」与「停」的时长。
  static const Duration burstOn = Duration(seconds: 2);
  static const Duration burstOff = Duration(seconds: 4);

  /// 一个完整周期的采样数（响 + 停）。
  static int get periodSamples =>
      (sampleRate * (burstOn + burstOff).inMilliseconds / 1000).round();

  /// 幅度系数。
  ///
  /// ## 为什么是 0.7（而不是「越大越响」）
  ///
  /// 双音是「各乘 0.5 再相加」，所以合成的理论最大值是
  /// `amplitude × 1.0`；但**440 与 480 Hz 永远不可能同时到峰值**
  /// （两者的相位差以 40 Hz 的拍频旋转，同相的时刻恰好落在彼此都不是
  /// 峰值的点上）。实测合成峰值只有 `amplitude × 0.99`。
  ///
  /// 也就是说：这个系数可以直接当「满幅比例的 99%」来读。
  /// 0.7 对应约 -3 dBFS —— 回铃音本来就是个要听得见的信号
  /// （电话里的回铃音就很响），但不留余量的话，
  /// 将来往波形里加第三个频率或做归一化调整就会削波。
  static const double amplitude = 0.7;

  /// 每段「响」两端的淡入淡出时长。不做的话，方波式的起停会有
  /// 「咔哒」声（瞬态导致的宽频能量）。
  static const Duration ramp = Duration(milliseconds: 8);

  /// 生成完整的 WAV 字节（含 44 字节文件头）。
  ///
  /// 纯函数：同样的参数永远得到同样的字节，所以可以直接拿来断言。
  static Uint8List wavBytes() {
    final int onSamples =
        (sampleRate * burstOn.inMilliseconds / 1000).round();
    final int total = periodSamples;
    final int rampSamples = (sampleRate * ramp.inMilliseconds / 1000).round();

    // 16 位单声道 PCM
    final ByteData pcm = ByteData(total * 2);
    for (int i = 0; i < total; i++) {
      double v = 0;
      if (i < onSamples) {
        final double t = i / sampleRate;
        // 双音等权叠加。除以 2 是归一化，不是「变小声」——
        // 两个满幅正弦相加本来就会到 2.0。
        v = (math.sin(2 * math.pi * toneFreqA * t) +
                math.sin(2 * math.pi * toneFreqB * t)) /
            2 *
            amplitude;
        // 两端各做一个线性淡入/淡出。
        if (rampSamples > 0) {
          if (i < rampSamples) {
            v *= i / rampSamples;
          } else if (i >= onSamples - rampSamples) {
            v *= (onSamples - i) / rampSamples;
          }
        }
      }
      pcm.setInt16(i * 2, (v * 32767).round().clamp(-32768, 32767), Endian.little);
    }
    return _wrapWav(pcm.buffer.asUint8List());
  }

  /// 可直接喂给 `<audio src=...>` 的 data URI。
  static String dataUri() =>
      'data:audio/wav;base64,${base64Encode(wavBytes())}';

  /// 套上 44 字节的 canonical WAV 头。
  ///
  /// 手写而不是找库：头只有 7 个字段，而且这样一来「采样率 / 位深 /
  /// 声道数」与 [sampleRate] 等常量就不可能对不上。
  static Uint8List _wrapWav(Uint8List pcm) {
    const int channels = 1;
    const int bits = 16;
    final int byteRate = sampleRate * channels * bits ~/ 8;
    final int blockAlign = channels * bits ~/ 8;

    final ByteData header = ByteData(44);
    void ascii(int offset, String s) {
      for (int i = 0; i < s.length; i++) {
        header.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    ascii(0, 'RIFF');
    header.setUint32(4, 36 + pcm.length, Endian.little);
    ascii(8, 'WAVE');
    ascii(12, 'fmt ');
    header.setUint32(16, 16, Endian.little); // PCM 子块大小
    header.setUint16(20, 1, Endian.little); // 格式 1 = PCM
    header.setUint16(22, channels, Endian.little);
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, byteRate, Endian.little);
    header.setUint16(32, blockAlign, Endian.little);
    header.setUint16(34, bits, Endian.little);
    ascii(36, 'data');
    header.setUint32(40, pcm.length, Endian.little);

    final Uint8List out = Uint8List(44 + pcm.length)
      ..setRange(0, 44, header.buffer.asUint8List())
      ..setRange(44, 44 + pcm.length, pcm);
    return out;
  }
}
