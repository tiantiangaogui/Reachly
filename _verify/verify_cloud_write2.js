// 验证 Firestore 云端写入 —— 走真实登录 + 真实通话结算，检查数据是否落库。
//
// 为什么要走通话：首页是纯读的，不触发任何写路径。只有结算（settleCall）
// 才会写 stats / quest_progress / call_records / counters / achievements。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const fs = require('fs');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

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

  // 抓 Firestore 写请求（POST=create / PATCH=update）
  const writes = [];
  page.on('response', (res) => {
    const u = res.url();
    if (!u.includes('firestore.googleapis.com')) return;
    const m = res.request().method();
    if (m === 'GET') return;
    writes.push({
      method: m,
      status: res.status(),
      path: (u.split('/documents/')[1] || u).split('?')[0],
    });
  });

  await page.goto('http://127.0.0.1:8099/', { waitUntil: 'domcontentloaded', timeout: 90000 });
  await sleep(3000);
  // 真清空，走完整注册流程（含匿名登录）
  await page.evaluate(() => localStorage.clear());
  await page.reload({ waitUntil: 'networkidle2' });
  await sleep(7000);

  const sem = async () => {
    await page.evaluate(() => {
      const ph = document.querySelector('flt-semantics-placeholder');
      if (ph) ph.click();
    });
    await sleep(1300);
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
    await sleep(opts.wait || 1300);
    await sem();
    return box;
  };

  // ---- 真实登录 ----
  await sem();
  let t = await texts();
  console.log('初始页:', t.filter((x) => x.length < 40).slice(0, 6).join(' / '));

  const clicked = await tap('Continue with Apple', { wait: 4000 });
  log('L1 点击 Apple 登录', clicked !== null, clicked ? '已点击' : '找不到按钮');

  await sleep(3000);
  t = await texts();
  const ageGate = has(t, /13|older|age/i);
  log('L2 进入年龄门', ageGate, t.filter((x) => x.length < 50).slice(0, 8).join(' / '));

  // 年龄门：勾选 13+ 再 Continue
  await tap('13', { wait: 800 });
  await tap('Continue', { exact: true, wait: 2500 });
  t = await texts();
  const perms = has(t, /camera|microphone|Allow|permission/i);
  log('L3 进入权限页', perms, t.filter((x) => x.length < 50).slice(0, 8).join(' / '));

  if (perms) {
    // 权限页有 3 个 Allow（camera / microphone / notifications），
    // 必须逐个点完 —— 只点一个的话 Continue 按钮是禁用的。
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
  log('L4 落到首页', home, t.filter((x) => x.length < 40).slice(0, 8).join(' / '));

  // ---- 检查登录后的 uid ----
  const uid = await page.evaluate(
    () => localStorage.getItem('flutter.reachly.user_id') || ''
  );
  log('L5 拿到 Firebase uid', uid.length > 10, `uid=${uid}`);

  const authKeys = await page.evaluate(() =>
    Object.keys(localStorage).filter((k) => k.includes('firebase:authUser'))
  );
  log('L6 Firebase Auth 持久化', authKeys.length > 0, authKeys.join(', '));

  // ---- 走通话结算，触发写路径 ----
  if (home) {
    await tap('Call now', {});
    await tap('Call now', { below: 500 });
    t = await texts();
    const inCall = has(t, /Connect/);
    if (inCall) {
      await tap('Connect', { wait: 2500 });
      console.log('  通话中，等 20 秒后挂断（不达标，触发 logFailedCall 写路径）...');
      await sleep(20000);
      await tap('End', { wait: 4000 });
      t = await texts();
      log('L7 结算页出现', has(t, /Call ended|Quest|min/i),
          t.filter((x) => x.length < 50).slice(0, 10).join(' / '));
    } else {
      log('L7 结算页出现', false, '未进入通话页');
    }
  }

  await sleep(4000); // 给 fire-and-forget 的云端写入留时间

  // ---- 汇总 ----
  console.log('\n===== Firestore 写请求 =====');
  const byPath = {};
  writes.forEach((w) => {
    const key = w.path.split('/').slice(-2).join('/');
    byPath[key] = byPath[key] || { count: 0, statuses: [] };
    byPath[key].count++;
    byPath[key].statuses.push(w.status);
  });
  Object.entries(byPath).forEach(([k, v]) =>
    console.log(`  ${k} → ${v.count} 次, HTTP ${[...new Set(v.statuses)].join(',')}`)
  );
  console.log(`  总计 ${writes.length} 次写请求`);
  writes.slice(0, 15).forEach((w) => console.log(`    ${w.method} ${w.status} ${w.path}`));

  log('L8 云端写入发生', writes.length > 0, `${writes.length} 次写请求`);
  log(
    'L9 写入全部成功',
    writes.length > 0 && writes.every((w) => w.status >= 200 && w.status < 300),
    writes.length ? [...new Set(writes.map((w) => w.status))].join(',') : '无请求'
  );

  fs.writeFileSync(
    'cloud_write_result.json',
    JSON.stringify({ uid, writes, errors, results }, null, 2)
  );

  await browser.close();
  console.log('\n===== RUNTIME ERRORS =====');
  console.log(errors.length ? errors.slice(0, 8).join('\n') : '(none)');
  console.log(`\nSCORE pass=${results.filter((r) => r.ok).length}/${results.length}`);
})();
