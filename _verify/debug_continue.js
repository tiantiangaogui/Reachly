// 验证 Continue 按钮坐标点击是否真的能推进流程。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

(async () => {
  const browser = await puppeteer.launch({ headless: 'new', args: ['--no-sandbox', '--disable-setuid-sandbox'] });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932, deviceScaleFactor: 2 });
  page.on('pageerror', (e) => console.log('PAGEERROR >>>', e.message));

  await page.goto('http://127.0.0.1:8099/', { waitUntil: 'networkidle2', timeout: 90000 });
  await sleep(6000);

  const sem = async () => {
    await page.evaluate(() => {
      const ph = document.querySelector('flt-semantics-placeholder');
      if (ph) ph.click();
    });
    await sleep(1200);
  };
  const texts = async () =>
    page.evaluate(() => {
      const h = document.querySelector('flt-semantics-host');
      return h ? Array.from(h.querySelectorAll('*')).map((e) => (e.textContent || '').trim()).filter(Boolean).filter((v, i, a) => a.indexOf(v) === i) : [];
    });

  await sem();
  // 点 Apple 登录（按 role=button 的 rect）
  const appleBox = await page.evaluate(() => {
    const h = document.querySelector('flt-semantics-host');
    const el = Array.from(h.querySelectorAll('[role="button"]')).find((e) => e.textContent.includes('Apple'));
    if (!el) return null;
    const r = el.getBoundingClientRect();
    return { x: r.x + r.width / 2, y: r.y + r.height / 2 };
  });
  console.log('appleBox', appleBox);
  await page.mouse.click(appleBox.x, appleBox.y);
  await sleep(1500); await sem();
  console.log('at age gate?', (await texts()).some((t) => t.includes('How old')));
  await page.screenshot({ path: 'dbg_01_agegate.png' });

  // 选 13+（按 role=button 找）
  const optBox = await page.evaluate(() => {
    const h = document.querySelector('flt-semantics-host');
    const el = Array.from(h.querySelectorAll('[role="button"]')).find((e) => e.textContent.includes('13 or older'));
    if (!el) return null;
    const r = el.getBoundingClientRect();
    return { x: r.x + r.width / 2, y: r.y + r.height / 2 };
  });
  console.log('optBox', optBox);
  await page.mouse.click(optBox.x, optBox.y);
  await sleep(900);
  await page.screenshot({ path: 'dbg_02_selected.png' });

  // Continue 按钮
  const contBox = await page.evaluate(() => {
    const h = document.querySelector('flt-semantics-host');
    const btns = Array.from(h.querySelectorAll('[role="button"]'));
    const el = btns.find((e) => {
      const t = e.textContent.trim();
      const r = e.getBoundingClientRect();
      return t.startsWith('Continue') && r.y > 600;
    });
    if (!el) return null;
    const r = el.getBoundingClientRect();
    return { x: r.x + r.width / 2, y: r.y + r.height / 2, text: el.textContent.trim(), rect: [r.x, r.y, r.width, r.height] };
  });
  console.log('contBox', contBox);

  await page.mouse.click(contBox.x, contBox.y);
  await sleep(1800); await sem();
  const after = await texts();
  console.log('AFTER CONTINUE >>>', JSON.stringify(after.filter((t) => t.length < 60).slice(0, 12), null, 2));
  await page.screenshot({ path: 'dbg_03_after_continue.png' });

  await browser.close();
})();
