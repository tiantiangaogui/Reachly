// 路由冒烟：逐条访问，确认渲染的是目标页面而不是 NotFoundPage。
//
// 起因：`router.dart` 的「设置子页」整块被重写过（含一次误删后重建），
// 而单测只查源码文本、查不出「路由指向了错误的页面」。
// 这里用真浏览器逐条走一遍 —— 唯一能证明「点进去是这个页面」的方式。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const BASE = (process.argv[2] || 'http://127.0.0.1:8123').replace(/\/$/, '');
const S = (v) => JSON.stringify(v);

// [hash, 期望在语义树里出现的关键词, 说明]
const ROUTES = [
  ['#/settings', 'Preferences', '设置首页'],
  ['#/settings/availability', 'Mornings', '活跃时间'],
  ['#/settings/privacy', 'What we collect', '隐私与数据'],
  ['#/settings/delete', 'Delete', '删除账号'],
  ['#/settings/blocked', 'Blocked', '已屏蔽'],
  ['#/settings/support', 'support', '支持'],
  ['#/settings/terms', 'Terms of Service', '用户协议'],
  ['#/settings/privacy-policy', 'Privacy Policy', '隐私政策'],
  ['#/report', 'happened', '举报'],
  ['#/calls', 'Recent', '通话中心'],
  ['#/today', 'Weekly Progress', '首页'],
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
  await page.evaluateOnNewDocument((name, uid) => {
    localStorage.setItem('flutter.reachly.signed_in', 'true');
    localStorage.setItem('flutter.reachly.age_verified', 'true');
    localStorage.setItem('flutter.reachly.permissions_done', 'true');
    localStorage.setItem('flutter.reachly.display_name', name);
    localStorage.setItem('flutter.reachly.user_id', uid);
    localStorage.setItem('flutter.reachly.terms_version', '"1.0"');
  }, S('Tester'), S('probe-user-1'));

  await page.goto(BASE + '/#/today', { waitUntil: 'domcontentloaded', timeout: 180000 });
  await sleep(17000);
  await page.evaluate(() => {
    const p = document.querySelector('flt-semantics-placeholder');
    if (p) p.click();
  });
  await sleep(2000);

  let bad = 0;
  for (const [hash, expect, label] of ROUTES) {
    await page.evaluate((h) => { location.hash = h; }, hash);
    await sleep(2600);
    const text = await page.evaluate(() => {
      const out = [];
      document.querySelectorAll('flt-semantics').forEach((el) => {
        const r = el.getBoundingClientRect();
        if (r.width === 0 || r.height === 0) return;
        const t = ((el.textContent || '').trim()) || (el.getAttribute('aria-label') || '');
        if (t) out.push(t);
      });
      return out.join(' | ');
    });
    // ⚠️ 两个坑（都踩过）：
    //   ① `SectionLabel` 会**转成大写**渲染（原型要求 uppercase），
    //      所以「Preferences」在语义树里是「PREFERENCES」—— 必须忽略大小写；
    //   ② 别用「not found / lost」这种泛词判 NotFound：Terms 正文里
    //      真的出现过 `lost`（财务条款），会造成假失败。
    //      用 NotFoundPage 自己的文案。
    const notFound = /took a walk|not part of Reachly/i.test(text);
    const ok = text.toLowerCase().includes(expect.toLowerCase()) && !notFound;
    if (!ok) bad++;
    console.log(`  ${ok ? '✅' : '❌'} ${hash.padEnd(28)} ${label.padEnd(10)} `
      + (ok ? `命中「${expect}」` : `未命中「${expect}」${notFound ? ' ← 疑似 NotFound' : ''}`));
    if (!ok) console.log(`      实际: ${text.slice(0, 150)}`);
  }

  await browser.close();
  console.log(bad === 0 ? '\n✅ 全部路由渲染正确' : `\n❌ ${bad} 条路由异常`);
  process.exitCode = bad === 0 ? 0 : 1;
})();
