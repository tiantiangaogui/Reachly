// 探明 Flutter Web SharedPreferences 的真实 localStorage 键名与编码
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
    await sleep(1300);
  };
  const texts = async () => page.evaluate(() => {
    const h = document.querySelector('flt-semantics-host');
    return h ? Array.from(h.querySelectorAll('*')).map((e) => (e.textContent || '').trim()).filter(Boolean).filter((v, i, a) => a.indexOf(v) === i) : [];
  });
  const tap = async (needle, opts = {}) => {
    const box = await page.evaluate((target, o) => {
      const h = document.querySelector('flt-semantics-host');
      if (!h) return null;
      const btns = Array.from(h.querySelectorAll('[role="button"]'));
      const cands = btns.filter((e) => {
        const t = (e.textContent || '').trim();
        const r = e.getBoundingClientRect();
        if (r.width === 0) return false;
        if (o.below && r.y < o.below) return false;
        if (o.exact) return t.split('\n').every((s) => s.trim() === target);
        return t.includes(target);
      });
      if (!cands.length) return null;
      cands.sort((a, b) => a.getBoundingClientRect().y - b.getBoundingClientRect().y);
      const el = o.last ? cands[cands.length - 1] : cands[0];
      const r = el.getBoundingClientRect();
      return { x: r.x + r.width / 2, y: r.y + r.height / 2 };
    }, needle, opts);
    if (!box) return null;
    await page.mouse.click(box.x, box.y);
    await sleep(opts.wait || 1200);
    await sem();
  };

  // 走完真实注册，产生真实的 localStorage 写入
  await sem();
  await tap('Apple');
  await tap('13 or older');
  await tap('Continue', { exact: true, below: 600 });
  for (let i = 0; i < 3; i++) { const b = await tap('Allow', { exact: true, wait: 600 }); if (!b) break; }
  await tap('Continue', { exact: true, below: 600 });
  let t = await texts();
  if (t.some((x) => /A few permissions/i.test(x))) await tap('Not now', { exact: true });
  t = await texts();
  console.log('at home?', t.some((x) => /Lv 1|Good (morning|afternoon|evening)/.test(x)));

  // 读真实键名与值
  const dump = await page.evaluate(() => {
    const out = {};
    for (let i = 0; i < localStorage.length; i++) {
      const k = localStorage.key(i);
      out[k] = localStorage.getItem(k);
    }
    return out;
  });
  console.log('\n===== localStorage (real) =====');
  console.log(JSON.stringify(dump, null, 2));

  await browser.close();
})();
