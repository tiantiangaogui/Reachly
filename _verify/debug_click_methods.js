// 对比三种点击方式，找出能真正驱动 Flutter 的路径。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

(async () => {
  const browser = await puppeteer.launch({ headless: 'new', args: ['--no-sandbox', '--disable-setuid-sandbox'] });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932, deviceScaleFactor: 2 });
  await page.goto('http://127.0.0.1:8099/', { waitUntil: 'networkidle2', timeout: 90000 });
  await sleep(6000);

  const sem = async () => {
    await page.evaluate(() => { const ph = document.querySelector('flt-semantics-placeholder'); if (ph) ph.click(); });
    await sleep(1200);
  };
  const texts = async () => page.evaluate(() => {
    const h = document.querySelector('flt-semantics-host');
    return h ? Array.from(h.querySelectorAll('*')).map((e) => (e.textContent || '').trim()).filter(Boolean).filter((v, i, a) => a.indexOf(v) === i) : [];
  });

  await sem();
  // Apple
  await page.evaluate(() => {
    const h = document.querySelector('flt-semantics-host');
    const el = Array.from(h.querySelectorAll('[role="button"]')).find((e) => e.textContent.includes('Apple'));
    if (el) el.click();
  });
  await sleep(1500); await sem();
  console.log('age gate?', (await texts()).some((t) => t.includes('How old')));

  // 选 13+
  await page.evaluate(() => {
    const h = document.querySelector('flt-semantics-host');
    const el = Array.from(h.querySelectorAll('[role="button"]')).find((e) => e.textContent.includes('13 or older'));
    if (el) el.click();
  });
  await sleep(900);

  // 【方式 A】语义节点 .click()
  await page.evaluate(() => {
    const h = document.querySelector('flt-semantics-host');
    const btns = Array.from(h.querySelectorAll('[role="button"]')).filter((e) => e.textContent.trim().startsWith('Continue'));
    const el = btns.find((e) => e.getBoundingClientRect().y > 600) || btns[0];
    if (el) { window.__cont = el; el.click(); }
  });
  await sleep(1800); await sem();
  let t = await texts();
  let moved = !t.some((x) => x.includes('How old are you?'));
  console.log('METHOD A (semantic .click()) moved =', moved);
  if (moved) { console.log('landed >>>', JSON.stringify(t.filter((x) => x.length < 60).slice(0, 10))); }
  await page.screenshot({ path: 'dbgA.png' });

  if (!moved) {
    // 【方式 B】用 CDP 派发真实触摸
    const client = await page.target().createCDPSession();
    await client.send('Input.dispatchTouchEvent', {
      type: 'touchStart',
      touchPoints: [{ x: 215, y: 834 }],
    });
    await sleep(60);
    await client.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
    await sleep(1800); await sem();
    t = await texts();
    moved = !t.some((x) => x.includes('How old are you?'));
    console.log('METHOD B (CDP touch) moved =', moved);
    await page.screenshot({ path: 'dbgB.png' });
  }

  if (!moved) {
    // 【方式 C】PointerEvent 序列手动派发到 flutter view
    await page.evaluate(() => {
      const view = document.querySelector('flutter-view') || document.body;
      const opts = { bubbles: true, cancelable: true, composed: true, pointerId: 1, pointerType: 'mouse', isPrimary: true, button: 0, buttons: 1, clientX: 215, clientY: 834 };
      view.dispatchEvent(new PointerEvent('pointerdown', opts));
      view.dispatchEvent(new PointerEvent('pointerup', { ...opts, buttons: 0 }));
    });
    await sleep(1800); await sem();
    t = await texts();
    moved = !t.some((x) => x.includes('How old are you?'));
    console.log('METHOD C (PointerEvent) moved =', moved);
    await page.screenshot({ path: 'dbgC.png' });
  }

  console.log('FINAL TEXTS >>>', JSON.stringify(t.filter((x) => x.length < 60).slice(0, 12)));

  await browser.close();
})();
