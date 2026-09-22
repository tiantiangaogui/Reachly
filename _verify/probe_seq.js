// 验证顺序依赖：先开音频再开视频 vs 只开视频，在 headless fake-device 下的差异。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
(async () => {
  const browser = await puppeteer.launch({ headless: 'new', args: ['--no-sandbox',
    '--use-fake-ui-for-media-stream', '--use-fake-device-for-media-stream'] });
  const page = await browser.newPage();
  await page.goto('http://127.0.0.1:8123/');
  await new Promise((r) => setTimeout(r, 2500));

  const r = await page.evaluate(async () => {
    const out = [];
    const hold = [];
    const tryGet = async (name, c) => {
      try {
        const s = await navigator.mediaDevices.getUserMedia(c);
        out.push(name + ' -> OK');
        return s;
      } catch (e) { out.push(name + ' -> ' + e.name); return null; }
    };
    // 场景 1：只请求视频（干净状态）
    let s = await tryGet('1. video only (fresh)', { video: true });
    if (s) { s.getTracks().forEach((t) => t.stop()); }
    // 场景 2：同时请求音视频
    s = await tryGet('2. video+audio (fresh)', { video: true, audio: true });
    if (s) { s.getTracks().forEach((t) => t.stop()); }
    // 场景 3：先单独请求音频并保持持有，再请求视频
    const a = await tryGet('3a. audio only (hold)', { audio: true });
    if (a) hold.push(a);
    s = await tryGet('3b. video only (audio held)', { video: true });
    if (s) s.getTracks().forEach((t) => t.stop());
    hold.forEach((st) => st.getTracks().forEach((t) => t.stop()));
    // 场景 4：先请求音视频并保持，再单独请求视频
    const both = await tryGet('4a. video+audio (hold)', { video: true, audio: true });
    if (both) hold.push(both);
    s = await tryGet('4b. video only (both held)', { video: true });
    if (s) s.getTracks().forEach((t) => t.stop());
    hold.forEach((st) => st.getTracks().forEach((t) => t.stop()));
    // 场景 5：全部释放后再单独请求视频
    await new Promise((r) => setTimeout(r, 1200));
    s = await tryGet('5. video only (after release)', { video: true });
    if (s) s.getTracks().forEach((t) => t.stop());
    return out;
  });
  r.forEach((l) => console.log('  ' + l));
  await browser.close();
})().catch((e) => { console.error('FATAL', e); process.exit(1); });
