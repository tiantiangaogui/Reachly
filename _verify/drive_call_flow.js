// 深入一步：从主页点进通话流程，观察真实的 Agora join 日志。
//
// 用无障碍树按「按钮名」定位（文本节点 pointer-events:none，可点的是带 role
// 的兄弟节点），逐步走到 ActiveCall，全程收集 Agora SDK 日志。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');

const URL = 'http://127.0.0.1:8123/';

async function openSemantics(page) {
  await page.evaluate(() => {
    const ph = document.querySelector('flt-semantics-placeholder');
    if (ph) ph.click();
  });
  await new Promise((r) => setTimeout(r, 1200));
}

// 按无障碍名找可点节点并点击。role 节点才是可点的，文本节点不行。
async function clickByName(page, name) {
  const hit = await page.evaluate((target) => {
    const nodes = [...document.querySelectorAll('flt-semantics, [role]')];
    // 先精确匹配文本，再退回包含匹配；命中后向上找最近的可点祖先/兄弟。
    const cand = nodes.filter((n) => (n.textContent || '').trim() === target);
    const list = cand.length ? cand : nodes.filter((n) =>
      (n.textContent || '').trim().includes(target));
    for (const n of list) {
      const r = n.getBoundingClientRect();
      if (r.width > 0 && r.height > 0) {
        return { x: r.x + r.width / 2, y: r.y + r.height / 2,
                 role: n.getAttribute('role') || '', txt: (n.textContent||'').trim() };
      }
    }
    return null;
  }, name);
  if (!hit) return null;
  await page.mouse.click(hit.x, hit.y);
  return hit;
}

async function snap(page) {
  return page.evaluate(() => {
    const out = [];
    document.querySelectorAll('flt-semantics, [role]').forEach((n) => {
      const txt = (n.textContent || '').trim();
      const role = n.getAttribute('role') || '';
      if (txt && txt.length < 44) out.push(`[${role}] ${txt}`);
    });
    return [...new Set(out)].slice(0, 45);
  });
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

  const agoraLogs = [];
  const pageErrors = [];
  await page.evaluateOnNewDocument(() => {
    window.__errs = [];
    window.addEventListener('error', (e) => window.__errs.push('error: ' + (e.message || '')));
    window.addEventListener('unhandledrejection', (e) => {
      const r = e.reason; window.__errs.push('rejection: ' + (r && r.message ? r.message : String(r)));
    });
    try {
      const set = (k, v) => localStorage.setItem('flutter.' + k, JSON.stringify(v));
      set('reachly.signed_in', true);
      set('reachly.age_verified', true);
      set('reachly.permissions_done', true);
      set('reachly.display_name', 'Verifier');
      set('reachly.user_id', 'verify-uid-001');
      set('reachly.notify_enabled', true);
      set('reachly.do_not_disturb', false);
    } catch (_) {}
  });
  page.on('pageerror', (e) => pageErrors.push(e.message));
  page.on('console', (m) => {
    const t = m.text();
    if (/Agora-SDK|\[RTC\]/.test(t)) agoraLogs.push(t.replace(/%c/g, '').slice(0, 260));
  });

  await page.goto(URL, { waitUntil: 'networkidle2', timeout: 90000 });
  await new Promise((r) => setTimeout(r, 8000));
  await openSemantics(page);

  console.log('=== step 1: 主页 ===');
  (await snap(page)).slice(0, 20).forEach((s) => console.log('  ' + s));

  for (const [label, name] of [
    ['step 2: 点 Call now', 'Call now'],
    ['step 3: 点好友', 'Tom'],
  ]) {
    const hit = await clickByName(page, name);
    console.log(`\n=== ${label} → ${hit ? JSON.stringify(hit) : 'NOT FOUND'} ===`);
    await new Promise((r) => setTimeout(r, 2500));
    await openSemantics(page);
    (await snap(page)).slice(0, 24).forEach((s) => console.log('  ' + s));
  }

  // 通话设置页通常有开始按钮；尝试几种常见文案。
  for (const name of ['Start call', 'Start', 'Begin call', 'Call now', 'Start call now']) {
    const hit = await clickByName(page, name);
    if (hit) {
      console.log(`\n=== step 4: 点「${name}」 → ${JSON.stringify(hit)} ===`);
      await new Promise((r) => setTimeout(r, 6000));
      await openSemantics(page);
      (await snap(page)).slice(0, 26).forEach((s) => console.log('  ' + s));
      break;
    }
  }

  console.log('\n=== Agora SDK / RTC 日志 ===');
  agoraLogs.slice(0, 30).forEach((l) => console.log('  ' + l));
  if (!agoraLogs.length) console.log('  （无）');

  console.log('\n=== 页面内异常 ===');
  const errs = await page.evaluate(() => window.__errs || []);
  console.log('  ' + JSON.stringify(errs));
  console.log('=== pageerror ===');
  pageErrors.forEach((e) => console.log('  ' + e));

  await page.screenshot({ path: 'C:/project/Reachly/_verify/shot_call_flow.png' });
  console.log('\nscreenshot -> _verify/shot_call_flow.png');
  await browser.close();
})().catch((e) => { console.error('FATAL', e); process.exit(1); });
