#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""一条命令把 Web 版构建到「可发布」状态，并（可选）写入发布台账。

## 为什么需要它

发布步骤原先散在 `reachly_app/DEPLOY_WEB.md` 里靠人照着敲：构建 → 改入口
哈希名 → 同步 `_deploy/web`。漏掉第二步的表现是「代码改了、线上没变」——
CDN 按路径缓存，入口名不变就永远拿旧产物。历史上踩过这个坑，所以把它固化成
**一步不可省**的脚本。

## 用法

    python _tools/release_web.py                    # 构建 + 改哈希名 + 同步产物
    python _tools/release_web.py --skip-tests       # 跳过前置测试（不推荐）
    python _tools/release_web.py --allow-dirty      # 允许工作区有未提交改动
    python _tools/release_web.py --record <访问链接>  # 部署成功后写台账

`--record` 应当在**云端部署成功之后**再跑：台账记的是「线上跑的到底是哪个
提交、哪个入口文件」，先把记录写了就会变成假账，回滚时按它 checkout 会跑偏。
"""
import argparse
import datetime
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
APP = os.path.join(ROOT, 'reachly_app')
WEB = os.path.join(APP, 'build', 'web')
DEPLOY_WEB = os.path.join(ROOT, '_deploy', 'web')
LOG = os.path.join(ROOT, 'DEPLOY_LOG.md')

FLUTTER = os.environ.get('FLUTTER_BIN') or shutil.which('flutter') or (
    r'C:\flutter\bin\flutter.bat' if os.name == 'nt' else 'flutter')

ENV = dict(os.environ)
if os.name == 'nt':
    ENV.setdefault('PUB_HOSTED_URL', 'https://pub.flutter-io.cn')
    ENV.setdefault('FLUTTER_STORAGE_BASE_URL', 'https://storage.flutter-io.cn')


def run(cmd, cwd=None, desc=''):
    print('→ %s' % (desc or ' '.join(cmd)))
    proc = subprocess.run(cmd, cwd=cwd, env=ENV)
    if proc.returncode != 0:
        print('\n✗ 失败：%s' % (desc or cmd[0]))
        raise SystemExit(proc.returncode)


def capture(cmd, cwd=None):
    return subprocess.run(cmd, cwd=cwd, env=ENV, stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT).stdout.decode('utf-8', 'replace')


def git(*args):
    return capture(['git'] + list(args), cwd=ROOT).strip()


def entry_hash():
    for name in sorted(os.listdir(WEB)):
        m = re.fullmatch(r'main\.([0-9a-f]{16})\.js', name)
        if m:
            return name, m.group(1)
    return None, None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--skip-tests', action='store_true', help='跳过前置 flutter test')
    ap.add_argument('--allow-dirty', action='store_true', help='允许有未提交改动')
    ap.add_argument('--record', metavar='LINK', help='部署成功后写台账（传线上链接）')
    args = ap.parse_args()

    if args.record:
        commit = git('rev-parse', '--short', 'HEAD')
        _, digest = entry_hash()
        stamp = datetime.datetime.now().strftime('%Y-%m-%d %H:%M')
        if not os.path.exists(LOG):
            with open(LOG, 'w', encoding='utf-8') as f:
                f.write('# Reachly 发布台账\n\n'
                        '> 每行 = 一次线上发布。回滚就是按这里的**提交**重新构建发布。\n\n'
                        '| 时间 | 提交 | 入口 | 链接 |\n'
                        '|---|---|---|---|\n')
        with open(LOG, 'a', encoding='utf-8') as f:
            f.write('| %s | `%s` | `%s` | %s |\n'
                    % (stamp, commit, digest or '(未构建)', args.record))
        print('✓ 台账已记录：%s → %s' % (commit, digest))
        return

    # 1. 工作区必须干净：产物要能和某个提交对上，否则回滚无据。
    dirty = git('status', '--porcelain')
    if dirty:
        if not args.allow_dirty:
            print('✗ 工作区有未提交改动，先提交再发布（要跳过加 --allow-dirty）：')
            print(dirty[:1500])
            raise SystemExit(1)
        print('⚠️ 工作区不干净（--allow-dirty），本次产物无法对应到某个提交')

    # 2. 前置测试：CI 也会跑，但本地先拦一道，避免把红的东西发上去。
    if not args.skip_tests:
        run([FLUTTER, 'test'], cwd=APP, desc='前置测试 flutter test')

    # 3. 构建
    run([FLUTTER, 'build', 'web', '--release'], cwd=APP, desc='构建 Web 产物')

    # 4. 入口改名（不可省）
    run([sys.executable, os.path.join('tool', 'postbuild_cachebust.py'), 'build/web'],
        cwd=APP, desc='入口脚本改内容哈希名')

    name, digest = entry_hash()
    if not digest:
        print('✗ 找不到 main.<16位hex>.js —— cachebust 没生效，别发布')
        raise SystemExit(1)

    # 5. 同步到部署单元（_deploy 是 Node 服务，web/ 是它的静态根）
    if os.path.isdir(DEPLOY_WEB):
        shutil.rmtree(DEPLOY_WEB)
    shutil.copytree(WEB, DEPLOY_WEB)
    files = sum(len(f) for _, _, f in os.walk(DEPLOY_WEB))

    commit = git('rev-parse', '--short', 'HEAD')
    print('\n=== 可以发布了 ===')
    print('提交      : %s' % commit)
    print('入口      : %s' % name)
    print('产物      : _deploy/web（%d 个文件）' % files)
    print('本地预检  : %s' % ('已跳过（--skip-tests）' if args.skip_tests else 'flutter test 通过'))
    print('\n下一步（两件，缺一不可）：')
    print('  1) 把 _deploy 目录部署到云端（appId wbapp_jIiVHDKA9331hv3nKhErGm）')
    print('  2) 部署成功后写台账：python _tools/release_web.py --record <访问链接>')
    print('\n发布后请核对线上入口与本地一致（线上 index.html 里的 main.<hash>.js）')


if __name__ == '__main__':
    main()
