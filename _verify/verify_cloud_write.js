// 验证 Firestore 云端写入：跑一遍注册闭环，然后检查云端是否真的落库。
// 重点不是 UI 是否跳转，而是「云端数据有没有写进去」——那才是这次改动的目的。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const fs = require('fs');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const lsBool = (k, v) => `localStorage.setItem('flutter.reachly.${k}', '${v}');`;
const lsStr = (k, v) =>
  `localStorage.setItem('flutter.reachly.${k}', JSON.stringify(${JSON.stringify(v)}));`;

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    // Firebase 域名在本地网络不可直连，必须走本机代理，
    // 否则所有 firestore/identitytoolkit 请求都会失败，
    // 表现为「云端写入 0 次」的假象。
    args: [
      '--no-sandbox',
      '--disable-setuid-sandbox',
      '--proxy-server=http://127.0.0.1:7897',
      // 代理只用于外网；本地预览服务器必须直连，否则会 502。
      '--proxy-bypass-list=127.0.0.1;localhost',
      '--ignore-certificate-errors',
    ],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932, deviceScaleFactor: 2 });

  const errors = [];
  page.on('pageerror', (e) => errors.push('pageerror: ' + e.message));
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push('console: ' + m.text());
  });

  // 记录网络层：Firestore 写入会打到 firestore.googleapis.com
  const fsCalls = [];
  page.on('response', async (res) => {
    const u = res.url();
    if (!u.includes('firestore.googleapis.com')) return;
    const method = res.request().method();
    if (method === 'GET') return; // 只看写入
    fsCalls.push({ url: u.split('/documents/')[1] || u, status: res.status(), method });
  });

  await page.goto('http://127.0.0.1:8099/', { waitUntil: 'domcontentloaded', timeout: 90000 });
  await sleep(2500);

  // 清空本地 + 清空 Firebase Auth 持久化，强制走一遍完整注册（含匿名登录）
  await page.evaluate(`
    localStorage.clear();
    ${lsBool('signed_in', 'true')}
    ${lsBool('age_verified', 'true')}
    ${lsBool('permissions_done', 'true')}
    ${lsStr('display_name', 'CloudTester')}
  `);
  await page.reload({ waitUntil: 'networkidle2' });
  await sleep(8000);

  const sem = async () => {
    await page.evaluate(() => {
      const ph = document.querySelector('flt-semantics-placeholder');
      if (ph) ph.click();
    });
    await sleep(1300);
  };
  const texts = async () =>
    page.evaluate(() => {
      const h = document.querySelector('flt-semantics-host');
      return h
        ? Array.from(h.querySelectorAll('*'))
            .map((e) => (e.textContent || '').trim())
            .filter(Boolean)
            .filter((v, i, a) => a.indexOf(v) === i)
        : [];
    });
  const has = (t, re) => t.some((x) => re.test(x));

  await sem();
  let t = await texts();
  console.log('首页文本样本:', t.filter((x) => x.length < 40).slice(0, 10).join(' / '));

  // 读本地 uid，供后续去云端核对
  const localUid = await page.evaluate(
    () => localStorage.getItem('flutter.reachly.user_id') || ''
  );
  console.log('本地 uid:', localUid || '(空)');

  // 登录态是否真的建立了 Firebase 账号
  const fbKeys = await page.evaluate(() =>
    Object.keys(localStorage).filter((k) => k.includes('firebase') || k.includes('authUser'))
  );
  console.log('Firebase 相关 localStorage 键:', fbKeys);

  const report = {
    homeRendered: has(t, /Lv|Good (morning|afternoon|evening)/),
    localUid,
    fbKeys,
    fsWrites: fsCalls,
    errors,
  };
  fs.writeFileSync('cloud_check.json', JSON.stringify(report, null, 2));
  console.log('首页渲染:', report.homeRendered);
  console.log('Firestore 写入调用数:', fsCalls.length);
  fsCalls.slice(0, 12).forEach((c) => console.log('  ', c.method, c.status, c.url));

  await browser.close();
  console.log('\n===== RUNTIME ERRORS =====');
  console.log(errors.length ? errors.slice(0, 8).join('\n') : '(none)');
})();
