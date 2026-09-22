// 视频端到端验证（强化版）：
// 关键是让**两端都真的发布视频轨**，这样双方都能收到远端首帧。
//
// 上一版的漏洞：合成摄像头只在「首次 goto 之后」注入，
// 而 Flutter 启动时会先自行调用 getUserMedia，抢在注入之前，
// 于是 A 端拿到的是 fake-device（在 headless 下失败）。
// 现在改成：在页面脚本执行前就把 getUserMedia 替换掉，
// 且不依赖任何 DOM（用 OffscreenCanvas/普通 canvas 都行，此时 document 已可用）。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const URL = 'http://127.0.0.1:8123/';

function installSynthCamera(sid, tag) {
  window.__uidTag = sid;
  window.__peerTag = tag;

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
      ctx.fillRect(40, 300, (t * 3) % 560, 40);
    }, 33);
    return canvas.captureStream(25);
  }

  // 尽早覆盖：这段脚本在文档创建后立即执行，早于 Flutter 引擎读写设备。
  const md = navigator.mediaDevices;
  if (md && md.getUserMedia) {
    const orig = md.getUserMedia.bind(md);
    md.getUserMedia = function (constraints) {
      const wantVideo = constraints && constraints.video;
      if (!wantVideo) return orig(constraints);
      try {
        return Promise.resolve(makeSynth());
      } catch (e) {
        return orig(constraints);
      }
    };
  }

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

async function mk(browser, sid, tag) {
  const ctx = await browser.createBrowserContext();
  const page = await ctx.newPage();
  await page.setViewport({ width: 430, height: 932 });
  // 先落地一次拿到 origin，再把「合成摄像头 + 登录态」一起装上，最后 reload。
  await page.goto(URL, { waitUntil: 'domcontentloaded', timeout: 90000 });
  await page.evaluate(installSynthCamera, sid, tag);
  const log = [];
  page.on('console', function (m) {
    const t = m.text().replace(/%c/g, '').trim();
    if (/\[RTC\]|remote user|first remote frame|Publish success|create camera/i.test(t)) {
      log.push(t.slice(0, 180));
    }
  });
  return { page: page, log: log };
}

async function enterCall(page) {
  await page.reload({ waitUntil: 'networkidle2', timeout: 90000 });
  await new Promise(function (r) { setTimeout(r, 11000); });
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
    headless: false,
    args: ['--no-sandbox', '--use-fake-ui-for-media-stream',
           '--use-fake-device-for-media-stream', '--autoplay-policy=no-user-gesture-required'],
  });
  const A = await mk(browser, 'uid-alpha-111', 'AAA');
  const B = await mk(browser, 'uid-bravo-222', 'BBB');

  await Promise.all([enterCall(A.page), enterCall(B.page)]);
  await new Promise(function (r) { setTimeout(r, 24000); });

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
  // 查 Agora 真实渲染节点：video 元素是否存在且有尺寸
  const renderNodes = async function (p) {
    return p.evaluate(function () {
      const out = [];
      document.querySelectorAll('div[id^="agora"], video').forEach(function (e) {
        let vw = 0, vh = 0;
        if (e.tagName === 'VIDEO') { vw = e.videoWidth; vh = e.videoHeight; }
        out.push(e.tagName + '#' + (e.id || '(noid)') + ' ' + vw + 'x' + vh);
      });
      return out;
    });
  };

  const pairs = [['A', A], ['B', B]];
  for (let i = 0; i < pairs.length; i++) {
    const name = pairs[i][0];
    const P = pairs[i][1];
    const ui = await uiText(P.page);
    const nodes = await renderNodes(P.page);
    console.log('\n########## ' + name + ' ##########');
    console.log('create camera :', P.log.some(function (l) { return /create camera video success/.test(l); }) ? 'YES' : 'NO');
    console.log('推视频轨      :', P.log.some(function (l) { return /Publish success, id track-cam/.test(l); }) ? 'YES' : 'NO');
    console.log('onUserJoined  :', P.log.some(function (l) { return /remote user joined/.test(l); }) ? 'YES' : 'NO');
    console.log('远端首帧      :', P.log.some(function (l) { return /first remote frame/.test(l); }) ? 'YES' : 'NO');
    console.log('Waiting 占位  :', ui.some(function (t) { return /Waiting for video/.test(t); }) ? 'YES' : 'NO');
    console.log('渲染节点      :', JSON.stringify(nodes));
    console.log('日志:');
    P.log.filter(function (l) { return /\[RTC\]|video success|Publish success|first remote/.test(l); })
      .slice(-8).forEach(function (l) { console.log('   ' + l); });
    await P.page.screenshot({ path: 'e2e_' + name + '.png' });
  }
  await browser.close();
})().catch(function (e) { console.error('FATAL', e); process.exit(1); });
