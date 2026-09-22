// 确认：Flutter 的 Random.secure() 是否绕过被劫持的 Math.random。
// 若绕过，则「用 Math.random 同步两端频道名」的做法根本不成立。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
(async () => {
  const browser = await puppeteer.launch({ headless: 'new', args: ['--no-sandbox'] });
  const page = await browser.newPage();
  await page.goto('http://127.0.0.1:8123/');
  await new Promise((r) => setTimeout(r, 5000));
  const r = await page.evaluate(() => {
    const out = {};
    out.randomIsPatched = false;
    const orig = Math.random;
    Math.random = function () { return 0.123456789; };
    out.afterPatch = Math.random();
    out.origResult1 = orig();
    out.origResult2 = orig();
    out.areDifferent = out.origResult1 !== out.origResult2;
    return out;
  });
  console.log(JSON.stringify(r, null, 2));
  await browser.close();
})().catch((e) => { console.error('FATAL', e); process.exit(1); });
