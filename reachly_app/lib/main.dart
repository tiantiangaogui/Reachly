import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/config/env.dart';
import 'core/providers/reachly_providers.dart';
import 'core/repository/reachly_store.dart';
import 'core/services/local_notifier.dart';
import 'core/services/notification_service.dart';
import 'core/services/rtc_factory.dart';
import 'core/services/rtc_service.dart';
import 'core/services/rtc_token_source.dart';

/// Firebase 初始化。
///
/// - iOS：只用 `GoogleService-Info.plist`（与 [Env] 已对齐到同一项目）。
///   不要再传一份 Dart options，否则 apiKey/appId 不一致会抛
///   `[core/duplicate-app]`。
/// - Web / Android：用 [Env]（默认值来自同一份 plist；Web 若另有 appId
///   可用 `--dart-define=FIREBASE_APP_ID=...` 覆盖）。
Future<void> _ensureFirebase() async {
  final FirebaseOptions options = FirebaseOptions(
    apiKey: Env.firebaseApiKey,
    authDomain: Env.firebaseAuthDomain,
    projectId: Env.firebaseProjectId,
    storageBucket: Env.firebaseStorageBucket,
    messagingSenderId: Env.firebaseMessagingSenderId,
    appId: Env.firebaseAppId,
    iosBundleId: Env.iosBundleId,
  );

  try {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      await Firebase.initializeApp();
    } else {
      await Firebase.initializeApp(options: options);
    }
  } on FirebaseException catch (e) {
    // Hot restart / 原生侧已配好 [DEFAULT] 时的兜底。
    if (e.code != 'duplicate-app') {
      rethrow;
    }
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await _ensureFirebase();

  // Web 端启用持久化登录：刷新页面不丢会话，否则每次刷新都要重新登录，
  // 而本地缓存的数据会与云端账号脱钩。
  if (kIsWeb) {
    await FirebaseAuth.instance.setPersistence(Persistence.LOCAL);
  }

  // 本地是唯一读源；云端连接失败时自动降级为纯本地模式。
  final ReachlyStore store = await ReachlyStore.open();
  await store.connectCloud();

  // 通知模块：移动端走真实调度，Web 走 no-op（能力由 available 暴露给 UI）。
  // 渠道名与提醒文案按**本地存储的语言**生成 —— 系统通知在 App 之外弹出，
  // 不能等 UI 的语言上下文。
  await NotificationService.bootstrap(
    createPlatformNotifier,
    localeCode: store.localeCode,
  );

  // 音视频模块：Web 端依赖宿主页面引入的 vendor/AgoraRTC_N-4.24.8.js
  // （Agora Web SDK，挂 window.AgoraRTC），脚本缺失时 createRtcService
  // 返回 no-op，通话页据此明确提示能力不可用。
  RtcServiceRegistry.install(createRtcService(appId: Env.agoraAppId));

  // 入会 token 来源。本项目的 Agora App ID 开启了 App Certificate，
  // 无 token 入会会被网关拒绝（CAN_NOT_GET_GATEWAY_SERVER: dynamic use static key），
  // 所以必须配置 AGORA_TOKEN_ENDPOINT 指向自建 token server。
  RtcTokenRegistry.install(
    createRtcTokenSource(endpoint: Env.agoraTokenEndpoint),
  );

  runApp(
    ProviderScope(
      overrides: <Override>[
        storeProvider.overrideWithValue(store),
      ],
      child: const ReachlyApp(),
    ),
  );
}
