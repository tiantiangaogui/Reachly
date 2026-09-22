// 线上验收（强制禁缓存版）。
//
// 之前的版本漏了一步：Puppeteer 默认会带上自己的磁盘缓存，
// 而 CDN 把 index.html 的旧版本钉住过。若不清缓存，
// 浏览器可能加载到「旧 index.html → 旧 main.js」这条旁路，
// 于是看不到新代码里的任何日志 —— 会被误判成「功能没实现」。
// 这里显式禁缓存，确保测的就是线上当前真实产物。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');

const URL = process.env.LIVE_URL || 'https://reachly-app.app.workbuddy.host/';
const SELF_ID = process.env.SELF_ID || 'uid-live-verify-002';

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--use-fake-ui-for-media-stream',
           '--use-fake-device-for-media-stream',
           '--autoplay-policy=no-user-gesture-required',
           '--disable-application-cache', '--disk-cache-size=1'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932 });
  // 关键：对所有请求禁用缓存，模拟首次访问的真实用户。
  await page.setCacheEnabled(false);

  const entryScripts = new Set();
  const tokenRes = [];
  const irisLoaded = [];
  page.on('request', (r) => {
    const u = r.url();
    if (/main\.[A-Za-z0-9]+\.js$/.test(u)) entryScripts.add(u);
  });
  page.on('response', async (r) => {
    const u = r.url();
    if (/main\.[A-Za-z0-9]+\.js$/.test(u)) {
      const len = Number(r.headers()['content-length'] || 0);
      entryScripts.add(`${u}  [${r.status()}] len=${len}`);
    }
    if (u.includes('iris-web-rtc')) irisLoaded.push(`${r.status()} ${u}`);
    if (!u.includes('/api/agora/token')) return;
    let body = '';
    try { body = await r.text(); } catch (_) {}
    tokenRes.push({ url: u, status: r.status(), prefix: body.slice(0, 3), len: body.length });
  });
  const agora = [];
  const errs = [];
  page.on('pageerror', (e) => errs.push(e.message));
  page.on('console', (m) => {
    const t = m.text().replace(/%c/g, '');
    if (/Agora-SDK|\[RTC\]/.test(t)) agora.push(t.slice(0, 180));
  });

  await page.goto(URL, { waitUntil: 'domcontentloaded', timeout: 120000 });
  await new Promise((r) => setTimeout(r, 3500));
  await page.evaluate((sid) => {
    const set = (k, v) => localStorage.setItem('flutter.' + k, JSON.stringify(v));
    set('reachly.signed_in', true);
    set('reachly.age_verified', true);
    set('reachly.permissions_done', true);
    set('reachly.display_name', 'Live');
    set('reachly.user_id', sid);
    set('reachly.notify_enabled', true);
    set('reachly.do_not_disturb', false);
  }, SELF_ID);

  await page.reload({ waitUntil: 'networkidle2', timeout: 120000 });
  await new Promise((r) => setTimeout(r, 11000));

  const semantics = async () => {
    await page.evaluate(() => {
      const ph = document.querySelector('flt-semantics-placeholder');
      if (ph) ph.click();
    });
    await new Promise((r) => setTimeout(r, 1000));
  };
  const texts = () => page.evaluate(() => {
    const out = [];
    document.querySelectorAll('flt-semantics, [role]').forEach((n) => {
      const t = (n.textContent || '').trim();
      if (t && t.length < 50) out.push(t);
    });
    return [...new Set(out)].slice(0, 25);
  });
  const clickText = async (name) => {
    const hit = await page.evaluate((target) => {
      const nodes = [...document.querySelectorAll('flt-semantics, [role]')]
        .filter((n) => (n.textContent || '').trim().startsWith(target))
        .filter((n) => { const r = n.getBoundingClientRect(); return r.width > 0 && r.height > 0; });
      if (!nodes.length) return null;
      nodes.sort((a, b) => b.getBoundingClientRect().y - a.getBoundingClientRect().y);
      const n = nodes[0]; const r = n.getBoundingClientRect();
      return { x: r.x + r.width / 2, y: r.y + r.height / 2 };
    }, name);
    if (!hit) return null;
    await page.mouse.click(hit.x, hit.y);
    return hit;
  };

  await semantics();
  const home = await texts();
  console.log('=== 首页 UI ===');
  home.forEach((t) => console.log('  ' + t));

  for (let i = 0; i < 3; i++) {
    await clickText('Call now');
    await new Promise((r) => setTimeout(r, 2600));
    await semantics();
  }
  await clickText('Connect');
  await new Promise((r) => setTimeout(r, 15000));
  await semantics();

  console.log('\n=== 通话页 UI ===');
  (await texts()).forEach((t) => console.log('  ' + t));
  console.log('\n=== 入口脚本 ===');
  [...entryScripts].forEach((s) => console.log('  ' + s));
  console.log('=== 桥接脚本 ===', JSON.stringify(irisLoaded));
  console.log('=== token 响应 ===');
  tokenRes.forEach((r) => console.log('  ' + JSON.stringify(r)));
  console.log('=== RTC 日志（末尾 8 条）===');
  agora.slice(-8).forEach((l) => console.log('  ' + l));
  console.log('=== 异常 ===', JSON.stringify(errs));

  const gotToken = tokenRes.some((r) => r.status === 200 && r.prefix === '007');
  const joined = agora.some((l) => /joined channel=/.test(l));
  console.log('\nRESULT 线上取到 007 token=' + (gotToken ? 'PASS' : 'FAIL'));
  console.log('RESULT 线上成功入会=' + (joined ? 'PASS' : 'FAIL'));

  await browser.close();
})().catch((e) => { console.error('FATAL', e); process.exit(1); });
