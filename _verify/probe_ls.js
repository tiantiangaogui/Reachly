// 直接读两端 localStorage，确认 user_id 到底写成了什么。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
function hook(sid) {
  return function () {
    try {
      const set = (k, v) => localStorage.setItem('flutter.' + k, JSON.stringify(v));
      set('reachly.signed_in', true); set('reachly.age_verified', true);
      set('reachly.permissions_done', true); set('reachly.display_name', 'Peer');
      set('reachly.user_id', sid);
      set('reachly.notify_enabled', true); set('reachly.do_not_disturb', false);
    } catch (_) {}
  };
}
(async () => {
  const browser = await puppeteer.launch({ headless: 'new', args: ['--no-sandbox',
    '--use-fake-ui-for-media-stream', '--use-fake-device-for-media-stream'] });
  for (const sid of ['uid-alpha-111', 'uid-bravo-222']) {
    const ctx = await browser.createBrowserContext();
    const page = await ctx.newPage();
    await page.evaluateOnNewDocument(hook(sid));
    await page.goto('http://127.0.0.1:8123/', { waitUntil: 'networkidle2', timeout: 90000 });
    await new Promise((r) => setTimeout(r, 9000));
    const ls = await page.evaluate(() => {
      const out = {};
      for (let i = 0; i < localStorage.length; i++) {
        const k = localStorage.key(i);
        if (/user_id|signed_in|display_name/.test(k)) out[k] = localStorage.getItem(k);
      }
      return out;
    });
    console.log(sid, '->', JSON.stringify(ls));
    await ctx.close();
  }
  await browser.close();
})().catch((e) => { console.error('FATAL', e); process.exit(1); });
