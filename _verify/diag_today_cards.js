// 诊断：首页上半屏到底渲染了哪张卡、哪几条任务。
// 用法：node diag_today_cards.js <baseUrl> <none | done-first>
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const BASE = (process.argv[2] || 'http://127.0.0.1:8123').replace(/\/$/, '');
const MODE = process.argv[3] || 'done-first';
const S = (v) => JSON.stringify(v);

const todayMs = new Date().setHours(0, 0, 0, 0);
const PROGRESS = MODE === 'none'
  ? {}
  : { daily_hello: { questId: 'daily_hello', completedCount: 1,
      periodStart: todayMs, accumulatedValue: 300 } };
const STATS = { streakDays: 3, maxStreakDays: 5, totalCalls: 9, totalDurationSec: 5400,
  distinctFriendsCalled: 3, emberBalance: 300, totalEmberEarned: 900, totalXp: 200000 };

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--disable-setuid-sandbox',
      '--proxy-server=http://127.0.0.1:7897',
      '--proxy-bypass-list=127.0.0.1;localhost', '--ignore-certificate-errors'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932 });

  await page.evaluateOnNewDocument((progress, stats, name, uid) => {
    localStorage.setItem('flutter.reachly.signed_in', 'true');
    localStorage.setItem('flutter.reachly.age_verified', 'true');
    localStorage.setItem('flutter.reachly.permissions_done', 'true');
    localStorage.setItem('flutter.reachly.display_name', name);
    localStorage.setItem('flutter.reachly.user_id', uid);
    localStorage.setItem('flutter.reachly.terms_version', '"1.0"');
    localStorage.setItem('flutter.reachly.stats', JSON.stringify(stats));
    localStorage.setItem('flutter.reachly.quest_progress', JSON.stringify(progress));
  }, JSON.stringify(PROGRESS), JSON.stringify(STATS), S('Tester'), S('probe-user-1'));

  await page.goto(BASE + '/#/today', { waitUntil: 'domcontentloaded', timeout: 180000 });
  await sleep(18000);
  await page.evaluate(() => {
    const p = document.querySelector('flt-semantics-placeholder');
    if (p) p.click();
  });
  await sleep(2500);

  const nodes = await page.evaluate(() => {
    const out = [];
    document.querySelectorAll('flt-semantics').forEach((el) => {
      const r = el.getBoundingClientRect();
      if (r.width === 0 || r.height === 0) return;
      const t = ((el.textContent || '').trim()) || (el.getAttribute('aria-label') || '');
      if (!t) return;
      out.push({ t: t.slice(0, 60), y: Math.round(r.y), role: el.getAttribute('role') || '-' });
    });
    return out;
  });

  console.log('MODE=' + MODE + '  上半屏（y<560）：');
  nodes.filter((n) => n.y < 560).forEach((n) => {
    console.log('  y=' + String(n.y).padStart(4) + ' [' + n.role + '] "' + n.t + '"');
  });
  await page.screenshot({ path: 'C:/project/Reachly/_verify/tmp_today_' + MODE + '.png' });
  await browser.close();
})();
