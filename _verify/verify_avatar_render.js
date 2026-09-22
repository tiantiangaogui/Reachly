// 用一张「明显不是黑色」的图走完整流程，判定上传后头像是否正常渲染。
// 上一轮的测试图是 #2f2f2f 深灰，恰好无法区分「渲染正常」与「渲染成黑的」。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const fs = require('fs');
const zlib = require('zlib');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const URL = 'http://127.0.0.1:8123/#/profile/edit';
const PNG = 'C:/project/Reachly/_verify/tmp_avatar_bright.png';

// 128x128 四象限纯色：红 / 绿 / 蓝 / 黄。任何一象限缺失或拍平都一眼可见。
function writeBrightPng() {
  const w = 128, h = 128;
  const rows = [];
  for (let y = 0; y < h; y++) {
    const row = Buffer.alloc(1 + w * 3);
    row[0] = 0;
    for (let x = 0; x < w; x++) {
      let c;
      if (y < h / 2) c = x < w / 2 ? [255, 40, 40] : [40, 220, 80];
      else c = x < w / 2 ? [50, 90, 255] : [255, 210, 40];
      row[1 + x * 3] = c[0]; row[2 + x * 3] = c[1]; row[3 + x * 3] = c[2];
    }
    rows.push(row);
  }
  const raw = Buffer.concat(rows);
  const chunk = (type, data) => {
    const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
    const body = Buffer.concat([Buffer.from(type), data]);
    const crc = Buffer.alloc(4); crc.writeUInt32BE(zlib.crc32(body) >>> 0);
    return Buffer.concat([len, body, crc]);
  };
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(w, 0); ihdr.writeUInt32BE(h, 4);
  ihdr[8] = 8; ihdr[9] = 2;   // 8-bit RGB (无 alpha，排除透明导致的观感问题)
  fs.writeFileSync(PNG, Buffer.concat([
    Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
    chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0)),
  ]));
  console.log('测试图已生成：128x128 四象限（红/绿/蓝/黄），无 alpha');
}

async function semantics(page) {
  return page.evaluate(() => {
    const out = [];
    document.querySelectorAll('flt-semantics').forEach((el) => {
      const t = (el.textContent || '').trim();
      const r = el.getBoundingClientRect();
      if (t && r.width > 0) out.push({ t, x: Math.round(r.x + r.width / 2), y: Math.round(r.y + r.height / 2) });
    });
    return out;
  });
}

(async () => {
  writeBrightPng();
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
  page.on('response', async (r) => {
    if (r.url().includes('cloudinary') && r.request().method() === 'POST') {
      cloud.push(`POST HTTP ${r.status()}`);
      try { cloud.push('  body: ' + (await r.text()).slice(0, 400)); } catch (_) {}
    }
  });
  page.on('console', (m) => {
    const t = m.text();
    if (/image|头像|avatar|Cloudinary|选择|读取/i.test(t)) console.log(`[console] ${t.slice(0, 220)}`);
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

  console.log('① 点头像');
  await page.mouse.click(215, 146);
  await sleep(2200);
  const sheet = await semantics(page);
  const lib = sheet.find((n) => n.t === 'Choose from library');
  if (!lib) { console.log('❌ 弹层没出现'); await browser.close(); return; }

  console.log('② 选图 + 文件选择器');
  const [chooser] = await Promise.all([
    page.waitForFileChooser({ timeout: 10000 }),
    page.mouse.click(lib.x, lib.y),
  ]);
  await chooser.accept([PNG]);
  await sleep(4000);
  await page.screenshot({ path: 'C:/project/Reachly/_verify/tmp_bright_preview.png' });
  console.log('   本地预览截图已存');

  const s2 = await semantics(page);
  const save = s2.find((n) => n.t === 'Save');
  console.log('③ 点 Save');
  await page.mouse.click(save.x, save.y);
  await sleep(16000);

  const avatarUrl = await page.evaluate(() => localStorage.getItem('flutter.reachly.avatar_url'));
  console.log('④ avatar_url =', avatarUrl);
  console.log('⑤ cloudinary:');
  cloud.forEach((c) => console.log('   ' + c));
  await page.screenshot({ path: 'C:/project/Reachly/_verify/tmp_bright_saved.png' });

  // ⑥ 再刷新一次，纯走 Image.network（不走本地预览），看线上图渲染成什么样
  console.log('⑥ 刷新页面，只看 Image.network 渲染结果');
  await page.reload({ waitUntil: 'domcontentloaded' });
  await sleep(14000);
  await page.screenshot({ path: 'C:/project/Reachly/_verify/tmp_bright_reload.png' });
  console.log('   刷新后截图已存');

  await browser.close();
})();
