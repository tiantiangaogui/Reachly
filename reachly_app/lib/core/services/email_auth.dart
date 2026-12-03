import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'apple_auth.dart';

/// 邮箱密码登录 —— **测试专用**。
///
/// 正式登录入口是 Apple 登录（见 `SignInPage`）。
/// 邮箱通道只是为了让**两个真实设备各自拥有一个稳定账号**，从而验证
/// 双设备互拨：Apple 登录需要真机与已配置的 Service ID，
/// 做不到随时开两个号来互拨。
///
/// 上线前把 [kEnableEmailLogin] 改成 `false` 即可 —— 登录页的入口与弹层
/// 会**完全不渲染**，不留占位、不留空白，回到纯 Apple 单按钮形态。
///
/// **1.0 上架后已置为 false**：测试入口带 "For two-device testing only"
/// 文案，属于提审风险；`test/email_login_pool_test.dart` 现在断言它为
/// false，需要临时开回来做双设备测试时必须显式改动（测试会红，提醒改回去）。
///
/// ## ⚠️ 共享用户池带来的坑（实测踩过，现已迁出）
///
/// **现状（2026-12-03 核对）**：运行时用的是专属项目 `reachly-8c81f`
/// （见 `Env.firebaseProjectId` 与 iOS `GoogleService-Info.plist`）。
///
/// 下面这段是**迁移前**的经历，保留是因为"换回共享池"这个动作随时可能被
/// 重新提议，而它的代价不看这段就想不到：
///
/// 早期本项目复用 `emouse-b2ee7`，它同时承载 FuelTrack / BuckLog / ThingLog /
/// Bibliomancy / Reachly 等多个 App，**它们共用一个 Firebase Auth 用户池**
/// （`authDomain` 都是 `emouse-b2ee7.firebaseapp.com`）。
///
/// 后果：用户随手输入的邮箱（`abc@gmail.com`、`123456@qq.com` 之类）
/// 很可能**早已被另一个 App 占用**，注册时报 `EMAIL_EXISTS`，
/// 而用户对此一无所知 —— 表现就是「总是说邮箱已存在，根本注册不了」。
///
/// 已实测确认：同一个 apiKey 打 `accounts:signUp`，
/// 已存在的邮箱一律 `EMAIL_EXISTS`，随机新邮箱则能正常创建。
/// 即**服务端行为正确，是池子被共用**。
///
/// 因此测试账号请用本 App 专属的域名后缀 [kTestEmailDomain]（见其说明），
/// 不要用 gmail / qq / 163 这类公共邮箱域名。
/// **构建期开关**：生产包默认关闭，内部测试包由构建脚本注入开启。
///
/// 为什么不能写死 false：Android 上 Apple 登录需要 `APPLE_SERVICE_ID` /
/// `APPLE_REDIRECT_URI` 才能走 Web 授权，没有配置时那条路根本点不通；
/// 1.1.0 把开关写死 false 之后，Android 测试包**完全没有可用的登录入口**，
/// 真机直接卡在 Welcome 页（2026-11-26 实测复现）。
///
/// 所以改成按构建参数决定：
///   - 生产（App Store / 对外分发）：不传 define → false，登录页只有 Apple；
///   - 内部测试：`--dart-define=ENABLE_EMAIL_LOGIN=true`（`_tools/build_apk.py`
///     默认注入）→ 渲染邮箱入口，用于两台真机各配一个稳定账号验证互拨。
const bool kEnableEmailLogin =
    bool.fromEnvironment('ENABLE_EMAIL_LOGIN');

/// 测试账号建议使用的邮箱域名后缀。
///
/// 为什么要有这个：只要挂在 `example.com` 这种**保留域名**下，
/// 就几乎不可能与同池其它 App 的真实用户撞车。
/// 弹层会在用户填了公共域名时给出提示（不强制改写，避免把用户
/// 手里的既有账号改掉）。
const String kTestEmailDomain = 'example.com';

/// 邮箱密码登录/注册服务。
///
/// 返回值复用 `AppleAuth` 那边的 [AuthOutcome]，让登录页两条通道走同一段
/// 收尾逻辑（`completeSignIn`），不必为测试通道另开一套分支。
class EmailAuth {
  const EmailAuth._();

  /// 注册新账号并直接登录。
  static Future<AuthOutcome> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    if (!kEnableEmailLogin) {
      return const AuthOutcome(ok: false, message: 'Email sign-in is off.');
    }
    try {
      final UserCredential result = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final User? user = result.user;
      if (user == null) return _genericFailure;

      // Firebase 不会拿 email 自动填 displayName，而下游（好友看到的名字、
      // 云端档案里的 nickname）都依赖它。用户在弹层里填了就用填的，
      // 没填就退到邮箱 @ 之前那一段 —— 至少比空着强。
      final String name = displayName.trim().isEmpty
          ? _fallbackNameFrom(email)
          : displayName.trim();
      await user.updateDisplayName(name);

      return AuthOutcome(
        ok: true,
        displayName: name,
        uid: user.uid,
        email: user.email ?? email.trim(),
      );
    } on FirebaseAuthException catch (e) {
      // 关键补偿：这个 Firebase 项目（emouse-b2ee7）是**多 App 共享**的，
      // 所有 App 共用一个 Auth 用户池。所以用户随手输入的邮箱很可能
      // **已经被同池的其它 App 占用**，而用户自己完全不知道。
      //
      // 此时如果密码恰好一致，那多半就是他自己的账号 —— 直接帮他登进去，
      // 而不是把他堵在「邮箱已存在」上（那是个死结：注册不了，
      // 又不知道要去「登录」模式，因为在他看来这就是第一次用）。
      if (e.code == 'email-already-in-use') {
        return _adoptExistingAccount(email: email, password: password);
      }
      return AuthOutcome(ok: false, message: _messageFor(e));
    } on Object catch (e) {
      debugPrint('邮箱注册失败：$e');
      return _genericFailure;
    }
  }

  /// 用已有账号登录。
  static Future<AuthOutcome> signIn({
    required String email,
    required String password,
  }) async {
    if (!kEnableEmailLogin) {
      return const AuthOutcome(ok: false, message: 'Email sign-in is off.');
    }
    try {
      final UserCredential result = await FirebaseAuth.instance
          .signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final User? user = result.user;
      if (user == null) return _genericFailure;

      // 档案里已经有昵称时不覆盖：它是用户在对端可见的身份，
      // 不该因为换台设备登录就被抹成邮箱前缀。
      final String existing = user.displayName ?? '';
      final String name = existing.isEmpty
          ? _fallbackNameFrom(user.email ?? email)
          : existing;

      return AuthOutcome(
        ok: true,
        displayName: name,
        uid: user.uid,
        email: user.email ?? email.trim(),
      );
    } on FirebaseAuthException catch (e) {
      return AuthOutcome(ok: false, message: _messageFor(e));
    } on Object catch (e) {
      debugPrint('邮箱登录失败：$e');
      return _genericFailure;
    }
  }

  /// 把 Firebase 的错误码翻译成人话。
  ///
  /// 刻意**不做**「邮箱不存在 / 密码错误」的区分 —— 那是一个账号枚举漏洞：
  /// 攻击者可以据此逐个邮箱判断谁注册过。Firebase 自己也把这两种情况
  /// 合并成了 `invalid-credential`。
  static String _messageFor(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'That email already has an account. Try signing in instead.';
      case 'weak-password':
        return 'Use at least 6 characters for your password.';
      case 'invalid-email':
        return "That doesn't look like an email address.";
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'Email or password is incorrect.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Wait a moment and try again.';
      case 'network-request-failed':
        return 'No connection. Check your network and try again.';
      case 'operation-not-allowed':
        // 项目侧没开 Email/Password 提供商时会走到这里。
        // 这个提示是给开发者看的，不要含糊成「稍后再试」。
        return 'Email sign-in is not enabled for this project.';
      default:
        debugPrint('邮箱登录未映射的错误码：${e.code} ${e.message}');
        return 'We could not sign you in just now. Please try again.';
    }
  }

  static String _fallbackNameFrom(String email) {
    final int at = email.indexOf('@');
    final String local = at > 0 ? email.substring(0, at) : email;
    return local.isEmpty ? 'Friend' : local;
  }

  /// 「邮箱已被占用」时的补偿：先试试用同一组凭据登录。
  ///
  /// 成立则说明这本来就是同一个人的账号（密码对得上），直接沿用；
  /// 不成立（密码不对 / 账号属于别人）才把「已存在」如实告诉用户，
  /// 并明确指向「Sign in」那条路 —— 否则用户会卡在一个注册不了的死循环里。
  static Future<AuthOutcome> _adoptExistingAccount({
    required String email,
    required String password,
  }) async {
    // signIn 内部会处理 enabled 开关、异常映射与 displayName 保留，
    // 这里直接复用，避免两处各写一遍。
    final AuthOutcome attempt =
        await signIn(email: email, password: password);
    if (attempt.ok) return attempt;

    return const AuthOutcome(
      ok: false,
      message: 'That email is already registered. '
          'Switch to "I already have an account" and sign in instead.',
    );
  }

  static const AuthOutcome _genericFailure = AuthOutcome(
    ok: false,
    message: 'We could not sign you in just now. Please try again.',
  );
}
