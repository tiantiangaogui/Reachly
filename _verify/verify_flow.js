// Reachly MVP 闭环验收：打开 Flutter 无障碍树，按真实文本断言。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');

const URL = 'http://127.0.0.1:8099/';
const results = [];
const log = (step, ok, detail) => {
  results.push({ step, ok, detail });
  console.log(`${ok ? 'PASS' : 'FAIL'} | ${step} | ${detail}`);
};

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// 收集无障碍树中的全部文本
async function readSemantics(page) {
  return page.evaluate(() => {
    const host = document.querySelector('flt-semantics-host') || document.body;
    const out = [];
    host.querySelectorAll('*').forEach((el) => {
      const t = (el.textContent || '').trim();
      if (t) out.push(t);
    });
    // 去重 + 合并
    return Array.from(new Set(out));
  });
}

// 打开无障碍树（点一下 flt-semantics-placeholder）
async function enableSemantics(page) {
  await page.evaluate(() => {
    const ph = document.querySelector('flt-semantics-placeholder');
    if (ph) ph.click();
  });
  await sleep(1200);
}

// 按文本精确匹配可点击元素（role 节点或带 semantics 的实际节点）
async function clickByText(page, text) {
  const clicked = await page.evaluate((target) => {
    const host = document.querySelector('flt-semantics-host') || document.body;
    const nodes = Array.from(host.querySelectorAll('*'));
    // 找 textContent 精确等于目标的节点
    for (const el of nodes) {
      const t = (el.textContent || '').trim();
      if (t === target) {
        // 优先点有 role 的祖先/兄弟
        let cur = el;
        for (let i = 0; i < 4 && cur; i++) {
          if (cur.getAttribute && cur.getAttribute('role')) {
            cur.click();
            return 'role:' + cur.getAttribute('role');
          }
          cur = cur.parentElement;
        }
        el.click();
        return 'plain';
      }
    }
    return null;
  }, text);
  await sleep(900);
  return clicked;
}

// 点击含指定子串的第一个可点节点
async function clickContains(page, needle) {
  const clicked = await page.evaluate((target) => {
    const host = document.querySelector('flt-semantics-host') || document.body;
    const nodes = Array.from(host.querySelectorAll('*'));
    for (const el of nodes) {
      const t = (el.textContent || '').trim();
      if (t && t.includes(target) && t.length < 60) {
        let cur = el;
        for (let i = 0; i < 4 && cur; i++) {
          if (cur.getAttribute && cur.getAttribute('role')) {
            cur.click();
            return 'role:' + cur.getAttribute('role') + '|' + t;
          }
          cur = cur.parentElement;
        }
        el.click();
        return 'plain|' + t;
      }
    }
    return null;
  }, needle);
  await sleep(900);
  return clicked;
}

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--disable-setuid-sandbox', '--window-size=430,932'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932, deviceScaleFactor: 2 });

  const errors = [];
  page.on('pageerror', (e) => errors.push('pageerror: ' + e.message));
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push('console: ' + m.text());
  });

  await page.goto(URL, { waitUntil: 'networkidle2', timeout: 90000 });
  await sleep(5000);
  await enableSemantics(page);

  let texts = await readSemantics(page);
  log('初始落地页', texts.some((t) => /Sign in|Apple|Reachly|Get started/i.test(t)),
      texts.filter((t) => t.length < 40).slice(0, 8).join(' / '));

  // 走到 signin
  if (!texts.some((t) => /Sign in|Apple/i.test(t))) {
    await clickContains(page, 'Get started');
    await sleep(1200);
    await enableSemantics(page);
    texts = await readSemantics(page);
  }
  log('进入登录页', texts.some((t) => /Sign in|Apple/i.test(t)),
      texts.filter((t) => t.length < 40).slice(0, 8).join(' / '));

  // 点 Apple 登录
  await clickContains(page, 'Apple');
  await sleep(1500);
  await enableSemantics(page);
  texts = await readSemantics(page);
  log('登录后进入年龄门/权限/首页',
      texts.some((t) => /13|Age|permission|Today|quest/i.test(t)),
      texts.filter((t) => t.length < 45).slice(0, 10).join(' / '));

  // 若在年龄门，选 13+ 继续
  if (texts.some((t) => /13 and older|I am 13|Age/i.test(t))) {
    await clickContains(page, '13');
    await sleep(600);
    await clickContains(page, 'Continue');
    await sleep(1200);
    await enableSemantics(page);
    texts = await readSemantics(page);
  }
  // 若在权限页，授权继续
  if (texts.some((t) => /camera|microphone|Allow/i.test(t))) {
    await clickContains(page, 'Allow');
    await sleep(600);
    await clickContains(page, 'Continue');
    await sleep(1200);
    await enableSemantics(page);
    texts = await readSemantics(page);
  }

  log('落地首页 Today', texts.some((t) => /Today|Streak|Lv|quest|Friend/i.test(t)),
      texts.filter((t) => t.length < 45).slice(0, 12).join(' / '));

  // 进入任务板
  const wentQuests = await clickContains(page, 'Quest');
  await sleep(1200);
  await enableSemantics(page);
  texts = await readSemantics(page);
  log('任务板可达', texts.some((t) => /Today|This week|Monthly|min/i.test(t)),
      `clicked=${wentQuests} | ` + texts.filter((t) => t.length < 45).slice(0, 12).join(' / '));

  await browser.close();

  console.log('\n===== RUNTIME ERRORS =====');
  const realErrors = errors.filter((e) => !/favicon|Download the Flutter|Firebase|firestore|net::ERR/i.test(e));
  console.log(realErrors.length ? realErrors.slice(0, 15).join('\n') : '(none)');
  console.log('\n===== SUMMARY =====');
  console.log(`pass=${results.filter((r) => r.ok).length}/${results.length}`);
})();
