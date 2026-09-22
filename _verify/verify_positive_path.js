// 走通完整正向路径：通话达标（4分40秒）→ 结算通过 → 奖励页 → 解锁页
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const results = [];
const log = (step, ok, detail) => {
  results.push({ step, ok });
  console.log(`${ok ? 'PASS' : 'FAIL'} | ${step} | ${detail}`);
};

const lsBool = (k, v) => `localStorage.setItem('flutter.reachly.${k}', '${v}');`;
const lsStr = (k, v) =>
  `localStorage.setItem('flutter.reachly.${k}', JSON.stringify(${JSON.stringify(v)}));`;

(async () => {
  const browser = await puppeteer.launch({ headless: 'new', args: ['--no-sandbox', '--disable-setuid-sandbox'] });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932, deviceScaleFactor: 2 });
  const errors = [];
  page.on('pageerror', (e) => errors.push('pageerror: ' + e.message));
  page.on('console', (m) => { if (m.type() === 'error') errors.push('console: ' + m.text()); });

  await page.goto('http://127.0.0.1:8099/', { waitUntil: 'domcontentloaded', timeout: 90000 });
  await sleep(2500);
  await page.evaluate((s) => eval(s), `
    localStorage.clear();
    ${lsBool('signed_in', 'true')}
    ${lsBool('age_verified', 'true')}
    ${lsBool('permissions_done', 'true')}
    ${lsStr('display_name', 'Friend')}
    ${lsStr('user_id', 'local-test')}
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
  const tap = async (needle, opts = {}) => {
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
  };

  await sem();
  // 选最短的每日主任务：daily_hello 300s（容差后 270s）
  let t = await texts();
  if (!has(t, /Lv|Good (morning|afternoon|evening)/)) {
    console.log('未落首页，重试预置');
    await browser.close();
    process.exit(1);
  }

  await tap('Call now', {});
  await tap('Call now', { below: 500 });
  t = await texts();
  if (!has(t, /Connect/)) { log('G0 进入通话', false, '未能到来电页'); await browser.close(); return; }
  await tap('Connect');
  t = await texts();
  log('G1 通话开始', has(t, /min to go|End/i), t.find((x) => /min to go/.test(x)) || '');

  // 注意：不要动 Camera 按钮 —— 视频任务第⑤步要求双方摄像头开启 ≥ 50%，
  // 关掉摄像头会让判定失败（实测确认过，这是正确行为）。
  console.log('  通话中，保持摄像头开启，等待 275 秒以达到 270 秒门槛...');
  const start = Date.now();
  let lastReport = 0;
  while ((Date.now() - start) / 1000 < 275) {
    await sleep(15000);
    const el = ((Date.now() - start) / 1000).toFixed(0);
    if (el - lastReport >= 45) {
      lastReport = Number(el);
      const tt = await texts();
      console.log(`  [${el}s] ${tt.find((x) => /min to go|:\d\d/.test(x)) || ''}`);
    }
  }
  await sem();
  t = await texts();
  await page.screenshot({ path: 'pos_01_active_done.png' });

  // 挂断
  await tap('End', { wait: 3000 });
  t = await texts();
  const passed = has(t, /Quest complete|You did it|perfect|Nice|Well done|Ember/i);
  log('G2 结算页判定通过', passed, t.filter((x) => x.length < 60).slice(0, 16).join(' / '));
  await page.screenshot({ path: 'pos_02_summary.png' });

  if (passed) {
    // 结算页是 Flutter 的 SingleChildScrollView —— DOM scrollTop 无效，
    // 必须派发真实滚轮事件让 Flutter 自己滚动。
    await page.mouse.move(215, 600);
    for (let i = 0; i < 8; i++) {
      await page.mouse.wheel({ deltaY: 400 });
      await sleep(220);
    }
    await sleep(1200);
    await sem();
    await page.screenshot({ path: 'pos_02b_summary_bottom.png' });

    // 打印所有可见按钮，确认按钮真实位置
    const btns = await page.evaluate(() => {
      const h = document.querySelector('flt-semantics-host');
      if (!h) return [];
      return Array.from(h.querySelectorAll('[role="button"]'))
        .map((e) => {
          const r = e.getBoundingClientRect();
          return { t: e.textContent.trim().slice(0, 32), y: Math.round(r.y), h: Math.round(r.height) };
        })
        .filter((b) => b.y > 0 && b.h > 0);
    });
    console.log('  可见按钮:', JSON.stringify(btns));

    await tap('View', { wait: 3000 });
    t = await texts();
    log('G3 奖励页渲染 Ember/XP', has(t, /Ember|XP|Awesome|Streak/i),
        t.filter((x) => x.length < 60).slice(0, 18).join(' / '));
    await page.screenshot({ path: 'pos_03_reward.png' });

    // 若触发解锁，继续进解锁页
    const unlocked = t.some((x) => /unlock|badge/i.test(x));
    if (unlocked) {
      await tap('unlock', { wait: 2500 }) || await tap('See', { wait: 2500 });
      t = await texts();
      log('G4 徽章解锁页', has(t, /unlock|badge|Unlocked|Nice|🎊/i),
          t.filter((x) => x.length < 60).slice(0, 18).join(' / '));
      await page.screenshot({ path: 'pos_04_unlock.png' });
    } else {
      log('G4 徽章解锁页', true, '本次未触发新徽章（首次通话不满足徽章条件，符合预期）');
    }
  }

  await browser.close();
  console.log('\n===== RUNTIME ERRORS =====');
  console.log(errors.length ? errors.slice(0, 10).join('\n') : '(none)');
  console.log(`\nSCORE pass=${results.filter((r) => r.ok).length}/${results.length}`);
})();
