// 线上验收：裸路径 + 无缓存浏览器，走完「登录态 → 通话页」，验证线上真实表现。
//
// 为什么不能只看 curl 的 ?cb= 或部署工具的 verified:true：
//   ① verified:true 只证明**上传成功**，不证明用户拿到新版本（CDN 按路径缓存）。
//   ② 带查询串的请求绕过 CDN，永远拿到新文件，会给出假阳性。
// 所以这里直接访问裸域名，并额外 assert 入口脚本是哈希命名文件。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');

const URL = process.env.LIVE_URL || 'https://reachly-app.app.workbuddy.host/';
const SELF_ID = process.env.SELF_ID || 'uid-live-verify-001';

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--use-fake-ui-for-media-stream',
           '--use-fake-device-for-media-stream',
           '--autoplay-policy=no-user-gesture-required'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932 });

  const entryScripts = [];
  const tokenRes = [];
  page.on('request', (r) => {
    if (/main\.[A-Za-z0-9]+\.js$/.test(r.url())) entryScripts.push(r.url());
  });
  page.on('response', async (r) => {
    if (!r.url().includes('/api/agora/token')) return;
    let body = '';
    try { body = await r.text(); } catch (_) {}
    tokenRes.push({ url: r.url(), status: r.status(), prefix: body.slice(0, 3), len: body.length });
  });
  const agora = [];
  const errs = [];
  page.on('pageerror', (e) => errs.push(e.message));
  page.on('console', (m) => {
    const t = m.text().replace(/%c/g, '');
    if (/Agora-SDK|\[RTC\]/.test(t)) agora.push(t.slice(0, 180));
  });

  // 预置登录态：必须 goto → 写 localStorage → reload
  // （evaluateOnNewDocument 在 localStorage 存在之前执行，写不进去）
  await page.goto(URL, { waitUntil: 'domcontentloaded', timeout: 120000 });
  await new Promise((r) => setTimeout(r, 3000));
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
  await new Promise((r) => setTimeout(r, 10000));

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
  console.log('=== 刷新后 UI ===');
  const home = await texts();
  home.forEach((t) => console.log('  ' + t));

  for (let i = 0; i < 3; i++) {
    await clickText('Call now');
    await new Promise((r) => setTimeout(r, 2600));
    await semantics();
  }
  await clickText('Connect');
  await new Promise((r) => setTimeout(r, 14000));
  await semantics();

  console.log('\n=== 通话页 UI ===');
  (await texts()).forEach((t) => console.log('  ' + t));

  console.log('\n=== 入口脚本 ===', JSON.stringify(entryScripts));
  console.log('=== token 响应 ===');
  tokenRes.forEach((r) => console.log('  ' + JSON.stringify(r)));
  console.log('=== RTC 日志（末尾 6 条）===');
  agora.slice(-6).forEach((l) => console.log('  ' + l));
  console.log('=== 异常 ===', JSON.stringify(errs));

  const hashNamed = entryScripts.some((u) => /main\.[0-9a-f]{16}\.js$/.test(u));
  const gotToken = tokenRes.some((r) => r.status === 200 && r.prefix === '007');
  const joined = agora.some((l) => /joined channel=/.test(l));
  console.log('\nRESULT 线上入口哈希命名=' + (hashNamed ? 'PASS' : 'FAIL'));
  console.log('RESULT 应用已渲染=' + (home.length > 0 ? 'PASS' : 'FAIL(白屏)'));
  console.log('RESULT 线上取到 007 token=' + (gotToken ? 'PASS' : 'FAIL'));
  console.log('RESULT 线上成功入会=' + (joined ? 'PASS' : 'FAIL'));

  await browser.close();
})().catch((e) => { console.error('FATAL', e); process.exit(1); });
