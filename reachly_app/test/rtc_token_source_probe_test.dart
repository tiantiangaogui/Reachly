import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:reachly_app/core/services/rtc_token_source.dart';

/// 入会 token 端点的解析契约。
///
/// ## 这条测试钉住的缺陷（2026-09-23，Android 首次出包）
///
/// `AGORA_TOKEN_ENDPOINT` 的默认值是**相对路径** `/api/agora/token` —— 那是
/// 给 Web 端设计的：浏览器能按当前页面的 origin 补出主机名，站点换域名也不用
/// 重编译。但原生包没有「当前页面」，`Uri.base` 给不出 origin，于是 APK 里
/// 取不到 token；本项目 App ID 是证书模式，空 token 入会必被网关拒绝
/// （`CAN_NOT_GET_GATEWAY_SERVER: dynamic use static key`）。
///
/// 线上表现极具误导性：**Web 端一直好用，一和 APK 通话就两端全没画面**，
/// 看起来像编解码 / 渲染问题，实际是包里的配置形态不适用于原生。
void main() {
  group('[token] 端点形态必须与平台匹配', () {
    test('相对路径在原生平台解析不出主机名 → 返回 null（绝不伪造 token）', () async {
      final HttpRtcTokenSource src = HttpRtcTokenSource(
        endpoint: '/api/agora/token',
        client: MockClient((http.Request req) async {
          fail('不该发出请求：${req.url}');
        }),
      );
      expect(src.configured, isTrue, reason: '非空即视为「已配置」');
      expect(await src.fetch(channelId: 'chan', uid: 7), isNull,
          reason: '★ 这就是 APK 拿不到 token 的形态：相对路径 + 原生平台');
    });

    test('绝对地址能拼出正确请求并取回 token', () async {
      Uri? captured;
      final HttpRtcTokenSource src = HttpRtcTokenSource(
        endpoint: 'https://example.test/api/agora/token',
        client: MockClient((http.Request req) async {
          captured = req.url;
          return http.Response('tok-abc', 200);
        }),
      );
      expect(await src.fetch(channelId: 'chan 1', uid: 42), 'tok-abc');
      expect(captured?.scheme, 'https');
      expect(captured?.host, 'example.test');
      expect(captured?.path, '/api/agora/token');
      expect(captured?.queryParameters['channelName'], 'chan 1');
      expect(captured?.queryParameters['uid'], '42');
      expect(captured?.queryParameters['role'], 'publisher');
    });

    test('有 scheme 但没主机名 → null（不构造必然失败的请求）', () async {
      final HttpRtcTokenSource src = HttpRtcTokenSource(
        endpoint: 'http://',
        client: MockClient((_) async => http.Response('x', 200)),
      );
      expect(await src.fetch(channelId: 'c', uid: 1), isNull);
    });

    test('非 http(s) 协议 → null（mailto: 之类不该被当成端点）', () async {
      final HttpRtcTokenSource src = HttpRtcTokenSource(
        endpoint: 'ftp://example.test/api/agora/token',
        client: MockClient((_) async => http.Response('x', 200)),
      );
      expect(await src.fetch(channelId: 'c', uid: 1), isNull);
    });

    test('200 但空 body（反代把请求丢了）→ null，不当成 token', () async {
      final HttpRtcTokenSource src = HttpRtcTokenSource(
        endpoint: 'https://example.test/api/agora/token',
        client: MockClient((_) async => http.Response('', 200)),
      );
      expect(await src.fetch(channelId: 'c', uid: 1), isNull);
    });
  });

  group('[构建] APK 构建脚本必须注入绝对 token 端点', () {
    test('脚本里注入了 AGORA_TOKEN_ENDPOINT，且默认值是绝对 https 地址', () {
      final String script =
          File('../_tools/build_apk.py').readAsStringSync();
      expect(script.contains('--dart-define=AGORA_TOKEN_ENDPOINT='), isTrue,
          reason: '不注入的话 APK 会带着相对路径出包 → 通话两端全黑（真实事故）');
      expect(
        // 允许带 query（WorkBuddy 托管链接需要 sharecode），但路径必须落在
        // `/api/agora/token` 上，且是绝对 https 地址。
        RegExp(r'"https://[^"]*/api/agora/token(\?[^"]*)?"').hasMatch(script),
        isTrue,
        reason: '默认值必须是绝对 https 地址，相对路径在原生端无法解析',
      );
      expect(script.contains('必须是绝对地址'), isTrue,
          reason: '脚本要有自检：端点不是绝对地址时直接拒绝构建');
    });
  });
}
