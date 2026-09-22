// 验证假设：单独请求 video 失败，但 video+audio 一起请求成功。
// 若成立，说明是 headless fake-device 的行为差异，不是应用缺陷。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
(async () => {
  const browser = await puppeteer.launch({ headless: 'new', args: ['--no-sandbox',
    '--use-fake-ui-for-media-stream', '--use-fake-device-for-media-stream'] });
  const page = await browser.newPage();
  await page.goto('http://127.0.0.1:8123/');
  await new Promise((r) => setTimeout(r, 2500));

  const r = await page.evaluate(async () => {
    const results = [];
    const cases = [
      ['video only            ', { video: true }],
      ['video+audio           ', { video: true, audio: true }],
      ['audio then video      ', null],
      ['video with deviceId   ', null],
    ];
    for (const [name, c] of cases) {
      try {
        let s;
        if (name.startsWith('audio then video')) {
          s = await navigator.mediaDevices.getUserMedia({ audio: true });
          s.getTracks().forEach((t) => t.stop());
          s = await navigator.mediaDevices.getUserMedia({ video: true, audio: true });
        } else if (name.startsWith('video with deviceId')) {
          const ds = await navigator.mediaDevices.enumerateDevices();
          const cam = ds.find((d) => d.kind === 'videoinput');
          s = await navigator.mediaDevices.getUserMedia({ video: { deviceId: { exact: cam.deviceId } } });
        } else {
          s = await navigator.mediaDevices.getUserMedia(c);
        }
        results.push(name + ' -> OK: ' + s.getTracks().map((t) => t.kind).join(','));
        s.getTracks().forEach((t) => t.stop());
      } catch (e) {
        results.push(name + ' -> ' + e.name + ': ' + e.message);
      }
    }
    return results;
  });
  r.forEach((l) => console.log('  ' + l));
  await browser.close();
})().catch((e) => { console.error('FATAL', e); process.exit(1); });
