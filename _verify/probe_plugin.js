const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
(async () => {
  const target = process.argv[2];
  const browser = await puppeteer.launch({ headless: 'new', args: ['--no-sandbox','--disable-setuid-sandbox','--ignore-certificate-errors','--proxy-server=http://127.0.0.1:7897','--proxy-bypass-list=127.0.0.1;localhost'] });
  const page = await browser.newPage();
  await page.setCacheEnabled(false);
  await page.evaluateOnNewDocument(() => {
    window.__log = [];
    const origDefine = Object.defineProperty;
    window.addEventListener('error', e => window.__log.push(['error', String(e.error||e.message)]));
    window.addEventListener('unhandledrejection', e => window.__log.push(['rej', String(e.reason)]));
  });
  await page.goto(target, { waitUntil: 'networkidle2', timeout: 90000 });
  await new Promise(r=>setTimeout(r,8000));
  const log = await page.evaluate(() => window.__log || []);
  const reg = await page.evaluate(() => {
    const out = {};
    try { out.hasCore = typeof window.firebase_core; } catch(e){ out.hasCore = 'err'; }
    try { out.hasAuth = typeof window.firebase_auth; } catch(e){ out.hasAuth = 'err'; }
    try { out.hasFs = typeof window.firebase_firestore; } catch(e){ out.hasFs = 'err'; }
    out.sw = navigator.serviceWorker ? navigator.serviceWorker.controller ? 'controlled' : 'none' : 'unsupported';
    return out;
  });
  console.log(target);
  console.log('globals:', JSON.stringify(reg));
  console.log('events:', JSON.stringify(log));
  await browser.close();
})().catch(e=>{console.error(e);process.exit(1)});
