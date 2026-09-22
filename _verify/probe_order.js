const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
(async () => {
  const target = process.argv[2];
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--disable-setuid-sandbox', '--ignore-certificate-errors',
           '--proxy-server=http://127.0.0.1:7897', '--proxy-bypass-list=127.0.0.1;localhost'],
  });
  const page = await browser.newPage();
  await page.setCacheEnabled(false);

  // Capture every console message and the exact ordering of script loads.
  const consoleMsgs = [];
  page.on('console', (m) => consoleMsgs.push(m.type() + ': ' + m.text()));
  const scripts = [];
  page.on('response', (r) => {
    const u = r.url();
    if (/\.js(\?|$)/.test(u)) scripts.push(r.status() + ' ' + u.replace(/^https?:\/\/[^/]+/, ''));
  });

  await page.goto(target, { waitUntil: 'domcontentloaded', timeout: 90000 });
  await new Promise((r) => setTimeout(r, 10000));

  // Inspect the actual plugin registrar state inside the Flutter engine.
  const state = await page.evaluate(() => {
    const out = {};
    out.registrarKeys = [];
    try {
      // The web plugin registrar lives on the internal engine; look for the
      // generated registrant's side effects instead: channel handlers.
      out.hasSharedPrefsChannel = !!(window.flutter_inappwebview || null);
    } catch (e) { out.err = String(e); }
    out.scripts = Array.from(document.scripts).map((s) => s.src || 'inline').slice(-6);
    out.fbsdk = {
      core: typeof window.firebase_core,
      auth: typeof window.firebase_auth,
      fs: typeof window.firebase_firestore,
    };
    return out;
  });

  console.log('TARGET ' + target);
  console.log('--- scripts loaded ---');
  console.log(scripts.join('\n'));
  console.log('--- console ---');
  console.log(consoleMsgs.slice(0, 30).join('\n'));
  console.log('--- state ---');
  console.log(JSON.stringify(state, null, 2));
  await browser.close();
})().catch((e) => { console.error(e); process.exit(1); });
