// 验证「达标通话」路径是否把所有集合都推到 Firestore。
//
// 与 verify_cloud_write2.js 的区别：那个只跑了 20 秒（不达标），
// 只会走 logFailedCall()，按设计只写 call_records。
// 本脚本跑满 320 秒（Daily Hello 要求 300 秒），走 settleCall()，
// 应当写：user_stats / quest_progress / call_records / counters /
//         user_achievements / users/{uid}/friends
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const fs = require('fs');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const CALL_SECONDS = 320; // 需求 300，留 20 秒余量

const results = [];
const log = (step, ok, detail) => {
  results.push({ step, ok });
  console.log(`${ok ? 'PASS' : 'FAIL'} | ${step} | ${detail}`);
};

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: [
      '--no-sandbox',
      '--disable-setuid-sandbox',
      '--proxy-server=http://127.0.0.1:7897',
      '--proxy-bypass-list=127.0.0.1;localhost',
      '--ignore-certificate-errors',
    ],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932, deviceScaleFactor: 2 });

  const errors = [];
  page.on('pageerror', (e) => errors.push('pageerror: ' + e.message));
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push('console: ' + m.text());
  });

  // Firestore 写请求监听。注意：Web SDK 走 gRPC-Web，所有写都在
  // 一条 POST /Write/channel 上复用，URL 里看不出具体文档路径，
  // 所以这里只统计「写请求次数 + HTTP 状态」，
  // 具体落到哪些集合一律以 Admin SDK 回读为准（见 assert_pass_path.py）。
  const writes = [];
  page.on('response', (res) => {
    const u = res.url();
    if (!u.includes('firestore.googleapis.com')) return;
    const m = res.request().method();
    if (m === 'GET') return;
    writes.push({ method: m, status: res.status(), url: u.split('?')[0] });
  });

  await page.goto('http://127.0.0.1:8099/', { waitUntil: 'domcontentloaded', timeout: 90000 });
  await sleep(3000);
  await page.evaluate(() => localStorage.clear());
  await page.reload({ waitUntil: 'networkidle2' });
  await sleep(7000);

  const sem = async () => {
    await page.evaluate(() => {
      const ph = document.querySelector('flt-semantics-placeholder');
      if (ph) ph.click();
    });
    await sleep(1200);
  };
  const texts = async () =>
    page.evaluate(() => {
      const h = document.querySelector('flt-semantics-host');
      return h
        ? Array.from(h.querySelectorAll('*'))
            .map((e) => (e.textContent || '').trim())
            .filter(Boolean)
            .filter((v, i, a) => a.indexOf(v) === i)
        : [];
    });
  const has = (t, re) => t.some((x) => re.test(x));
  const tap = async (needle, opts = {}) => {
    const box = await page.evaluate(
      (target, o) => {
        const h = document.querySelector('flt-semantics-host');
        if (!h) return null;
        const cands = Array.from(h.querySelectorAll('[role="button"]')).filter((e) => {
          const t = (e.textContent || '').trim();
          const r = e.getBoundingClientRect();
          if (r.width === 0 || r.height === 0) return false;
          if (o.below && r.y < o.below) return false;
          if (o.exact) return t.split('\n').every((s) => s.trim() === target);
          return t.includes(target);
        });
        if (!cands.length) return null;
        cands.sort((a, b) => a.getBoundingClientRect().y - b.getBoundingClientRect().y);
        const r = cands[0].getBoundingClientRect();
        return { x: r.x + r.width / 2, y: r.y + r.height / 2 };
      },
      needle,
      opts
    );
    if (!box) return null;
    await page.mouse.click(box.x, box.y);
    await sleep(opts.wait || 1200);
    await sem();
    return box;
  };

  // ---- 登录 ----
  await sem();
  const clicked = await tap('Continue with Apple', { wait: 4000 });
  log('P1 点击 Apple 登录', clicked !== null, clicked ? '已点击' : '找不到按钮');
  await sleep(2500);

  await tap('13', { wait: 800 });
  await tap('Continue', { exact: true, wait: 2500 });

  let t = await texts();
  if (has(t, /Allow/)) {
    for (let i = 0; i < 3; i++) {
      const ok = await tap('Allow', { exact: true, wait: 900 });
      if (!ok) break;
    }
    await tap('Continue', { exact: true, wait: 3000 });
    await sleep(2000);
  }
  await sem();
  t = await texts();
  const home = has(t, /Lv|Good (morning|afternoon|evening)/);
  log('P2 落到首页', home, t.filter((x) => x.length < 40).slice(0, 6).join(' / '));

  const uid = await page.evaluate(
    () => (localStorage.getItem('flutter.reachly.user_id') || '').replace(/^"|"$/g, '')
  );
  log('P3 拿到 Firebase uid', uid.length > 10, `uid=${uid}`);

  // ---- 发起通话并跑满 ----
  if (home) {
    await tap('Call now', {});
    await tap('Call now', { below: 500 });
    t = await texts();
    const inCall = has(t, /Connect/);
    log('P4 进入通话页', inCall, t.filter((x) => x.length < 40).slice(0, 6).join(' / '));

    if (inCall) {
      await tap('Connect', { wait: 2500 });
      console.log(`  通话中，跑满 ${CALL_SECONDS} 秒后挂断（达标，触发 settleCall）...`);
      // 分片等待并周期性输出进度，避免看起来卡死
      for (let done = 0; done < CALL_SECONDS; done += 40) {
        await sleep(Math.min(40, CALL_SECONDS - done) * 1000);
        process.stdout.write(`    ... ${Math.min(done + 40, CALL_SECONDS)}s\n`);
      }
      await tap('End', { wait: 5000 });
      t = await texts();
      const summary = has(t, /Call ended|Complete|Great|Quest|min|Ember|XP/i);
      log('P5 结算页出现', summary, t.filter((x) => x.length < 60).slice(0, 12).join(' / '));

      // 结算页可能还有 Continue / Claim 之类，点掉以让成就页/奖励页走完
      await tap('Continue', { exact: true, wait: 2500 });
      await tap('Claim', { exact: true, wait: 2000 });
      await tap('Done', { exact: true, wait: 2000 });
    } else {
      log('P4 进入通话页', false, '未进入通话页');
    }
  }

  await sleep(6000); // fire-and-forget 写入留时间

  console.log('\n===== Firestore 写请求 =====');
  const statuses = [...new Set(writes.map((w) => w.status))];
  console.log(`  总计 ${writes.length} 次写请求, HTTP ${statuses.join(',') || '无'}`);
  log('P6 云端写入发生', writes.length > 0, `${writes.length} 次`);
  log(
    'P7 写入全部成功',
    writes.length > 0 && writes.every((w) => w.status >= 200 && w.status < 300),
    statuses.join(',') || '无'
  );

  fs.writeFileSync(
    'pass_path_result.json',
    JSON.stringify({ uid, callSeconds: CALL_SECONDS, writes, errors, results }, null, 2)
  );

  await browser.close();
  console.log('\n===== RUNTIME ERRORS =====');
  console.log(errors.length ? errors.slice(0, 8).join('\n') : '(none)');
  console.log(`\nSCORE pass=${results.filter((r) => r.ok).length}/${results.length}`);
  console.log(`UID_FOR_ASSERT=${uid}`);
})();
