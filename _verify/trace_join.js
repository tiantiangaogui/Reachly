// 聚焦追踪：把 join 全过程的关键事件按顺序打出来（不过滤 DEBUG 噪声），
// 重点看 onJoinChannelSuccess / onUserJoined / onError / 网关响应。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const URL = 'http://127.0.0.1:8123/';

const KEY = /\[RTC\]|joinChannel|JoinChannel|onUserJoined|user-joined|onError|errJoin|CAN_NOT_GET|unilbs|gw|uid=|remote|RtcEngine|initialize|enableVideo|publish/i;

function hook(seedVal, sid) {
  return function () {
    let s = 0x12345678 >>> 0;
    Math.random = function () { s = (s * 1664525 + 1013904223) >>> 0; return s / 4294967296; };
    window.__errs = []; window.__rtc = [];
    window.addEventListener('error', (e) => window.__errs.push('error: ' + (e.message || '')));
    window.addEventListener('unhandledrejection', (e) => {
      const r = e.reason; window.__errs.push('rejection: ' + (r && r.message ? r.message : String(r)));
    });
    try {
      const set = (k, v) => localStorage.setItem('flutter.' + k, JSON.stringify(v));
      set('reachly.signed_in', true); set('reachly.age_verified', true);
      set('reachly.permissions_done', true); set('reachly.display_name', 'Peer');
      set('reachly.user_id', 'uid-alpha-111');
      set('reachly.notify_enabled', true); set('reachly.do_not_disturb', false);
    } catch (_) {}
  };
}

async function sem(page) {
  await page.evaluate(() => { const ph = document.querySelector('flt-semantics-placeholder'); if (ph) ph.click(); });
  await new Promise((r) => setTimeout(r, 900));
}
async function clickText(page, name) {
  const hit = await page.evaluate((target) => {
    const vis = [...document.querySelectorAll('flt-semantics, [role]')]
      .filter((n) => (n.textContent || '').trim().startsWith(target))
      .filter((n) => { const r = n.getBoundingClientRect(); return r.width > 0 && r.height > 0; });
    if (!vis.length) return null;
    const n = vis[vis.length - 1];
    const r = n.getBoundingClientRect();
    return { x: r.x + r.width / 2, y: r.y + r.height / 2 };
  }, name);
  if (!hit) return null;
  await page.mouse.click(hit.x, hit.y);
  return hit;
}

(async () => {
  const browser = await puppeteer.launch({ headless: 'new',
    args: ['--no-sandbox', '--use-fake-ui-for-media-stream', '--use-fake-device-for-media-stream',
           '--autoplay-policy=no-user-gesture-required'] });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932 });
  await page.evaluateOnNewDocument(hook());

  const lines = [];
  page.on('console', (m) => {
    const t = m.text().replace(/%c/g, '').trim();
    if (KEY.test(t)) lines.push(t.slice(0, 260));
  });
  page.on('pageerror', (e) => lines.push('PAGEERROR ' + e.message.slice(0, 200)));

  await page.goto(URL, { waitUntil: 'networkidle2', timeout: 90000 });
  await new Promise((r) => setTimeout(r, 8000));
  await sem(page);
  await clickText(page, 'Call now'); await new Promise((r) => setTimeout(r, 2500));
  await sem(page);
  await clickText(page, 'Call now'); await new Promise((r) => setTimeout(r, 2500));
  await sem(page);
  await clickText(page, 'Call now'); await new Promise((r) => setTimeout(r, 4500));
  await sem(page);
  const c = await clickText(page, 'Connect');
  lines.push('--- clicked Connect: ' + JSON.stringify(c));
  await new Promise((r) => setTimeout(r, 20000));

  console.log('=== 入会时序（关键事件）===');
  lines.forEach((l, i) => console.log(String(i).padStart(3) + ' ' + l));
  const errs = await page.evaluate(() => window.__errs || []);
  console.log('\n=== 页面异常 ===', JSON.stringify(errs));
  await browser.close();
})().catch((e) => { console.error('FATAL', e); process.exit(1); });
