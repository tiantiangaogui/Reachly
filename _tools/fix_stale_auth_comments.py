"""修掉因「删除匿名登录」而**变得不成立**的注释。

注释与实现不一致比没有注释更糟：它会把下一个人引到错误的方向
（例如「Web 走匿名登录，uid 绑在浏览器存储上」—— 现在 uid 来自真实登录）。
"""

import pathlib

ROOT = pathlib.Path("lib")

PAIRS = [
    (
        "core/services/email_auth.dart",
        """/// 正式登录入口只有 Apple 一个按钮（Web 降级为匿名登录），见 `SignInPage`。
/// 这个通道的存在只是为了让**两个真实设备各自拥有一个稳定账号**，从而验证
/// 双设备互拨；匿名登录做不到这件事（Web 清一次 localStorage 账号就没了，
/// 两台设备无法稳定复现「同一个用户」）。""",
        """/// 正式登录入口是 Apple 登录（见 `SignInPage`）。
/// 邮箱通道只是为了让**两个真实设备各自拥有一个稳定账号**，从而验证
/// 双设备互拨：Apple 登录需要真机与已配置的 Service ID，
/// 做不到随时开两个号来互拨。""",
    ),
    (
        "features/auth/sign_in_page.dart",
        """/// 登录走 `AppleAuth`：iOS 上是真实 Apple Sign-In，
/// Web 上降级为匿名登录（同样是真实 Firebase uid，数据归属正常）。""",
        """/// 登录走 `AppleAuth`：iOS / macOS 用原生 Apple Sign-In，
/// Web / Android 走 Apple 的 JS 授权弹窗（需 Service ID + Return URL，见 `Env`）。""",
    ),
    (
        "core/providers/reachly_providers.dart",
        """  /// [uid] 来自 Firebase Auth（Apple 登录 / 匿名登录 / 邮箱登录），是云端数据
  /// 归属的唯一依据。空值时才回退到本地生成的 id —— 那只在网络完全不可用时发生。""",
        """  /// [uid] 来自 Firebase Auth（Apple 登录 / 邮箱登录），是云端数据归属的
  /// 唯一依据。空值时才回退到本地生成的 id —— 那只在网络完全不可用时发生。""",
    ),
    (
        "core/services/account_service.dart",
        """  /// 两者会不一致，而且不一致的时机很常见：`main()` 里
  /// `store.connectCloud()` 会给没有用户的浏览器**匿名登录**，
  /// 于是 `FirebaseAuth.currentUser` 立刻有值，而本地 `user_id`
  /// 要等用户走完登录流程才写入。此时若拿本地那份做判断，会得出
  /// 「没有 uid」的错误结论。""",
        """  /// 两者会不一致，而且不一致的时机很常见：`FirebaseAuth.currentUser`
  /// 在登录完成那一刻就有值，而本地 `user_id` 是随后几步才写入的。
  /// 此时若拿本地那份做判断，会得出「没有 uid」的错误结论。
  ///
  /// 注意云端连接是在 `completeSignIn` 里**登录之后**才建立的
  /// （`FirestoreSync.connect` 只认已登录的账号），所以这里读到 uid
  /// 就意味着云端可用。""",
    ),
    (
        "main.dart",
        """  // Web 端启用持久化登录：刷新页面不丢 uid，否则每次刷新都会新建匿名账号，
  // 上一轮的数据在云端变成孤儿（本地还在，但跨设备就接不上了）。""",
        """  // Web 端启用持久化登录：刷新页面不丢会话，否则每次刷新都要重新登录，
  // 而本地缓存的数据会与云端账号脱钩。""",
    ),
]


def main() -> None:
    for rel, old, new in PAIRS:
        p = ROOT / rel
        s = p.read_text(encoding="utf-8")
        if old in s:
            p.write_text(s.replace(old, new, 1), encoding="utf-8")
            print(f"  ✓ {rel}")
        else:
            print(f"  ⚠️ 未匹配 {rel}")


if __name__ == "__main__":
    main()
