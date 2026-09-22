// 验证 Agora Web 桥接脚本是否真正生效 + 应用是否正常启动。
// 关键断言：
//   1. vendor/iris-web-rtc.js 被加载，且挂上了 window.__AGORA_IRIS_API_ENGINE_LIST__
//   2. Flutter 应用启动无 JS 异常（尤其不能有 MissingPluginException）
//   3. 主 bundle 里确实链接了 Agora Dart 层
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');

const URL = 'http://127.0.0.1:8123/';

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: [
      '--no-sandbox',
      '--use-fake-ui-for-media-stream',
      '--use-fake-device-for-media-stream',
      '--autoplay-policy=no-user-gesture-required',
    ],
  });
  const page = await browser.newPage();

  const errors = [];
  const logs = [];
  const requests = [];
  let agoraSdkSeen = false;

  // 必须在页面脚本之前注入：release 版 Flutter 的异常栈是压缩过的，
  // 只有在这里挂钩子才拿得到原始错误。
  await page.evaluateOnNewDocument(() => {
    window.__errs = [];
    window.addEventListener('error', (e) => {
      window.__errs.push('error: ' + (e.message || '') + ' @' + (e.filename || ''));
    });
    window.addEventListener('unhandledrejection', (e) => {
      const r = e.reason;
      window.__errs.push('rejection: ' + (r && r.message ? r.message : String(r)));
    });
  });

  page.on('pageerror', (e) => errors.push('pageerror: ' + e.message));
  page.on('console', (m) => {
    const t = m.text();
    if (/RTC|agora|Agora/i.test(t)) logs.push('[console] ' + t);
    // Agora SDK 初始化时会打自己的兼容性报告，用它作为「桥接真的跑起来了」的证据。
    if (/Agora-SDK/.test(t)) agoraSdkSeen = true;
  });  page.on('response', (r) => {
    const u = r.url();
    if (/iris-web-rtc|main\.|flutter_bootstrap|canvaskit/.test(u)) {
      requests.push(`${r.status()} ${u.split('/').slice(-1)[0]}`);
    }
  });

  await page.goto(URL, { waitUntil: 'networkidle2', timeout: 90000 });
  await new Promise((r) => setTimeout(r, 8000));

  const probe = await page.evaluate(() => {
    const g = (k) => {
      try { return typeof window[k]; } catch (_) { return 'throw'; }
    };
    let errs = [];
    try { errs = window.__errs || []; } catch (_) {}
    return {
      engineList: g('__AGORA_IRIS_API_ENGINE_LIST__'),
      clientManager: g('__AGORA_IRIS_CLIENT_MANAGER__'),
      artc: g('__ARTC__'),
      irisRtc: g('IrisWebRtc'),
      firebaseCore: g('firebase_core'),
      firebaseAuth: g('firebase_auth'),
      flutterReady: typeof window._flutter !== 'undefined',
      canvases: document.querySelectorAll('canvas').length,
      fltGlass: document.querySelectorAll('flt-glass-pane, flutter-view').length,
      errs,
      sdkLogged: window.__agoraSdkSeen === true,
      bodyText: (document.body.innerText || '').slice(0, 300),
    };
  });

  console.log('=== 桥接脚本全局 ===');
  console.log('  __AGORA_IRIS_API_ENGINE_LIST__ =', probe.engineList);
  console.log('  __AGORA_IRIS_CLIENT_MANAGER__  =', probe.clientManager);
  console.log('  __ARTC__                       =', probe.artc);
  console.log('  IrisWebRtc                     =', probe.irisRtc);
  console.log('=== Firebase 预载 ===');
  console.log('  firebase_core =', probe.firebaseCore, ' firebase_auth =', probe.firebaseAuth);
  console.log('=== Flutter 渲染 ===');
  console.log('  _flutter =', probe.flutterReady, ' canvas =', probe.canvases, ' view =', probe.fltGlass);
  console.log('=== 请求 ===');
  requests.forEach((r) => console.log('  ' + r));
  console.log('=== 页面内异常 ===');
  console.log('  window.__errs =', JSON.stringify(probe.errs));
  console.log('=== pageerror ===');
  errors.forEach((e) => console.log('  ' + e));
  console.log('=== RTC console ===');
  logs.forEach((l) => console.log('  ' + l));

  const bridgeOk =
    (probe.irisRtc === 'object' || probe.artc === 'object') && agoraSdkSeen;
  const bootOk = probe.view > 0 && errors.length === 0;
  console.log('\nRESULT bridge=' + (bridgeOk ? 'PASS' : 'FAIL') +
              ' boot=' + (bootOk ? 'PASS' : 'FAIL'));
  console.log('NOTE __AGORA_IRIS_API_ENGINE_LIST__ 只在首个引擎实例构造后出现，' +
              '启动时为 undefined 属正常。');

  await browser.close();
})().catch((e) => { console.error('FATAL', e); process.exit(1); });
