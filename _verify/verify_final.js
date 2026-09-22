// 双端互连最终验证。
//
// 预置登录态的正确姿势（踩过坑）：
//   evaluateOnNewDocument 阶段 localStorage 尚不可用，写了也白写；
//   必须「先 goto 一次拿到 origin → 写 localStorage → reload」，
//   这样值在应用启动读取前就已经在库里。
//
// 频道名：应用内 buildChannelId 现在把两个 id 排序后拼接，两端算出的值相同。
// uid    ：buildRtcUid 按 self|peer 顺序哈希（不可交换），两端 uid 不同。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const URL = 'http://127.0.0.1:8123/';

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

async function mk(browser, sid) {
  const ctx = await browser.createBrowserContext();
  const page = await ctx.newPage();
  await page.setViewport({ width: 430, height: 932 });
  const log = [];
  page.on('console', (m) => {
    const t = m.text().replace(/%c/g, '').trim();
    if (/\[RTC\]|remote user|first remote frame|Publish success/i.test(t)) log.push(t.slice(0, 170));
  });

  // 先落地一次，拿到 origin 再写值，最后 reload 让应用读到。
  await page.goto(URL, { waitUntil: 'domcontentloaded', timeout: 90000 });
  await page.evaluate((v) => {
    const set = (k, val) => localStorage.setItem('flutter.' + k, JSON.stringify(val));
    set('reachly.user_id', v);
    set('reachly.display_name', 'Peer');
    localStorage.setItem('flutter.reachly.signed_in', 'true');
    localStorage.setItem('flutter.reachly.age_verified', 'true');
    localStorage.setItem('flutter.reachly.permissions_done', 'true');
    localStorage.setItem('flutter.reachly.notify_enabled', 'true');
    localStorage.setItem('flutter.reachly.do_not_disturb', 'false');
  }, sid);
  return { page, log, ctx };
}

async function enterCall(page) {
  await page.reload({ waitUntil: 'networkidle2', timeout: 90000 });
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

  const A = await mk(browser, 'uid-alpha-111');
  const B = await mk(browser, 'uid-bravo-222');

  // 并发进入：两端必须在同一时间窗口内共处频道才能互相发现。
  await Promise.all([enterCall(A.page), enterCall(B.page)]);
  await new Promise((r) => setTimeout(r, 20000));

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
    const joined = P.log.filter((l) => /joined channel/.test(l));
    console.log(`\n########## ${name} ##########`);
    console.log('加入:', JSON.stringify(joined));
    console.log('onUserJoined:', P.log.some((l) => /remote user joined/.test(l)) ? 'YES' : 'NO');
    console.log('first frame :', P.log.some((l) => /first remote frame/.test(l)) ? 'YES' : 'NO');
    console.log('Waiting 占位:', ui.some((t) => /Waiting for video/.test(t)) ? 'YES（未绑远端）' : 'NO（已绑远端）');
    console.log('UI:', JSON.stringify(ui));
    await P.page.screenshot({ path: `final_${name}.png` });
  }
  await browser.close();
})().catch((e) => { console.error('FATAL', e); process.exit(1); });
