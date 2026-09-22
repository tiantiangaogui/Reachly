// 视频链路验证：给两端各注入一路合成摄像头（canvas.captureStream），
// 绕开 headless fake-device「音频占用后视频不可用」的限制，
// 从而真正走通「发布视频轨 -> 对端订阅 -> 远端首帧到达」这条路径。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const URL = 'http://127.0.0.1:8123/';

function synthCamera() {
  const orig = navigator.mediaDevices.getUserMedia.bind(navigator.mediaDevices);
  navigator.mediaDevices.getUserMedia = async function (constraints) {
    const needVideo = constraints && constraints.video;
    if (!needVideo) return orig(constraints);
    const canvas = document.createElement('canvas');
    canvas.width = 640;
    canvas.height = 480;
    const ctx = canvas.getContext('2d');
    let t = 0;
    setInterval(function () {
      t += 1;
      ctx.fillStyle = 'hsl(' + ((t * 4) % 360) + ', 70%, 50%)';
      ctx.fillRect(0, 0, 640, 480);
      ctx.fillStyle = '#ffffff';
      ctx.font = '48px sans-serif';
      ctx.fillText(window.__peerTag || 'cam', 40, 240);
    }, 40);
    const stream = canvas.captureStream(25);
    window.__synthStream = stream;
    return stream;
  };
  try {
    const set = function (k, v) { localStorage.setItem('flutter.' + k, JSON.stringify(v)); };
    set('reachly.user_id', window.__uidTag);
    set('reachly.display_name', 'Peer');
    localStorage.setItem('flutter.reachly.signed_in', 'true');
    localStorage.setItem('flutter.reachly.age_verified', 'true');
    localStorage.setItem('flutter.reachly.permissions_done', 'true');
    localStorage.setItem('flutter.reachly.notify_enabled', 'true');
    localStorage.setItem('flutter.reachly.do_not_disturb', 'false');
  } catch (_) {}
}

async function sem(page) {
  await page.evaluate(function () {
    const ph = document.querySelector('flt-semantics-placeholder');
    if (ph) ph.click();
  });
  await new Promise(function (r) { setTimeout(r, 900); });
}

async function clickText(page, name) {
  const hit = await page.evaluate(function (target) {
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
  await page.mouse.click(hit.x, hit.y);
  return hit;
}

async function mk(browser, uid, tag) {
  const ctx = await browser.createBrowserContext();
  const page = await ctx.newPage();
  await page.setViewport({ width: 430, height: 932 });
  await page.evaluateOnNewDocument(function (u, g) {
    window.__uidTag = u;
    window.__peerTag = g;
  }, uid, tag);
  const log = [];
  page.on('console', function (m) {
    const t = m.text().replace(/%c/g, '').trim();
    if (/\[RTC\]|remote user|first remote frame|Publish success|video track|create camera/i.test(t)) {
      log.push(t.slice(0, 170));
    }
  });
  await page.goto(URL, { waitUntil: 'domcontentloaded', timeout: 90000 });
  await page.evaluate(synthCamera);
  return { page: page, log: log };
}

async function enterCall(page) {
  await page.reload({ waitUntil: 'networkidle2', timeout: 90000 });
  await new Promise(function (r) { setTimeout(r, 10000); });
  await sem(page);
  await clickText(page, 'Call now');
  await new Promise(function (r) { setTimeout(r, 2200); });
  await sem(page);
  await clickText(page, 'Call now');
  await new Promise(function (r) { setTimeout(r, 2200); });
  await sem(page);
  await clickText(page, 'Call now');
  await new Promise(function (r) { setTimeout(r, 4000); });
  await sem(page);
  await clickText(page, 'Connect');
}

(async function () {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--use-fake-ui-for-media-stream',
           '--use-fake-device-for-media-stream', '--autoplay-policy=no-user-gesture-required'],
  });
  const A = await mk(browser, 'uid-alpha-111', 'AAA');
  const B = await mk(browser, 'uid-bravo-222', 'BBB');

  await Promise.all([enterCall(A.page), enterCall(B.page)]);
  await new Promise(function (r) { setTimeout(r, 22000); });

  const uiText = async function (p) {
    return p.evaluate(function () {
      const out = [];
      document.querySelectorAll('flt-semantics, [role]').forEach(function (n) {
        const t = (n.textContent || '').trim();
        if (t && t.length < 40) out.push(t);
      });
      return Array.from(new Set(out));
    });
  };
  const canvases = async function (p) {
    return p.evaluate(function () {
      const els = Array.from(document.querySelectorAll('div[id^="agora"], canvas, video'));
      return els.map(function (e) {
        return e.tagName + '#' + (e.id || '(noid)') + ' ' + (e.width || '') + 'x' + (e.height || '');
      });
    });
  };

  const pairs = [['A', A], ['B', B]];
  for (let i = 0; i < pairs.length; i++) {
    const name = pairs[i][0];
    const P = pairs[i][1];
    const ui = await uiText(P.page);
    const cv = await canvases(P.page);
    console.log('\n########## ' + name + ' ##########');
    console.log('create camera:', P.log.some(function (l) { return /create camera video track/.test(l); }) ? 'YES' : 'NO');
    console.log('video Publish:', P.log.some(function (l) { return /Publish success/.test(l); }) ? 'YES' : 'NO');
    console.log('onUserJoined :', P.log.some(function (l) { return /remote user joined/.test(l); }) ? 'YES' : 'NO');
    console.log('远端首帧     :', P.log.some(function (l) { return /first remote frame/.test(l); }) ? 'YES' : 'NO');
    console.log('Waiting 占位 :', ui.some(function (t) { return /Waiting for video/.test(t); }) ? 'YES' : 'NO');
    console.log('渲染元素     :', JSON.stringify(cv));
    console.log('关键日志     :');
    P.log.filter(function (l) { return /\[RTC\]|Publish|frame|camera/.test(l); }).slice(-7).forEach(function (l) {
      console.log('   ' + l);
    });
    await P.page.screenshot({ path: 'video_' + name + '.png' });
  }
  await browser.close();
})().catch(function (e) { console.error('FATAL', e); process.exit(1); });
