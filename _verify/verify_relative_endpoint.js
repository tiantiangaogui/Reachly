// 部署前验证：确认 Web 产物在「同域相对路径」形态下能完整跑通。
//
// 这个脚本回答三个问题，且都用**可观测事实**回答，不靠推断：
//   1. 页面加载的入口脚本是不是新的哈希命名文件（缓存绕开是否生效）
//   2. 应用有没有真的启动起来（不是白屏）
//   3. token 端点是相对路径请求，且确实命中了反代拿到了 007 token
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');

const URL = process.env.PREVIEW_URL || 'http://127.0.0.1:8123/';

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--use-fake-ui-for-media-stream',
           '--use-fake-device-for-media-stream',
           '--autoplay-policy=no-user-gesture-required'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932 });

  // 记录所有请求的入口脚本与 token 端点，用来证明「加载了正确文件」+
  // 「端点是相对路径且真的发出去了」。只看日志文字无法区分这两件事。
  const entryScripts = [];
  const tokenReqs = [];
  page.on('request', (r) => {
    const u = r.url();
    if (/main\.[A-Za-z0-9]+\.js$/.test(u)) entryScripts.push(u);
    if (u.includes('/api/agora/')) tokenReqs.push(u);
  });
  const tokenRes = [];
  page.on('response', async (r) => {
    if (!r.url().includes('/api/agora/token')) return;
    let body = '';
    try { body = await r.text(); } catch (_) {}
    tokenRes.push({ status: r.status(), prefix: body.slice(0, 3), len: body.length });
  });

  const errs = [];
  const agora = [];
  page.on('pageerror', (e) => errs.push(e.message));
  page.on('console', (m) => {
    const t = m.text().replace(/%c/g, '');
    if (/Agora-SDK|\[RTC\]/.test(t)) agora.push(t.slice(0, 200));
    const ch = t.match(/channel=([A-Za-z0-9_]+)/);
    if (ch) agora.push('CHANNEL_ID=' + ch[1]);
  });

  await page.goto(URL, { waitUntil: 'networkidle2', timeout: 90000 });
  await new Promise((r) => setTimeout(r, 9000));

  // 打开无障碍树读真实文本，确认不是白屏。
  await page.evaluate(() => {
    const ph = document.querySelector('flt-semantics-placeholder');
    if (ph) ph.click();
  });
  await new Promise((r) => setTimeout(r, 1200));
  const ui = await page.evaluate(() => {
    const out = [];
    document.querySelectorAll('flt-semantics, [role]').forEach((n) => {
      const t = (n.textContent || '').trim();
      if (t && t.length < 50) out.push(t);
    });
    return [...new Set(out)].slice(0, 25);
  });

  console.log('=== 入口脚本 ===');
  console.log(entryScripts.length ? entryScripts.join('\n') : '(未捕获到 main.*.js)');
  console.log('\n=== token 请求 ===');
  console.log(tokenReqs.length ? tokenReqs.join('\n') : '(未发起 token 请求)');
  console.log('\n=== token 响应 ===', JSON.stringify(tokenRes));
  console.log('\n=== RTC 日志 ===');
  agora.slice(-14).forEach((l) => console.log('  ' + l));
  console.log('\n=== 页面异常 ===', JSON.stringify(errs));
  console.log('\n=== UI 文本（前 25 条）===');
  ui.forEach((t) => console.log('  ' + t));

  // 判定：入口脚本必须是哈希命名；应用必须渲染出文本。
  const hashNamed = entryScripts.some((u) => /main\.[0-9a-f]{16}\.js$/.test(u));
  console.log('\nRESULT 入口哈希命名=' + (hashNamed ? 'PASS' : 'FAIL'));
  console.log('RESULT 应用已渲染=' + (ui.length > 0 ? 'PASS' : 'FAIL(白屏)'));
  console.log('RESULT 异常数=' + errs.length);

  await browser.close();
})().catch((e) => { console.error('FATAL', e); process.exit(1); });
