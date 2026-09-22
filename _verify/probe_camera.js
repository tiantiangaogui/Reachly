// 直接问浏览器：这个环境到底有没有可用的摄像头？
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
(async () => {
  for (const variant of [
    { name: 'fake-device', args: ['--use-fake-ui-for-media-stream', '--use-fake-device-for-media-stream'] },
    { name: 'no-fake', args: [] },
  ]) {
    const browser = await puppeteer.launch({ headless: 'new', args: ['--no-sandbox', ...variant.args] });
    const page = await browser.newPage();
    await page.goto('about:blank');
    const r = await page.evaluate(async () => {
      const out = { devices: [], getUserMedia: null, enumerate: null };
      try {
        const ds = await navigator.mediaDevices.enumerateDevices();
        out.devices = ds.map((d) => d.kind + ':' + (d.label || '(no label)'));
      } catch (e) { out.enumerate = String(e); }
      try {
        const s = await navigator.mediaDevices.getUserMedia({ video: true, audio: true });
        out.getUserMedia = 'OK tracks=' + s.getTracks().map((t) => t.kind).join(',');
      } catch (e) { out.getUserMedia = e.name + ': ' + e.message; }
      return out;
    });
    console.log('--- ' + variant.name + ' ---');
    console.log('  devices     :', JSON.stringify(r.devices));
    console.log('  enumerate   :', r.enumerate || 'ok');
    console.log('  getUserMedia:', r.getUserMedia);
    await browser.close();
  }
})().catch((e) => { console.error('FATAL', e); process.exit(1); });
