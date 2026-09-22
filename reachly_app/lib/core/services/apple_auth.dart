import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../config/env.dart';

/// 登录结果。
class AuthOutcome {
  const AuthOutcome({
    required this.ok,
    this.displayName = '',
    this.uid = '',
    this.email = '',
    this.cancelled = false,
    this.message = '',
  });

  final bool ok;
  final String displayName;
  final String uid;
  final String email;

  /// 用户主动取消 —— 不是错误，UI 不应弹报错。
  final bool cancelled;

  /// 面向用户的失败原因（已过滤掉原始异常文本）。
  final String message;

  static const AuthOutcome cancelledByUser = AuthOutcome(
    ok: false,
    cancelled: true,
  );
}

/// 「Sign in with Apple」登录服务。
///
/// ## 链路
///
/// `sign_in_with_apple` 拿 `identityToken` + nonce →
/// 构造 `OAuthProvider('apple.com')` 凭据 → `signInWithCredential` 换 Firebase
/// 会话 → 拿 uid 用于 Firestore 归属。
///
/// ## 平台差异
///
/// | 平台 | 需要的配置 |
/// |---|---|
/// | iOS / macOS | Xcode 里开启 Sign in with Apple capability（entitlement） |
/// | Web / Android | Apple **Service ID** + **Return URL**，通过 `--dart-define` 注入 |
///
/// Web/Android 走的是 Apple 的 JS 授权弹窗，`clientId` 必须是 Service ID
/// （不是 App ID），`redirectUri` 必须与 Apple Developer 里登记的 Return URL
/// **逐字符一致**，且**不能是 localhost 或 IP**。缺任何一项 Apple 都会拒绝。
///
/// 未配置时**直接返回可读的失败**，不做任何降级登录：
/// 一个「看起来登录成功了、但其实没有 Apple 身份」的路径，
/// 会让账号体系在后续（换设备、解绑、客服核对）全线失效，
/// 而用户当时看到的是一切正常。
class AppleAuth {
  const AppleAuth._();

  /// Apple 要求 nonce 以 SHA-256 摘要传给服务端（此处是 Firebase），
  /// 原文另附在凭据里，由 Firebase 校验两者匹配。
  static String _generateNonce([int length = 32]) {
    const String charset =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final Random rng = Random.secure();
    return List<String>.generate(
      length,
      (_) => charset[rng.nextInt(charset.length)],
    ).join();
  }

  static String _sha256(String input) =>
      sha256.convert(utf8.encode(input)).toString();

  /// Web / Android 上的 Apple 授权需要 Service ID + Return URL。
  static bool get _needsWebOptions =>
      kIsWeb || defaultTargetPlatform == TargetPlatform.android;

  /// Web/Android 配置是否齐备（供 UI 在按钮上给出更早的提示）。
  static bool get webConfigured =>
      Env.appleServiceId.isNotEmpty && Env.appleRedirectUri.isNotEmpty;

  /// 执行登录。任何失败都返回 `AuthOutcome`，不抛异常给 UI。
  static Future<AuthOutcome> signIn() async {
    if (_needsWebOptions && !webConfigured) {
      debugPrint('[Auth] Web/Android 的 Apple 登录未配置：需要 '
          'APPLE_SERVICE_ID 与 APPLE_REDIRECT_URI');
      return const AuthOutcome(
        ok: false,
        message: 'Apple sign-in is not available in this build. '
            'Please use email instead.',
      );
    }
    try {
      return await _signInWithApple();
    } on SignInWithAppleAuthorizationException catch (e) {
      // 用户点了「取消」不是失败 —— 弹报错会让人以为登录坏了。
      if (e.code == AuthorizationErrorCode.canceled) {
        return AuthOutcome.cancelledByUser;
      }
      debugPrint('[Auth] Apple 授权被拒：${e.code}');
      return const AuthOutcome(
        ok: false,
        message: 'Apple could not complete the sign-in. Please try again.',
      );
    } on Object catch (e) {
      debugPrint('[Auth] 登录失败：$e');
      return const AuthOutcome(
        ok: false,
        message: 'We could not sign you in just now. Please try again.',
      );
    }
  }

  static Future<AuthOutcome> _signInWithApple() async {
    final String rawNonce = _generateNonce();
    final String hashedNonce = _sha256(rawNonce);

    final AuthorizationCredentialAppleID credential =
        await SignInWithApple.getAppleIDCredential(
      scopes: const <AppleIDAuthorizationScopes>[
        AppleIDAuthorizationScopes.email,
        AppleIDAuthorizationScopes.fullName,
      ],
      nonce: hashedNonce,
      webAuthenticationOptions: _needsWebOptions
          ? WebAuthenticationOptions(
              clientId: Env.appleServiceId,
              redirectUri: Uri.parse(Env.appleRedirectUri),
            )
          : null,
    );

    final OAuthCredential oauth = OAuthProvider('apple.com').credential(
      idToken: credential.identityToken,
      accessToken: credential.authorizationCode,
      rawNonce: rawNonce,
    );

    final UserCredential result =
        await FirebaseAuth.instance.signInWithCredential(oauth);
    final User? user = result.user;
    if (user == null) {
      return const AuthOutcome(
        ok: false,
        message: 'Apple did not return an account. Please try again.',
      );
    }

    // Apple 只在**首次授权**时返回姓名，之后为空。
    // 拿不到时回退到已有 displayName，否则老用户每次登录名字都会被清空。
    final String name = <String?>[
      credential.givenName,
      credential.familyName,
    ].where((String? s) => s != null && s.isNotEmpty).join(' ');

    return AuthOutcome(
      ok: true,
      displayName: name.isEmpty ? (user.displayName ?? '') : name,
      uid: user.uid,
      email: credential.email ?? user.email ?? '',
    );
  }

  /// 退出登录（只清会话，不删数据）。
  static Future<void> signOut() async {
    try {
      await FirebaseAuth.instance.signOut();
    } on Object catch (e) {
      debugPrint('[Auth] 退出登录失败：$e');
    }
  }

  /// 删除账号：Firebase 侧删用户，本地与云端数据由 store 清理。
  static Future<void> deleteAccount() async {
    try {
      await FirebaseAuth.instance.currentUser?.delete();
    } on Object catch (e) {
      // 长时间未登录的账号会被服务端回收，此时 delete 报 user-not-found ——
      // 对用户来说结果一样（账号没了），不计为失败。
      debugPrint('[Auth] Firebase 账号删除：$e');
    }
  }
}
