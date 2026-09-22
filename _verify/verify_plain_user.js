const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');

// 模拟真实用户：不清缓存、不加查询串，直接从首页地址访问。
(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--disable-setuid-sandbox', '--ignore-certificate-errors',
           '--proxy-server=http://127.0.0.1:7897', '--proxy-bypass-list=127.0.0.1;localhost'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 421, height: 932, deviceScaleFactor: 2 });
  // 刻意不清缓存

  await page.evaluateOnNewDocument(() => {
    window.__errs = [];
    window.addEventListener('error', (e) => window.__errs.push(String(e.error || e.message)));
    window.addEventListener('unhandledrejection', (e) => window.__errs.push(String(e.reason)));
  });

  await page.goto('https://reachly-app.app.workbuddy.host/', { waitUntil: 'networkidle2', timeout: 90000 });
  await new Promise((r) => setTimeout(r, 7000));

  await page.evaluate(() => {
    const p = document.querySelector('flt-semantics-placeholder');
    if (p) p.click();
  });
  await new Promise((r) => setTimeout(r, 2500));

  const result = await page.evaluate(() => {
    const root = document.querySelector('flt-semantics');
    const text = (root ? root.innerText : document.body.innerText || '').replace(/\s+/g, ' ').trim();
    return {
      errs: window.__errs || [],
      text: text.slice(0, 400),
      glassPane: document.querySelectorAll('flt-glass-pane').length,
      title: document.title,
    };
  });

  await page.screenshot({ path: 'C:/project/Reachly/_verify/cloud_plainuser.png' });

  const ok = result.errs.length === 0 && result.text.includes('Reachly') &&
             result.text.includes('Continue with Apple') && result.glassPane > 0;
  console.log(JSON.stringify({ plainLoadPASS: ok, title: result.title,
    glassPane: result.glassPane, errors: result.errs, text: result.text }, null, 2));
  await browser.close();
})().catch((e) => { console.error('FATAL', e); process.exit(1); });
