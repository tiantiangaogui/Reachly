// 单端诊断：完整打印一次 join 的全过程日志（不做任何过滤），
// 用来精确找出 errJoinChannelRejected 的成因。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const URL = 'http://127.0.0.1:8123/';
const PROXY = process.argv[2] || null;

async function semantics(page) {
  await page.evaluate(() => {
    const ph = document.querySelector('flt-semantics-placeholder');
    if (ph) ph.click();
  });
  await new Promise((r) => setTimeout(r, 900));
}
async function clickText(page, name) {
  const hit = await page.evaluate((target) => {
    const nodes = [...document.querySelectorAll('flt-semantics, [role]')]
      .filter((n) => (n.textContent || '').trim().startsWith(target));
    const vis = nodes.filter((n) => {
      const r = n.getBoundingClientRect();
      return r.width > 0 && r.height > 0;
    });
    if (!vis.length) return null;
    vis.sort((a, b) => b.getBoundingClientRect().y - a.getBoundingClientRect().y);
    const n = vis[0];
    const r = n.getBoundingClientRect();
    return { x: r.x + r.width / 2, y: r.y + r.height / 2 };
  }, name);
  if (!hit) return null;
  await page.mouse.click(hit.x, hit.y);
  return hit;
}

(async () => {
  const args = ['--no-sandbox', '--use-fake-ui-for-media-stream',
                '--use-fake-device-for-media-stream',
                '--autoplay-policy=no-user-gesture-required'];
  if (PROXY) args.push('--proxy-server=' + PROXY);

  const browser = await puppeteer.launch({ headless: 'new', args });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932 });

  const all = [];
  const netFail = [];
  await page.evaluateOnNewDocument(() => {
    window.__errs = [];
    window.addEventListener('error', (e) => window.__errs.push('error: ' + (e.message || '')));
    window.addEventListener('unhandledrejection', (e) => {
      const r = e.reason;
      window.__errs.push('rejection: ' + (r && r.message ? r.message : String(r)));
    });
    try {
      const set = (k, v) => localStorage.setItem('flutter.' + k, JSON.stringify(v));
      set('reachly.signed_in', true); set('reachly.age_verified', true);
      set('reachly.permissions_done', true); set('reachly.display_name', 'Diag');
      set('reachly.user_id', 'diag-self-001');
      set('reachly.notify_enabled', true); set('reachly.do_not_disturb', false);
    } catch (_) {}
  });
  page.on('pageerror', (e) => all.push('PAGEERROR ' + e.message));
  page.on('requestfailed', (r) => {
    const u = r.url();
    if (/agora|sd-rtn|edge|gateway/i.test(u)) {
      netFail.push('FAILED ' + r.failure().errorText + ' ' + u.slice(0, 140));
    }
  });
  page.on('console', (m) => {
    const t = m.text().replace(/%c/g, '').trim();
    if (/Agora-SDK|\[RTC\]/.test(t)) all.push(t.slice(0, 300));
  });

  await page.goto(URL, { waitUntil: 'networkidle2', timeout: 90000 });
  await new Promise((r) => setTimeout(r, 8000));
  await semantics(page);
  await clickText(page, 'Call now'); await new Promise((r) => setTimeout(r, 2200));
  await semantics(page);
  await clickText(page, 'Call now'); await new Promise((r) => setTimeout(r, 2200));
  await semantics(page);
  await clickText(page, 'Call now'); await new Promise((r) => setTimeout(r, 4000));
  await semantics(page);
  await clickText(page, 'Connect'); await new Promise((r) => setTimeout(r, 15000));

  console.log('proxy =', PROXY || '(none)');
  console.log('\n=== 全部 Agora/RTC 日志（按时间顺序）===');
  all.forEach((l, i) => console.log(String(i).padStart(3) + '  ' + l));
  console.log('\n=== 失败的网络请求（agora/edge）===');
  netFail.forEach((l) => console.log('  ' + l));
  const inner = await page.evaluate(() => window.__errs || []);
  console.log('\n=== 页面内异常 ===\n  ' + JSON.stringify(inner));
  await browser.close();
})().catch((e) => { console.error('FATAL', e); process.exit(1); });
