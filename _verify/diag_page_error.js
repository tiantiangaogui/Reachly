// 判定「Error: Error」是不是本轮改动引入的。
//
// 思路：本脚本的合成状态是「signed_in=true + 编造的 user_id」，
// 而 main() 会做匿名登录 → 云端同步。用编造的 uid 去写 Firestore 会被
// 规则拒绝，fire-and-forget 的写入就会变成一个未捕获错误。
// 若把好友列表换成空数组（不触发 pushFriends）后错误仍在，
// 说明它与好友/Bond 这条链路无关。
//
// 用法：node diag_page_error.js <serverUrl> <friendsJson | "empty">
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const BASE = (process.argv[2] || 'http://127.0.0.1:8123').replace(/\/$/, '');
const MODE = process.argv[3] || 'empty';

const S = (v) => JSON.stringify(v);
const FRIENDS = MODE === 'empty' ? [] : [
  { id: 'probe-best', name: 'Bestie', bondLevel: 'bestFriend', bondScore: 124,
    status: 'available', avatarUrl: '', tags: [], lastCallAt: null,
    availableHint: '', isFamily: false, totalCallCount: 62 },
];

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--disable-setuid-sandbox',
      '--proxy-server=http://127.0.0.1:7897',
      '--proxy-bypass-list=127.0.0.1;localhost', '--ignore-certificate-errors'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932 });
  const errs = [];
  page.on('pageerror', (e) => errs.push(String(e && e.stack ? e.stack : e).slice(0, 400)));
  page.on('console', (m) => { if (m.type() === 'error') errs.push('[console] ' + m.text().slice(0, 240)); });

  await page.evaluateOnNewDocument((friendsJson, displayName, userId, termsVer) => {
    localStorage.setItem('flutter.reachly.signed_in', 'true');
    localStorage.setItem('flutter.reachly.age_verified', 'true');
    localStorage.setItem('flutter.reachly.permissions_done', 'true');
    localStorage.setItem('flutter.reachly.display_name', displayName);
    localStorage.setItem('flutter.reachly.user_id', userId);
    localStorage.setItem('flutter.reachly.terms_version', termsVer);
    localStorage.setItem('flutter.reachly.friends', JSON.stringify(friendsJson));
  }, JSON.stringify(FRIENDS), S('Tester'), S('probe-user-1'), S('1.0'));

  await page.goto(BASE + '/#/today', { waitUntil: 'domcontentloaded', timeout: 180000 });
  await sleep(20000);

  console.log(`MODE=${MODE}  friends=${FRIENDS.length}`);
  console.log('捕获到的异常/错误数:', errs.length);
  errs.slice(0, 6).forEach((e, i) => console.log(`  [${i}] ${e.split('\n')[0]}`));
  await browser.close();
})();
