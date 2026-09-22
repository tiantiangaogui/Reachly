// 端到端验证：Web 上「选图 → 本地预览 → Save → 上传 Cloudinary → 落到本地/云端」。
//
// 关键判据：
//   ① waitForFileChooser 能拿到 → 文件选择器真的打开了（这是用户报的那一条）
//   ② 有 cloudinary POST 且 200 → 上传通道通
//   ③ localStorage 的 reachly.avatar_url 变成 res.cloudinary.com 地址 → 保存真的落地
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const fs = require('fs');
const zlib = require('zlib');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const URL = 'http://127.0.0.1:8123/#/profile/edit';
const PNG = 'C:/project/Reachly/_verify/tmp_avatar_pick.png';

function writePng() {
  const w = 64, h = 64;
  const raw = Buffer.concat(
    Array.from({ length: h }, () => Buffer.concat([Buffer.from([0]), Buffer.alloc(w * 3, 0x2f)])),
  );
  const chunk = (type, data) => {
    const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
    const body = Buffer.concat([Buffer.from(type), data]);
    const crc = Buffer.alloc(4); crc.writeUInt32BE(zlib.crc32(body) >>> 0);
    return Buffer.concat([len, body, crc]);
  };
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(w, 0); ihdr.writeUInt32BE(h, 4);
  ihdr[8] = 8; ihdr[9] = 2;
  fs.writeFileSync(PNG, Buffer.concat([
    Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
    chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0)),
  ]));
}

async function semantics(page) {
  return page.evaluate(() => {
    const out = [];
    document.querySelectorAll('flt-semantics').forEach((el) => {
      const t = (el.textContent || '').trim();
      const r = el.getBoundingClientRect();
      if (t && r.width > 0) {
        out.push({ t, x: Math.round(r.x + r.width / 2), y: Math.round(r.y + r.height / 2) });
      }
    });
    return out;
  });
}

(async () => {
  writePng();
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--disable-setuid-sandbox',
      '--proxy-server=http://127.0.0.1:7897',
      '--proxy-bypass-list=127.0.0.1;localhost',
      '--ignore-certificate-errors'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932, deviceScaleFactor: 2 });

  const cloud = [];
  page.on('response', (r) => {
    if (r.url().includes('cloudinary')) cloud.push(`HTTP ${r.status()} ${r.url().slice(0, 80)}`);
  });
  page.on('console', (m) => {
    const t = m.text();
    if (/avatar|头像|cloudinary|选择图片/i.test(t)) console.log(`[console] ${t.slice(0, 200)}`);
  });

  await page.evaluateOnNewDocument(() => {
    localStorage.setItem('flutter.reachly.signed_in', 'true');
    localStorage.setItem('flutter.reachly.age_verified', 'true');
    localStorage.setItem('flutter.reachly.permissions_done', 'true');
    localStorage.setItem('flutter.reachly.display_name', '"Tester"');
  });

  await page.goto(URL, { waitUntil: 'domcontentloaded', timeout: 120000 });
  await sleep(14000);

  await page.evaluate(() => {
    const ph = document.querySelector('flt-semantics-placeholder');
    if (ph) ph.click();
  });
  await sleep(2000);
  await page.screenshot({ path: 'C:/project/Reachly/_verify/tmp_v2_page.png' });

  const before = await semantics(page);
  console.log('=== 页面语义项 ===');
  before.forEach((n) => console.log(`   "${n.t.slice(0, 40)}" @ (${n.x},${n.y})`));

  // ① 点头像
  console.log('\n① 点击头像 (215,146)');
  await page.mouse.click(215, 146);
  await sleep(2200);

  const sheet = await semantics(page);
  const lib = sheet.find((n) => n.t === 'Choose from library');
  if (!lib) {
    console.log('❌ 弹层里没找到精确的「Choose from library」节点');
    sheet.forEach((n) => console.log(`   "${n.t.slice(0, 40)}" @ (${n.x},${n.y})`));
    await browser.close();
    return;
  }
  console.log(`   弹层已出现，tile 位于 (${lib.x},${lib.y})`);

  // ② 决定性：点它，等文件选择器
  console.log('② 点击「Choose from library」，等文件选择器…');
  let chooser = null;
  try {
    const [c] = await Promise.all([
      page.waitForFileChooser({ timeout: 10000 }),
      page.mouse.click(lib.x, lib.y),
    ]);
    chooser = c;
    console.log('   ✅ 文件选择器打开了');
  } catch (e) {
    console.log('   ❌ 没打开:', e.message.split('\n')[0]);
    const dom = await page.evaluate(() => ({
      host: !!document.querySelector('#flt-image-picker-inputs'),
      inputs: document.querySelectorAll('#flt-image-picker-inputs input[type=file]').length,
    }));
    console.log('   插件 DOM:', JSON.stringify(dom));
    await browser.close();
    return;
  }

  await chooser.accept([PNG]);
  console.log('   已选定文件，等本地预览…');
  await sleep(4000);
  await page.screenshot({ path: 'C:/project/Reachly/_verify/tmp_v2_preview.png' });

  const afterPick = await semantics(page);
  const save = afterPick.find((n) => n.t === 'Save');
  console.log(`   本地预览阶段语义项含 Save: ${!!save}${save ? ` @ (${save.x},${save.y})` : ''}`);

  // ③ 点 Save
  if (!save) {
    console.log('❌ 找不到 Save 按钮');
    await browser.close();
    return;
  }
  console.log('③ 点击 Save，等上传…');
  await page.mouse.click(save.x, save.y);
  await sleep(15000);

  const avatarUrl = await page.evaluate(() =>
    localStorage.getItem('flutter.reachly.avatar_url'));
  console.log('④ localStorage avatar_url =', avatarUrl);
  console.log('⑤ cloudinary 响应:');
  cloud.forEach((c) => console.log('   ' + c));

  await page.screenshot({ path: 'C:/project/Reachly/_verify/tmp_v2_saved.png' });

  // ⑥ 回首页看底栏
  console.log('⑥ 回 /today 看底栏');
  await page.goto('http://127.0.0.1:8123/#/today', { waitUntil: 'domcontentloaded' });
  await sleep(9000);
  await page.screenshot({ path: 'C:/project/Reachly/_verify/tmp_v2_today.png' });
  const nav = await page.evaluate(() => {
    const out = [];
    document.querySelectorAll('flt-semantics').forEach((el) => {
      const t = (el.textContent || '').trim();
      const r = el.getBoundingClientRect();
      if (t && r.top > 820 && r.width > 0) {
        out.push(`"${t.slice(0, 20)}" @ (${Math.round(r.x)},${Math.round(r.y)}) ${Math.round(r.width)}x${Math.round(r.height)}`);
      }
    });
    return out;
  });
  console.log('   底栏语义项:', JSON.stringify(nav));

  await browser.close();
})();
