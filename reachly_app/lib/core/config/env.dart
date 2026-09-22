/// 环境配置。
///
/// 通过 `--dart-define` 注入，未提供时回退到默认值（便于本地预览）。
/// 例如：
///   flutter run --dart-define=FIREBASE_API_KEY=xxx \
///               --dart-define=AGORA_APP_ID=xxx
class Env {
  const Env._();

  static const String firebaseApiKey = String.fromEnvironment(
    'FIREBASE_API_KEY',
    defaultValue: 'AIzaSyCEUUGDS8ODz-sV6bQcdN3n36NI2MBzywk',
  );
  static const String firebaseAuthDomain = String.fromEnvironment(
    'FIREBASE_AUTH_DOMAIN',
    defaultValue: 'emouse-b2ee7.firebaseapp.com',
  );
  static const String firebaseProjectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
    defaultValue: 'emouse-b2ee7',
  );
  static const String firebaseStorageBucket = String.fromEnvironment(
    'FIREBASE_STORAGE_BUCKET',
    defaultValue: 'emouse-b2ee7.firebasestorage.app',
  );
  static const String firebaseMessagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
    defaultValue: '50856080505',
  );
  static const String firebaseAppId = String.fromEnvironment(
    'FIREBASE_APP_ID',
    defaultValue: '1:50856080505:web:7fe0f5c422d3cd8055d0a8',
  );

  /// Agora App ID。
  ///
  /// 注意：这是**有证书模式**的 App ID —— 实测 `token: ''` 会被网关拒绝，
  /// 报 `CAN_NOT_GET_GATEWAY_SERVER: dynamic use static key`。
  /// 因此入会必须携带由 App Certificate 签发的 AccessToken2。
  static const String agoraAppId = String.fromEnvironment(
    'AGORA_APP_ID',
    defaultValue: 'c83e644f0ca8412ca4299f6fed96222e',
  );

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
