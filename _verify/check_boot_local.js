const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const fs = require('fs');

const URL = process.env.TARGET_URL || 'http://127.0.0.1:8099/';
const TAG = process.env.TAG || 'local';

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: [
      '--no-sandbox',
      '--disable-setuid-sandbox',
      '--ignore-certificate-errors',
      '--proxy-server=http://127.0.0.1:7897',
      '--proxy-bypass-list=127.0.0.1;localhost',
    ],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 421, height: 932, deviceScaleFactor: 2 });

  // Hook BEFORE page scripts run — this is what exposed the real error last time.
  await page.evaluateOnNewDocument(() => {
    window.__errs = [];
    window.addEventListener('error', (e) => {
      window.__errs.push({
        msg: e.message,
        name: e.error && e.error.name,
        file: e.filename,
        line: e.lineno,
        col: e.colno,
        toString: e.error ? String(e.error) : '',
      });
    });
    window.addEventListener('unhandledrejection', (e) => {
      window.__errs.push({
        msg: 'unhandledrejection',
        toString: e.reason ? String(e.reason) : String(e),
      });
    });
  });

  const pageErrors = [];
  page.on('pageerror', (e) => pageErrors.push(String(e.message || e)));
  const failedReqs = [];
  page.on('requestfailed', (r) => failedReqs.push(r.url() + ' :: ' + (r.failure() || {}).errorText));

  await page.goto(URL, { waitUntil: 'networkidle2', timeout: 90000 });
  await new Promise((r) => setTimeout(r, 6000));

  const errs = await page.evaluate(() => window.__errs || []);

  const dom = await page.evaluate(() => {
    const q = (s) => document.querySelectorAll(s).length;
    return {
      flutterView: q('flutter-view'),
      glassPane: q('flt-glass-pane'),
      sceneHost: q('flt-scene-host'),
      canvas: q('canvas'),
      semanticsPlaceholder: q('flt-semantics-placeholder'),
      bodyChildCount: document.body ? document.body.childElementCount : -1,
      title: document.title,
    };
  });

  // Activate the semantics tree so we can read real text (canvas hides it otherwise).
  await page.evaluate(() => {
    const p = document.querySelector('flt-semantics-placeholder');
    if (p) p.click();
  });
  await new Promise((r) => setTimeout(r, 2500));
  const semanticsText = await page.evaluate(() => {
    const root = document.querySelector('flt-semantics');
    return (root ? root.innerText : document.body.innerText || '')
      .replace(/\s+/g, ' ')
      .trim()
      .slice(0, 1200);
  });

  const ls = await page.evaluate(() => {
    const o = {};
    for (let i = 0; i < localStorage.length; i++) {
      const k = localStorage.key(i);
      o[k] = String(localStorage.getItem(k)).slice(0, 120);
    }
    return o;
  });

  const shot = `C:/project/Reachly/_verify/boot_${TAG}.png`;
  await page.screenshot({ path: shot, fullPage: false });

  const rendered = (dom.canvas > 0 || dom.glassPane > 0 || dom.sceneHost > 0) &&
    errs.length === 0 && pageErrors.length === 0;

  const report = {
    url: URL,
    PASS: rendered,
    dom,
    runtimeErrors: errs,
    pageErrors,
    failedRequests: failedReqs,
    semanticsText,
    localStorageKeys: Object.keys(ls),
    localStorage: ls,
    screenshot: shot,
  };
  fs.writeFileSync(`C:/project/Reachly/_verify/boot_${TAG}.json`, JSON.stringify(report, null, 2));
  console.log(JSON.stringify(report, null, 2));

  await browser.close();
})().catch((e) => {
  console.error('FATAL', e);
  process.exit(1);
});
