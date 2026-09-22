// 放大诊断：抓完整异常栈 + 所有网络请求，定位云端预览白屏原因。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const URL = process.argv[2] || 'https://reachly-app.app.workbuddy.host/';

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: [
      '--no-sandbox',
      '--disable-setuid-sandbox',
      '--proxy-server=http://127.0.0.1:7897',
      '--proxy-bypass-list=127.0.0.1;localhost',
      '--ignore-certificate-errors',
    ],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932, deviceScaleFactor: 2 });

  page.on('pageerror', (e) => console.log('[pageerror]', e.message, '\n  stack:', (e.stack || '').slice(0, 600)));
  page.on('console', (m) => console.log(`[console.${m.type()}]`, m.text().slice(0, 400)));
  const reqs = [];
  page.on('response', (r) => reqs.push(`${r.status()} ${r.url()}`));
  page.on('requestfailed', (r) => console.log('[requestfailed]', r.failure()?.errorText, r.url()));

  await page.goto(URL, { waitUntil: 'networkidle2', timeout: 120000 });
  await sleep(10000);

  console.log('\n=== 全部响应 ===');
  reqs.forEach((r) => console.log(' ', r));

  const state = await page.evaluate(() => ({
    flutterLoaded: typeof window._flutter !== 'undefined',
    hasBootstrap: !!document.querySelector('script[src*="flutter_bootstrap"]'),
    views: [...document.querySelectorAll('flutter-view, flt-glass-pane, flt-scene-host')].map(e => e.tagName),
    canvases: document.querySelectorAll('canvas').length,
    html: document.body.innerHTML.slice(0, 500),
  }));
  console.log('\n=== 页面状态 ===');
  console.log(JSON.stringify(state, null, 2));

  await browser.close();
})();
