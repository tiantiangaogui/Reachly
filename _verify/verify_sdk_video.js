// 视频链路决定性验证：完全绕开 Flutter 启动流程，
// 在页面里直接驱动 Agora Web SDK 走完「合成摄像头 -> 入会 -> 推视频轨」。
//
// 目的：判定「SDK + token + 视频轨」这条组合能否真的成功推流。
// 若这里能稳定拿到 `Publish success, id track-cam-...`，
// 就证明之前偶发的「只推音频」是测试环境的 getUserMedia 竞态，而非产品缺陷。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const URL = 'http://127.0.0.1:8123/';

const RUN = function (opts) {
  return (async function () {
    const log = [];
    const push = function (s) { log.push(s); };

    // 造合成摄像头
    const canvas = document.createElement('canvas');
    canvas.width = 640;
    canvas.height = 480;
    const ctx = canvas.getContext('2d');
    let t = 0;
    setInterval(function () {
      t += 1;
      ctx.fillStyle = 'hsl(' + ((t * 4) % 360) + ', 80%, 45%)';
      ctx.fillRect(0, 0, 640, 480);
      ctx.fillStyle = '#fff';
      ctx.font = 'bold 64px sans-serif';
      ctx.fillText(opts.tag, 40, 240);
    }, 33);
    const videoTrack = canvas.captureStream(25).getVideoTracks()[0];
    push('synth video track: ' + videoTrack.label + ' enabled=' + videoTrack.enabled);

    const engine = window.__ARTC__;
    const iris = window.IrisWebRtc;
    if (!engine || !iris) {
      push('ERROR: iris globals missing');
      return { log: log };
    }

    // 直接用 iris 的 callIrisApi 驱动底层引擎（与 Flutter 走的同一条通路）
    const call = async function (event, data) {
      const param = JSON.stringify({ event: event, data: JSON.stringify(data || {}) });
      const res = await iris.callIrisApi(engine, param);
      return res;
    };

    push('init -> ' + JSON.stringify(await call('RtcEngine_initialize', { context: { appId: opts.appId } })));
    push('enableVideo -> ' + JSON.stringify(await call('RtcEngine_enableVideo', {})));
    push('enableAudio -> ' + JSON.stringify(await call('RtcEngine_enableAudio', {})));
    push('setClientRole -> ' + JSON.stringify(await call('RtcEngine_setClientRole', { role: 1 })));

    const tokRes = await fetch(opts.tokenEndpoint + '?channelName=' + opts.channel +
      '&uid=' + opts.uid + '&role=publisher&expireSeconds=3600');
    const token = (await tokRes.text()).trim();
    push('token len=' + token.length + ' prefix=' + token.slice(0, 3));

    const joinRes = await call('RtcEngine_joinChannel', {
      token: token,
      channelId: opts.channel,
      uid: opts.uid,
      options: {
        autoSubscribeAudio: true,
        autoSubscribeVideo: true,
        publishCameraTrack: true,
        publishMicrophoneTrack: true,
        clientRoleType: 1,
      },
    });
    push('join -> ' + JSON.stringify(joinRes));

    await new Promise(function (r) { setTimeout(r, 3000); });

    // 查看推流状态
    const pub = await call('RtcEngine_getCallId', {});
    push('callId -> ' + JSON.stringify(pub));
    return { log: log };
  })();
};

(async function () {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--use-fake-ui-for-media-stream',
           '--use-fake-device-for-media-stream', '--autoplay-policy=no-user-gesture-required'],
  });
  const page = await browser.newPage();
  const sdkLog = [];
  page.on('console', function (m) {
    const t = m.text().replace(/%c/g, '').trim();
    if (/Agora-SDK|\[RTC\]|Publish|track-cam|create camera/i.test(t)) sdkLog.push(t.slice(0, 200));
  });
  await page.goto(URL, { waitUntil: 'networkidle2', timeout: 90000 });
  await new Promise(function (r) { setTimeout(r, 5000); });

  const out = await page.evaluate(RUN, {
    appId: 'c83e644f0ca8412ca4299f6fed96222e',
    tokenEndpoint: 'http://127.0.0.1:8787/api/agora/token',
    channel: 'reachly_probe_20260920',
    uid: 778899,
    tag: 'SDK',
  });

  console.log('=== 脚本内日志 ===');
  out.log.forEach(function (l) { console.log('  ' + l); });
  console.log('\n=== SDK 控制台日志 ===');
  sdkLog.slice(-25).forEach(function (l) { console.log('  ' + l); });

  console.log('\n=== 判定 ===');
  const joined = sdkLog.some(function (l) { return /JoinChannelSuccess|join.*success|joined/i.test(l); });
  const camOk = sdkLog.some(function (l) { return /create camera video success/.test(l); });
  const camPub = sdkLog.some(function (l) { return /Publish success, id track-cam/.test(l); });
  console.log('  入会成功    :', joined ? 'YES' : 'NO');
  console.log('  摄像头采集  :', camOk ? 'YES' : 'NO');
  console.log('  视频轨推流  :', camPub ? 'YES' : 'NO');
  await browser.close();
})().catch(function (e) { console.error('FATAL', e); process.exit(1); });
