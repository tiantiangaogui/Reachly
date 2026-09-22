const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
(async () => {
  const browser = await puppeteer.launch({ headless: 'new', args: ['--no-sandbox',
    '--use-fake-ui-for-media-stream', '--use-fake-device-for-media-stream'] });
  const page = await browser.newPage();
  await page.goto('http://127.0.0.1:8123/');  // 需要安全上下文才有 mediaDevices
  await new Promise((r) => setTimeout(r, 3000));
  const r = await page.evaluate(async () => {
    const out = {};
    out.hasMediaDevices = !!navigator.mediaDevices;
    out.isSecureContext = window.isSecureContext;
    try {
      const ds = await navigator.mediaDevices.enumerateDevices();
      out.devices = ds.map((d) => d.kind + ':' + (d.label || '(no label)'));
    } catch (e) { out.enumerateErr = e.name + ': ' + e.message; }
    for (const constraint of [{ video: true, audio: true }, { video: true }, { audio: true }]) {
      try {
        const s = await navigator.mediaDevices.getUserMedia(constraint);
        const key = Object.keys(constraint).join('+');
        out[key] = 'OK -> ' + s.getTracks().map((t) => t.kind + '/' + t.label).join(', ');
      } catch (e) {
        out[Object.keys(constraint).join('+')] = e.name + ': ' + e.message;
      }
    }
    return out;
  });
  console.log(JSON.stringify(r, null, 2));
  await browser.close();
})().catch((e) => { console.error('FATAL', e); process.exit(1); });
