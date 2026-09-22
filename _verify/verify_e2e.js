// 端到端闭环验证：任务板 → 通话设置 → 来电 → 通话中 → 挂断 → 结算 → 奖励
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const results = [];
const log = (step, ok, detail) => {
  results.push({ step, ok });
  console.log(`${ok ? 'PASS' : 'FAIL'} | ${step} | ${detail}`);
};

(async () => {
  const browser = await puppeteer.launch({ headless: 'new', args: ['--no-sandbox', '--disable-setuid-sandbox'] });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932, deviceScaleFactor: 2 });
  const errors = [];
  page.on('pageerror', (e) => errors.push('pageerror: ' + e.message));
  page.on('console', (m) => { if (m.type() === 'error') errors.push('console: ' + m.text()); });

  const sem = async () => {
    await page.evaluate(() => { const ph = document.querySelector('flt-semantics-placeholder'); if (ph) ph.click(); });
    await sleep(1300);
  };
  const texts = async () => page.evaluate(() => {
    const h = document.querySelector('flt-semantics-host');
    return h ? Array.from(h.querySelectorAll('*')).map((e) => (e.textContent || '').trim()).filter(Boolean).filter((v, i, a) => a.indexOf(v) === i) : [];
  });
  const has = (t, re) => t.some((x) => re.test(x));

  // 按 role=button 的文本定位并鼠标点击
  async function tap(needle, opts = {}) {
    const box = await page.evaluate((target, o) => {
      const h = document.querySelector('flt-semantics-host');
      if (!h) return null;
      const btns = Array.from(h.querySelectorAll('[role="button"]'));
      const cands = btns.filter((e) => {
        const t = (e.textContent || '').trim();
        const r = e.getBoundingClientRect();
        if (r.width === 0) return false;
        if (o.below && r.y < o.below) return false;
        if (o.exact) return t.split('\n').every((s) => s.trim() === target);
        return t.includes(target);
      });
      const el = cands.sort((a, b) => {
        const ra = a.getBoundingClientRect(), rb = b.getBoundingClientRect();
        return ra.y - rb.y;
      })[o.last ? cands.length - 1 : 0];
      if (!el) return null;
      const r = el.getBoundingClientRect();
      return { x: r.x + r.width / 2, y: r.y + r.height / 2, text: el.textContent.trim().slice(0, 40) };
    }, needle, opts);
    if (!box) return null;
    await page.mouse.click(box.x, box.y);
    await sleep(opts.wait || 1200);
    await sem();
    return box;
  }

  await page.goto('http://127.0.0.1:8099/', { waitUntil: 'networkidle2', timeout: 90000 });
  await sleep(6000);
  await sem();

  // 登录
  await tap('Apple');
  // 年龄门
  await tap('13 or older');
  await tap('Continue', { exact: true, below: 600 });
  // 权限
  for (let i = 0; i < 3; i++) {
    const b = await tap('Allow', { exact: true, wait: 600 });
    if (!b) break;
  }
  await tap('Continue', { exact: true, below: 600 });
  let t = await texts();
  if (has(t, /A few permissions/i)) await tap('Not now', { exact: true });
  t = await texts();
  log('C1 注册闭环 → 首页', has(t, /Good (morning|afternoon|evening)|Lv 1/i),
      t.filter((x) => x.length < 50).slice(0, 10).join(' / '));

  // 首页 → Call now（主任务卡，位于页面上部）
  await tap('Call now', {});
  t = await texts();
  log('C2 进入通话设置', has(t, /Call now|Video|Voice|min to go|How do you want/i),
      t.filter((x) => x.length < 55).slice(0, 10).join(' / '));
  await page.screenshot({ path: 'e2e_01_setup.png' });

  // 发起通话（设置页底部的 Call now）
  await tap('Call now', { below: 500 });
  t = await texts();
  const atIncoming = has(t, /Connect|Cancel|Ringing|incoming/i);
  log('C3 来电页', atIncoming, t.filter((x) => x.length < 55).slice(0, 10).join(' / '));
  await page.screenshot({ path: 'e2e_02_incoming.png' });

  if (atIncoming) {
    await tap('Connect');
    t = await texts();
    const atActive = has(t, /\d+:\d\d|mute|End|Hang|min to go/i);
    log('C4 通话中（计时运行）', atActive, t.filter((x) => x.length < 55).slice(0, 12).join(' / '));
    await page.screenshot({ path: 'e2e_03_active.png' });

    // 等 5 秒确认计时器在走
    await sleep(5000);
    const t2 = await texts();
    const timer1 = t.find((x) => /^\d+:\d\d$/.test(x.trim()));
    const timer2 = t2.find((x) => /^\d+:\d\d$/.test(x.trim()));
    log('C5 计时器递增', timer1 !== timer2, `${timer1} → ${timer2}`);

    // 挂断
    await tap('End', { wait: 2000 }) || await tap('Hang', { wait: 2000 });
    t = await texts();
    const atSummary = has(t, /Almost|Quest complete|Duration|quality|Nice|reward/i);
    log('C6 通话结算页', atSummary, t.filter((x) => x.length < 55).slice(0, 12).join(' / '));
    await page.screenshot({ path: 'e2e_04_summary.png' });

    // 进奖励页
    const rewardBtn = await tap('reward', { wait: 2000 }) || await tap('Done', { wait: 2000 });
    t = await texts();
    const atReward = has(t, /Ember|XP|Awesome|Streak/i);
    log('C7 奖励页', atReward, t.filter((x) => x.length < 55).slice(0, 12).join(' / '));
    await page.screenshot({ path: 'e2e_05_reward.png' });
  }

  await browser.close();
  console.log('\n===== RUNTIME ERRORS =====');
  console.log(errors.length ? errors.slice(0, 10).join('\n') : '(none)');
  console.log(`\nSCORE pass=${results.filter((r) => r.ok).length}/${results.length}`);
})();
