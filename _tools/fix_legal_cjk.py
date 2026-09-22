"""把隐私政策正文里的中文内部注记（`[实现] ...`）挪进 Dart 注释。

背景：用户报「协议中有中文」。扫出来 11 处，全部是 `[实现] ...` 注记，
它们直接写在**用户可见的字符串**里，于是应用内、导出件、App Store 提交文件
里都能看到中文实现细节。

做法：注记原样搬到该块前面的 `//` 注释里 ——
「每句声明都能对应到代码」这条纪律完整保留（`grep '[实现]'` 照样能查），
只是不再出现在正文中。

⚠️ 本脚本是一次性迁移工具。迁移完成后它会报「未匹配」，
那是正常的（源码已经没有中文注记了）。
"""

import pathlib

SRC = pathlib.Path("lib/core/legal/legal_documents.dart")

PAIRS = [
    (
        """          'A user identifier for your account. This comes from Apple when you '
              'sign in with Apple. [实现] `FirebaseAuth` / `users/{uid}`',""",
        """          // [实现] `FirebaseAuth` / `users/{uid}`
          'A user identifier for your account. This comes from Apple when you '
              'sign in with Apple.',""",
    ),
    (
        """        LegalBlock.bullets(<String>[
          'Call details: who you called, when the call started, how long it '
              'lasted, and whether it was a voice or video call. '
              '[实现] `call_records` 的 `friendId` / `startedAt` / '
              '`durationSec` / `mediaType`',
          'Whether a call counted toward a goal, and which goal. '
              '[实现] `call_records` 的 `passed` / `questId`',
          'Your progress and rewards: streaks, total calls and minutes, the '
              'number of different friends you have reached, badges you have '
              'unlocked, and your Ember and XP balances. '
              '[实现] `user_stats`',
          'The age confirmation you give during setup. This one is stored on '
              'your device only. [实现] `reachly.age_verified`（SharedPreferences）',""",
        """        // [实现] `call_records` 的 `friendId` / `startedAt` /
        // `durationSec` / `mediaType`
        LegalBlock.bullets(<String>[
          'Call details: who you called, when the call started, how long it '
              'lasted, and whether it was a voice or video call.',
          // [实现] `call_records` 的 `passed` / `questId`
          'Whether a call counted toward a goal, and which goal.',
          // [实现] `user_stats`
          'Your progress and rewards: streaks, total calls and minutes, the '
              'number of different friends you have reached, badges you have '
              'unlocked, and your Ember and XP balances.',
          // [实现] `reachly.age_verified`（SharedPreferences）
          'The age confirmation you give during setup. This one is stored on '
              'your device only.',""",
    ),
    (
        """          'Your calls are never recorded and never stored. There is no audio '
              'or video recording feature in Reachly, and neither party can '
              'turn one on. Call data travels in real time between you, your '
              'friend and our calling provider, and is not saved. '
              '[实现] 工程内不存在任何 Agora 录制/落盘调用',""",
        """          // [实现] 工程内不存在任何 Agora 录制/落盘调用
          'Your calls are never recorded and never stored. There is no audio '
              'or video recording feature in Reachly, and neither party can '
              'turn one on. Call data travels in real time between you, your '
              'friend and our calling provider, and is not saved.',""",
    ),
    (
        """          'We do not read or upload your contacts. Nothing in your phone book '
              'leaves your device. [实现] 未申请通讯录权限，`Info.plist` 中无 '
              '`NSContactsUsageDescription`',""",
        """          // [实现] 未申请通讯录权限，`Info.plist` 中无
          // `NSContactsUsageDescription`
          'We do not read or upload your contacts. Nothing in your phone book '
              'leaves your device.',""",
    ),
    (
        """          'We do not track you across other apps or websites, and we do not '
              'use advertising identifiers. [实现] 未接入 IDFA / 归因 SDK；'
              '`NSUserTrackingUsageDescription` 明确声明不追踪',""",
        """          // [实现] 未接入 IDFA / 归因 SDK；
          // `NSUserTrackingUsageDescription` 明确声明不追踪
          'We do not track you across other apps or websites, and we do not '
              'use advertising identifiers.',""",
    ),
    (
        """              'No information about you is sent with it. '
              '[实现] `sign_in_page.dart` 的 `_ConnectionIllustration` '
              '引用 `images.unsplash.com`',""",
        """              'No information about you is sent with it.',""",
    ),
    (
        """/// 声称一类数据「不收集」而代码里其实在收，是有实质法律风险的，不是文案问题。
/// 因此本文件里每处关键声明后面都带了 `[实现]` 注记，指向对应的代码位置，
/// 便于日后有人改了数据流时能顺手核对这里。""",
        """/// 声称一类数据「不收集」而代码里其实在收，是有实质法律风险的，不是文案问题。
///
/// ## 注记放注释里，**不放正文里**
///
/// 每条关键声明旁边都有一条 `// [实现] ...` 注释指向对应代码位置，
/// 便于日后有人改了数据流时顺手核对（`grep '[实现]'` 照样能查）。
///
/// ⚠️ 这些注记**必须是注释**，不能混进字符串。曾经它们直接写在正文末尾，
/// 于是用户读到的隐私政策里长这样：
///
///     ... when you sign in with Apple. [实现] `FirebaseAuth` / `users/{uid}`
///
/// 面向美国用户的正文里出现中文内部注记，既像没写完，也泄漏实现细节；
/// 导出成 App Store 提交用的文件后更明显。用户报了之后改成注释。""",
    ),
]


def main() -> None:
    s = SRC.read_text(encoding="utf-8")
    applied = 0
    for old, new in PAIRS:
        if old in s:
            s = s.replace(old, new, 1)
            applied += 1
        else:
            print("  ⚠️ 未匹配（可能已迁移过）:", old.strip().split("\n")[0][:60])
    SRC.write_text(s, encoding="utf-8")
    print(f"  应用 {applied}/{len(PAIRS)} 处替换")


if __name__ == "__main__":
    main()
