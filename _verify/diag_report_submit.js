// 逐步骤诊断举报提交：每一步都 dump 页面文本 + localStorage + 异常。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const BASE = (process.argv[2] || 'http://127.0.0.1:8123').replace(/\/$/, '');
const S = (v) => JSON.stringify(v);

const FRIENDS = [{
  id: 'u_probe_friend', name: 'Probe Friend', bondLevel: 'close', bondScore: 260,
  status: 'online', avatarUrl: '', tags: [], lastCallAt: null,
  availableHint: 'Usually evenings', isFamily: false, totalCallCount: 12, activeSlots: '',
}];

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--disable-setuid-sandbox',
      '--proxy-server=http://127.0.0.1:7897',
      '--proxy-bypass-list=127.0.0.1;localhost', '--ignore-certificate-errors'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932 });
  page.on('pageerror', (e) => console.log('  [pageerror]', String(e).slice(0, 300)));
  page.on('console', (m) => {
    const t = m.text();
    if (/error|Error|exception|Failed/i.test(t)) console.log('  [console]', t.slice(0, 220));
  });

  await page.evaluateOnNewDocument((name, uid, friends) => {
    localStorage.setItem('flutter.reachly.signed_in', 'true');
    localStorage.setItem('flutter.reachly.age_verified', 'true');
    localStorage.setItem('flutter.reachly.permissions_done', 'true');
    localStorage.setItem('flutter.reachly.display_name', name);
    localStorage.setItem('flutter.reachly.user_id', uid);
    localStorage.setItem('flutter.reachly.terms_version', '"1.0"');
    localStorage.setItem('flutter.reachly.friends', JSON.stringify(friends));
  }, S('Probe User'), S('u_probe_self'), JSON.stringify(FRIENDS));

  const btn = async (needle) => page.evaluate((needle) => {
    const nodes = Array.from(document.querySelectorAll('flt-semantics'));
    const hit = nodes.find((el) => el.getAttribute('role') &&
      ((el.textContent || '').trim()) === needle);
    if (!hit) return null;
    const r = hit.getBoundingClientRect();
    return { x: r.x + r.width / 2, y: r.y + r.height / 2, label: (hit.textContent || '').trim().slice(0, 30) };
  }, needle);

  const state = async (tag) => {
    const texts = await page.evaluate(() => {
      const out = [];
      document.querySelectorAll('flt-semantics').forEach((el) => {
        const r = el.getBoundingClientRect();
        if (r.width === 0) return;
        const t = (el.textContent || '').trim();
        if (t && el.children.length === 0) out.push(t.slice(0, 50));
      });
      return out;
    });
    const ls = await page.evaluate(() => {
      const raw = localStorage.getItem('flutter.reachly.reports');
      return raw === null ? 'NULL(未写入)' : String(raw).slice(0, 200);
    });
    console.log(`--- ${tag} ---`);
    console.log('  屏幕文本:', JSON.stringify(texts.slice(0, 12)));
    console.log('  reports 键:', ls);
  };

  console.log('步骤 1：直达举报页（带 id/name 参数）');
  await page.goto(BASE + '/#/report?id=u_probe_friend&name=' + encodeURIComponent('Probe Friend'),
    { waitUntil: 'domcontentloaded', timeout: 180000 });
  await sleep(15000);
  await page.evaluate(() => {
    const ph = document.querySelector('flt-semantics-placeholder');
    if (ph) ph.click();
  });
  await sleep(1500);
  await state('初始');

  console.log('步骤 2：点原因「Harassment or bullying」');
  const b1 = await btn('Harassment or bullying');
  console.log('  命中按钮:', JSON.stringify(b1));
  if (b1) { await page.mouse.click(b1.x, b1.y); await sleep(1500); }
  await state('点了原因之后');

  console.log('步骤 3：点「Submit report」');
  const b2 = await btn('Submit report\nSubmit report') || await btn('Submit report');
  console.log('  命中按钮:', JSON.stringify(b2));
  if (b2) { await page.mouse.click(b2.x, b2.y); await sleep(3000); }
  await state('提交之后');

  await page.screenshot({ path: '_verify/diag_report_after_submit.png' });
  await browser.close();
})();
