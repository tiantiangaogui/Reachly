// 找出「在 Flutter 读取前写入 localStorage」的可靠时机。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
(async () => {
  const browser = await puppeteer.launch({ headless: 'new', args: ['--no-sandbox'] });
  const ctx = await browser.createBrowserContext();
  const page = await ctx.newPage();

  page.on('console', (m) => console.log('  [page]', m.text().slice(0, 120)));

  // 先访问一次站点，拿到 origin，再写 localStorage，然后 reload。
  await page.goto('http://127.0.0.1:8123/', { waitUntil: 'domcontentloaded', timeout: 90000 });
  const wrote = await page.evaluate(() => {
    try {
      localStorage.setItem('flutter.reachly.user_id', JSON.stringify('uid-probe-777'));
      return 'ok len=' + localStorage.length;
    } catch (e) { return 'ERR ' + e.message; }
  });
  console.log('写入结果:', wrote);

  const readBack = await page.evaluate(() => localStorage.getItem('flutter.reachly.user_id'));
  console.log('立即回读:', readBack);

  await page.reload({ waitUntil: 'domcontentloaded' });
  await new Promise((r) => setTimeout(r, 2500));
  const afterReload = await page.evaluate(() => localStorage.getItem('flutter.reachly.user_id'));
  console.log('reload 后仍在:', afterReload);

  // 关键：确认应用启动后有没有被覆盖
  await new Promise((r) => setTimeout(r, 8000));
  const afterBoot = await page.evaluate(() => {
    const out = {};
    for (let i = 0; i < localStorage.length; i++) {
      const k = localStorage.key(i);
      if (/user_id|signed_in/.test(k)) out[k] = localStorage.getItem(k);
    }
    return out;
  });
  console.log('启动后:', JSON.stringify(afterBoot));
  await browser.close();
})().catch((e) => { console.error('FATAL', e); process.exit(1); });
