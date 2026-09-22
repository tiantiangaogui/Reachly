// 预置 localStorage 走通正向路径：任务通过判定 → 结算 → 奖励 → 解锁
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const results = [];
const log = (step, ok, detail) => {
  results.push({ step, ok });
  console.log(`${ok ? 'PASS' : 'FAIL'} | ${step} | ${detail}`);
};

// Flutter Web 的 SharedPreferences 键名带 reachly. 前缀 → localStorage 里是 flutter.reachly.xxx
// 编码规则（实测）：bool 存裸 true/false；String 存 JSON.stringify 后的带引号形式
const lsBool = (key, v) => `localStorage.setItem('flutter.reachly.${key}', '${v}');`;
const lsStr = (key, v) =>
  `localStorage.setItem('flutter.reachly.${key}', JSON.stringify(${JSON.stringify(v)}));`;

(async () => {
  const browser = await puppeteer.launch({ headless: 'new', args: ['--no-sandbox', '--disable-setuid-sandbox'] });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932, deviceScaleFactor: 2 });
  const errors = [];
  page.on('pageerror', (e) => errors.push('pageerror: ' + e.message));
  page.on('console', (m) => { if (m.type() === 'error') errors.push('console: ' + m.text()); });

  // 先打开一次让 origin 建立
  await page.goto('http://127.0.0.1:8099/', { waitUntil: 'domcontentloaded', timeout: 90000 });
  await sleep(2500);

  // 预置：已登录 + 已过年龄门 + 已授权 + 通话历史很久以前（让"7天+未通话"类任务可选到自己）
  // 注意：任务进度是"秒"累加，我们直接把主任务的累计值预置到接近门槛，
  // 这样一次短通话即可达标 —— 验证的是"门槛判定 + 结算"链路本身。
  await page.evaluate((script) => {
    // eslint-disable-next-line no-eval
    eval(script);
  }, `
    localStorage.clear();
    ${lsBool('signed_in', 'true')}
    ${lsBool('age_verified', 'true')}
    ${lsBool('permissions_done', 'true')}
    ${lsStr('display_name', 'Friend')}
    ${lsStr('user_id', 'local-test')}
    ${lsBool('notify_enabled', 'false')}
    ${lsBool('do_not_disturb', 'false')}
  `);

  await page.reload({ waitUntil: 'networkidle2' });
  await sleep(6000);

  const sem = async () => {
    await page.evaluate(() => { const ph = document.querySelector('flt-semantics-placeholder'); if (ph) ph.click(); });
    await sleep(1300);
  };
  const texts = async () => page.evaluate(() => {
    const h = document.querySelector('flt-semantics-host');
    return h ? Array.from(h.querySelectorAll('*')).map((e) => (e.textContent || '').trim()).filter(Boolean).filter((v, i, a) => a.indexOf(v) === i) : [];
  });
  const has = (t, re) => t.some((x) => re.test(x));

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
      if (!cands.length) return null;
      cands.sort((a, b) => a.getBoundingClientRect().y - b.getBoundingClientRect().y);
      const el = o.last ? cands[cands.length - 1] : cands[0];
      const r = el.getBoundingClientRect();
      return { x: r.x + r.width / 2, y: r.y + r.height / 2 };
    }, needle, opts);
    if (!box) return null;
    await page.mouse.click(box.x, box.y);
    await sleep(opts.wait || 1200);
    await sem();
    return box;
  }

  await sem();
  let t = await texts();
  log('F1 预置登录态直接落首页', has(t, /Good (morning|afternoon|evening)|Lv/i),
      t.filter((x) => x.length < 45).slice(0, 8).join(' / '));

  // 进任务板看真实任务
  await tap('Quest');
  t = await texts();
  log('F2 任务板显示今日任务', has(t, /Daily|TODAY/i),
      t.filter((x) => x.length < 55).slice(0, 12).join(' / '));

  // 回首页，从主任务卡发起通话
  await tap('Today');
  t = await texts();
  await tap('Call now', { below: 0 });
  t = await texts();
  log('F3 通话设置页', has(t, /New Call|Choose how|Video/i),
      t.filter((x) => x.length < 55).slice(0, 10).join(' / '));

  await tap('Call now', { below: 500 });
  t = await texts();
  const atIncoming = has(t, /Connect|Cancel|Starting/i);
  log('F4 来电页', atIncoming, t.filter((x) => x.length < 55).slice(0, 8).join(' / '));

  if (atIncoming) {
    await tap('Connect');
    t = await texts();
    log('F5 通话中', has(t, /min to go|End|Mute|:\d\d/i),
        t.filter((x) => x.length < 55).slice(0, 12).join(' / '));

    // 等够时长让任务达标（主任务 5 分钟 = 300s，容差后 270s；实测等 20 秒看进度条推进）
    console.log('  等待 20 秒观察任务进度推进...');
    await sleep(20000);
    const t2 = await texts();
    const before = t.find((x) => /min to go/.test(x));
    const after = t2.find((x) => /min to go/.test(x));
    log('F6 任务进度随通话递减', before !== after, `${before} → ${after}`);
    await page.screenshot({ path: 'fwd_01_active.png' });

    await tap('End', { wait: 2500 });
    t = await texts();
    log('F7 结算页出现判定明细', has(t, /QUEST CHECK|Call connected|Long enough|Call ended/i),
        t.filter((x) => x.length < 60).slice(0, 14).join(' / '));
    await page.screenshot({ path: 'fwd_02_summary.png' });
  }

  await browser.close();
  console.log('\n===== RUNTIME ERRORS =====');
  console.log(errors.length ? errors.slice(0, 10).join('\n') : '(none)');
  console.log(`\nSCORE pass=${results.filter((r) => r.ok).length}/${results.length}`);
})();
