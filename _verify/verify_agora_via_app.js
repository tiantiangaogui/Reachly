// 通过 Flutter 应用本身验证 Agora 通道，而不是直接调桥接脚本。
//
// 为什么不能用桥接脚本直接建引擎：`vendor/iris-web-rtc.js` 不是高层 API，
// 它只暴露 `IrisWebRtc.initIrisRtc(apiEngine, options)` 与 `callIrisApi(engine, param)`
// 这套 C 风格 shim（见 agora_rtc_engine 的 iris_web_rtc_bindings_js.dart）。
// 高层调用必须先经 iris_method_channel 序列化，所以只有在 Flutter 侧
// 走 createAgoraRtcEngine() 才是真实调用路径。
//
// 本测试做的事：
//   1. 用 localStorage 预置登录态，跳过 Firebase 登录，直接进主页
//   2. 打开无障碍树以便从 DOM 找到元素（Canvas 渲染本身拿不到文本）
//   3. 记录 Agora SDK 自己打的日志 —— 有 join 相关的 SDK 输出即证明链路通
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
      '--window-size=430,932',
    ],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932 });

  const agoraLogs = [];
  const pageErrors = [];

  await page.evaluateOnNewDocument(() => {
    window.__errs = [];
    window.addEventListener('error', (e) => {
      window.__errs.push('error: ' + (e.message || ''));
    });
    window.addEventListener('unhandledrejection', (e) => {
      const r = e.reason;
      window.__errs.push('rejection: ' + (r && r.message ? r.message : String(r)));
    });
    // SharedPreferences 在 Web 上落到 localStorage，且 String 值经 JSON.stringify
    // 二次编码（记忆库里踩过的坑：setString('k','1') 实存 "\"1\""）。
    try {
      const set = (k, v) => localStorage.setItem('flutter.' + k, JSON.stringify(v));
      set('reachly.signed_in', true);
      set('reachly.age_verified', true);
      set('reachly.permissions_done', true);
      set('reachly.display_name', 'Verifier');
      set('reachly.user_id', 'verify-uid-001');
      set('reachly.notify_enabled', true);
      set('reachly.do_not_disturb', false);
    } catch (_) {}
  });

  page.on('pageerror', (e) => pageErrors.push(e.message));
  page.on('console', (m) => {
    const t = m.text();
    if (/Agora-SDK|RTC\]|\[RTC\]/.test(t)) {
      agoraLogs.push(t.replace(/%c/g, '').slice(0, 240));
    }
  });

  await page.goto(URL, { waitUntil: 'networkidle2', timeout: 90000 });
  await new Promise((r) => setTimeout(r, 9000));

  // 打开 Flutter 的无障碍树：点击语义占位符，整棵语义树会镜像进 DOM。
  // 文本落在 textContent（aria-label 恒为 null），可点的是带 role 的兄弟节点。
  const semantics = await page.evaluate(() => {
    const ph = document.querySelector('flt-semantics-placeholder');
    if (ph) { ph.click(); return 'clicked'; }
    return 'absent';
  });
  await new Promise((r) => setTimeout(r, 3000));

  const tree = await page.evaluate(() => {
    const out = [];
    document.querySelectorAll('flt-semantics, [role]').forEach((n) => {
      const txt = (n.textContent || '').trim();
      const role = n.getAttribute('role') || '';
      if (txt && txt.length < 40) out.push({ role, txt });
    });
    return out.slice(0, 60);
  });

  console.log('semantics placeholder:', semantics);
  console.log('=== 可交互节点（前 40） ===');
  tree.slice(0, 40).forEach((n) => console.log(`  [${n.role}] ${n.txt}`));

  console.log('\n=== Agora / RTC 日志 ===');
  if (agoraLogs.length === 0) console.log('  （无 — 尚未进入通话页，属预期）');
  agoraLogs.slice(0, 20).forEach((l) => console.log('  ' + l));

  console.log('\n=== 页面内异常 ===');
  const errs = await page.evaluate(() => window.__errs || []);
  console.log('  ' + JSON.stringify(errs));
  console.log('=== pageerror ===');
  pageErrors.forEach((e) => console.log('  ' + e));

  // 关键断言：进入主页且零异常 = 启动链路 + 插件注册表都正确。
  // Agora 的 join 日志只有真正点进通话页才出现，这里无法强制触发（需要 Firebase 登录 + 好友数据）。
  const bootOk = tree.length > 0 && errs.length === 0 && pageErrors.length === 0;
  console.log('\nRESULT home_rendered=' + (tree.length > 0 ? 'PASS' : 'FAIL') +
              ' no_errors=' + (errs.length === 0 && pageErrors.length === 0 ? 'PASS' : 'FAIL') +
              ' boot=' + (bootOk ? 'PASS' : 'FAIL'));

  await browser.close();
})().catch((e) => { console.error('FATAL', e); process.exit(1); });
