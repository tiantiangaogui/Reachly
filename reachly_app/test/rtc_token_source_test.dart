import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:reachly_app/core/services/rtc_token_source.dart';

/// 用假 http client 捕获实际请求出去的 URI。
///
/// token 端点解析是本项目里最容易「本地全绿、线上全挂」的一环：
/// 解析写错时客户端只会拿到「取 token 失败」，被网关翻译成鉴权错误，
/// 排查方向会被完全带偏。所以这里断言的是**真实请求的 URL**，而不是「有没有报错」。
({HttpRtcTokenSource source, List<Uri> seen}) build(String endpoint) {
  final List<Uri> seen = <Uri>[];
  final MockClient client = MockClient((http.Request req) async {
    seen.add(req.url);
    return http.Response('007faketoken', 200);
  });
  return (source: HttpRtcTokenSource(endpoint: endpoint, client: client), seen: seen);
}

void main() {
  group('token 端点解析', () {
    test('绝对地址原样使用', () async {
      final r = build('https://api.example.com/api/agora/token');
      final String? token = await r.source.fetch(channelId: 'ch1', uid: 42);
      expect(token, '007faketoken');
      expect(r.seen.single.toString(), startsWith('https://api.example.com/api/agora/token?'));
    });

    test('查询参数按约定拼装', () async {
      final r = build('https://api.example.com/api/agora/token');
      await r.source.fetch(channelId: 'reachly_ftom_20260920', uid: 2022048515);
      final Map<String, String> q = r.seen.single.queryParameters;
      expect(q['channelName'], 'reachly_ftom_20260920');
      expect(q['uid'], '2022048515');
      expect(q['role'], 'publisher');
      expect(q['expireSeconds'], isNotEmpty);
    });

    test('带路径的绝对地址不会被 query 覆盖掉 path', () async {
      final r = build('https://api.example.com/base/token');
      await r.source.fetch(channelId: 'c', uid: 1);
      expect(r.seen.single.path, '/base/token');
    });

    test('空端点视为未配置，直接返回 null 且不发请求', () async {
      final r = build('');
      expect(r.source.configured, isFalse);
      expect(await r.source.fetch(channelId: 'c', uid: 1), isNull);
      expect(r.seen, isEmpty);
    });

    test('非 200 响应返回 null（不把错误体当 token）', () async {
      final MockClient client = MockClient((_) async => http.Response('boom', 500));
      final HttpRtcTokenSource source =
          HttpRtcTokenSource(endpoint: 'https://x/token', client: client);
      expect(await source.fetch(channelId: 'c', uid: 1), isNull);
    });

    test('JSON 错误体不被当成 token', () async {
      final MockClient client = MockClient(
        (_) async => http.Response(jsonEncode({'error': 'bad'}), 200),
      );
      final HttpRtcTokenSource source =
          HttpRtcTokenSource(endpoint: 'https://x/token', client: client);
      expect(await source.fetch(channelId: 'c', uid: 1), isNull);
    });

    test('空白响应不被当成 token', () async {
      final MockClient client = MockClient((_) async => http.Response('   \n ', 200));
      final HttpRtcTokenSource source =
          HttpRtcTokenSource(endpoint: 'https://x/token', client: client);
      expect(await source.fetch(channelId: 'c', uid: 1), isNull);
    });

    test('token 两端空白被裁掉', () async {
      final MockClient client = MockClient((_) async => http.Response(' 007abc \n', 200));
      final HttpRtcTokenSource source =
          HttpRtcTokenSource(endpoint: 'https://x/token', client: client);
      expect(await source.fetch(channelId: 'c', uid: 1), '007abc');
    });

    test('请求抛异常时返回 null 而不是向上冒泡', () async {
      final MockClient client = MockClient((_) async => throw const SocketishError());
      final HttpRtcTokenSource source =
          HttpRtcTokenSource(endpoint: 'https://x/token', client: client);
      expect(await source.fetch(channelId: 'c', uid: 1), isNull);
    });

    test('非 http/https 协议被拒绝且不发请求', () async {
      // `hasScheme` 判断会误放 mailto: / data: 这类值，生成必然失败的 URL。
      final r = build('mailto:someone@example.com');
      expect(await r.source.fetch(channelId: 'c', uid: 1), isNull);
      expect(r.seen, isEmpty);
    });

    test('http 但缺主机名时不发请求', () async {
      final r = build('http:///api/agora/token');
      expect(await r.source.fetch(channelId: 'c', uid: 1), isNull);
      expect(r.seen, isEmpty);
    });

    test('http（非 https）绝对地址也支持，便于本地联调', () async {
      final r = build('http://127.0.0.1:8787/api/agora/token');
      await r.source.fetch(channelId: 'c', uid: 1);
      expect(r.seen.single.toString(),
          startsWith('http://127.0.0.1:8787/api/agora/token?'));
    });
  });

  group('相对路径端点', () {
    // 相对路径是线上推荐形态（同域部署，免 CORS、免重编译）。
    // 注意：`Uri.base` 在单元测试里是 dart 进程的 file:// 基址，
    // 所以这里只断言「不发请求 / 不崩」这条安全兜底，真正的同域解析
    // 由 build/web 里的真实浏览器验证覆盖。
    test('相对路径在无法推导 origin 时不发请求，安全返回 null', () async {
      final r = build('/api/agora/token');
      expect(r.source.configured, isTrue);
      final String? token = await r.source.fetch(channelId: 'c', uid: 1);
      // 关键：不能抛异常。抛出去会从 join 链路冒到 UI 层。
      expect(token, isNull);
      expect(r.seen, isEmpty);
    });
  });

  group('NoopRtcTokenSource', () {
    test('始终未配置且返回 null', () async {
      const NoopRtcTokenSource source = NoopRtcTokenSource();
      expect(source.configured, isFalse);
      expect(await source.fetch(channelId: 'c', uid: 1), isNull);
    });
  });
}

/// 模拟网络层异常。
class SocketishError implements Exception {
  const SocketishError();
  @override
  String toString() => 'connection refused';
}
