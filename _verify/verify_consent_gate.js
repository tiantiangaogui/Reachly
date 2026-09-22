// 登录前同意门的端到端验证。
//
// 判定的是**行为**，不是「代码里有没有那个字符串」：
//   ① 未勾选点登录 → 必须出现明确提示，且必须**留在登录页**
//   ② 两份全文必须能从登录页真的打开（内容对上）
//   ③ 勾选后点登录 → 必须放行（离开登录页）
//   ④ localStorage 里必须留下「同意的是哪一版」
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const BASE = (process.argv[2] || 'http://127.0.0.1:8123/').replace(/\/$/, '');

async function semantics(page) {
  return page.evaluate(() => {
    const out = [];
    document.querySelectorAll('flt-semantics').forEach((el) => {
      const r = el.getBoundingClientRect();
      const text = (el.textContent || '').trim();
      // ★ 必须同时读 aria-label。Flutter Web 有个反直觉之处：
      //   由 `Text` widget 产生的节点把文字放在 textContent 里，
      //   而由 `Semantics(label:)` 产生的节点**没有** textContent，
      //   文字只在 aria-label 上。只读 textContent 会漏掉整个勾选框 ——
      //   我这版脚本第一跑就是这么误判成「找不到勾选框」的。
      const label = el.getAttribute('aria-label') || '';
      const t = text || label;
      if (t && r.width > 0 && r.height > 0) {
        out.push({
          t,
          x: Math.round(r.x + r.width / 2),
          y: Math.round(r.y + r.height / 2),
          w: Math.round(r.width),
          h: Math.round(r.height),
          checked: el.getAttribute('aria-checked'),
          role: el.getAttribute('role'),
        });
      }
    });
    return out;
  });
}

async function open(page, hash) {
  await page.goto(BASE + '/' + hash, { waitUntil: 'domcontentloaded', timeout: 180000 });
  await sleep(17000);
  await page.evaluate(() => {
    const ph = document.querySelector('flt-semantics-placeholder');
    if (ph) ph.click();
  });
  await sleep(2500);
}

function find(nodes, text) {
  return nodes.find((n) => n.t === text) ||
    nodes.find((n) => n.t.includes(text));
}

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--disable-setuid-sandbox',
      '--proxy-server=http://127.0.0.1:7897',
      '--proxy-bypass-list=127.0.0.1;localhost',
      '--ignore-certificate-errors'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932, deviceScaleFactor: 2 });

  const fails = [];
  const ok = (cond, label, extra = '') => {
    console.log(`  ${cond ? '✅' : '❌'} ${label}${extra ? '  ' + extra : ''}`);
    if (!cond) fails.push(label);
  };

  // ── ① 登录页：勾选行存在、且两份全文各自是可点的独立语义项 ──
  console.log('\n=== ① 登录页（不预置登录态）===');
  await open(page, '#/signin');
  let nodes = await semantics(page);
  console.log('  语义项:', nodes.map((n) => `"${n.t.slice(0, 26)}"`).join(' | ').slice(0, 300));

  const apple = find(nodes, 'Continue with Apple');
  const agree = find(nodes, 'I agree to the');
  const tos = find(nodes, 'Terms of Service');
  const pol = find(nodes, 'Privacy Policy');
  ok(!!apple, '登录按钮存在');
  ok(!!agree, '「I agree to the」文案存在');
  ok(!!tos, '「Terms of Service」是独立可点项（不是熔在一段文字里）');
  ok(!!pol, '「Privacy Policy」是独立可点项');

  // 勾选框必须在无障碍树里是个真正的 checkbox，且**初始未勾选**。
  // 预勾选（pre-ticked）在 GDPR 下不构成有效同意，这条是行为级判据。
  const box0 = find(nodes, 'Agree to the Terms of Service and Privacy Policy');
  ok(!!box0, '勾选框在无障碍树里是独立节点');
  ok(!!box0 && box0.role === 'checkbox', '它的 role 是 checkbox',
      box0 ? `role=${box0.role}` : '');
  ok(!!box0 && box0.checked === 'false', '★ 初始状态为未勾选（不得预勾选）',
      box0 ? `aria-checked=${box0.checked}` : '');
  ok(!!box0 && box0.h >= 44, '触达高度 ≥ 44pt（Apple HIG 最小值）',
      box0 ? `实际 ${box0.w}×${box0.h}` : '');
  await page.screenshot({ path: 'C:/project/Reachly/_verify/tmp_consent_signin.png' });

  // ── ② 未勾选就点登录：必须被拦住，且留在登录页 ──
  console.log('\n=== ② 未勾选点「Continue with Apple」===');
  if (apple) {
    await page.mouse.click(apple.x, apple.y);
    await sleep(2600);
    nodes = await semantics(page);
    const err = find(nodes, 'Please agree before continuing');
    const stillSignIn = !!find(nodes, 'Continue with Apple');
    ok(!!err, '出现明确提示（不是静默无反应）');
    ok(stillSignIn, '仍然留在登录页 —— 登录被真的拦住了');
    console.log('  当前 URL:', page.url());
    await page.screenshot({ path: 'C:/project/Reachly/_verify/tmp_consent_blocked.png' });
  } else {
    ok(false, '找不到登录按钮，②无法执行');
  }

  // ── ③ 两条链接必须真的能打开全文 ──
  console.log('\n=== ③ 点「Terms of Service」===');
  await open(page, '#/signin');
  nodes = await semantics(page);
  let t = find(nodes, 'Terms of Service');
  if (t) {
    await page.mouse.click(t.x, t.y);
    await sleep(3000);
    nodes = await semantics(page);
    const joined = nodes.map((n) => n.t).join(' ');
    ok(joined.includes('This agreement'), '用户协议正文已渲染（第 1 节）');
    ok(joined.includes('Version 1.0'), '页面显示了版本号');
    ok(joined.includes('Reachly is not an emergency service'),
        '包含「不是紧急服务」这一条关键声明');
    await page.screenshot({ path: 'C:/project/Reachly/_verify/tmp_consent_tos.png' });
  } else {
    ok(false, '找不到用户协议入口');
  }

  console.log('\n=== ④ 点「Privacy Policy」===');
  await open(page, '#/signin');
  nodes = await semantics(page);
  let p = find(nodes, 'Privacy Policy');
  if (p) {
    await page.mouse.click(p.x, p.y);
    await sleep(3000);
    nodes = await semantics(page);
    const joined = nodes.map((n) => n.t).join(' ');
    ok(joined.includes('What we collect'), '隐私政策正文已渲染（收集哪些数据）');
    ok(joined.includes('never recorded and never stored'),
        '包含「不录音、不存储」这一条关键承诺');
    ok(joined.toLowerCase().includes('cloudinary') &&
       joined.toLowerCase().includes('agora'),
        '披露了实际使用的第三方服务（Cloudinary / Agora）');
    await page.screenshot({ path: 'C:/project/Reachly/_verify/tmp_consent_privacy.png' });
  } else {
    ok(false, '找不到隐私政策入口');
  }

  // ── ⑤ 勾选后必须放行 ──
  console.log('\n=== ⑤ 勾选后点登录，应放行 ===');
  await open(page, '#/signin');
  nodes = await semantics(page);
  const box = find(nodes, 'Agree to the Terms of Service and Privacy Policy');
  if (box) {
    console.log(`  点勾选框 @ (${box.x},${box.y})`);
    await page.mouse.click(box.x, box.y);
    await sleep(1200);
    nodes = await semantics(page);
    const boxAfter = find(nodes, 'Agree to the Terms of Service and Privacy Policy');
    ok(!!boxAfter && boxAfter.checked === 'true', '勾上后 aria-checked 变为 true',
        boxAfter ? `aria-checked=${boxAfter.checked}` : '');
    // 错误提示应当已经收掉（用户主动勾选时清除）
    ok(!find(nodes, 'Please agree before continuing'),
        '勾上后错误提示消失');
    await page.screenshot({ path: 'C:/project/Reachly/_verify/tmp_consent_checked.png' });

    const a2 = find(nodes, 'Continue with Apple');
    if (a2) {
      await page.mouse.click(a2.x, a2.y);
      await sleep(9000);
      nodes = await semantics(page);
      const left = !find(nodes, 'Continue with Apple');
      ok(left, '已离开登录页（登录被放行）');
      console.log('  当前 URL:', page.url());

      const stored = await page.evaluate(() => {
        const out = {};
        for (let i = 0; i < localStorage.length; i++) {
          const k = localStorage.key(i);
          if (k && k.indexOf('terms') >= 0) out[k] = localStorage.getItem(k);
        }
        return out;
      });
      console.log('  localStorage 里的同意记录:', JSON.stringify(stored));
      const versionRaw = Object.entries(stored)
        .find(([k]) => k.includes('terms_version'));
      ok(!!versionRaw, '本地留下了「同意的是哪一版」的记录',
          versionRaw ? `→ ${versionRaw[1]}` : '');
      await page.screenshot({ path: 'C:/project/Reachly/_verify/tmp_consent_after.png' });
    } else {
      ok(false, '勾选后找不到登录按钮');
    }
  } else {
    ok(false, '找不到勾选框语义项');
  }

  console.log('\n──────────────────────────────');
  console.log(fails.length === 0
    ? '✅ 全部通过'
    : `❌ 未通过 ${fails.length} 项：\n  - ${fails.join('\n  - ')}`);
  await browser.close();
  process.exit(fails.length === 0 ? 0 : 1);
})();
