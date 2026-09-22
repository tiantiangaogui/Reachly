// 诊断：首页顶部任务卡点击是否还能进任务列表。
// 用法：node diag_today_tap.js <baseUrl>
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const BASE = (process.argv[2] || 'http://127.0.0.1:8123').replace(/\/$/, '');
const S = (v) => JSON.stringify(v);

const todayMs = new Date().setHours(0, 0, 0, 0);
const PROGRESS = {
  daily_hello: { questId: 'daily_hello', completedCount: 1,
    periodStart: todayMs, accumulatedValue: 300 },
};
const MODE = process.argv[3] || 'one-done';
const PROGRESS_ALL_DONE = {
  daily_hello: { questId: 'daily_hello', completedCount: 1, periodStart: todayMs, accumulatedValue: 300 },
  daily_chat: { questId: 'daily_chat', completedCount: 1, periodStart: todayMs, accumulatedValue: 600 },
  morning_sunrise: { questId: 'morning_sunrise', completedCount: 1, periodStart: todayMs, accumulatedValue: 300 },
  night_wind_down: { questId: 'night_wind_down', completedCount: 1, periodStart: todayMs, accumulatedValue: 600 },
};
const STATS = { streakDays: 3, maxStreakDays: 5, totalCalls: 9, totalDurationSec: 5400,
  distinctFriendsCalled: 3, emberBalance: 300, totalEmberEarned: 900, totalXp: 200000 };

const sem = (page) => page.evaluate(() => {
  const out = [];
  document.querySelectorAll('flt-semantics').forEach((el) => {
    const r = el.getBoundingClientRect();
    if (r.width === 0 || r.height === 0) return;
    const t = ((el.textContent || '').trim()) || (el.getAttribute('aria-label') || '');
    if (!t) return;
    out.push({ t: t.slice(0, 70), role: el.getAttribute('role') || '-',
      w: Math.round(r.width), h: Math.round(r.height),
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
  await page.setViewport({ width: 430, height: 932 });
  const errs = [];
  page.on('pageerror', (e) => errs.push(String(e && e.stack ? e.stack : e).slice(0, 200)));

  await page.evaluateOnNewDocument((progress, stats, name, uid) => {
    localStorage.setItem('flutter.reachly.signed_in', 'true');
    localStorage.setItem('flutter.reachly.age_verified', 'true');
    localStorage.setItem('flutter.reachly.permissions_done', 'true');
    localStorage.setItem('flutter.reachly.display_name', name);
    localStorage.setItem('flutter.reachly.user_id', uid);
    localStorage.setItem('flutter.reachly.terms_version', '"1.0"');
    localStorage.setItem('flutter.reachly.stats', JSON.stringify(stats));
    localStorage.setItem('flutter.reachly.quest_progress', JSON.stringify(progress));
  }, JSON.stringify(MODE === 'alldone' ? PROGRESS_ALL_DONE : PROGRESS),
     JSON.stringify(STATS), S('Tester'), S('probe-user-1'));

  await page.goto(BASE + '/#/today', { waitUntil: 'domcontentloaded', timeout: 180000 });
  await sleep(18000);
  await page.evaluate(() => {
    const p = document.querySelector('flt-semantics-placeholder');
    if (p) p.click();
  });
  await sleep(2500);

  let n = await sem(page);
  console.log('=== 首页上半屏节点（带可点信息）===');
  n.filter((x) => x.y < 420).forEach((x) => {
    console.log(`  y=${String(x.y).padStart(4)} [${x.role}] ${x.w}x${x.h} "${x.t}"`);
  });

  // 找「Call now」按钮 → 它是主卡里唯一的可点元素
  const callNow = n.find((x) => x.role === 'button' && x.t === 'Call now');
  console.log('\nCall now 按钮:', callNow ? `y=${callNow.y} (${callNow.w}x${callNow.h})` : '找不到');

  // 主卡本体：在 Call now 左边那一大片区域（图标 + 标题）
  // 语义树里主卡的容器是 group。先列出所有 group 看哪个覆盖卡片区。
  const groups = n.filter((x) => x.role === 'group' && x.y < 300);
  console.log('卡片区 group:', JSON.stringify(groups.map((g) => ({ t: g.t.slice(0, 20), y: g.y, w: g.w, h: g.h }))));

  // 点主卡标题区域（y≈110 附近，左侧 x≈200）
  console.log('\n=== 点击主卡（标题区域）===');
  await page.mouse.click(200, 115);
  await sleep(3500);
  let after = (await sem(page)).map((x) => x.t).join(' | ');
  console.log('  点击后:', after.slice(0, 200));
  console.log('  进入任务页?', after.includes('Quests') && after.includes('Today') ? '❓' : after.includes('Daily Hello') || after.includes('Quest') ? '✅ 像是进了任务页' : '❌ 没有');
  console.log('  URL:', page.url());

  await browser.close();
  if (errs.length) console.log('\n异常:', errs.slice(0, 3).join(' / '));
})();
