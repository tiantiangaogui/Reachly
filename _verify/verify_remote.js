// 最终验证：两端同时在频道里，检查 onUserJoined 是否触发、UI 是否还显示 Waiting for video。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const URL = 'http://127.0.0.1:8123/';

function hook(sid) {
  return function () {
    let s = 0x12345678 >>> 0;
    Math.random = function () { s = (s * 1664525 + 1013904223) >>> 0; return s / 4294967296; };
    window.__errs = [];
    window.addEventListener('error', (e) => window.__errs.push('error: ' + (e.message || '')));
    try {
      const set = (k, v) => localStorage.setItem('flutter.' + k, JSON.stringify(v));
      set('reachly.signed_in', true); set('reachly.age_verified', true);
      set('reachly.permissions_done', true); set('reachly.display_name', 'Peer');
      set('reachly.user_id', sid);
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
    const n = vis[vis.length - 1]; const r = n.getBoundingClientRect();
    return { x: r.x + r.width / 2, y: r.y + r.height / 2 };
  }, name);
  if (!hit) return null;
  await page.mouse.click(hit.x, hit.y); return hit;
}
async function driveIntoCall(page, selfId) {
  await page.goto(URL, { waitUntil: 'networkidle2', timeout: 90000 });
  await new Promise((r) => setTimeout(r, 9000));
  await sem(page);
  await clickText(page, 'Call now'); await new Promise((r) => setTimeout(r, 2200));
  await sem(page);
  await clickText(page, 'Call now'); await new Promise((r) => setTimeout(r, 2200));
  await sem(page);
  await clickText(page, 'Call now'); await new Promise((r) => setTimeout(r, 4000));
  await sem(page);
  await clickText(page, 'Connect');
}

(async () => {
  const browser = await puppeteer.launch({ headless: 'new', args: ['--no-sandbox',
    '--use-fake-ui-for-media-stream', '--use-fake-device-for-media-stream',
    '--autoplay-policy=no-user-gesture-required'] });

  const mk = async (sid, label) => {
    const ctx = await browser.createBrowserContext();
    const page = await ctx.newPage();
    await page.setViewport({ width: 430, height: 932 });
    await page.evaluateOnNewDocument(hook(sid));
    const log = [];
    page.on('console', (m) => {
      const t = m.text().replace(/%c/g, '').trim();
      if (/\[RTC\]|remote user|first remote frame|Publish success/i.test(t)) log.push(t.slice(0, 180));
    });
    return { page, log, label };
  };
  const A = await mk('uid-alpha-111', 'A');
  const B = await mk('uid-bravo-222', 'B');

  // 先让 A 进频道并稳定，再让 B 进来 —— 这样 A 必然收到 onUserJoined。
  await driveIntoCall(A.page, 'uid-alpha-111');
  await new Promise((r) => setTimeout(r, 14000));
  console.log('A 入会后日志:', JSON.stringify(A.log.slice(-4)));

  await driveIntoCall(B.page, 'uid-bravo-222');
  await new Promise((r) => setTimeout(r, 16000));

  const uiText = async (p) => p.evaluate(() => {
    const out = [];
    document.querySelectorAll('flt-semantics, [role]').forEach((n) => {
      const t = (n.textContent || '').trim();
      if (t && t.length < 40) out.push(t);
    });
    return [...new Set(out)];
  });
  const ua = await uiText(A.page);
  const ub = await uiText(B.page);

  console.log('\n########## A ##########');
  console.log('RTC 日志:', JSON.stringify(A.log.slice(-8), null, 1));
  console.log('UI:', JSON.stringify(ua));
  console.log('收到 onUserJoined:', A.log.some((l) => /remote user joined/.test(l)) ? 'YES' : 'NO');
  console.log('仍显示 Waiting:', ua.some((t) => /Waiting for video/.test(t)) ? 'YES' : 'NO');

  console.log('\n########## B ##########');
  console.log('RTC 日志:', JSON.stringify(B.log.slice(-8), null, 1));
  console.log('UI:', JSON.stringify(ub));
  console.log('收到 onUserJoined:', B.log.some((l) => /remote user joined/.test(l)) ? 'YES' : 'NO');
  console.log('仍显示 Waiting:', ub.some((t) => /Waiting for video/.test(t)) ? 'YES' : 'NO');

  await A.page.screenshot({ path: 'final_peerA.png' });
  await B.page.screenshot({ path: 'final_peerB.png' });
  await browser.close();
})().catch((e) => { console.error('FATAL', e); process.exit(1); });
