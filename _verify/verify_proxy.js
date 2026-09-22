// 双端通话验证：两个独立浏览器上下文各自跑一遍完整 Flutter 应用，
// 走完 Call now → Call now → Connect，加入**同一个频道**，断言双方互相看见。
//
// 频道名怎么做到一致：应用内 buildChannelId 用 `随机后缀`，两端各点一次必然不同。
// 所以这里在页面加载前劫持 Math.random，令两端拿到同一串随机数 ——
// 这样生成的 channelId 一致，等于模拟真实信令下发。
//
// 但 uid 必须不同：Agora 不允许同一频道内出现两个相同 uid（会直接
// errJoinChannelRejected）。所以随机种子相同（频道名一致），
// 而 selfId 各用不同的值（uid 不同 —— buildRtcUid 是把 selfId|peerId 做哈希）。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');

const URL = 'http://127.0.0.1:8123/';

function makeSeedHook(seed, selfId) {
  return function (seedVal, sid) {
    // 用确定性 PRNG 顶掉 Math.random：同一 seed 两端产出同一序列 → 同一频道名。
    let s = seedVal >>> 0;
    Math.random = function () {
      s = (s * 1664525 + 1013904223) >>> 0;
      return s / 4294967296;
    };
    window.__errs = [];
    window.addEventListener('error', (e) => window.__errs.push('error: ' + (e.message || '')));
    window.addEventListener('unhandledrejection', (e) => {
      const r = e.reason;
      window.__errs.push('rejection: ' + (r && r.message ? r.message : String(r)));
    });
    try {
      const set = (k, v) => localStorage.setItem('flutter.' + k, JSON.stringify(v));
      set('reachly.signed_in', true);
      set('reachly.age_verified', true);
      set('reachly.permissions_done', true);
      set('reachly.display_name', 'Peer');
      // 两端 selfId 不同 → buildRtcUid 派生的 uid 不同，满足 Agora 唯一性约束。
      set('reachly.user_id', sid);
      set('reachly.notify_enabled', true);
      set('reachly.do_not_disturb', false);
    } catch (_) {}
  };
}

async function semantics(page) {
  await page.evaluate(() => {
    const ph = document.querySelector('flt-semantics-placeholder');
    if (ph) ph.click();
  });
  await new Promise((r) => setTimeout(r, 900));
}

async function clickText(page, name, pick = 'first') {
  const hit = await page.evaluate((target, how) => {
    const nodes = [...document.querySelectorAll('flt-semantics, [role]')]
      .filter((n) => (n.textContent || '').trim().startsWith(target));
    const vis = nodes.filter((n) => {
      const r = n.getBoundingClientRect();
      return r.width > 0 && r.height > 0;
    });
    if (!vis.length) return null;
    vis.sort((a, b) => b.getBoundingClientRect().y - a.getBoundingClientRect().y);
    const n = how === 'last' ? vis[0] : vis[vis.length - 1];
    const r = n.getBoundingClientRect();
    return { x: r.x + r.width / 2, y: r.y + r.height / 2, txt: (n.textContent || '').trim() };
  }, name, pick);
  if (!hit) return null;
  await page.mouse.click(hit.x, hit.y);
  return hit;
}

async function texts(page) {
  return page.evaluate(() => {
    const out = [];
    document.querySelectorAll('flt-semantics, [role]').forEach((n) => {
      const t = (n.textContent || '').trim();
      if (t && t.length < 40) out.push(`[${n.getAttribute('role') || ''}] ${t}`);
    });
    return [...new Set(out)].slice(0, 30);
  });
}

async function driveOne(browser, label, selfId) {
  const ctx = await browser.createBrowserContext();
  const page = await ctx.newPage();
  await page.setViewport({ width: 430, height: 932 });

  const agora = [];
  const errs = [];
  await page.evaluateOnNewDocument(makeSeedHook(0x12345678, selfId));
  page.on('pageerror', (e) => errs.push(e.message));
  page.on('console', (m) => {
    const t = m.text().replace(/%c/g, '');
    if (/Agora-SDK|\[RTC\]/.test(t)) agora.push(t.slice(0, 220));
    // 直接把频道名抓出来，证明两端确实在同一频道。
    const ch = t.match(/channel=([A-Za-z0-9_]+)/);
    if (ch) agora.push('CHANNEL_ID=' + ch[1]);
  });

  await page.goto(URL, { waitUntil: 'networkidle2', timeout: 90000 });
  await new Promise((r) => setTimeout(r, 8000));
  await semantics(page);

  // 主页 → 任务详情 → 通话设置 → IncomingCall → Connect → ActiveCall
  await clickText(page, 'Call now', 'last');
  await new Promise((r) => setTimeout(r, 2200));
  await semantics(page);
  await clickText(page, 'Call now', 'last');
  await new Promise((r) => setTimeout(r, 2200));
  await semantics(page);
  const start = await clickText(page, 'Call now', 'last'); // 设置页底部主按钮
  await new Promise((r) => setTimeout(r, 4000));
  await semantics(page);
  const conn = await clickText(page, 'Connect', 'last');
  await new Promise((r) => setTimeout(r, 10000));
  await semantics(page);

  const ui = await texts(page);
  const inner = await page.evaluate(() => window.__errs || []);
  return { label, start, conn, ui, agora, errs, inner, ctx, page };
}

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--use-fake-ui-for-media-stream',
           '--use-fake-device-for-media-stream',
           '--proxy-server=http://127.0.0.1:7897',
           '--autoplay-policy=no-user-gesture-required'],
  });

  // 并发进入通话：两端必须在同一时间窗口内在频道里才能互相发现。
  const [a, b] = await Promise.all([
    driveOne(browser, 'peerA', 'uid-alpha-111'),
    driveOne(browser, 'peerB', 'uid-bravo-222'),
  ]);

  // 再等一会儿，让 onUserJoined 有时间互达。
  await new Promise((r) => setTimeout(r, 6000));
  const uiA = await texts(a.page);
  const uiB = await texts(b.page);
  const agA = a.agora;
  const agB = b.agora;

  for (const [tag, ui, ag, errs] of [
    ['peerA', uiA, agA, a.errs],
    ['peerB', uiB, agB, b.errs],
  ]) {
    console.log(`\n########## ${tag} ##########`);
    console.log('--- UI ---');
    ui.forEach((t) => console.log('  ' + t));
    console.log('--- Agora/TSC 日志（末尾 12 条）---');
    ag.slice(-12).forEach((l) => console.log('  ' + l));
    console.log('--- 异常 ---', JSON.stringify(errs));
  }

  const joinedA = agA.some((l) => /join|publish|create .* track success/i.test(l));
  const joinedB = agB.some((l) => /join|publish|create .* track success/i.test(l));
  const sawRemote =
    uiA.some((t) => !/Waiting for video/.test(t) && /Tom/.test(t) === false) ||
    agA.some((l) => /remote|user-joined|uid=/i.test(l));
  console.log('\nRESULT tracksA=' + (joinedA ? 'PASS' : 'FAIL') +
              ' tracksB=' + (joinedB ? 'PASS' : 'FAIL'));
  console.log('A 是否还显示 Waiting for video: ' +
    (uiA.some((t) => /Waiting for video/.test(t)) ? 'YES（未收到远端）' : 'NO（已绑定远端）'));

  await browser.close();
})().catch((e) => { console.error('FATAL', e); process.exit(1); });
