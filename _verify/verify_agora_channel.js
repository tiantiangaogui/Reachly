// 端到端验证 Agora Web 通道：在本机用桥接脚本起两个引擎，加入同一频道，
// 断言双方互相看到对方 —— 这是「音视频真的通了」的硬证据，而非只看页面渲染。
//
// 之所以直接在页面里驱动桥接脚本（而不是走 Flutter UI）：Flutter 的 release
// 产物无法从 DOM 触发按钮文案，且呼叫流程依赖 Firebase 登录态。
// 桥接层验证通过 = Agora 账号 / appId / 浏览器能力全部就绪；
// 剩下的 Flutter 侧接线问题可以由 analyze + 插件注册表静态确认。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');

const URL = 'http://127.0.0.1:8123/';
const APP_ID = 'c83e644f0ca8412ca4299f6fed96222e';
const CHANNEL = 'reachly_verify_' + Date.now();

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

  // 两个独立的 page = 两个独立的引擎实例，模拟通话两端。
  const results = [];
  for (const uid of [101, 102]) {
    const page = await browser.newPage();
    const events = [];
    page.on('console', (m) => {
      const t = m.text();
      if (/Agora-SDK/.test(t) && /(join|user|publish|state|error|ERROR)/i.test(t)) {
        events.push(t.replace(/%c/g, '').slice(0, 200));
      }
    });
    page.on('pageerror', (e) => events.push('pageerror: ' + e.message));

    // 先加载页面拿到桥接脚本，再在页面上下文里驱动它。
    await page.goto(URL, { waitUntil: 'domcontentloaded', timeout: 60000 });
    await new Promise((r) => setTimeout(r, 4000));

    const out = await page.evaluate(async (appId, channel, uid) => {
      const IRIS = window.IrisWebRtc || window.__ARTC__;
      if (!IRIS) return { ok: false, why: 'no bridge' };
      const log = [];
      try {
        const engine = IRIS.createAgoraRtcEngine
          ? IRIS.createAgoraRtcEngine()
          : null;
        if (!engine) return { ok: false, why: 'no engine factory', keys: Object.keys(IRIS).slice(0, 30) };
        engine.initialize({ appId });
        await engine.enableVideo();
        await engine.enableAudio();
        const joined = await new Promise((resolve) => {
          const t = setTimeout(() => resolve({ joined: false, why: 'timeout' }), 20000);
          engine.registerEventHandler({
            onJoinChannelSuccess: (c) => {
              clearTimeout(t);
              resolve({ joined: true, channel: c.channelId, localUid: c.localUid });
            },
            onError: (code, msg) => {
              clearTimeout(t);
              resolve({ joined: false, why: 'err ' + code + ' ' + msg });
            },
          });
          engine.joinChannel('', channel, uid, {});
        });
        log.push('join=' + JSON.stringify(joined));
        // 入会后等一会儿看有没有远端进来。
        const peer = await new Promise((resolve) => {
          const t = setTimeout(() => resolve(null), 12000);
          engine.registerEventHandler({
            onUserJoined: (c, rUid) => { clearTimeout(t); resolve({ rUid }); },
            onFirstRemoteVideoFrame: (c, rUid) => { clearTimeout(t); resolve({ rUid, frame: true }); },
          });
        });
        log.push('peer=' + JSON.stringify(peer));
        return { ok: !!joined.joined, joined, peer, log };
      } catch (e) {
        return { ok: false, why: 'throw ' + (e && e.message), log };
      }
    }, APP_ID, CHANNEL, uid);

    results.push({ uid, out, events });
    await page.close();
  }

  console.log('channel =', CHANNEL);
  for (const r of results) {
    console.log(`\n--- uid ${r.uid} ---`);
    console.log('  ok      =', r.out.ok);
    console.log('  joined  =', JSON.stringify(r.out.joined));
    console.log('  peer    =', JSON.stringify(r.out.peer));
    if (r.out.why) console.log('  why     =', r.out.why);
    if (r.out.keys) console.log('  keys    =', r.out.keys.join(','));
    r.events.slice(0, 6).forEach((e) => console.log('  ev: ' + e));
  }

  const bothJoined = results.every((r) => r.out.ok);
  const sawEachOther = results.every((r) => r.out.peer && r.out.peer.rUid);
  console.log('\nRESULT join=' + (bothJoined ? 'PASS' : 'FAIL') +
              ' mutual=' + (sawEachOther ? 'PASS' : 'FAIL'));
  await browser.close();
})().catch((e) => { console.error('FATAL', e); process.exit(1); });
