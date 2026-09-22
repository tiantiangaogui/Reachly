// 端到端验证：走完「预置登录态 → 进入通话」链路，证明相对路径端点真的取到了 token。
//
// 关键点（这次踩过的坑）：`evaluateOnNewDocument` 在 localStorage 存在之前就执行，
// 在那里写 localStorage 必然失败，表现为「明明注入了登录态却停在 Welcome 页」。
// 可靠模式是 goto → 写 localStorage → reload。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');

const URL = process.env.PREVIEW_URL || 'http://127.0.0.1:8123/';
const SELF_ID = process.env.SELF_ID || 'uid-verify-rel-001';
const FRIEND_ID = process.env.FRIEND_ID || 'ftom';

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--use-fake-ui-for-media-stream',
           '--use-fake-device-for-media-stream',
           '--autoplay-policy=no-user-gesture-required'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932 });

  const tokenRes = [];
  page.on('response', async (r) => {
    if (!r.url().includes('/api/agora/')) return;
    let body = '';
    try { body = await r.text(); } catch (_) {}
    tokenRes.push({ url: r.url(), status: r.status(), bodyPrefix: body.slice(0, 12), len: body.length });
  });
  const agora = [];
  const errs = [];
  page.on('pageerror', (e) => errs.push(e.message));
  page.on('console', (m) => {
    const t = m.text().replace(/%c/g, '');
    if (/Agora-SDK|\[RTC\]/.test(t)) agora.push(t.slice(0, 200));
  });

  // 步骤 1：先加载一次，让 localStorage 可用。
  await page.goto(URL, { waitUntil: 'domcontentloaded', timeout: 90000 });
  await new Promise((r) => setTimeout(r, 2500));

  // 步骤 2：写入登录态后刷新，让应用在启动时就读到。
  const written = await page.evaluate((sid) => {
    const set = (k, v) => localStorage.setItem('flutter.' + k, JSON.stringify(v));
    set('reachly.signed_in', true);
    set('reachly.age_verified', true);
    set('reachly.permissions_done', true);
    set('reachly.display_name', 'Verify');
    set('reachly.user_id', sid);
    set('reachly.notify_enabled', true);
    set('reachly.do_not_disturb', false);
    return Object.fromEntries(Object.entries(localStorage).filter(([k]) => k.startsWith('flutter.')));
  }, SELF_ID);
  console.log('=== 已写入 localStorage ===');
  console.log(JSON.stringify(written));

  // 步骤 3：刷新进入已登录状态。
  await page.reload({ waitUntil: 'networkidle2', timeout: 90000 });
  await new Promise((r) => setTimeout(r, 9000));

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
      const n = nodes[0];
      const r = n.getBoundingClientRect();
      return { x: r.x + r.width / 2, y: r.y + r.height / 2 };
    }, name);
    if (!hit) return null;
    await page.mouse.click(hit.x, hit.y);
    return hit;
  };

  await semantics();
  console.log('\n=== 刷新后停在 ===');
  (await texts()).forEach((t) => console.log('  ' + t));

  // 步骤 4：推进到通话页。
  for (const step of ['Call now', 'Call now', 'Call now']) {
    await clickText(step);
    await new Promise((r) => setTimeout(r, 2500));
    await semantics();
  }
  console.log('\n=== 通话设置页 ===');
  (await texts()).forEach((t) => console.log('  ' + t));

  await clickText('Connect');
  await new Promise((r) => setTimeout(r, 12000));
  await semantics();

  console.log('\n=== 通话页 ===');
  (await texts()).forEach((t) => console.log('  ' + t));

  console.log('\n=== /api/agora/* 响应 ===');
  tokenRes.forEach((r) => console.log('  ' + JSON.stringify(r)));

  console.log('\n=== RTC 日志（末尾 16 条）===');
  agora.slice(-16).forEach((l) => console.log('  ' + l));

  console.log('\n=== 异常 ===', JSON.stringify(errs));

  const gotToken = tokenRes.some((r) => r.status === 200 && r.bodyPrefix.startsWith('007'));
  const joined = agora.some((l) => /joined channel=/.test(l));
  console.log('\nRESULT 取到 007 token=' + (gotToken ? 'PASS' : 'FAIL'));
  console.log('RESULT 成功入会=' + (joined ? 'PASS' : 'FAIL'));

  await browser.close();
})().catch((e) => { console.error('FATAL', e); process.exit(1); });
