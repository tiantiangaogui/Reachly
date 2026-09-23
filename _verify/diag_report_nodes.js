// 诊断：举报页在无障碍树里长什么样、哪一层才是可点节点。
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
  page.on('pageerror', (e) => console.log('PAGEERROR', String(e).slice(0, 200)));

  await page.evaluateOnNewDocument((name, uid, friends) => {
    localStorage.setItem('flutter.reachly.signed_in', 'true');
    localStorage.setItem('flutter.reachly.age_verified', 'true');
    localStorage.setItem('flutter.reachly.permissions_done', 'true');
    localStorage.setItem('flutter.reachly.display_name', name);
    localStorage.setItem('flutter.reachly.user_id', uid);
    localStorage.setItem('flutter.reachly.terms_version', '"1.0"');
    localStorage.setItem('flutter.reachly.friends', JSON.stringify(friends));
  }, S('Probe User'), S('u_probe_self'), JSON.stringify(FRIENDS));

  await page.goto(BASE + '/#/report?id=u_probe_friend&name=' + encodeURIComponent('Probe Friend'),
    { waitUntil: 'domcontentloaded', timeout: 180000 });
  await sleep(15000);
  await page.evaluate(() => {
    const ph = document.querySelector('flt-semantics-placeholder');
    if (ph) ph.click();
  });
  await sleep(1500);

  const dump = await page.evaluate(() => {
    const out = [];
    document.querySelectorAll('flt-semantics').forEach((el) => {
      const r = el.getBoundingClientRect();
      const t = (el.textContent || '').trim();
      out.push({
        role: el.getAttribute('role'),
        own: (el.children.length === 0 ? t : '').slice(0, 40),
        all: t.slice(0, 40),
        rect: [Math.round(r.x), Math.round(r.y), Math.round(r.width), Math.round(r.height)],
        pe: getComputedStyle(el).pointerEvents,
      });
    });
    return out;
  });
  console.log('=== 无障碍树（role / 自身文本 / 全部文本 / rect / pointer-events）===');
  dump.forEach((d) => console.log(JSON.stringify(d)));
  console.log('总数:', dump.length);

  const raw = await page.evaluate(() => {
    const keys = Object.keys(localStorage).filter((k) => k.includes('reachly'));
    return keys.map((k) => [k, String(localStorage.getItem(k)).slice(0, 60)]);
  });
  console.log('=== localStorage（reachly.*）===');
  raw.forEach((kv) => console.log(kv[0], '=', kv[1]));

  await browser.close();
})();
