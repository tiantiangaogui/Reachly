// 探查年龄门页面的语义节点结构，找出 Continue 按钮的真实定位方式。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--disable-setuid-sandbox'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932, deviceScaleFactor: 2 });
  await page.goto('http://127.0.0.1:8099/', { waitUntil: 'networkidle2', timeout: 90000 });
  await sleep(6000);

  const dump = async (label) => {
    const nodes = await page.evaluate(() => {
      const host = document.querySelector('flt-semantics-host');
      if (!host) return [];
      return Array.from(host.querySelectorAll('*')).map((el) => {
        const r = el.getBoundingClientRect();
        return {
          tag: el.tagName,
          role: el.getAttribute('role'),
          aria: el.getAttribute('aria-label'),
          text: (el.textContent || '').trim().slice(0, 50),
          rect: [Math.round(r.x), Math.round(r.y), Math.round(r.width), Math.round(r.height)],
          clickable: el.hasAttribute('flt-tappable') || el.getAttribute('role') === 'button',
        };
      }).filter((n) => n.text && n.rect[2] > 0);
    });
    console.log(`\n===== ${label} =====`);
    nodes.forEach((n) => {
      console.log(
        `${n.clickable ? '[CLICK]' : '       '} role=${String(n.role).padEnd(8)} rect=${JSON.stringify(n.rect).padEnd(24)} text="${n.text}"`
      );
    });
  };

  await page.evaluate(() => {
    const ph = document.querySelector('flt-semantics-placeholder');
    if (ph) ph.click();
  });
  await sleep(1500);
  await dump('WELCOME');

  // 点到年龄门
  await page.evaluate(() => {
    const host = document.querySelector('flt-semantics-host');
    const el = Array.from(host.querySelectorAll('*')).find(
      (e) => (e.textContent || '').trim().includes('Continue with Apple') && e.textContent.trim().length < 60
    );
    if (el) { el.click(); }
  });
  await sleep(2000);
  await page.evaluate(() => {
    const ph = document.querySelector('flt-semantics-placeholder');
    if (ph) ph.click();
  });
  await sleep(1200);
  await dump('AGE GATE');

  await browser.close();
})();
