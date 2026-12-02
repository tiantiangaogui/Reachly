import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:reachly_app/core/audio/ringback_tone.dart';

/// 冻结回铃音的**波形参数**与**起停时机**。
///
/// 音频「听起来对不对」很难自动化，但两件事是可以钉住的：
///   1. **采样数据本身**——WAV 头、时长、响/停的节奏、静音段必须真的是 0；
///   2. **起停时机**——起播在拨打页创建时、停止只依赖 `dispose`。
///
/// 第 2 条尤其重要：拨打页的出口有六条以上（接听 / 拒接 / 超时 / 取消 /
/// 对方结束 / 手动返回），逐个分支去停必然会漏一条，而漏掉的表现是
/// 「人都已经在通话页里说话了，铃声还在响」。
void main() {
  group('[机制] 回铃音波形', () {
    late Uint8List wav;

    setUpAll(() => wav = RingbackTone.wavBytes());

    int sampleAt(int index) {
      final ByteData d = ByteData.sublistView(wav, 44);
      return d.getInt16(index * 2, Endian.little);
    }

    test('是合法的 16 位单声道 PCM WAV', () {
      String ascii(int o, int n) =>
          String.fromCharCodes(wav.sublist(o, o + n));
      final ByteData h = ByteData.sublistView(wav, 0, 44);

      expect(ascii(0, 4), 'RIFF');
      expect(ascii(8, 4), 'WAVE');
      expect(ascii(12, 4), 'fmt ');
      expect(ascii(36, 4), 'data');
      expect(h.getUint16(20, Endian.little), 1, reason: '格式 1 = PCM');
      expect(h.getUint16(22, Endian.little), 1, reason: '单声道');
      expect(h.getUint32(24, Endian.little), RingbackTone.sampleRate);
      expect(h.getUint16(34, Endian.little), 16, reason: '16 位');
      // 头里声明的长度必须和实际字节数对得上，否则浏览器解码会截断。
      expect(h.getUint32(40, Endian.little), wav.length - 44);
      expect(h.getUint32(4, Endian.little), wav.length - 8);
    });

    test('时长 = 响 2 秒 + 停 4 秒（北美制式的一个循环周期）', () {
      expect(RingbackTone.burstOn, const Duration(seconds: 2));
      expect(RingbackTone.burstOff, const Duration(seconds: 4));
      expect(RingbackTone.periodSamples, 6 * RingbackTone.sampleRate);
      expect(wav.length, 44 + 6 * RingbackTone.sampleRate * 2);
    });

    test('★ 节奏：前 2 秒有声、后 4 秒必须是**逐采样为 0**', () {
      final int onSamples =
          RingbackTone.sampleRate * 2;
      final int total = RingbackTone.periodSamples;

      // 有声段：取中段（避开两端的淡入淡出），必须有明显振幅。
      int peak = 0;
      for (int i = RingbackTone.sampleRate ~/ 2; i < onSamples - 400; i++) {
        peak = peak > sampleAt(i).abs() ? peak : sampleAt(i).abs();
      }
      expect(peak, greaterThan(3000),
          reason: '响的那两秒必须真的有信号（峰值 $peak）');

      // 静音段：**逐采样**都是 0。留一点点尾巴都会变成持续的底噪。
      for (int i = onSamples; i < total; i++) {
        expect(sampleAt(i), 0, reason: '第 $i 个采样不是静音');
      }
    });

    test('★ 两端有淡入淡出（否则起停会有「咔哒」声）', () {
      // 淡入：第一个采样必须接近 0；第 ramp 个采样已经到幅度量级。
      expect(sampleAt(0).abs(), lessThan(200), reason: '起点有瞬态');
      final int rampSamples = RingbackTone.sampleRate *
          RingbackTone.ramp.inMilliseconds ~/
          1000;
      int rampPeak = 0;
      for (int i = rampSamples; i < rampSamples + 200; i++) {
        rampPeak = rampPeak > sampleAt(i).abs() ? rampPeak : sampleAt(i).abs();
      }
      expect(rampPeak, greaterThan(3000));
    });

    test('★ 峰值 = amplitude × 0.99，且不削波', () {
      int peak = 0;
      for (int i = 0; i < RingbackTone.periodSamples; i++) {
        peak = peak > sampleAt(i).abs() ? peak : sampleAt(i).abs();
      }
      final double ratio = peak / 32767;

      // 反直觉但重要：**两个非同频正弦永远不会同时到达峰值**
      // （440 与 480 的相位差以 40 Hz 拍频旋转，同相时刻恰好落在
      // 彼此都不是峰值的点上），所以合成峰值只有 amplitude × 0.99，
      // 而不是「两个满幅相加 = 2」。第一版按 2 去估，以为要归一化到 0.5。
      expect(ratio, closeTo(RingbackTone.amplitude * 0.99, 0.02),
          reason: '实际峰值 $peak（$ratio 满幅）');

      // 不削波：留有余量，将来加第三个频率也不会顶到 32767。
      expect(peak, lessThan(32767 * 0.9), reason: '削波会产生刺耳谐波');
      expect(peak, greaterThan(32767 * 0.55),
          reason: '回铃音要听得见，不能做得太轻');
    });

    test('是纯函数：两次生成的字节完全一致', () {
      expect(RingbackTone.wavBytes(), RingbackTone.wavBytes());
    });

    test('data URI 可直接喂给 <audio src>', () {
      final String uri = RingbackTone.dataUri();
      expect(uri.startsWith('data:audio/wav;base64,'), isTrue);
      // base64 段必须能解回同一份字节 —— 解不回就是编码写错了。
      final String b64 = uri.substring('data:audio/wav;base64,'.length);
      expect(base64Decode(b64), RingbackTone.wavBytes());
    });
  });

  group('[源码] 起停时机', () {
    late String page;

    setUpAll(() {
      page = _stripComments(
          _read('lib/features/call/caller_waiting_page.dart'));
    });

    test('★ 起播在 initState（用户刚点过 Call now，手势存在）', () {
      final int idx = page.indexOf('void initState()');
      expect(idx, isNonNegative);
      final String body = page.substring(idx, idx + 400);
      expect(body.contains('_ringtone.start()'), isTrue,
          reason: '拨打页创建时就该响');
    });

    test('★★ 停止只依赖 dispose —— 出口太多，逐个分支停必然漏', () {
      final int idx = page.indexOf('void dispose()');
      expect(idx, isNonNegative);
      final String body = page.substring(idx, idx + 600);
      expect(body.contains('_ringtone.stop()'), isTrue,
          reason: '★ dispose 是所有出口的必经之路；'
              '漏停的表现是「人都进通话页了铃声还在响」');

      // 反过来也要钉：**不许**只在某个具体分支里停。
      // 至少「接听」那条分支不该是唯一的停止点。
      final int accepted = page.indexOf('CallSignalStatus.accepted:');
      expect(accepted, isNonNegative);
      final String acceptedBody = page.substring(accepted, accepted + 500);
      expect(acceptedBody.contains('_ringtone.stop()'), isFalse,
          reason: '在分支里停会让人以为「别的分支也停了」—— '
              '而实际上只有 dispose 是可靠的');
    });

    test('回铃音是这一页（"Starting video call"）', () {
      // 用户的原话是「在 starting video call 页面等对方接听的时候播放」。
      // 这条把「哪个页面」也钉住，免得将来有人把它挪到别的页面。
      //
      // 文案本身已本地化（`callStartingVideo` / `callStartingVoice`），
      // 所以这里认的是键而不是那句英文。
      expect(page.contains('callStartingVideo'), isTrue);
      expect(page.contains('callStartingVoice'), isTrue);
    });

    test('失败不阻断拨打（没有铃声也要能打通电话）', () {
      final String web =
          _stripComments(_read('lib/core/services/ringtone_impl_web.dart'));
      expect(web.contains('catch'), isTrue,
          reason: 'play() 被自动播放策略拦下时只 reject 不抛，必须 catch');
      expect(web.contains('print('), isTrue,
          reason: '静默失败会让「没有声音」无从排查');
    });
  });
}

String _read(String rel) {
  for (final String path in <String>[rel, '../$rel', '../../$rel']) {
    final File f = File(path);
    if (f.existsSync()) return f.readAsStringSync();
  }
  throw StateError('读不到文件：$rel');
}

String _stripComments(String src) {
  final StringBuffer out = StringBuffer();
  for (final String line in src.split('\n')) {
    final int slash = line.indexOf('//');
    final bool wholeLine =
        slash >= 0 && line.substring(0, slash).trim().isEmpty;
    out.writeln(wholeLine ? '' : line);
  }
  final String joined = out.toString();
  return joined.endsWith('\n')
      ? joined.substring(0, joined.length - 1)
      : joined;
}
