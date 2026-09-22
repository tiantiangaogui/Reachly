// 线上判定：在 reachly-live 上，点头像 → Choose from library → 文件选择器开不开？
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const BASE = process.argv[2] || 'https://reachly-live.app.workbuddy.host/';
const URL = BASE.replace(/\/$/, '') + '/#/profile/edit';

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--disable-setuid-sandbox',
      '--proxy-server=http://127.0.0.1:7897',
      '--proxy-bypass-list=127.0.0.1;localhost',
      '--ignore-certificate-errors'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932, deviceScaleFactor: 2 });

  await page.evaluateOnNewDocument(() => {
    localStorage.setItem('flutter.reachly.signed_in', 'true');
    localStorage.setItem('flutter.reachly.age_verified', 'true');
    localStorage.setItem('flutter.reachly.permissions_done', 'true');
    localStorage.setItem('flutter.reachly.display_name', '"Tester"');
  });

  console.log('打开', URL);
  await page.goto(URL, { waitUntil: 'domcontentloaded', timeout: 180000 });
  await sleep(18000);

  // 线上入口版本
  const entry = await page.evaluate(() => {
    const s = Array.from(document.querySelectorAll('script')).map((x) => x.src).join(' ');
    const m = s.match(/main\.[0-9a-f]{16}\.js/);
    return m ? m[0] : '(未找到)';
  });
  console.log('线上入口:', entry);

  await page.evaluate(() => {
    const ph = document.querySelector('flt-semantics-placeholder');
    if (ph) ph.click();
  });
  await sleep(2500);

  const nodes = await page.evaluate(() => {
    const out = [];
    document.querySelectorAll('flt-semantics').forEach((el) => {
      const t = (el.textContent || '').trim();
      const r = el.getBoundingClientRect();
      if (t && r.width > 0) out.push({ t, x: Math.round(r.x + r.width / 2), y: Math.round(r.y + r.height / 2) });
    });
    return out;
  });
  console.log('页面语义项:', nodes.map((n) => `"${n.t.slice(0, 24)}"@(${n.x},${n.y})`).join(' '));

  console.log('① 点头像 (215,146)');
  await page.mouse.click(215, 146);
  await sleep(2500);

  const sheet = await page.evaluate(() => {
    const out = [];
    document.querySelectorAll('flt-semantics').forEach((el) => {
      const t = (el.textContent || '').trim();
      const r = el.getBoundingClientRect();
      if (t && r.width > 0) out.push({ t, x: Math.round(r.x + r.width / 2), y: Math.round(r.y + r.height / 2) });
    });
    return out;
  });
  const lib = sheet.find((n) => n.t === 'Choose from library');
  if (!lib) {
    console.log('❌ 弹层没出现');
    console.log(sheet.map((n) => `"${n.t.slice(0, 30)}"`).join(' | '));
    await browser.close();
    return;
  }

  console.log(`② 点「Choose from library」@ (${lib.x},${lib.y})`);
  try {
    const [chooser] = await Promise.all([
      page.waitForFileChooser({ timeout: 12000 }),
      page.mouse.click(lib.x, lib.y),
    ]);
    console.log('✅ 线上文件选择器打开了 —— 问题已修复');
    console.log('   chooser.isMultiple =', chooser.isMultiple());
  } catch (e) {
    console.log('❌ 线上没打开:', e.message.split('\n')[0]);
  }

  await page.screenshot({ path: 'C:/project/Reachly/_verify/tmp_live_picker.png' });
  await browser.close();
})();
