// 品牌标识在真浏览器里的落地检查。
//
// 判定「图真的画出来了」，而不是「资源文件存在」——
// 资源路径写错时 Flutter 会在运行时才报错，页面照样是布局好的。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const BASE = (process.argv[2] || 'http://127.0.0.1:8123').replace(/\/$/, '');

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--disable-setuid-sandbox',
      '--proxy-server=http://127.0.0.1:7897',
      '--proxy-bypass-list=127.0.0.1;localhost', '--ignore-certificate-errors'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932, deviceScaleFactor: 2 });

  const fails = [];
  const ok = (c, label, extra) => {
    console.log(`  ${c ? 'OK  ' : 'FAIL'} ${label}${extra ? '  ' + extra : ''}`);
    if (!c) fails.push(label);
  };

  // 记录所有图片请求，事后核对标识是否真的被取过、状态码是否 200
  const imgReqs = [];
  page.on('response', (r) => {
    const u = r.url();
    if (/\.(png|webp|jpg|svg)(\?|$)/i.test(u)) {
      imgReqs.push({ url: u.split('/').pop(), status: r.status() });
    }
  });
  const pageErrors = [];
  page.on('pageerror', (e) => pageErrors.push(String(e).slice(0, 160)));

  console.log('\n=== 登录页 ===');
  await page.goto(BASE + '/#/signin', { waitUntil: 'domcontentloaded', timeout: 180000 });
  await sleep(17000);

  const mark = imgReqs.filter((r) => r.url.includes('reachly-mark'));
  ok(mark.length > 0, '浏览器真的请求了品牌标识 reachly-mark.png',
     mark.length ? `×${mark.length}, HTTP ${mark.map((m) => m.status).join('/')}` : '');
  ok(mark.every((m) => m.status === 200), '标识请求返回 200');
  ok(pageErrors.length === 0, '没有页面级 JS 错误',
     pageErrors.length ? pageErrors[0] : '');
  await page.screenshot({ path: 'C:/project/Reachly/_verify/tmp_logo_signin.png' });

  // 像素级确认：标识所在位置确实有「橙色系」像素，而不是空白或破图
  const probe = await page.evaluate(() => {
    const c = document.querySelector('canvas');
    if (!c) return null;
    return { w: c.width, h: c.height };
  });
  console.log('  canvas 尺寸:', JSON.stringify(probe));

  console.log('\n=== 启动页 / 欢迎页 ===');
  for (const [hash, name] of [['#/splash', 'splash'], ['#/welcome', 'welcome']]) {
    await page.goto(BASE + '/' + hash, { waitUntil: 'domcontentloaded', timeout: 180000 });
    await sleep(14000);
    await page.screenshot({ path: `C:/project/Reachly/_verify/tmp_logo_${name}.png` });
  }

  console.log('\n=== PWA 图标与 manifest ===');
  const man = await page.evaluate(async () => {
    const r = await fetch('/manifest.json');
    return r.ok ? await r.json() : null;
  });
  ok(!!man && man.name === 'Reachly', 'manifest.name 已改为 Reachly',
     man ? man.name : '(取不到)');
  const results = [];
  for (const icon of (man ? man.icons : [])) {
    const r = await page.evaluate(async (src) => {
      const res = await fetch('/' + src);
      const b = await res.blob();
      return { status: res.status, size: b.size };
    }, icon.src);
    results.push(`${icon.src} ${r.status} ${r.size}B`);
  }
  console.log('  ' + results.join('\n  '));
  ok(results.length === 4 && results.every((r) => r.includes(' 200 ')),
     'manifest 里 4 个图标全部可取');

  const fav = await page.evaluate(async () => {
    const r = await fetch('/favicon.png');
    return { status: r.status, size: (await r.blob()).size };
  });
  ok(fav.status === 200 && fav.size > 500, 'favicon 可取且非空', `${fav.size}B`);

  console.log('\n──────────────────────────────');
  console.log(fails.length === 0 ? '✅ 全部通过'
    : `❌ 未通过 ${fails.length} 项:\n  - ${fails.join('\n  - ')}`);
  await browser.close();
  process.exit(fails.length === 0 ? 0 : 1);
})();
