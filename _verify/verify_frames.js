// 判定「视频链路是否真的通」的决定性测试。
//
// 反复出现的两种现象都需要一个不含竞态的证据：
//   - create camera video success  （说明采集成功）
//   - Publish success, id track-cam-xxx （说明视频轨真的推上去了）
//   - DIV#agora-video-player-track-cam-xxx / VIDEO#video_track-... （说明渲染器已挂载）
//
// 这里用「同页两个 iframe」：iframe 之间 localStorage 隔离用不同 origin 端口实现，
// 且两者都在同一浏览器进程里、时序完全由我们掌控，排除 getUserMedia 抢跑。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const URL = 'http://127.0.0.1:8123/';

function patch(sid, tag) {
  window.__uidTag = sid;
  window.__peerTag = tag;
  window.__videoRec = [];

  function makeSynth() {
    const canvas = document.createElement('canvas');
    canvas.width = 640;
    canvas.height = 480;
    const ctx = canvas.getContext('2d');
    let t = 0;
    setInterval(function () {
      t += 1;
      ctx.fillStyle = 'hsl(' + ((t * 3) % 360) + ', 80%, 45%)';
      ctx.fillRect(0, 0, 640, 480);
      ctx.fillStyle = '#ffffff';
      ctx.font = 'bold 64px sans-serif';
      ctx.fillText(tag, 40, 200);
    }, 33);
    const s = canvas.captureStream(25);
    window.__videoRec.push('synth stream created, tracks=' + s.getVideoTracks().length);
    return s;
  }

  const md = navigator.mediaDevices;
  const orig = md.getUserMedia.bind(md);
  md.getUserMedia = function (constraints) {
    if (constraints && constraints.video) {
      window.__videoRec.push('getUserMedia(video) intercepted');
      return Promise.resolve(makeSynth());
    }
    return orig(constraints);
  };

  try {
    const set = function (k, v) { localStorage.setItem('flutter.' + k, JSON.stringify(v)); };
    set('reachly.user_id', sid);
    set('reachly.display_name', 'Peer');
    localStorage.setItem('flutter.reachly.signed_in', 'true');
    localStorage.setItem('flutter.reachly.age_verified', 'true');
    localStorage.setItem('flutter.reachly.permissions_done', 'true');
    localStorage.setItem('flutter.reachly.notify_enabled', 'true');
    localStorage.setItem('flutter.reachly.do_not_disturb', 'false');
  } catch (_) {}
}

async function sem(frame) {
  await frame.evaluate(function () {
    const ph = document.querySelector('flt-semantics-placeholder');
    if (ph) ph.click();
  });
  await new Promise(function (r) { setTimeout(r, 900); });
}

async function clickText(frame, name) {
  const hit = await frame.evaluate(function (target) {
    const vis = Array.from(document.querySelectorAll('flt-semantics, [role]'))
      .filter(function (n) { return (n.textContent || '').trim().startsWith(target); })
      .filter(function (n) {
        const r = n.getBoundingClientRect();
        return r.width > 0 && r.height > 0;
      });
    if (!vis.length) return null;
    const n = vis[vis.length - 1];
    const r = n.getBoundingClientRect();
    return { x: r.x + r.width / 2, y: r.y + r.height / 2 };
  }, name);
  if (!hit) return null;
  await frame.page().mouse.click(hit.x, hit.y);
  return hit;
}

async function drive(frame, label) {
  await frame.goto(URL, { waitUntil: 'domcontentloaded', timeout: 90000 });
  await frame.evaluate(patch, 'uid-' + label + '-111', label.toUpperCase());
  await frame.goto(frame.url(), { waitUntil: 'networkidle2', timeout: 90000 });
  await new Promise(function (r) { setTimeout(r, 11000); });
  await sem(frame);
  await clickText(frame, 'Call now');
  await new Promise(function (r) { setTimeout(r, 2200); });
  await sem(frame);
  await clickText(frame, 'Call now');
  await new Promise(function (r) { setTimeout(r, 2200); });
  await sem(frame);
  await clickText(frame, 'Call now');
  await new Promise(function (r) { setTimeout(r, 4000); });
  await sem(frame);
  await clickText(frame, 'Connect');
}

(async function () {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--use-fake-ui-for-media-stream',
           '--use-fake-device-for-media-stream', '--autoplay-policy=no-user-gesture-required'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 900, height: 1000 });

  // 两个 iframe 指向同一站点；用 query 无法隔离 localStorage，
  // 所以让第二个 iframe 用 127.0.0.1 与 localhost 的差异来隔离存储分区。
  await page.goto(URL, { waitUntil: 'domcontentloaded', timeout: 90000 });

  const logs = { A: [], B: [] };
  page.on('console', function (m) {
    const t = m.text().replace(/%c/g, '').trim();
    if (/\[RTC\]|video success|Publish success|first remote|remote user/.test(t)) {
      const tag = /uid=2022048515|AAA/.test(t) ? 'A' : 'B';
      logs[tag].push(t.slice(0, 170));
    }
  });

  // 顺序执行：A 先进频道稳定，再让 B 进来 —— 保证 A 必然收到 onUserJoined。
  const fA = page.mainFrame();
  await drive(fA, 'aaa');
  await new Promise(function (r) { setTimeout(r, 12000); });

  const el = await page.$('body');
  const iframeHandle = await page.evaluateHandle(function () {
    const f = document.createElement('iframe');
    f.src = 'http://localhost:8123/';
    f.style.cssText = 'width:430px;height:932px;border:0';
    document.body.appendChild(f);
    return f;
  });
  const frameB = await iframeHandle.contentFrame();
  await new Promise(function (r) { setTimeout(r, 2000); });
  await drive(frameB, 'bbb');
  await new Promise(function (r) { setTimeout(r, 24000); });

  const probe = async function (frame) {
    return frame.evaluate(function () {
      const out = { videoRec: window.__videoRec || [], nodes: [] };
      document.querySelectorAll('div[id^="agora"], video').forEach(function (e) {
        out.nodes.push(e.tagName + '#' + (e.id || '(noid)') + ' ' +
          (e.tagName === 'VIDEO' ? e.videoWidth + 'x' + e.videoHeight : ''));
      });
      const sem = [];
      document.querySelectorAll('flt-semantics, [role]').forEach(function (n) {
        const t = (n.textContent || '').trim();
        if (t && t.length < 40) sem.push(t);
      });
      out.ui = Array.from(new Set(sem));
      return out;
    });
  };

  const ra = await probe(fA);
  const rb = await probe(frameB);
  console.log('########## A (main frame) ##########');
  console.log('getUserMedia 记录:', JSON.stringify(ra.videoRec));
  console.log('渲染节点:', JSON.stringify(ra.nodes));
  console.log('UI:', JSON.stringify(ra.ui));
  console.log('日志:');
  logs.A.slice(-10).forEach(function (l) { console.log('   ' + l); });

  console.log('\n########## B (iframe) ##########');
  console.log('getUserMedia 记录:', JSON.stringify(rb.videoRec));
  console.log('渲染节点:', JSON.stringify(rb.nodes));
  console.log('UI:', JSON.stringify(rb.ui));
  console.log('日志:');
  logs.B.slice(-10).forEach(function (l) { console.log('   ' + l); });

  await page.screenshot({ path: 'e2e_frames.png' });
  await browser.close();
})().catch(function (e) { console.error('FATAL', e); process.exit(1); });
