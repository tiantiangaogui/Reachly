#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""变异测试：证明「断言真的会红」。

## 为什么需要它

本项目的历史问题是**假绿**——断言写着、看着在测，但把缺陷做进去它也不会红
（例如在剥完注释的源码里找 `///` 定界、断言一个已改名的方法名不存在）。

所以每次「把假断言改成真断言」之后，必须**反向验证**：故意在生产代码里做进
那个缺陷，看测试是否真的失败。不红的断言等于没有。

## 用法

    python _tools/mutation_check.py            # 全部跑
    python _tools/mutation_check.py M3         # 只跑指定项

每项：备份原文件 → 注入缺陷 → 只跑相关测试文件 → 还原 → 报告。
**任何情况下都会还原**（try/finally），别把注入留在源码里。
"""
import io
import os
import shutil
import subprocess
import sys

APP = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'reachly_app')
APP = os.path.abspath(APP)

# flutter 可执行文件：优先取环境变量（CI 里由 flutter-action 注入 PATH，
# `shutil.which` 就能找到；Windows 本机则是 C:\flutter\bin\flutter.bat）。
# 写死路径会让这个脚本在 Linux CI 上直接跑不起来。
FLUTTER = os.environ.get('FLUTTER_BIN') or shutil.which('flutter') or (
    r'C:\flutter\bin\flutter.bat' if os.name == 'nt' else 'flutter')

# 环境：国内镜像只在 Windows 本机需要（GitHub runner 直连 pub.dev 更快）。
ENV = dict(os.environ)
if os.name == 'nt':
    ENV.setdefault('PUB_HOSTED_URL', 'https://pub.flutter-io.cn')
    ENV.setdefault('FLUTTER_STORAGE_BASE_URL', 'https://storage.flutter-io.cn')

# (编号, 说明, 目标文件, 原文, 注入后, 应当失败的测试文件)
MUTATIONS = [
    (
        'M1', 'callHistory 落库丢掉 passed 字段',
        'lib/core/repository/reachly_store.dart',
        "'passed': e.passed,",
        "'passed': true,",
        'test/settlement_chain_probe_test.dart',
    ),
    (
        'M2', '对端挂断时本端不再结算（_finishFromPeer 里去掉 _settleCall）',
        'lib/features/call/active_call_page.dart',
        "    if (reallyTalked && session != null) {\n      unawaited(_settleCall(session, quality, deps));",
        "    if (reallyTalked && session != null) {\n      // unawaited(_settleCall(session, quality, deps));",
        'test/bond_counting_probe_test.dart',
    ),
    (
        'M3', '挂断时把结算改成 await（拖住退出）',
        'lib/features/call/active_call_page.dart',
        "\n    unawaited(_settleCall(session, quality, deps));",
        "\n    await _settleCall(session, quality, deps);",
        'test/call_screen_probe_test.dart',
    ),
    (
        'M4', '邀请码先校验长度、后归一化（小写码被拒）',
        'lib/core/services/account_service.dart',
        "    final String normalized = code.trim().toUpperCase();\n    if (normalized.length != inviteLength) return null;",
        "    if (code.length != inviteLength) return null;\n    final String normalized = code.trim().toUpperCase();",
        'test/invite_code_test.dart',
    ),
    (
        'M5', '查询失败也清空本地好友（把 keep 换成 clear）',
        'lib/core/utils/friend_sync_rules.dart',
        'if (!succeeded) return EmptyFriendsAction.keep;',
        'if (!succeeded) return EmptyFriendsAction.clear;',
        'test/friends_sync_semantics_test.dart',
    ),
    (
        'M6', '语音通话也开始要求摄像头（短路失效）',
        'lib/core/utils/quest_judge.dart',
        '    // ⑤ 媒体判定（视频任务要求双方摄像头累计 ≥50% 时长）\n'
        '    final bool mediaOk = mediaType == CallMediaType.voice ||',
        '    // ⑤ 媒体判定（视频任务要求双方摄像头累计 ≥50% 时长）\n'
        '    final bool mediaOk = mediaType == CallMediaType.voice &&',
        'test/call_hangup_test.dart',
    ),
    (
        'M7', '权限页的 Allow 不向系统申请（退回「只改界面」）',
        'lib/features/onboarding/permissions_page.dart',
        '    final CallPermissionStatus? s = await requestCallPermissions(\n'
        '      camera: kind == _PermissionKind.camera,\n'
        '      microphone: kind == _PermissionKind.microphone,\n'
        '    );',
        '    const CallPermissionStatus? s = null;  // 缺陷注入：跳过系统申请',
        'test/permissions_page_probe_test.dart',
    ),
    (
        'M8', '权限页把「系统拒绝」也画成已授权',
        'lib/features/onboarding/permissions_page.dart',
        '      final bool ok =\n'
        '          kind == _PermissionKind.camera ? s.camera : s.microphone;\n'
        '      _state[kind] = ok ? _PermState.granted : _PermState.denied;',
        '      _state[kind] = _PermState.granted;  // 缺陷注入：拒绝也打勾',
        'test/permissions_page_probe_test.dart',
    ),
]


def run_case(idx, desc, rel, old, new, test_file):
    path = os.path.join(APP, rel)
    with io.open(path, encoding='utf-8') as f:
        original = f.read()
    if original.count(old) != 1:
        return idx, desc, False, (
            '注入点不唯一（出现 %d 次）—— 变异测试自身失效，请修正锚点' % original.count(old))
    backup = path + '.mutation_backup'
    shutil.copyfile(path, backup)
    try:
        with io.open(path, 'w', encoding='utf-8', newline='') as f:
            f.write(original.replace(old, new))
        proc = subprocess.run(
            [FLUTTER, 'test', test_file],
            cwd=APP, env=ENV, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            timeout=900,
        )
        out = proc.stdout.decode('utf-8', 'replace')
        caught = proc.returncode != 0
        detail = '测试变红 ✅（说明断言有效）' if caught else '测试仍绿 ❌（仍是假绿！）'
        if caught:
            for line in out.splitlines():
                if 'Expected:' in line or 'Actual:' in line:
                    detail += ' | ' + line.strip()[:90]
                    break
        return idx, desc, caught, detail
    except subprocess.TimeoutExpired:
        return idx, desc, False, '测试超时（可能编译失败）'
    finally:
        shutil.copyfile(backup, path)
        os.remove(backup)


def main():
    only = sys.argv[1:] if len(sys.argv) > 1 else None
    print('变异测试：注入缺陷 → 期望相关测试变红\n' + '-' * 78)
    results = []
    for case in MUTATIONS:
        if only and case[0] not in only:
            continue
        idx, desc, caught, detail = run_case(*case)
        results.append((idx, desc, caught, detail))
        print('%s %-46s %s' % (idx, desc[:46], detail))
    print('-' * 78)
    ok = sum(1 for r in results if r[2])
    print('有效 %d / %d' % (ok, len(results)))
    if ok != len(results):
        print('⚠️ 有断言仍是假绿，需修正')
        return 1
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
