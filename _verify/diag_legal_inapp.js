// 验证应用内的法律文本页已无中文。
//
// ⚠️ 长文档的语义树**只镜像可见部分**，必须边滚边收集 ——
// 只读首屏的话，结尾章节里的中文会被漏掉（本项目记过这条）。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const BASE = (process.argv[2] || 'http://127.0.0.1:8123').replace(/\/$/, '');
const S = (v) => JSON.stringify(v);

const CJK = /[\u3000-\u303f\u3400-\u4dbf\u4e00-\u9fff\uff00-\uffef]/;

async function collectText(page) {
  const seen = new Set();
  for (let i = 0; i < 25; i++) {
    const items = await page.evaluate(() => {
      const out = [];
      document.querySelectorAll('flt-semantics').forEach((el) => {
        const r = el.getBoundingClientRect();
        if (r.width === 0 || r.height === 0) return;
        const t = ((el.textContent || '').trim()) || (el.getAttribute('aria-label') || '');
        if (t) out.push(t);
      });
      return out;
    });
    items.forEach((t) => seen.add(t));
    const before = await page.evaluate(() => window.scrollY);
    await page.mouse.wheel({ deltaY: 900 });
    await sleep(700);
    const after = await page.evaluate(() => window.scrollY);
    if (after === before && i > 2) break;
  }
  return Array.from(seen).join(' ');
}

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
  for (const [hash, label] of [['#/settings/privacy-policy', 'Privacy Policy'],
                               ['#/settings/terms', 'Terms of Service']]) {
    await page.evaluate((h) => { location.hash = h; }, hash);
    await sleep(3000);
    const text = await collectText(page);
    const hits = text.match(new RegExp(CJK.source, 'g')) || [];
    bad += hits.length;
    console.log(`  ${label}: 收集 ${text.length} 字符，中文 ${hits.length} 处 `
      + (hits.length ? `→ ${Array.from(new Set(hits)).join('')}` : '✅'));
    const tail = text.slice(-160);
    console.log(`     结尾片段: ${JSON.stringify(tail)}`);
  }
  await browser.close();
  console.log(bad === 0 ? '\n✅ 应用内两页均无中文' : `\n❌ 仍有 ${bad} 处中文`);
  process.exitCode = bad === 0 ? 0 : 1;
})();
