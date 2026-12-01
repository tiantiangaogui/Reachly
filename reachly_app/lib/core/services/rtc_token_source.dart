import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// RTC 入会 token 的获取入口。
///
/// 为什么必须有这一层：本项目使用的 Agora App ID 是**有证书模式**，实测
/// `token: ''` 入会会被网关直接拒绝（`CAN_NOT_GET_GATEWAY_SERVER:
/// dynamic use static key`）。App Certificate 属于服务端机密，绝不能打进
/// 客户端产物，所以客户端只能向自建 token server 换取 AccessToken2。
///
/// 没有配置 token server 时返回 null，由调用方决定怎么提示用户 ——
/// 这里刻意不伪造一个假 token，否则会把「配置缺失」伪装成「网络问题」。
abstract class RtcTokenSource {
  /// 是否有可用的 token 来源。
  bool get configured;

  /// 取一次入会 token。失败返回 null。
  Future<String?> fetch({
    required String channelId,
    required int uid,
  });
}

/// 未配置 token server 时的实现。
class NoopRtcTokenSource implements RtcTokenSource {
  const NoopRtcTokenSource();

  @override
  bool get configured => false;

  @override
  Future<String?> fetch({
    required String channelId,
    required int uid,
  }) async =>
      null;
}

/// 通过 HTTP 从自建 token server 取 token。
///
/// 约定接口（与声网官方 token-server 参考实现一致）：
///   `GET {endpoint}?channelName=<channel>&uid=<uid>&role=publisher`
/// 响应体为纯文本 token。
///
/// **同一个构建产物要能同时服务本地联调和线上生产**，所以 endpoint 支持两种形态：
///
///   * **绝对地址**（`https://api.example.com/api/agora/token`）：直接使用。
///   * **相对路径**（`/api/agora/token`）：按当前页面 origin 解析。
///
/// 相对路径是**线上推荐形态**：把 token server 与 Web 站点部署在同一域名下，
/// 于是天然同源 —— 不需要配 CORS、不需要额外域名、HTTPS 证书复用站点的。
/// 更关键的是：地址不再随环境变化，同一份产物本地和线上都能用，
/// 免去「改环境就要重编译」这个极易漏掉的部署陷阱。
class HttpRtcTokenSource implements RtcTokenSource {
  HttpRtcTokenSource({required this.endpoint, http.Client? client})
      : _client = client ?? http.Client();

  final String endpoint;
  final http.Client _client;

  @override
  bool get configured => endpoint.isNotEmpty;

  /// 把配置值解析成真正可请求的绝对 URI。
  ///
  /// 相对路径必须补上 origin，否则 `http` 包会抛
  /// `ArgumentError: No host specified in URI` —— 而这个异常会被下面的
  /// catch 吞成「取 token 失败」，表面看像网络抖动，实际是配置形态没解析。
  /// 之所以不让配置端写死绝对地址：线上域名单靠构建参数注入，
  /// 一旦漏传就会把 `127.0.0.1` 打进产物（正是这次踩过的坑）。
  Uri? _resolve({required String channelId, required int uid}) {
    final Map<String, String> params = <String, String>{
      'channelName': channelId,
      'uid': '$uid',
      'role': 'publisher',
      'expireSeconds': '3600',
    };
    final Uri raw = Uri.parse(endpoint);
    // 只认 http/https 这两种真正可请求的 scheme。用 `hasScheme` 判断会放过
    // `mailto:` / `data:` 之类的垃圾值，生成出请求必然失败的 URL。
    if (raw.isScheme('http') || raw.isScheme('https')) {
      if (raw.host.isEmpty) {
        debugPrint('[RTC] token 端点缺少主机名：$endpoint');
        return null;
      }
      return raw.replace(queryParameters: <String, String>{
        // 端点自带的查询参数必须保留：托管平台常要求 `?sharecode=…` 之类的
        // 访问凭证，而 `replace(queryParameters:)` 是**整段替换** ——
        // 直接换成 params 会把凭证冲掉，服务端只会回一个 403，
        // 在客户端看起来和"网络抖动"一模一样。
        ...raw.queryParameters,
        ...params,
      });
    }
    if (raw.hasScheme) {
      debugPrint('[RTC] token 端点协议不支持（只支持 http/https）：$endpoint');
      return null;
    }
    if (!kIsWeb) {
      // 非 Web 平台没有「当前页面 origin」这个概念，相对路径无从解析。
      // **这不是网络抖动，是配置形态不适用于原生**：必须在构建时注入绝对
      // 地址（`_tools/build_apk.py` 已默认注入）。搞错的后果很隐蔽 ——
      // 有证书模式下空 token 入会会被网关拒绝，用户只看到「通话双方都没有
      // 画面」，而 release 包里没有控制台可看。
      debugPrint('[RTC] token 端点是相对路径（$endpoint），原生平台无法解析 —— '
          '请用 --dart-define=AGORA_TOKEN_ENDPOINT=<绝对地址> 重新构建');
      return null;
    }
    // 用当前页面的 origin 补齐。这样站点换域名、换端口都不用动配置。
    final Uri base = Uri.base;
    if (base.scheme.isEmpty || base.host.isEmpty) {
      debugPrint('[RTC] 无法从页面推导 origin，token 端点解析失败');
      return null;
    }
    // `pathSegments` 会自动吃掉 `.` 并折叠出 `..`（Uri 只做「不会越出根」的
    // 保守折叠），比直接取 `raw.path` 更接近规范路径 ——
    // 直接取的话 `./api/agora/token` 会原样拼进 URL，多出一个 `./` 段。
    // 注意：路径**必须**保持绝对（以 `/` 开头）。若配成相对当前文档的
    // 形式，站点一旦部署在子路径（如 `/app/`）就会解析到错误位置，
    // 反代规则随之失配，且报错只有一个 404。
    final List<String> segments =
        raw.pathSegments.isEmpty ? const <String>['api', 'agora', 'token'] : raw.pathSegments;
    return base.replace(
      path: '/${segments.join('/')}',
      // 页面自带的查询参数要带过去：Web 站点若挂在带 `sharecode` 的平台域名下，
      // 取 token 的同域请求同样需要它，否则一律 403。
      queryParameters: <String, String>{
        ...base.queryParameters,
        ...params,
      },
      // 必须清掉 fragment：`Uri.base` 含当前页面的 hash 路由（本项目是
      // GoRouter 的 `#/today`）。浏览器不会把 hash 发给服务端，功能上无害，
      // 但它会出现在日志、埋点、以及任何检查 URL 的地方 ——
      // 排查 token 问题时多出一个 `#/today` 只会增加噪音。
      fragment: '',
    );
  }

  @override
  Future<String?> fetch({
    required String channelId,
    required int uid,
  }) async {
    if (!configured) return null;
    final Uri? uri = _resolve(channelId: channelId, uid: uid);
    if (uri == null) return null;
    try {
      final http.Response res =
          await _client.get(uri).timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) {
        debugPrint('[RTC] token server 返回 ${res.statusCode}');
        return null;
      }
      final String token = utf8.decode(res.bodyBytes).trim();
      if (token.isEmpty || token.startsWith('{')) {
        // 空响应或 JSON 错误体都视为拿不到 token。
        // 空响应要单独区分出来：它最常见的成因是**反代/Vercel 之类的网关
        // 把请求路由丢了**（返回 200 + 空 body），而不是 token server 本身报错。
        // 不区分的话日志只剩一个冒号，排查时完全看不出线索。
        debugPrint(
          token.isEmpty
              ? '[RTC] token server 返回空 body（检查反代是否把请求转到了 token 服务）'
              : '[RTC] token server 响应不可用：${token.substring(0, token.length.clamp(0, 80))}',
        );
        return null;
      }
      return token;
    } on Object catch (e) {
      debugPrint('[RTC] 取 token 失败：$e');
      return null;
    }
  }
}

/// 按配置装配 token 来源。
RtcTokenSource createRtcTokenSource({required String endpoint}) {
  if (endpoint.isEmpty) return const NoopRtcTokenSource();
  return HttpRtcTokenSource(endpoint: endpoint);
}
