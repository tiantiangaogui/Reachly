// 诊断：主叫等待页（"Starting video call"）的回铃音是否真的在播、是否循环、
// 离开页面时是否停。
//
// 用法：node diag_ringtone.js <baseUrl>
//
// ⚠️ 一个必须处理的细节：浏览器的自动播放策略要求**用户手势**。
// 真实流程里用户是点着「Call now」进来的，手势天然存在；
// 而 Puppeteer 里 `page.goto` 是程序化导航，**不给手势** ——
// 直接测会得到「被拦住」，而那是**测试环境**的限制，不是产品的缺陷。
// 所以这里先点一下页面（等价于用户碰过屏幕），再进拨打页。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const BASE = (process.argv[2] || 'http://127.0.0.1:8123').replace(/\/$/, '');
const S = (v) => JSON.stringify(v);

const STATS = { streakDays: 3, maxStreakDays: 5, totalCalls: 9, totalDurationSec: 5400,
  distinctFriendsCalled: 3, emberBalance: 300, totalEmberEarned: 900, totalXp: 200000 };

const probeAudio = () => page_eval(() => {
  const list = Array.from(document.querySelectorAll('audio'));
  return {
    count: list.length,
    items: list.map((a) => ({
      loop: a.loop,
      paused: a.paused,
      currentTime: Number(a.currentTime.toFixed(2)),
      srcPrefix: String(a.src).slice(0, 24),
      srcLength: String(a.src).length,
    })),
  };
});

let _page = null;
function page_eval(fn) { return _page.evaluate(fn); }

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--disable-setuid-sandbox',
      '--proxy-server=http://127.0.0.1:7897',
      '--proxy-bypass-list=127.0.0.1;localhost', '--ignore-certificate-errors'],
  });
  const page = await browser.newPage();
  _page = page;
  await page.setViewport({ width: 430, height: 932 });
  const logs = [];
  page.on('console', (m) => logs.push(m.text().slice(0, 200)));
  page.on('pageerror', (e) => logs.push('PAGEERROR ' + String(e).slice(0, 160)));

  await page.evaluateOnNewDocument((stats, name, uid) => {
    localStorage.setItem('flutter.reachly.signed_in', 'true');
    localStorage.setItem('flutter.reachly.age_verified', 'true');
    localStorage.setItem('flutter.reachly.permissions_done', 'true');
    localStorage.setItem('flutter.reachly.display_name', name);
    localStorage.setItem('flutter.reachly.user_id', uid);
    localStorage.setItem('flutter.reachly.terms_version', '"1.0"');
    localStorage.setItem('flutter.reachly.stats', JSON.stringify(stats));
  }, JSON.stringify(STATS), S('Tester'), S('probe-user-1'));

  console.log('1) 打开首页');
  await page.goto(BASE + '/#/today', { waitUntil: 'domcontentloaded', timeout: 180000 });
  await sleep(17000);

  // 给文档一个真实手势（真实流程里这一步是「用户点了 Call now」）。
  console.log('2) 先制造一次用户手势（模拟用户点过按钮）');
  await page.mouse.click(215, 880);
  await sleep(2000);

  console.log('3) 进入拨打页 /#/call/waiting');
  await page.evaluate(() => { location.hash = '#/call/waiting'; });
  await sleep(3000);

  // 用语义树确认**页面真的挂载了** —— 光看 <audio> 分不清
  // 「页面没进」和「元素没进 DOM」。
  // 没有会话时这一页会渲染 "Call ended / This call is no longer active."，
  // 但有会话时会显示 "Starting video call"（本轮的目标页）。
  await page.evaluate(() => {
    const ph = document.querySelector('flt-semantics-placeholder');
    if (ph) ph.click();
  });
  await sleep(2000);
  const sem = await page.evaluate(() => {
    const out = [];
    document.querySelectorAll('flt-semantics').forEach((el) => {
      const r = el.getBoundingClientRect();
      if (r.width === 0 || r.height === 0) return;
      const t = ((el.textContent || '').trim()) || (el.getAttribute('aria-label') || '');
      if (t) out.push(t.slice(0, 60));
    });
    return out.slice(0, 6);
  });
  const a1 = await probeAudio();
  console.log('   页面语义项（证明页面已挂载）:', JSON.stringify(sem));
  console.log('   <audio> 元素:', JSON.stringify(a1, null, 2));

  // 「在前进」必须在**短窗口**里看：回铃音一个周期只有 6 秒，
  // 隔 2.5 秒再看可能刚好跨过循环点（实测 4.82 → 1.25），
  // 用「单调递增」去判会把**正常的循环**误报成故障。
  // 分开验两件事：短窗口单调前进 + 长窗口不越界（= 真的在循环）。
  await sleep(800);
  const a2 = await probeAudio();
  console.log('   0.8 秒后再看（应单调前进）:', JSON.stringify(a2.items));
  await sleep(6000);
  const a4 = await probeAudio();
  console.log('   再等 6 秒（应已绕回，currentTime < 6）:', JSON.stringify(a4.items));

  console.log('4) 离开拨打页（回首页）→ 铃声必须停');
  await page.evaluate(() => { location.hash = '#/today'; });
  await sleep(2500);
  const a3 = await probeAudio();
  console.log('   离开后:', JSON.stringify(a3, null, 2));

  console.log('');
  console.log('=== 结论 ===');
  const playing = a1.count > 0 && a1.items.some((x) => !x.paused);
  const looped = a1.items.some((x) => x.loop === true);
  const isWav = a1.items.some((x) => x.srcPrefix.startsWith('data:audio/wav;base64') && x.srcLength > 50000);
  const advanced = a2.items.length > 0 && a1.items.length > 0 &&
      a2.items[0].currentTime > a1.items[0].currentTime;
  // 循环的**真凭据**：等过一个完整周期后，currentTime 仍然小于周期长度。
  // 一个不循环的播放器会一直往上加（6 → 12 → 18…）。
  const wrapped = a4.items.length > 0 && a4.items[0].currentTime < 6.2 &&
      !a4.items[0].paused;
  const stopped = a3.count === 0 || a3.items.every((x) => x.paused);
  console.log(`  有 <audio> 元素      : ${a1.count > 0 ? '✅' : '❌'} (${a1.count})`);
  console.log(`  正在播放 (paused=false): ${playing ? '✅' : '❌'}`);
  console.log(`  循环 (loop=true)      : ${looped ? '✅' : '❌'}`);
  console.log(`  src 是内联 WAV        : ${isWav ? '✅' : '❌'}`);
  console.log(`  短窗口内时间在前进    : ${advanced ? '✅' : '❌'}`);
  console.log(`  跨过周期后绕回（真循环）: ${wrapped ? '✅' : '❌'}`);
  console.log(`  离开页面后停止        : ${stopped ? '✅' : '❌'}`);

  const rt = logs.filter((l) => l.includes('Ringtone') || l.includes('autoplay') || l.includes('NotAllowed'));
  if (rt.length) {
    console.log('  相关日志:');
    rt.slice(0, 5).forEach((l) => console.log('    ' + l));
  }

  await browser.close();
  const allOk = playing && looped && isWav && advanced && wrapped && stopped;
  process.exitCode = allOk ? 0 : 1;
})();
