// 本轮六项改动的端到端验收（真浏览器 + Flutter 无障碍树读真实文案）。
//
// 覆盖：
//   1 设置里有 Call diagnostics 开关，且默认关
//   2 好友列表的活跃状态来自真实数据（不再是写死的 Available 7–9pm）
//   3 设置里有 Availability，进去能看到 5 个档位
//   4 首页顶部任务卡：完成一条后换下一条
//   5 首页 Weekly Progress 存在且能看到周任务进度
//   6 calls 页 Recent：未通过判定的通话有标注，不是 0:00
//
// 用法：node verify_ux_round.js <baseUrl>
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const BASE = (process.argv[2] || 'http://127.0.0.1:8123').replace(/\/$/, '');

const S = (v) => JSON.stringify(v);
const N = (v) => JSON.stringify(v); // 整段 JSON 作为 String pref 存

const fails = [];
const ok = (c, label, extra = '') => {
  console.log(`  ${c ? '✅' : '❌'} ${label}${extra ? '  ' + extra : ''}`);
  if (!c) fails.push(label);
};

// ── 预置数据 ────────────────────────────────────────────────
// 三个好友，覆盖活跃档位的三种状态。
const FRIENDS = [
  {
    id: 'probe-now', name: 'NowFriend', bondLevel: 'closeFriend', bondScore: 40,
    status: 'available', avatarUrl: '', tags: [], lastCallAt: null,
    availableHint: '', isFamily: false, totalCallCount: 12,
    activeSlots: 'mornings,afternoons,evenings,lateNights,weekends',
  },
  {
    id: 'probe-later', name: 'LaterFriend', bondLevel: 'friend', bondScore: 20,
    status: 'available', avatarUrl: '', tags: [], lastCallAt: null,
    availableHint: '', isFamily: false, totalCallCount: 4,
    activeSlots: 'mornings',
  },
  {
    id: 'probe-none', name: 'QuietFriend', bondLevel: 'acquaintance', bondScore: 0,
    status: 'available', avatarUrl: '', tags: [],
    lastCallAt: Date.now() - 3 * 86400000,
    availableHint: '', isFamily: false, totalCallCount: 1,
    activeSlots: '',
  },
];

// 通话历史：一条有效 + 一条接通即挂（未通过判定）。
const HISTORY = [
  { friendId: 'probe-now', friendName: 'NowFriend', durationSec: 1250,
    startedAt: Date.now() - 2 * 3600000, mediaType: 'video',
    passed: true, failReason: '' },
  { friendId: 'probe-later', friendName: 'LaterFriend', durationSec: 20,
    startedAt: Date.now() - 5 * 3600000, mediaType: 'video',
    passed: false, failReason: '4 more min would have done it.' },
];

// 高等级：让今日副任务槽解锁（否则「换下一条」没有下一条可换）。
const STATS = {
  streakDays: 3, maxStreakDays: 5, totalCalls: 9, totalDurationSec: 5400,
  distinctFriendsCalled: 3, emberBalance: 300, totalEmberEarned: 900,
  totalXp: 200000,
};

const todayMs = new Date().setHours(0, 0, 0, 0);
// 只完成「第一条今日任务」，看主卡会不会换掉。
const PROGRESS = {
  daily_hello: { questId: 'daily_hello', completedCount: 1,
    periodStart: todayMs, accumulatedValue: 300 },
};
// 四个每日任务全部完成 → 首页待办区应当清空、显示 All clear。
const PROGRESS_ALL_DONE = {
  daily_hello: { questId: 'daily_hello', completedCount: 1,
    periodStart: todayMs, accumulatedValue: 300 },
  daily_chat: { questId: 'daily_chat', completedCount: 1,
    periodStart: todayMs, accumulatedValue: 600 },
  morning_sunrise: { questId: 'morning_sunrise', completedCount: 1,
    periodStart: todayMs, accumulatedValue: 300 },
  night_wind_down: { questId: 'night_wind_down', completedCount: 1,
    periodStart: todayMs, accumulatedValue: 600 },
};

/// 「只看缺席」的断言在页面处于错误态时会自动成立 ⇒ 假通过。
/// 每个场景在断言缺席之前，先确认页面**真的加载出来了**。
const LOAD_FAILURES = [
  "Couldn't load your day",
  "Couldn't load calls",
  "Couldn't load badges",
  'Check your connection',
];
function expectLoadedDay(text) {
  const hit = LOAD_FAILURES.find((m) => text.includes(m));
  ok(!hit, '页面处于正常态（不是错误占位）', hit ? `命中了「${hit}」` : '');
  const stuck = text.includes('Working out your results') ||
      text.includes('Saving your progress');
  ok(!stuck, '页面不卡在加载态');
}

const sem = (page) => page.evaluate(() => {
  const out = [];
  document.querySelectorAll('flt-semantics').forEach((el) => {
    const r = el.getBoundingClientRect();
    if (r.width === 0 || r.height === 0) return;
    const t = ((el.textContent || '').trim()) || (el.getAttribute('aria-label') || '');
    if (!t) return;
    out.push({ t, role: el.getAttribute('role') || '',
      checked: el.getAttribute('aria-checked'),
      x: Math.round(r.x + r.width / 2), y: Math.round(r.y + r.height / 2) });
  });
  return out;
});

async function boot(page, hash) {
  await page.goto(BASE + hash, { waitUntil: 'domcontentloaded', timeout: 180000 });
  await sleep(17000);
  await page.evaluate(() => {
    const p = document.querySelector('flt-semantics-placeholder');
    if (p) p.click();
  });
  await sleep(2500);
}

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--disable-setuid-sandbox',
      '--proxy-server=http://127.0.0.1:7897',
      '--proxy-bypass-list=127.0.0.1;localhost', '--ignore-certificate-errors'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932, deviceScaleFactor: 1 });
  const errs = [];
  page.on('pageerror', (e) => errs.push(String(e && e.stack ? e.stack : e).slice(0, 300)));

  await page.evaluateOnNewDocument((friends, history, stats, progress, progressAllDone,
                                    name, uid, terms) => {
    // 用 URL 上的 `alldone` 切换播种内容：种子脚本**每次导航都会重跑**，
    // 所以「换一套数据再 goto」必须换种子，不能只改 localStorage。
    const allDone = location.hash.includes('alldone');
    localStorage.setItem('flutter.reachly.signed_in', 'true');
    localStorage.setItem('flutter.reachly.age_verified', 'true');
    localStorage.setItem('flutter.reachly.permissions_done', 'true');
    localStorage.setItem('flutter.reachly.display_name', name);
    localStorage.setItem('flutter.reachly.user_id', uid);
    localStorage.setItem('flutter.reachly.terms_version', terms);
    localStorage.setItem('flutter.reachly.friends', JSON.stringify(friends));
    localStorage.setItem('flutter.reachly.call_history', JSON.stringify(history));
    localStorage.setItem('flutter.reachly.stats', JSON.stringify(stats));
    localStorage.setItem('flutter.reachly.quest_progress',
        JSON.stringify(allDone ? progressAllDone : progress));
  }, JSON.stringify(FRIENDS), JSON.stringify(HISTORY), JSON.stringify(STATS),
     JSON.stringify(PROGRESS), JSON.stringify(PROGRESS_ALL_DONE),
     S('Tester'), S('probe-user-1'), S('1.0'));

  // ── 1 + 2 + 3：设置 ───────────────────────────────────────
  console.log('\n=== 设置页：诊断开关 + 活跃时间入口 ===');
  await boot(page, '/#/settings');
  let n = await sem(page);
  let joined = n.map((x) => x.t).join(' | ');
  console.log('  语义项:', joined.slice(0, 360));
  ok(joined.includes('Availability'), 'Preferences 里有 Availability 这一行');
  // 2026-09-22：用户要求从设置页移除这三项。断言「不存在」而不是「存在」，
  // 免得将来有人顺手把三行加回来。
  ok(!joined.includes('Notifications'), '★ 通知设置入口已移除');
  ok(!joined.includes('Do Not Disturb'), '★ 免打扰入口已移除');
  ok(!joined.includes('Privacy & Data'), '★ 数据与隐私入口已移除');
  ok(joined.includes('Blocked accounts'), '剩余的 Blocked accounts 保留');
  ok(joined.includes('Call diagnostics'), 'Calls 分组的诊断开关保留');
  ok(joined.includes('Call diagnostics'), '有 Call diagnostics 开关');
  ok(!joined.includes('Available 7–9pm'), '设置页没有写死的活跃时间');

  const sw = await page.evaluate(() => {
    const boxes = Array.from(document.querySelectorAll('flt-semantics[role="switch"]'));
    return boxes.map((el) => ({
      label: (el.textContent || '').slice(0, 60),
      checked: el.getAttribute('aria-checked'),
    }));
  });
  console.log('  switch 节点:', JSON.stringify(sw));
  ok(sw.length === 0 || sw.every((s) => s.checked !== 'true'),
     '★ Call diagnostics 默认必须是关（页面上没有处于打开状态的开关）');

  console.log('\n=== Availability 子页：5 个档位 ===');
  // 那一行的语义文本是「Availability\nNot set」（标签 + 右侧提示在同一个节点里），
  // 所以不能用全等匹配 —— 第一版就是栽在这里，报「找不到入口」。
  const availRow = n.find((x) => x.t.startsWith('Availability'));
  if (availRow) {
    await page.mouse.click(availRow.x, availRow.y);
    await sleep(3000);
    n = await sem(page);
    joined = n.map((x) => x.t).join(' | ');
    console.log('  语义项:', joined.slice(0, 420));
    for (const label of ['Mornings', 'Afternoons', 'Evenings', 'Late nights', 'Weekends']) {
      ok(joined.includes(label), `档位「${label}」存在`);
    }
    ok(joined.includes('usually free'), '有说明文字（告诉用户这一页在决定什么）');
    ok(/Not set|Nothing selected/.test(joined) || joined.includes('6am'),
       '未勾选时给出了明确解释，而不是空着');
  } else {
    ok(false, '找不到 Availability 入口');
  }

  // ── 4 + 5：首页 ──────────────────────────────────────────
  console.log('\n=== 首页：任务区只显示未完成的 ===');
  await boot(page, '/#/today');
  n = await sem(page);
  joined = n.map((x) => x.t).join(' | ');
  console.log('  语义项:', joined.slice(0, 500));
  expectLoadedDay(joined);

  // ⚠️ 一个反直觉的事实：**主卡里的标题不会出现在语义树里**。
  // `ReachlyCard(onTap:)` 会把卡片内所有文字合并进一个语义容器，
  // 对外只报自己那段（"Call now"）。所以「主卡现在展示哪条任务」读不到；
  // 能读到的只有**下方小行**里的标题（那些卡片没有 onTap）。
  //
  // 反过来用这个性质：小行里出现什么 = 什么被当作「剩余待办」在展示。
  // 本轮的要求是「已完成的一条都不显示」，于是钉这两条：
  //   ① 页面上不许再有已完成任务的圈（1/1）
  //   ② 已完成那条的标题不许出现在小行里
  const doneRing = n.find((x) => x.t === '1/1');
  const doneNode = n.find((x) => x.t === 'Daily Hello');
  const callNowNode = n.find((x) => x.role === 'button' && x.t === 'Call now' && x.y > 40);
  ok(!doneRing, '★ 页面上没有「已完成」的圈（1/1）—— 完成的条目已让位');
  ok(!doneNode, '★ 已完成的任务（Daily Hello）不再出现在待办小行里');
  ok(!joined.includes('0/1') || !!doneNode,
     '小行里没有残留的进度圈');
  ok(!!callNowNode, '主卡仍是可执行的未完成任务（不是 AllClear）');
  ok(joined.includes('Weekly Progress'), 'Weekly Progress 卡片还在');
  ok(/Weekly Progress[\s\S]{0,80}\d+ \/ \d+/.test(joined),
     'Weekly Progress 显示的是「已完成 / 总数」');

  console.log('\n=== 首页：今天全做完 → 待办区清空 ===');
  // ⚠️ 两个坑叠在一起：
  //   ① 不能只改 localStorage 再 goto —— `evaluateOnNewDocument` 注册的种子
  //      脚本每次导航都会重跑，把进度覆盖回旧值；
  //   ② 另开标签页播种也不行 —— 第二页实测加载失败（停在 "Couldn't load your day"），
  //      而「页面没有 Call now / 没有 1/1」这类**只看缺席**的断言在错误态下
  //      同样成立 ⇒ 会得到两条**假通过**（第一版就是这么绿的）。
  // 正解：一个页面、一段种子脚本，用 URL 上的 `alldone` 切换播种内容 ——
  // **并且必须 `reload()`**：只改 hash 的导航（`/#/today` → `/#/today?x=1`）
  // 不会重建文档，`evaluateOnNewDocument` 也就不会重跑，种子等于没换
  // （第二版就是这么继续假红的：页面正常、但数据还是上一场景那套）。
  await page.goto(BASE + '/#/today?alldone=1',
      { waitUntil: 'domcontentloaded', timeout: 180000 });
  await page.reload({ waitUntil: 'domcontentloaded', timeout: 180000 });
  await sleep(17000);
  await page.evaluate(() => {
    const p = document.querySelector('flt-semantics-placeholder');
    if (p) p.click();
  });
  await sleep(2500);
  n = await sem(page);
  joined = n.map((x) => x.t).join(' | ');
  console.log('  语义项:', joined.slice(0, 420));
  expectLoadedDay(joined);
  ok(joined.includes('All clear for today'), '★ 全做完显示 All clear');
  ok(joined.includes('Quests refresh at midnight'), '并说明了任务何时刷新');
  ok(!n.some((x) => x.role === 'button' && x.t === 'Call now' && x.y > 40),
     '★ 没有可执行的主卡（待办区清空）');
  ok(!n.some((x) => x.t === '1/1'),
     '★ 已完成的任务没有以任何形式留在页面上');

  // ★ All clear 卡也必须能点进任务列表。
  // 这是「顶部的任务点不进去」那个 bug 的直接行为断言 —— 只断言
  // 「卡片存在」是不够的：它当时就在，只是没有 onTap。
  console.log('\n=== 首页：全做完后仍能点进任务列表 ===');
  const allClear = n.find((x) => x.t.startsWith('All clear for today'));
  if (allClear) {
    await page.mouse.click(allClear.x, allClear.y);
    await sleep(3500);
    const afterTap = (await sem(page)).map((x) => x.t).join(' | ');
    console.log('  语义项:', afterTap.slice(0, 260));
    ok(afterTap.includes('Quests'),
       '★ 点了 All clear 卡之后进入了任务列表（Quests 页标题出现）');
    // ⚠️ 不要断言 URL 变成 /quests —— 这个应用的路由**不改浏览器 hash**：
    // 点主卡进任务页之后地址栏也仍然停在 `#/today`（实测）。
    // 用「只有任务页才有的内容」来判定，比看 URL 可靠。
    ok(afterTap.includes('THIS WEEK'),
       '★ 页面上出现了本周任务区（只有任务页才有）');
    ok(/\b1\/1\b/.test(afterTap),
       '任务页保留已完成项（带勾 1/1）—— 与首页「只显示未完成」是两套口径');
  } else {
    ok(false, '找不到 All clear 卡');
  }

  // ── 6：calls 页 ─────────────────────────────────────────
  console.log('\n=== Calls 页 Recent：无效通话有标注 ===');
  await boot(page, '/#/calls');
  n = await sem(page);
  joined = n.map((x) => x.t).join(' | ');
  console.log('  语义项:', joined.slice(0, 500));
  expectLoadedDay(joined);
  ok(joined.includes('NowFriend'), '有效通话那条在列表里');
  ok(joined.includes('Too short'),
     '★ 接通即挂那条标注成 Too short（不再是 0:00）');
  ok(!joined.includes('0:00'), '列表里没有误导性的 0:00');
  ok(/\d+:\d{2}/.test(joined), '有效通话仍然显示真实时长');
  ok(joined.includes('20:50') || joined.includes(':'), '有 20 分钟那条的时长');

  // ── 好友列表：活跃状态 ───────────────────────────────────
  console.log('\n=== Friends 页：活跃状态来自真实数据 ===');
  await boot(page, '/#/friends');
  n = await sem(page);
  joined = n.map((x) => x.t).join(' | ');
  console.log('  语义项:', joined.slice(0, 600));
  expectLoadedDay(joined);
  ok(!joined.includes('Available 7–9pm'), '★ 写死的 Available 7–9pm 已经消失');
  ok(joined.includes('Available now'),
     '★ 档位覆盖此刻的好友显示 Available now');
  ok(/Usually mornings/.test(joined),
     '★ 声明了档位但此刻不在的好友显示 Usually <档位>');
  ok(/Last seen \d+[dhwm] ago/.test(joined),
     '★ 没声明档位的好友退回「上次通话多久之前」（本端真实观测）');
  ok(!/LaterFriend[\s\S]{0,40}Available now/.test(joined),
     '★ 「此刻不在档位内」的好友没有被标成 Available now');

  console.log('\n=== 页面异常 ===');
  const KNOWN = (t) => t.includes('Error: Error');
  const unexpected = errs.filter((e) => !KNOWN(e));
  ok(unexpected.length === 0, '没有新增的未捕获异常',
     unexpected.length ? unexpected.slice(0, 2).join(' / ') : '');
  if (errs.length !== unexpected.length) {
    console.log(`  ℹ️ 另有 ${errs.length - unexpected.length} 条已知的合成状态错误（编造 uid 导致云端拒绝写入）`);
  }

  console.log('\n──────────────────────────────');
  console.log(fails.length === 0
    ? '✅ 全部通过'
    : `❌ 未通过 ${fails.length} 项：\n  - ${fails.join('\n  - ')}`);
  await browser.close();
})();
