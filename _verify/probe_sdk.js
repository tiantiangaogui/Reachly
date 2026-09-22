// 直接调用 SDK 的 API 查询摄像头能力与设备，拿到真实错误码而不是猜。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
(async () => {
  const browser = await puppeteer.launch({ headless: 'new', args: ['--no-sandbox',
    '--use-fake-ui-for-media-stream', '--use-fake-device-for-media-stream'] });
  const page = await browser.newPage();
  await page.goto('http://127.0.0.1:8123/');
  await new Promise((r) => setTimeout(r, 5000));

  const r = await page.evaluate(async () => {
    const out = {};
    // 探针：拿到 iris 引擎实例
    const list = window.__AGORA_IRIS_API_ENGINE_LIST__;
    out.hasEngineList = !!list;
    out.engineCount = Array.isArray(list) ? list.length : (list ? Object.keys(list).length : 0);
    out.irisGlobals = Object.keys(window).filter((k) => /iris|agora|artc|ARTC/i.test(k));

    // 浏览器层：分辨率约束差异
    const tries = [
      ['video 640x480@24', { video: { width: 640, height: 480, frameRate: 24 } }],
      ['video 640x480    ', { video: { width: 640, height: 480 } }],
      ['video ideal      ', { video: { width: { ideal: 640 }, height: { ideal: 480 } } }],
      ['video exact 640  ', { video: { width: { exact: 640 }, height: { exact: 480 } } }],
      ['video frameRate24', { video: { frameRate: 24 } }],
      ['video ideal fr   ', { video: { frameRate: { ideal: 24 } } }],
    ];
    out.constraints = [];
    for (const [name, c] of tries) {
      try {
        const s = await navigator.mediaDevices.getUserMedia(c);
        const st = s.getVideoTracks()[0].getSettings();
        out.constraints.push(name + ' -> OK ' + JSON.stringify({ w: st.width, h: st.height, fr: st.frameRate }));
        s.getTracks().forEach((t) => t.stop());
      } catch (e) {
        out.constraints.push(name + ' -> ' + e.name);
      }
    }
    return out;
  });
  console.log(JSON.stringify(r, null, 2));
  await browser.close();
})().catch((e) => { console.error('FATAL', e); process.exit(1); });
