#!/usr/bin/env python3
"""批量生成 22 枚成就徽章（poka t2i）。

## 为什么是「一枚一次」而不是一张大图再切

试过一张图放多个图标再按格子切片，但模型不保证每格居中/等距，
切出来常常裁到边缘。一枚一次可以让每个提示词聚焦在一个主体上，
产物也不需要猜切分点。

## 并发

单张实测约 65 秒。22 张串行要 24 分钟，所以按 CONCURRENCY 并发提交。
不再往上加的原因：429 是「活跃任务过多」，撞上了会白等一轮。
"""
import concurrent.futures as cf
import json
import pathlib
import subprocess
import sys
import time

PY = r'C:\project\poke-t2v\.venv\Scripts\python.exe'
CLI = r'C:\project\poke-t2v\cli.py'
ROOT = pathlib.Path(r'C:\project\Reachly')
OUT = ROOT / '_badges' / 'raw'

# ★ 并发必须为 1。
#
# 第一轮用并发 4 跑，结果 **17/22 在提交后 1~2 秒就报 `Generation not found`**，
# 而 CLI 打印的顺序是「已提交，轮询中…」—— 也就是说 create 返回了一个 id，
# 紧接着 GET 那个 id 就 404。
#
# 判定它们「真的没被创建」的依据（不是猜）：
#   跑之前 `list` 的 total 是 72，跑完是 81，增量 9 =
#   本批成功 5 枚 + 探测 4 张，**恰好对得上**。失败的那 17 条一条都不存在。
#   所以重试不会重复扣积分。
#
# 结论：该接口在短时间内密集创建时会**静默丢任务**（既不报 429 也不报 500，
# 只在随后的 GET 上表现为 404）。改成串行 + 提交间隔，稳定得多。
CONCURRENCY = 1
RETRIES = 2
SUBMIT_GAP_SEC = 3

# 统一的画风后缀。
# 关键约束及其理由：
#   - 「no rounded square tile / no app icon container」：第一次探测时模型
#     默认产出的是 iOS 风格的应用图标（圆角方块贴片），而我们要的是
#     **光秃秃的图形** —— 应用里徽章是「染色圆底 + 图标」的结构，
#     贴片会让它变成「圆里套方块」。
#   - 「floats alone」「plain flat white background」：便于后面把白底
#     抠成透明（按边缘 flood fill），合成到任意底色上都不出白边。
#   - 「no text/letters/numbers」：徽章下面已经有标题了；图里再出现文字
#     既是重复又会糊成一团（小尺寸下完全不可读）。
#   - 「readable at 48 pixels」：徽章墙上的实际显示尺寸约 48–64。
STYLE = (
    'flat 2D vector illustration of {subject}, '
    'the glyph floats alone on a flat pure white background, '
    'no rounded square tile, no app icon container, no frame, no plate, '
    'no background circle, no shadow, no gradient, '
    'bold chunky shapes, thick uniform dark outlines, '
    'a warm limited palette of two or three flat colors, '
    'extremely minimal, highly readable at 48 pixels, '
    'no text, no letters, no numbers, no logo, no watermark, '
    'glyph centered filling about 70 percent of the square frame'
)

# 22 枚，每枚一个**不同的主体**。
#
# ⚠️ 设计要点：同一族里不能只是「同一个东西画得更大」—— 那正是用户报的
# 「很多都是一样的」。所以每一档都换成**形状不同的实物**，
# 只保留配色/画风上的一致性来表达「同一族」。
ICONS = {
    # 首通：一束刚划亮的火柴
    'first_call':   'a freshly struck lit match with a small bright spark above it',
    # 连击族：蜡烛 → 火苗 → 带火星的火苗 → 火炬 → 篝火 → 围着月桂的火堆
    'streak_3':     'a short candle with a small steady flame',
    'streak_7':     'a single upright flame with three small sparks around it',
    'streak_14':    'a flame enclosed inside a simple circular ring',
    'streak_30':    'a handheld torch with a wooden handle and a bright flame',
    'streak_60':    'a small campfire built from three crossed logs',
    'streak_100':   'a tall bonfire with two laurel branches at its base',
    # 深度族：水滴 → 波浪 → 潜水镜 → 潜水头盔 → 鲸鱼
    'deep_1h':      'a single water droplet with a small highlight',
    'deep_10h':     'a single rolling ocean wave',
    'deep_50h':     'a diver mask with a snorkel tube',
    'deep_100h':    'a vintage brass diving helmet',
    'deep_500h':    'a whale silhouette with a small spout of water',
    # 羁绊族：握手 → 双环相扣 → 宝石
    'bond_10':      'two simple hands clasped in a handshake',
    'bond_50':      'two interlocking metal rings',
    'bond_100':     'a faceted gemstone with a small sparkle',
    # 社交族：一只 → 两只 → 带光点 → 三只环绕
    'connector_5':  'a single butterfly seen from above',
    'connector_10': 'two butterflies flying side by side',
    'connector_25': 'a butterfly surrounded by tiny sparkles',
    'connector_50': 'three butterflies arranged around a small dot',
    # 时刻族：日出 → 猫头鹰与月 → 四叶草
    'early_bird':   'a rising sun with three simple rays over a horizon line',
    'night_owl':    'an owl head beside a crescent moon',
    'lucky_7':      'a four leaf clover',
}


def gen_once(code: str, subject: str) -> tuple[bool, str]:
    d = OUT / code
    d.mkdir(parents=True, exist_ok=True)
    prompt = STYLE.format(subject=subject)
    cmd = [PY, CLI, 't2i', '--prompt', prompt,
           '--width', '512', '--height', '512', '--out', str(d) + '\\']
    t0 = time.time()
    try:
        p = subprocess.run(cmd, capture_output=True, text=True, timeout=600)
    except subprocess.TimeoutExpired:
        return False, 'timeout(600s)'
    dt = time.time() - t0
    files = [f for f in d.iterdir()
             if f.suffix.lower() in ('.webp', '.png', '.jpg')]
    if p.returncode == 0 and files:
        return True, f'{dt:.0f}s -> {files[0].name}'
    tail = (p.stderr or p.stdout or '').strip().splitlines()
    return False, f'rc={p.returncode} {dt:.0f}s {" | ".join(tail[-2:])[:160]}'


def gen(code: str, subject: str) -> tuple[str, bool, str]:
    """带重试的生成。

    重试是安全的：上面注释里验证过，报 `Generation not found` 的那批任务
    **确实没有被创建**（总数增量与成功数完全吻合），所以重发不会重复扣费。
    """
    last = ''
    for attempt in range(1, RETRIES + 1):
        ok, info = gen_once(code, subject)
        if ok:
            return code, True, info if attempt == 1 else f'第{attempt}次: {info}'
        last = info
        print(f'  ..   {code:14s} 第{attempt}次失败：{info}', flush=True)
        if attempt < RETRIES:
            time.sleep(SUBMIT_GAP_SEC * attempt)
    return code, False, last


def main() -> int:
    only = sys.argv[1:] or None
    # 已有产物的直接跳过（重跑时不必再花积分）
    targets = {}
    for k, v in ICONS.items():
        if only is not None and k not in only:
            continue
        d = OUT / k
        if d.is_dir() and any(f.suffix.lower() in ('.webp', '.png', '.jpg')
                              for f in d.iterdir()):
            print(f'  skip {k:14s} 已有产物', flush=True)
            continue
        targets[k] = v

    if not targets:
        print('无需生成')
        return 0
    print(f'待生成 {len(targets)} 枚，并发 {CONCURRENCY}，最多 {RETRIES} 次尝试',
          flush=True)

    results = {}
    with cf.ThreadPoolExecutor(max_workers=CONCURRENCY) as ex:
        futs = []
        for k, v in targets.items():
            futs.append(ex.submit(gen, k, v))
            time.sleep(SUBMIT_GAP_SEC)   # 控制提交节奏，避免被静默丢弃
        for fut in cf.as_completed(futs):
            code, ok, info = fut.result()
            results[code] = ok
            print(f'  {"OK  " if ok else "FAIL"} {code:14s} {info}', flush=True)

    bad = [k for k, ok in results.items() if not ok]
    print(f'\n成功 {len(results) - len(bad)}/{len(results)}')
    if bad:
        print('失败：', bad)
    (OUT / '_result.json').write_text(
        json.dumps(results, ensure_ascii=False, indent=2), encoding='utf-8')
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
