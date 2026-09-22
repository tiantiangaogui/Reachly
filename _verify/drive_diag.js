// 最后一步：在通话设置页点「Call now」，进入 ActiveCall，观察真实 joinChannel。
// 这是整条链路的终点断言：应看到 Agora SDK 的 join / publish / 频道事件日志。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');

const URL = 'http://127.0.0.1:8123/';

async function semantics(page) {
  await page.evaluate(() => {
    const ph = document.querySelector('flt-semantics-placeholder');
    if (ph) ph.click();
  });
  await new Promise((r) => setTimeout(r, 1000));
}

async function snap(page) {
  return page.evaluate(() => {
    const out = [];
    document.querySelectorAll('flt-semantics, [role]').forEach((n) => {
      const t = (n.textContent || '').trim();
      const r = n.getAttribute('role') || '';
      if (t && t.length < 44) out.push(`[${r}] ${t}`);
    });
    return [...new Set(out)].slice(0, 40);
  });
}

async function click(page, name, exact = true) {
  const hit = await page.evaluate((target, exactMatch) => {
    const nodes = [...document.querySelectorAll('flt-semantics, [role]')];
    const match = (n) => {
      const t = (n.textContent || '').trim();
      return exactMatch ? t === target : t.includes(target);
    };
    const cand = nodes.filter(match);
    for (const n of cand) {
      const r = n.getBoundingClientRect();
      if (r.width > 0 && r.height > 0) {
        return { x: r.x + r.width / 2, y: r.y + r.height / 2,
                 role: n.getAttribute('role') || '', txt: (n.textContent||'').trim() };
      }
    }
    return null;
  }, name, exact);
  if (!hit) return null;
  await page.mouse.click(hit.x, hit.y);
  return hit;
}

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--use-fake-ui-for-media-stream',
           '--use-fake-device-for-media-stream',
           '--autoplay-policy=no-user-gesture-required'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932 });

  const agora = [];
  const perr = [];
  await page.evaluateOnNewDocument(() => {
    window.__errs = [];
    window.addEventListener('error', (e) => window.__errs.push('error: ' + (e.message||'')));
    window.addEventListener('unhandledrejection', (e) => {
      const r = e.reason; window.__errs.push('rejection: ' + (r && r.message ? r.message : String(r)));
    });
    try {
      const set = (k, v) => localStorage.setItem('flutter.' + k, JSON.stringify(v));
      set('reachly.signed_in', true); set('reachly.age_verified', true);
      set('reachly.permissions_done', true); set('reachly.display_name', 'Verifier');
      set('reachly.user_id', 'verify-uid-001');
      set('reachly.notify_enabled', true); set('reachly.do_not_disturb', false);
    } catch (_) {}
  });
  page.on('pageerror', (e) => perr.push(e.stack || e.message));
  page.on('console', (m) => {
    const t = m.text().replace(/%c/g, '');
    // Agora SDK 会打 join/publish/频道相关日志；另收 Flutter 侧 [RTC] debugPrint。
    if (/Agora-SDK/.test(t) || /\[RTC\]/.test(t)) agora.push(t.slice(0, 300));
  });

  await page.goto(URL, { waitUntil: 'networkidle2', timeout: 90000 });
  await new Promise((r) => setTimeout(r, 8000));
  await semantics(page);

  const path = [['Call now', true], ['Call now', true]];
  for (const [n, ex] of path) {
    const h = await click(page, n, ex);
    console.log(`click "${n}" -> ${h ? JSON.stringify(h) : 'NOT FOUND'}`);
    await new Promise((r) => setTimeout(r, 2500));
    await semantics(page);
  }
  console.log('\n=== 通话设置页 ===');
  (await snap(page)).forEach((s) => console.log('  ' + s));

  // 进入真实通话。按钮文本是 'Call now\nCall now'，用精确匹配 'Call now' 会
  // 命中多个节点；这里取最后一个可见的（设置页底部的主按钮）。
  const started = await page.evaluate(() => {
    const nodes = [...document.querySelectorAll('flt-semantics, [role]')]
      .filter((n) => (n.textContent || '').trim().startsWith('Call now'));
    const vis = nodes.filter((n) => {
      const r = n.getBoundingClientRect();
      return r.width > 0 && r.height > 0;
    });
    // 取 y 最大的那个 = 页面最下方的开始按钮。
    vis.sort((a, b) => b.getBoundingClientRect().y - a.getBoundingClientRect().y);
    const n = vis[0];
    if (!n) return null;
    const r = n.getBoundingClientRect();
    return { x: r.x + r.width / 2, y: r.y + r.height / 2, txt: (n.textContent||'').trim() };
  });
  console.log('\n=== 进入通话 → ' + JSON.stringify(started) + ' ===');
  if (started) {
    await page.mouse.click(started.x, started.y);
    await new Promise((r) => setTimeout(r, 12000));
    await semantics(page);
    console.log('=== IncomingCall ===');
    (await snap(page)).forEach((s) => console.log('  ' + s));
    const conn = await click(page, 'Connect', true);
    console.log('Connect -> ' + JSON.stringify(conn));
    await new Promise((r) => setTimeout(r, 14000));
    await semantics(page);
    console.log('=== ActiveCall ===');
    (await snap(page)).forEach((s) => console.log('  ' + s));
    const st = await page.evaluate(() => { const el=[...document.querySelectorAll('flt-semantics,[role]')].map(n=>(n.textContent||'').trim()).filter(Boolean); return el.slice(0,20); });
    console.log('UI: ' + JSON.stringify(st));
  }

  console.log('\n=== Agora SDK / RTC 日志（共 ' + agora.length + ' 条）===');
  agora.slice(-40).forEach((l) => console.log('  ' + l));

  const errs = await page.evaluate(() => window.__errs || []);
  console.log('\n=== 页面内异常 ===\n  ' + JSON.stringify(errs));
  console.log('=== pageerror ===');
  perr.forEach((e) => console.log('  ' + e));

  await page.screenshot({ path: 'C:/project/Reachly/_verify/shot_active_call.png' });
  console.log('\nscreenshot -> _verify/shot_active_call.png');
  await browser.close();
})().catch((e) => { console.error('FATAL', e); process.exit(1); });
