import 'package:flutter/foundation.dart' show kDebugMode;

/// 环境配置。
///
/// 通过 `--dart-define` 注入，未提供时回退到默认值（便于本地预览）。
/// 例如：
///   flutter run --dart-define=FIREBASE_API_KEY=xxx \
///               --dart-define=AGORA_APP_ID=xxx
class Env {
  const Env._();

  // Firebase 默认值与 `ios/Runner/GoogleService-Info.plist` 对齐
  // （项目 reachly-8c81f / Bundle ID com.mutell.realchlypackapp）。
  // iOS 原生初始化直接读 plist；Web / Android 走这里的 Env。
  // 若控制台另注册了 Web App，用 `--dart-define=FIREBASE_APP_ID=...` 覆盖
  // 下面的 iOS appId 即可，其余字段通常可共用。
  static const String firebaseApiKey = String.fromEnvironment(
    'FIREBASE_API_KEY',
    defaultValue: 'AIzaSyDu9tChO7uFn9zzAdePv7K9Klnr6sJhAcE',
  );
  static const String firebaseAuthDomain = String.fromEnvironment(
    'FIREBASE_AUTH_DOMAIN',
    defaultValue: 'reachly-8c81f.firebaseapp.com',
  );
  static const String firebaseProjectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
    defaultValue: 'reachly-8c81f',
  );
  static const String firebaseStorageBucket = String.fromEnvironment(
    'FIREBASE_STORAGE_BUCKET',
    defaultValue: 'reachly-8c81f.firebasestorage.app',
  );
  static const String firebaseMessagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
    defaultValue: '104145986912',
  );
  static const String firebaseAppId = String.fromEnvironment(
    'FIREBASE_APP_ID',
    defaultValue: '1:104145986912:ios:fe28614f3878b69f4d6a05',
  );
  /// 与 plist `BUNDLE_ID` / Xcode `PRODUCT_BUNDLE_IDENTIFIER` 一致。
  static const String iosBundleId = String.fromEnvironment(
    'IOS_BUNDLE_ID',
    defaultValue: 'com.mutell.realchlypackapp',
  );

  /// Agora App ID（debug / release 各一套）。
  ///
  /// 默认：`kDebugMode` → debug 项目，否则 → release 项目。
  /// 仍可用 `--dart-define=AGORA_APP_ID=xxx` 强制覆盖。
  ///
  /// 注意：有证书模式的 App ID —— 实测 `token: ''` 会被网关拒绝，
  /// 报 `CAN_NOT_GET_GATEWAY_SERVER: dynamic use static key`。
  /// 因此入会必须携带由 **对应项目** App Certificate 签发的 AccessToken2；
  /// 换 App ID 时 token server 的证书也要一起换。
  static const String _agoraAppIdOverride = String.fromEnvironment(
    'AGORA_APP_ID',
  );
  static const String _agoraAppIdDebug = '60b7e8993ee0494694c845735d7c8ccf';
  static const String _agoraAppIdRelease = '60b7e8993ee0494694c845735d7c8ccf';

  static String get agoraAppId {
    if (_agoraAppIdOverride.isNotEmpty) return _agoraAppIdOverride;
    return kDebugMode ? _agoraAppIdDebug : _agoraAppIdRelease;
  }

  /// 取 token 的服务端地址（自建 token server）。
  ///
  /// App Certificate 绝不能进客户端，所以 token 只能由服务端签发。
  /// 未配置时 RTC 会以「无 token」入会；若该 App ID 开启了证书，
  /// 会在通话页明确报错而不是静默失败。
  ///
  /// **默认值刻意用同域相对路径**：线上把 token server 挂在站点同一域名下，
  /// 天然同源 —— 不用配 CORS，也不用为每个环境重新编译。
  /// 本地联调时用 `--dart-define=AGORA_TOKEN_ENDPOINT=http://127.0.0.1:8787/api/agora/token`
  /// 覆盖成绝对地址即可（两种形态都支持，见 `HttpRtcTokenSource`）。
  static const String agoraTokenEndpoint = String.fromEnvironment(
    'AGORA_TOKEN_ENDPOINT',
    defaultValue: '/api/agora/token',
  );

  /// Apple 登录的 **Service ID**（Web / Android 必需；iOS 用 App ID + entitlement）。
  ///
  /// 取值：Apple Developer → Identifiers → **Services IDs** 里那一项 Identifier，
  /// 形如 `app.reachly.signin`。注意**不是** App ID（`com.xxx.yyy`）——
  /// 两者混用会被 Apple 以 invalid_client 拒绝。
  static const String appleServiceId = String.fromEnvironment(
    'APPLE_SERVICE_ID',
  );

  /// Apple 登录的回调地址（Web / Android 必需）。
  ///
  /// 必须与 Apple Developer 里该 Service ID 登记的 **Return URL 逐字符一致**，
  /// 且**不能是 localhost 或 IP**（Apple 只接受域名）。
  /// 域名还必须先通过 Apple 的验证：把 Apple 给的
  /// `apple-developer-domain-association.txt` 放到
  /// `https://<域名>/.well-known/` 下。
  static const String appleRedirectUri = String.fromEnvironment(
    'APPLE_REDIRECT_URI',
  );

  /// 数据隔离命名空间（Firestore 多租户：apps/reachly/...）。
  static const String appNamespace = 'reachly';
}
