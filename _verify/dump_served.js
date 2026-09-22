const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const fs = require('fs');
const crypto = require('crypto');

// Dump the exact bytes the browser received for main.dart.js on each host,
// then locate the plugin-registrant section inside them.
(async () => {
  const target = process.argv[2];
  const tag = process.argv[3] || 'x';
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--disable-setuid-sandbox', '--ignore-certificate-errors',
           '--proxy-server=http://127.0.0.1:7897', '--proxy-bypass-list=127.0.0.1;localhost'],
  });
  const page = await browser.newPage();
  await page.setCacheEnabled(false);
  let buf = null;
  page.on('response', async (res) => {
    if (!/main\.dart\.js/.test(res.url())) return;
    try { buf = await res.buffer(); } catch (e) {}
  });
  await page.goto(target, { waitUntil: 'networkidle2', timeout: 90000 });
  await new Promise((r) => setTimeout(r, 6000));
  await browser.close();

  if (!buf) { console.log(tag + ': main.dart.js NOT CAPTURED'); return; }
  const md5 = crypto.createHash('md5').update(buf).digest('hex');
  const s = buf.toString('utf8');
  const idx = s.indexOf('plugins.flutter.io/shared_preferences');
  const hasRegistrar = s.includes('registerWith');
  console.log(tag + ': len=' + buf.length + ' md5=' + md5 +
    ' sharedPrefsChannelAt=' + idx + ' hasRegisterWith=' + hasRegistrar);
  if (idx >= 0) console.log(tag + ' ctx: ' + JSON.stringify(s.slice(Math.max(0, idx - 200), idx + 80)));
  fs.writeFileSync('C:/project/Reachly/_verify/served_' + tag + '.js', buf);
})().catch((e) => { console.error(e); process.exit(1); });
