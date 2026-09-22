// 双端远端验证（修正版）。
//
// 关键修正：Flutter Web 的 SharedPreferences 会在启动时一次性读取 localStorage 并缓存，
// 所以「页面加载后写 localStorage」会与它抢跑，导致 user_id 丢失、双方回落成同一个 anon uid。
// 解法：用 CDP 在文档创建前注入 localStorage（Page.addScriptToEvaluateOnNewDocument 会在
// 文档生成时立刻执行，早于任何应用代码读取）。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const URL = 'http://127.0.0.1:8123/';

function preload(sid) {
  return function () {
    try {
      const set = (k, v) => localStorage.setItem('flutter.' + k, JSON.stringify(v));
      // String 值存 JSON 编码后的形式（带引号），bool 存裸值 —— 与 Flutter Web 写入口径一致。
      set('reachly.user_id', sid);
      set('reachly.display_name', 'Peer');
      localStorage.setItem('flutter.reachly.signed_in', 'true');
      localStorage.setItem('flutter.reachly.age_verified', 'true');
      localStorage.setItem('flutter.reachly.permissions_done', 'true');
      localStorage.setItem('flutter.reachly.notify_enabled', 'true');
      localStorage.setItem('flutter.reachly.do_not_disturb', 'false');
      window.__preloaded = true;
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
async function drive(page) {
  await page.goto(URL, { waitUntil: 'networkidle2', timeout: 90000 });
  await new Promise((r) => setTimeout(r, 10000));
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

  const mk = async (sid) => {
    const ctx = await browser.createBrowserContext();
    const page = await ctx.newPage();
    await page.setViewport({ width: 430, height: 932 });
    await page.evaluateOnNewDocument(preload(sid));
    const log = [];
    page.on('console', (m) => {
      const t = m.text().replace(/%c/g, '').trim();
      if (/\[RTC\]|remote user|first remote frame|Publish success/i.test(t)) log.push(t.slice(0, 180));
    });
    return { page, log };
  };
  const A = await mk('uid-alpha-111');
  const B = await mk('uid-bravo-222');

  // 两端「同时」进频道：并发驱动，避免 A 早就离开/超时。
  await Promise.all([drive(A.page), drive(B.page)]);
  await new Promise((r) => setTimeout(r, 18000));

  const uiText = async (p) => p.evaluate(() => {
    const out = [];
    document.querySelectorAll('flt-semantics, [role]').forEach((n) => {
      const t = (n.textContent || '').trim();
      if (t && t.length < 40) out.push(t);
    });
    return [...new Set(out)];
  });
  for (const [name, P] of [['A', A], ['B', B]]) {
    const ui = await uiText(P.page);
    const uids = P.log.filter((l) => /joined channel/.test(l)).map((l) => l.replace(/^.*joined /, ''));
    console.log(`\n########## ${name} ##########`);
    console.log('加入信息:', JSON.stringify(uids));
    console.log('收到 onUserJoined:', P.log.some((l) => /remote user joined/.test(l)) ? 'YES' : 'NO');
    console.log('仍显示 Waiting  :', ui.some((t) => /Waiting for video/.test(t)) ? 'YES' : 'NO');
    console.log('UI:', JSON.stringify(ui));
    console.log('RTC 日志:', JSON.stringify(P.log.slice(-6), null, 1));
    await P.page.screenshot({ path: `peer_${name}.png` });
  }
  await browser.close();
})().catch((e) => { console.error('FATAL', e); process.exit(1); });
