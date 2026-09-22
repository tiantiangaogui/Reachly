// Reachly MVP 闭环验收 v2：用语义节点 boundingBox 做真实点击。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');

const URL = 'http://127.0.0.1:8099/';
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const results = [];
const log = (step, ok, detail) => {
  results.push({ step, ok });
  console.log(`${ok ? 'PASS' : 'FAIL'} | ${step} | ${detail}`);
};

async function enableSemantics(page) {
  await page.evaluate(() => {
    const ph = document.querySelector('flt-semantics-placeholder');
    if (ph) ph.click();
  });
  await sleep(1500);
}

async function readTexts(page) {
  return page.evaluate(() => {
    const host = document.querySelector('flt-semantics-host');
    if (!host) return [];
    return Array.from(host.querySelectorAll('*'))
      .map((el) => (el.textContent || '').trim())
      .filter(Boolean)
      .filter((v, i, a) => a.indexOf(v) === i);
  });
}

const has = (texts, re) => texts.some((t) => re.test(t));

// 在语义节点上找文本并返回其可点祖先的中心坐标，然后鼠标点击
async function tapText(page, needle, exact = false) {
  const box = await page.evaluate((target, wantExact) => {
    const host = document.querySelector('flt-semantics-host');
    if (!host) return null;
    const nodes = Array.from(host.querySelectorAll('*'));
    for (const el of nodes) {
      const t = (el.textContent || '').trim();
      const hit = wantExact
        ? t === target || t.split('\n').every((s) => s.trim() === target)
        : (t.includes(target) && t.length < 80);
      if (!hit) continue;
      // 向上找带 role 的可点祖先，取它
      let target_el = el;
      let cur = el;
      for (let i = 0; i < 5 && cur; i++) {
        if (cur.getAttribute && cur.getAttribute('role')) {
          target_el = cur;
          break;
        }
        cur = cur.parentElement;
      }
      const r = target_el.getBoundingClientRect();
      if (r.width > 0 && r.height > 0) {
        return { x: r.x + r.width / 2, y: r.y + r.height / 2, w: r.width, h: r.height, text: t };
      }
    }
    return null;
  }, needle, exact);

  if (!box) return null;
  await page.mouse.click(box.x, box.y);
  await sleep(1100);
  await enableSemantics(page);
  return box;
}

// 按屏幕坐标直接点击（用于语义不可靠的控件）
async function tapAt(page, x, y) {
  await page.mouse.click(x, y);
  await sleep(1100);
  await enableSemantics(page);
}

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--disable-setuid-sandbox'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932, deviceScaleFactor: 2 });

  const errors = [];
  page.on('pageerror', (e) => errors.push('pageerror: ' + e.message));
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push('console: ' + m.text());
  });

  await page.goto(URL, { waitUntil: 'networkidle2', timeout: 90000 });
  await sleep(6000);
  await enableSemantics(page);

  let texts = await readTexts(page);
  log('P1 落地欢迎/登录页', has(texts, /Continue with Apple/i) || has(texts, /Get started/i),
      texts.filter((t) => t.length < 50).slice(0, 4).join(' / '));

  // Apple 登录
  await tapText(page, 'Continue with Apple');
  texts = await readTexts(page);
  log('P2 进入年龄门', has(texts, /How old are you/i), texts.filter((t) => t.length < 50).slice(0, 5).join(' / '));

  // 选 13+
  let box = await tapText(page, 'I am 13 or older');
  texts = await readTexts(page);
  log('P3 选中 13+（按钮激活）', box !== null, box ? `tapped@(${Math.round(box.x)},${Math.round(box.y)})` : 'not found');

  // Continue（精确匹配，避免命中卡片内 "Continue setting up..." 子文案）
  await tapText(page, 'Continue', true);
  texts = await readTexts(page);
  const atPerm = has(texts, /camera|microphone|Allow|permission/i);
  log('P4 进入权限页或首页', atPerm || has(texts, /Today|Streak|quest/i),
      texts.filter((t) => t.length < 50).slice(0, 8).join(' / '));

  // 权限页：逐个授权 Camera / Microphone，再继续
  if (atPerm) {
    for (let i = 0; i < 4; i++) {
      const t = await readTexts(page);
      // 还有未授权的 required 权限时，点第一个 Allow
      const allowCount = t.filter((x) => x.trim() === 'Allow').length;
      if (allowCount === 0) break;
      await tapText(page, 'Allow', true);
    }
    await tapText(page, 'Continue', true);
    texts = await readTexts(page);
    // 若仍停在权限页，用 Not now 兜底
    if (has(texts, /A few permissions/i)) {
      await tapText(page, 'Not now', true);
      texts = await readTexts(page);
    }
  }

  const atToday = has(texts, /Today|Streak|Lv|Ember|quest/i);
  log('P5 落地首页 Today', atToday, texts.filter((t) => t.length < 55).slice(0, 14).join(' / '));
  await page.screenshot({ path: 'shot_today.png' });

  // 打开任务板
  await tapText(page, 'Quest');
  texts = await readTexts(page);
  const atQuests = has(texts, /This week|Monthly|Today/i);
  log('P6 任务板可达', atQuests, texts.filter((t) => t.length < 55).slice(0, 14).join(' / '));
  await page.screenshot({ path: 'shot_quests.png' });

  // 从任务板发起通话
  await tapText(page, 'Start');
  texts = await readTexts(page);
  log('P7 通话设置页', has(texts, /Call now|Video|Voice/i),
      texts.filter((t) => t.length < 55).slice(0, 12).join(' / '));
  await page.screenshot({ path: 'shot_setup.png' });

  // 发起通话 → 来电页
  await tapText(page, 'Call now');
  texts = await readTexts(page);
  log('P8 来电页', has(texts, /Connect|Cancel|incoming|Ringing/i),
      texts.filter((t) => t.length < 55).slice(0, 10).join(' / '));
  await page.screenshot({ path: 'shot_incoming.png' });

  await browser.close();

  console.log('\n===== RUNTIME ERRORS =====');
  console.log(errors.length ? errors.slice(0, 12).join('\n') : '(none)');
  console.log('\n===== SCORE =====');
  console.log(`pass=${results.filter((r) => r.ok).length}/${results.length}`);
})();
