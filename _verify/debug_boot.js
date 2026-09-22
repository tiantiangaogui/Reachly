const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--disable-setuid-sandbox'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932, deviceScaleFactor: 2 });

  page.on('pageerror', (e) => console.log('PAGEERROR >>>', e.message, '\n', e.stack));
  page.on('console', (m) => {
    if (m.type() === 'error' || m.type() === 'warning') {
      console.log('CONSOLE[' + m.type() + '] >>>', m.text());
    }
  });

  await page.goto('http://127.0.0.1:8099/', { waitUntil: 'networkidle2', timeout: 90000 });
  await sleep(8000);

  await page.screenshot({ path: 'shot_01_boot.png' });

  const info = await page.evaluate(() => ({
    hasPlaceholder: !!document.querySelector('flt-semantics-placeholder'),
    hasHost: !!document.querySelector('flt-semantics-host'),
    bodyChildren: Array.from(document.body.children).map((e) => e.tagName).join(','),
    glassPane: !!document.querySelector('flt-glass-pane') || !!document.querySelector('flutter-view'),
    title: document.title,
  }));
  console.log('DOM INFO >>>', JSON.stringify(info, null, 2));

  // 打开无障碍树
  await page.evaluate(() => {
    const ph = document.querySelector('flt-semantics-placeholder');
    if (ph) ph.click();
  });
  await sleep(2500);
  await page.screenshot({ path: 'shot_02_semantics.png' });

  const texts = await page.evaluate(() => {
    const host = document.querySelector('flt-semantics-host');
    if (!host) return ['<no host>'];
    return Array.from(host.querySelectorAll('*'))
      .map((el) => (el.textContent || '').trim())
      .filter(Boolean)
      .filter((v, i, a) => a.indexOf(v) === i)
      .slice(0, 60);
  });
  console.log('TEXTS >>>', JSON.stringify(texts, null, 2));

  await browser.close();
})();
