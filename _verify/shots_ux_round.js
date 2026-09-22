// 验收截图：本轮六项改动在真浏览器里的样子。
// 用法：node shots_ux_round.js <baseUrl>
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const BASE = (process.argv[2] || 'http://127.0.0.1:8123').replace(/\/$/, '');
const OUT = 'C:/project/Reachly/_verify/screenshots/';
const S = (v) => JSON.stringify(v);

const FRIENDS = [
  { id: 'probe-now', name: 'NowFriend', bondLevel: 'closeFriend', bondScore: 40,
    status: 'available', avatarUrl: '', tags: [], lastCallAt: null,
    availableHint: '', isFamily: false, totalCallCount: 12,
    activeSlots: 'mornings,afternoons,evenings,lateNights,weekends' },
  { id: 'probe-later', name: 'LaterFriend', bondLevel: 'friend', bondScore: 20,
    status: 'available', avatarUrl: '', tags: [], lastCallAt: null,
    availableHint: '', isFamily: false, totalCallCount: 4,
    activeSlots: 'mornings' },
  { id: 'probe-none', name: 'QuietFriend', bondLevel: 'acquaintance', bondScore: 0,
    status: 'available', avatarUrl: '', tags: [],
    lastCallAt: Date.now() - 3 * 86400000,
    availableHint: '', isFamily: false, totalCallCount: 1, activeSlots: '' },
];
const HISTORY = [
  { friendId: 'probe-now', friendName: 'NowFriend', durationSec: 1250,
    startedAt: Date.now() - 2 * 3600000, mediaType: 'video', passed: true, failReason: '' },
  { friendId: 'probe-later', friendName: 'LaterFriend', durationSec: 20,
    startedAt: Date.now() - 5 * 3600000, mediaType: 'video', passed: false,
    failReason: '4 more min would have done it.' },
  { friendId: 'probe-none', friendName: 'QuietFriend', durationSec: 0,
    startedAt: Date.now() - 26 * 3600000, mediaType: 'video', passed: false, failReason: '' },
  { friendId: 'probe-now', friendName: 'NowFriend', durationSec: 640,
    startedAt: Date.now() - 30 * 3600000, mediaType: 'voice', passed: true, failReason: '' },
];
const STATS = { streakDays: 3, maxStreakDays: 5, totalCalls: 9, totalDurationSec: 5400,
  distinctFriendsCalled: 3, emberBalance: 300, totalEmberEarned: 900, totalXp: 200000 };
const todayMs = new Date().setHours(0, 0, 0, 0);
const PROGRESS = { daily_hello: { questId: 'daily_hello', completedCount: 1,
  periodStart: todayMs, accumulatedValue: 300 } };

const sem = (page) => page.evaluate(() => {
  const out = [];
  document.querySelectorAll('flt-semantics').forEach((el) => {
    const r = el.getBoundingClientRect();
    if (r.width === 0 || r.height === 0) return;
    const t = ((el.textContent || '').trim()) || (el.getAttribute('aria-label') || '');
    if (!t) return;
    out.push({ t, role: el.getAttribute('role') || '',
      x: Math.round(r.x + r.width / 2), y: Math.round(r.y + r.height / 2) });
  });
  return out;
});

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--disable-setuid-sandbox',
      '--proxy-server=http://127.0.0.1:7897',
      '--proxy-bypass-list=127.0.0.1;localhost', '--ignore-certificate-errors'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932, deviceScaleFactor: 2 });

  await page.evaluateOnNewDocument((friends, history, stats, progress, name, uid, terms) => {
    localStorage.setItem('flutter.reachly.signed_in', 'true');
    localStorage.setItem('flutter.reachly.age_verified', 'true');
    localStorage.setItem('flutter.reachly.permissions_done', 'true');
    localStorage.setItem('flutter.reachly.display_name', name);
    localStorage.setItem('flutter.reachly.user_id', uid);
    localStorage.setItem('flutter.reachly.terms_version', terms);
    localStorage.setItem('flutter.reachly.friends', JSON.stringify(friends));
    localStorage.setItem('flutter.reachly.call_history', JSON.stringify(history));
    localStorage.setItem('flutter.reachly.stats', JSON.stringify(stats));
    localStorage.setItem('flutter.reachly.quest_progress', JSON.stringify(progress));
  }, JSON.stringify(FRIENDS), JSON.stringify(HISTORY), JSON.stringify(STATS),
     JSON.stringify(PROGRESS), S('Tester'), S('probe-user-1'), S('1.0'));

  async function shot(hash, file, label, after) {
    await page.goto(BASE + hash, { waitUntil: 'domcontentloaded', timeout: 180000 });
    await sleep(17000);
    if (after) await after();
    await page.screenshot({ path: OUT + file });
    console.log('  saved ' + file + '  (' + label + ')');
  }

  const enableSemantics = () => page.evaluate(() => {
    const p = document.querySelector('flt-semantics-placeholder');
    if (p) p.click();
  });

  console.log('开始截图…');
  await shot('/#/today', 'ux_today.png', '首页：任务卡已换下一条');
  await shot('/#/calls', 'ux_calls.png', 'Calls：Recent 无效通话有标注');
  await shot('/#/friends', 'ux_friends.png', 'Friends：真实活跃状态');
  await shot('/#/settings', 'ux_settings.png', '设置：Availability + Calls');
  await shot('/#/settings/availability', 'ux_availability.png', '活跃时间：5 个档位');

  // 再补一张：把档位勾上两个，看「已选摘要」是否回到设置页那一行
  await page.goto(BASE + '/#/settings/availability', { waitUntil: 'domcontentloaded', timeout: 180000 });
  await sleep(17000);
  await enableSemantics();
  await sleep(2000);
  // 点开关本身，按**索引**定位而不是找文字：
  // 5 个开关的渲染顺序就是 `ActiveSlots.all` 的顺序
  // （Mornings, Afternoons, Evenings, Late nights, Weekends），
  // 而「标签 + 说明」在同一个语义节点里，靠文字匹配容易失手。
  const swPos = await page.evaluate(() => {
    return Array.from(document.querySelectorAll('flt-semantics[role="switch"]')).map((el) => {
      const r = el.getBoundingClientRect();
      return {
        label: (el.textContent || '').trim().slice(0, 30),
        checked: el.getAttribute('aria-checked'),
        x: Math.round(r.x + r.width / 2),
        y: Math.round(r.y + r.height / 2),
      };
    });
  });
  console.log('  开关节点:', JSON.stringify(swPos));

  // 索引 2 = Evenings，4 = Weekends
  for (const idx of [2, 4]) {
    const sw = swPos[idx];
    if (!sw) { console.log(`  ⚠ 没有第 ${idx} 个开关`); continue; }
    await page.mouse.click(sw.x, sw.y);
    await sleep(1500);
    const after = await page.evaluate(() =>
      Array.from(document.querySelectorAll('flt-semantics[role="switch"]'))
        .map((el) => el.getAttribute('aria-checked')).join(','));
    console.log(`  点了索引 ${idx} → 全部开关状态 [${after}]`);
  }
  const pagesText = (await sem(page)).map((x) => x.t).join(' | ');
  console.log('  勾选后的提示:', (pagesText.match(/Friends see[^|]*/) || ['(没读到)'])[0].slice(0, 120));
  await page.screenshot({ path: OUT + 'ux_availability_checked.png' });
  console.log('  saved ux_availability_checked.png  (勾上 Evenings + Weekends)');

  await page.goto(BASE + '/#/settings', { waitUntil: 'domcontentloaded', timeout: 180000 });
  await sleep(9000);
  await page.screenshot({ path: OUT + 'ux_settings_after.png' });
  console.log('  saved ux_settings_after.png  (设置页回显已选档位)');

  await browser.close();
})();
