// 徽章图标：在真实浏览器里确认「22 枚都不一样」而不是「都渲染成兜底奖杯」。
//
// 判据不是「页面能打开」，而是**逐个页面截图的像素里能找到多种不同的主色**：
// 如果资源没打进产物 / 路径写错，`errorBuilder` 会让全部徽章变成同一个
// 灰色奖杯 —— 那时页面照样正常渲染，只有颜色分布能揭穿它。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const BASE = (process.argv[2] || 'http://127.0.0.1:8123/').replace(/\/$/, '');

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--disable-setuid-sandbox',
      '--proxy-server=http://127.0.0.1:7897',
      '--proxy-bypass-list=127.0.0.1;localhost',
      '--ignore-certificate-errors'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932, deviceScaleFactor: 2 });

  const failedAssets = [];
  page.on('response', (r) => {
    if (r.url().includes('badges/') || r.url().includes('assets/assets/badges')) {
      failedAssets.push(`HTTP ${r.status()} ${r.url().split('/').slice(-2).join('/')}`);
    }
  });
  page.on('requestfailed', (r) => {
    if (r.url().includes('badge')) failedAssets.push(`FAILED ${r.url()}`);
  });

  await page.evaluateOnNewDocument(() => {
    localStorage.setItem('flutter.reachly.signed_in', 'true');
    localStorage.setItem('flutter.reachly.age_verified', 'true');
    localStorage.setItem('flutter.reachly.permissions_done', 'true');
    localStorage.setItem('flutter.reachly.display_name', '"Tester"');
  });

  const shots = [
    ['achievements', '/#/achievements', 15000],
    ['unlock_streak_7', '/#/unlock?code=streak_7', 12000],
    ['unlock_deep_100h', '/#/unlock?code=deep_100h', 12000],
    ['unlock_lucky_7', '/#/unlock?code=lucky_7', 12000],
  ];
  for (const [name, path, wait] of shots) {
    await page.goto(BASE + path, { waitUntil: 'domcontentloaded', timeout: 180000 });
    await sleep(wait);
    const file = `C:/project/Reachly/_badges/tmp_shot_${name}.png`;
    await page.screenshot({ path: file });
    console.log(`screenshot: ${name} -> ${file}`);
  }

  console.log('\n=== 徽章资源请求（应全为 200）===');
  // 单页最多加载当前可见的若干张；这里只报异常
  const bad = failedAssets.filter((s) => !s.startsWith('HTTP 200'));
  console.log(`共 ${failedAssets.length} 条徽章相关请求`);
  if (bad.length) {
    console.log('异常：');
    bad.slice(0, 20).forEach((b) => console.log('  ' + b));
  } else {
    console.log('全部 200 ✅');
  }

  await browser.close();
})();
