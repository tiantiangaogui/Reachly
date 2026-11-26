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
    this.isNewUser = false,
  });

  final bool ok;
  final String displayName;
  final String uid;
  final String email;

  /// 用户主动取消 —— 不是错误，UI 不应弹报错。
  final bool cancelled;

  /// 面向用户的失败原因（已过滤掉原始异常文本）。
  final String message;

  /// Firebase 是否刚为此 Apple 身份创建了新账号（首次注册）。
  final bool isNewUser;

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
/// Firebase 对 Apple 没有单独的「注册」接口：首次 `signInWithCredential`
/// 会自动建 Auth 用户；本 App 的「注册」落点是随后
/// `completeSignIn` → `AccountService.ensureProfile` 写云端档案 + 邀请码。
///
/// ## 平台差异
///
/// | 平台 | 需要的配置 |
/// |---|---|
/// | iOS / macOS | Xcode Sign in with Apple capability（`Runner.entitlements`） |
/// | Web / Android | Apple **Service ID** + **Return URL**，通过 `--dart-define` 注入 |
///
/// 未配置时**直接返回可读的失败**，不做任何降级登录。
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

    // 模拟器 / 未开 capability 的设备上提前拦，避免抛出难读的系统错。
    if (!kIsWeb) {
      final bool available = await SignInWithApple.isAvailable();
      if (!available) {
        return const AuthOutcome(
          ok: false,
          message: 'Sign in with Apple is not available on this device.',
        );
      }
    }

    try {
      return await _signInWithApple();
    } on SignInWithAppleAuthorizationException catch (e) {
      // 用户点了「取消」不是失败 —— 弹报错会让人以为登录坏了。
      if (e.code == AuthorizationErrorCode.canceled) {
        return AuthOutcome.cancelledByUser;
      }
      debugPrint('[Auth] Apple 授权被拒：${e.code} ${e.message}');
      return AuthOutcome(
        ok: false,
        message: _appleAuthMessage(e.code),
      );
    } on FirebaseAuthException catch (e) {
      debugPrint('[Auth] Firebase Apple 登录失败：${e.code} ${e.message}');
      return AuthOutcome(ok: false, message: _firebaseAuthMessage(e));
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

    final String? idToken = credential.identityToken;
    if (idToken == null || idToken.isEmpty) {
      // 常见于：没开 Sign in with Apple capability、或 Apple 侧拒绝发 token。
      return const AuthOutcome(
        ok: false,
        message: 'Apple did not return an identity token. '
            'Check that Sign in with Apple is enabled for this app.',
      );
    }

    // 只传 idToken + rawNonce。不要把 authorizationCode 塞进 accessToken ——
    // Apple 的 authorizationCode 不是 OAuth access token，混用会让 Firebase
    // 校验失败（invalid-credential / invalid-grant）。
    final OAuthCredential oauth = OAuthProvider('apple.com').credential(
      idToken: idToken,
      rawNonce: rawNonce,
    );

    // 这一步会打 `www.googleapis.com/identitytoolkit/.../verifyAssertion`。
    // 国内网络偶发超时（Apple 授权成功、Firebase 校验失败），短暂重试一次。
    final UserCredential result = await _signInWithCredentialRetry(oauth);
    final User? user = result.user;
    if (user == null) {
      return const AuthOutcome(
        ok: false,
        message: 'Apple did not return an account. Please try again.',
      );
    }

    // Apple 只在**首次授权**时返回姓名，之后为空。
    // 拿到名字时立刻写回 Firebase Auth，避免下次登录 user.displayName 仍为空。
    final String appleName = <String?>[
      credential.givenName,
      credential.familyName,
    ].where((String? s) => s != null && s.isNotEmpty).join(' ');

    String displayName = appleName;
    if (displayName.isEmpty) {
      displayName = user.displayName?.trim() ?? '';
    } else if (user.displayName?.trim().isEmpty ?? true) {
      try {
        await user.updateDisplayName(displayName);
      } on Object catch (e) {
        debugPrint('[Auth] 写入 Apple 显示名失败：$e');
      }
    }

    return AuthOutcome(
      ok: true,
      displayName: displayName,
      uid: user.uid,
      email: credential.email ?? user.email ?? '',
      isNewUser: result.additionalUserInfo?.isNewUser ?? false,
    );
  }

  static String _appleAuthMessage(AuthorizationErrorCode code) {
    switch (code) {
      case AuthorizationErrorCode.canceled:
        return '';
      case AuthorizationErrorCode.failed:
        return 'Apple could not complete the sign-in. Please try again.';
      case AuthorizationErrorCode.invalidResponse:
        return 'Apple returned an invalid response. Please try again.';
      case AuthorizationErrorCode.notHandled:
      case AuthorizationErrorCode.notInteractive:
        return 'Sign in with Apple could not be presented. Please try again.';
      case AuthorizationErrorCode.unknown:
        return 'Apple sign-in is unavailable. Confirm the Sign in with Apple '
            'capability is enabled, then try again.';
      case AuthorizationErrorCode.credentialExport:
      case AuthorizationErrorCode.credentialImport:
      case AuthorizationErrorCode.matchedExcludedCredential:
        return 'Apple could not complete the sign-in. Please try again.';
    }
  }

  /// Firebase 校验 Apple 凭据；仅对瞬时网络失败重试一次。
  static Future<UserCredential> _signInWithCredentialRetry(
    OAuthCredential oauth,
  ) async {
    try {
      return await FirebaseAuth.instance.signInWithCredential(oauth);
    } on FirebaseAuthException catch (e) {
      if (e.code != 'network-request-failed') rethrow;
      debugPrint('[Auth] verifyAssertion 网络失败，1.2s 后重试一次');
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      return FirebaseAuth.instance.signInWithCredential(oauth);
    }
  }

  static String _firebaseAuthMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-credential':
      case 'invalid-verification-code':
        return 'Apple credential was rejected. Please try again.';
      case 'operation-not-allowed':
        // Firebase Console → Authentication → Sign-in method → Apple 未开启。
        return 'Apple sign-in is not enabled for this project yet.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'network-request-failed':
        // Apple 本机授权已成功；失败点在访问 Google Identity Toolkit。
        return 'Could not reach Firebase (googleapis.com timed out). '
            'Check that this device can access Google services, then try again.';
      default:
        return 'We could not sign you in just now. Please try again.';
    }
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
