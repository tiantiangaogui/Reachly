const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const crypto = require('crypto');
(async () => {
  const target = process.argv[2];
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--disable-setuid-sandbox', '--ignore-certificate-errors',
           '--proxy-server=http://127.0.0.1:7897', '--proxy-bypass-list=127.0.0.1;localhost'],
  });
  const page = await browser.newPage();
  await page.setCacheEnabled(false);
  page.on('response', async (res) => {
    const u = res.url();
    if (!/main\.dart\.js|index\.html|firebase/.test(u)) return;
    let md5 = 'unknown';
    let len = res.headers()['content-length'] || '?';
    try {
      const b = await res.buffer();
      md5 = crypto.createHash('md5').update(b).digest('hex');
      len = b.length;
    } catch (e) { md5 = 'ERR:' + e.message; }
    console.log(res.status() + ' len=' + len + ' md5=' + md5 + ' ' + u);
  });
  await page.goto(target, { waitUntil: 'networkidle2', timeout: 90000 });
  await new Promise((r) => setTimeout(r, 7000));
  await browser.close();
})().catch((e) => { console.error(e); process.exit(1); });
