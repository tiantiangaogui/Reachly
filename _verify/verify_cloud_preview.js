// 验证云端预览链接能真正启动应用（不是只返回 200 的白页）。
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

  const errors = [];
  page.on('pageerror', (e) => errors.push('pageerror: ' + e.message));
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push('console: ' + m.text());
  });
  const failed = [];
  page.on('requestfailed', (r) => failed.push(`${r.failure()?.errorText} ${r.url()}`));
  page.on('response', (r) => {
    if (r.status() >= 400) failed.push(`HTTP ${r.status()} ${r.url()}`);
  });

  console.log('打开', URL);
  const resp = await page.goto(URL, { waitUntil: 'domcontentloaded', timeout: 120000 });
  console.log('HTTP', resp.status());
  await sleep(9000);

  // Flutter 渲染后，DOM 里应有 flutter-view / flt-glass-pane
  const dom = await page.evaluate(() => ({
    title: document.title,
    hasFlutterView: !!document.querySelector('flutter-view, flt-glass-pane, flt-scene-host'),
    canvasCount: document.querySelectorAll('canvas').length,
    bodyText: (document.body.innerText || '').slice(0, 200),
  }));
  console.log('DOM:', JSON.stringify(dom));

  // 截图留证
  await page.screenshot({ path: 'cloud_preview.png' });

  // 打开无障碍树，读真实文本（Canvas 渲染下唯一可靠的取文本方式）
  await page.evaluate(() => {
    const ph = document.querySelector('flt-semantics-placeholder');
    if (ph) ph.click();
  });
  await sleep(1500);
  const texts = await page.evaluate(() => {
    const h = document.querySelector('flt-semantics-host');
    return h
      ? Array.from(h.querySelectorAll('*'))
          .map((e) => (e.textContent || '').trim())
          .filter(Boolean)
          .filter((v, i, a) => a.indexOf(v) === i)
      : [];
  });
  console.log('页面文本:', texts.filter((x) => x.length < 60).slice(0, 12).join(' / '));

  await browser.close();

  const ok = dom.hasFlutterView && dom.canvasCount > 0 && errors.length === 0;
  console.log('\n=== 运行时错误 ===');
  console.log(errors.length ? errors.slice(0, 6).join('\n') : '(none)');
  console.log('\n=== 失败请求 ===');
  console.log(failed.length ? failed.slice(0, 8).join('\n') : '(none)');
  console.log(`\nSCORE ${ok ? 'PASS' : 'FAIL'} | flutter渲染=${dom.hasFlutterView} canvas=${dom.canvasCount} 错误=${errors.length}`);
  process.exit(ok ? 0 : 1);
})();
