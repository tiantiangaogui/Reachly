// 用「非 headless」浏览器 + 真实摄像头权限策略，看应用里摄像头是否正常启用。
// headless 的 fake-device 在「先申请音频、再申请视频」时会误报 NotFoundError，
// 属于测试环境缺陷；这里换 headed 模式复核。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const URL = 'http://127.0.0.1:8123/';

function hook() {
  return function () {
    let s = 0x12345678 >>> 0;
    Math.random = function () { s = (s * 1664525 + 1013904223) >>> 0; return s / 4294967296; };
    window.__errs = [];
    window.addEventListener('error', (e) => window.__errs.push('error: ' + (e.message || '')));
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
    const n = vis[vis.length - 1]; const r = n.getBoundingClientRect();
    return { x: r.x + r.width / 2, y: r.y + r.height / 2 };
  }, name);
  if (!hit) return null;
  await page.mouse.click(hit.x, hit.y); return hit;
}

(async () => {
  const browser = await puppeteer.launch({
    headless: false,
    args: ['--no-sandbox', '--use-fake-ui-for-media-stream', '--use-fake-device-for-media-stream',
           '--autoplay-policy=no-user-gesture-required', '--window-size=460,1000'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932 });
  await page.evaluateOnNewDocument(hook());
  const lines = [];
  page.on('console', (m) => {
    const t = m.text().replace(/%c/g, '').trim();
    if (/\[RTC\]|Publish success|Publishing tracks|startPreview|track success|video track/i.test(t)) {
      lines.push(t.slice(0, 200));
    }
  });
  await page.goto(URL, { waitUntil: 'networkidle2', timeout: 90000 });
  await new Promise((r) => setTimeout(r, 9000));
  await sem(page);
  await clickText(page, 'Call now'); await new Promise((r) => setTimeout(r, 2500));
  await sem(page);
  await clickText(page, 'Call now'); await new Promise((r) => setTimeout(r, 2500));
  await sem(page);
  await clickText(page, 'Call now'); await new Promise((r) => setTimeout(r, 4500));
  await sem(page);
  await clickText(page, 'Connect'); await new Promise((r) => setTimeout(r, 16000));

  console.log('=== 关键日志 ===');
  lines.forEach((l, i) => console.log(String(i).padStart(3) + ' ' + l));
  const camDown = lines.some((l) => /视频启用失败/.test(l));
  console.log('\n摄像头是否降级:', camDown ? 'YES（仍失败）' : 'NO（正常启用）');
  const pl = lines.filter((l) => /Publish/i.test(l));
  console.log('推流记录:', JSON.stringify(pl));
  await page.screenshot({ path: 'headed_call.png' });
  await browser.close();
})().catch((e) => { console.error('FATAL', e); process.exit(1); });
