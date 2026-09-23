// 对照实验：pageerror 是环境噪音还是本次改动引入的。
// 冷启动（page.goto，全新加载）分别打开未改动页 / 改动页，统计各自的 pageerror。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const BASE = (process.argv[2] || 'http://127.0.0.1:8123').replace(/\/$/, '');
const S = (v) => JSON.stringify(v);

const FRIENDS = [{
  id: 'u_probe_friend', name: 'Probe Friend', bondLevel: 'close', bondScore: 260,
  status: 'online', avatarUrl: '', tags: [], lastCallAt: null,
  availableHint: 'Usually evenings', isFamily: false, totalCallCount: 12, activeSlots: '',
}];

const CASES = [
  ['未改动：/#/today', '#/today'],
  ['未改动：/#/friends', '#/friends'],
  ['未改动：/#/profile', '#/profile'],
  ['本次改动：/#/report?id=..&name=..',
    '#/report?id=u_probe_friend&name=' + encodeURIComponent('Probe Friend')],
  ['本次改动：/#/settings/blocked', '#/settings/blocked'],
];

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--disable-setuid-sandbox',
      '--proxy-server=http://127.0.0.1:7897',
      '--proxy-bypass-list=127.0.0.1;localhost', '--ignore-certificate-errors'],
  });

  for (const [label, hash] of CASES) {
    const page = await browser.newPage();
    await page.setViewport({ width: 430, height: 932 });
    const errs = [];
    page.on('pageerror', (e) => errs.push(String(e).slice(0, 80)));
    page.on('console', (m) => {
      if (m.type() === 'error') errs.push('console.error: ' + m.text().slice(0, 80));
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

    await page.goto(BASE + '/' + hash, { waitUntil: 'domcontentloaded', timeout: 180000 });
    await sleep(14000);
    console.log(`${label}\n   pageerror/console.error: ${errs.length} 条 ${JSON.stringify([...new Set(errs)].slice(0, 3))}`);
    await page.close();
  }

  await browser.close();
})();
