// 用未捕获异常钩子 + 反混淆堆栈，定位 release 构建下的真实错误。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const URL = process.argv[2] || 'https://reachly-app.app.workbuddy.host/';

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: [
      '--no-sandbox', '--disable-setuid-sandbox',
      '--proxy-server=http://127.0.0.1:7897',
      '--proxy-bypass-list=127.0.0.1;localhost',
      '--ignore-certificate-errors',
    ],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932 });

  // 在页面脚本前注入钩子，抓完整错误信息
  await page.evaluateOnNewDocument(() => {
    window.__errs = [];
    window.addEventListener('error', (e) => {
      window.__errs.push({
        msg: String(e.message),
        filename: e.filename,
        line: e.lineno, col: e.colno,
        stack: e.error && e.error.stack ? String(e.error.stack).slice(0, 1200) : null,
        toString: e.error ? String(e.error) : null,
        name: e.error ? e.error.name : null,
      });
    });
    window.addEventListener('unhandledrejection', (e) => {
      window.__errs.push({
        kind: 'unhandledrejection',
        reason: String(e.reason),
        stack: e.reason && e.reason.stack ? String(e.reason.stack).slice(0, 1200) : null,
      });
    });
  });

  page.on('console', (m) => {
    const t = m.text();
    if (!/TrustedTypes|Injecting|Initializing Firebase|firebase_core|firebase_firestore|firebase_auth/.test(t))
      console.log(`[console.${m.type()}]`, t.slice(0, 500));
  });

  await page.goto(URL, { waitUntil: 'domcontentloaded', timeout: 120000 });
  await sleep(12000);

  const errs = await page.evaluate(() => window.__errs || []);
  console.log('=== 捕获到的异常 ===');
  errs.forEach((e, i) => {
    console.log(`\n#${i}`, JSON.stringify({ msg: e.msg, name: e.name, line: e.line, col: e.col,
                                             reason: e.reason, kind: e.kind, toString: e.toString }, null, 0));
    if (e.stack) console.log('   stack:', e.stack.split('\n').slice(0, 5).join('\n   '));
  });
  if (!errs.length) console.log('(无)');

  // 关键：看 main() 走到哪一步 —— 检查 localStorage 是否被写入 uid
  const ls = await page.evaluate(() => ({
    keys: Object.keys(localStorage),
    signedIn: localStorage.getItem('flutter.reachly.signed_in'),
  }));
  console.log('\n=== localStorage ===');
  console.log(JSON.stringify(ls, null, 2));

  await browser.close();
})();
