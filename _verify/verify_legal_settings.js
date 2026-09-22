// 设置页 / 隐私与数据页的法律入口验证（需要预置登录态）。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const BASE = (process.argv[2] || 'http://127.0.0.1:8123').replace(/\/$/, '');

async function sem(page) {
  return page.evaluate(() => {
    const out = [];
    document.querySelectorAll('flt-semantics').forEach((el) => {
      const r = el.getBoundingClientRect();
      const t = ((el.textContent || '').trim()) ||
        (el.getAttribute('aria-label') || '');
      if (t && r.width > 0 && r.height > 0) {
        out.push({
          t,
          x: Math.round(r.x + r.width / 2),
          y: Math.round(r.y + r.height / 2),
        });
      }
    });
    return out;
  });
}

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--disable-setuid-sandbox',
      '--proxy-server=http://127.0.0.1:7897',
      '--proxy-bypass-list=127.0.0.1;localhost', '--ignore-certificate-errors'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932, deviceScaleFactor: 2 });

  // 预置登录态 + 一份同意记录。
  // ⚠️ Flutter Web 的 String 值经过 JSON 编码，所以要双重 stringify ——
  //    只写 '1.0' 会存成没有引号的裸值，读回来类型不对。
  await page.evaluateOnNewDocument(() => {
    localStorage.setItem('flutter.reachly.signed_in', 'true');
    localStorage.setItem('flutter.reachly.age_verified', 'true');
    localStorage.setItem('flutter.reachly.permissions_done', 'true');
    localStorage.setItem('flutter.reachly.display_name', '"Tester"');
    localStorage.setItem('flutter.reachly.terms_version', JSON.stringify('1.0'));
    localStorage.setItem('flutter.reachly.terms_accepted_at', '1790053141081');
  });

  const fails = [];
  const ok = (c, label, extra) => {
    console.log(`  ${c ? 'OK  ' : 'FAIL'} ${label}${extra ? '  ' + extra : ''}`);
    if (!c) fails.push(label);
  };

  console.log('\n=== 设置页：Legal 分组 ===');
  await page.goto(BASE + '/#/settings', { waitUntil: 'domcontentloaded', timeout: 180000 });
  await sleep(17000);
  await page.evaluate(() => {
    const p = document.querySelector('flt-semantics-placeholder');
    if (p) p.click();
  });
  await sleep(2500);

  let n = await sem(page);
  console.log('  语义项:', n.map((x) => `"${x.t.slice(0, 22)}"`).join(' | ').slice(0, 430));

  // SectionLabel 会把标题转大写渲染（"Legal" → "LEGAL"），
  // 所以这里必须大小写不敏感地比 —— 第一版写死 'Legal' 就是这个原因误报的。
  const legalLabel = n.find((x) => x.t.toLowerCase() === 'legal');
  const tosRow = n.find((x) => x.t.startsWith('Terms of Service'));
  const polRow = n.find((x) => x.t.startsWith('Privacy Policy'));
  ok(!!legalLabel, '有独立的 Legal 分组标题');
  ok(!!tosRow, 'Terms of Service 一行存在', tosRow ? `-> "${tosRow.t}"` : '');
  ok(!!polRow, 'Privacy Policy 一行存在', polRow ? `-> "${polRow.t}"` : '');
  // 行右侧要显示当前版本号，用户才能核对「我同意的是哪一版」
  ok(!!tosRow && /v\d+\.\d+/.test(tosRow.t), '用户协议那行显示了版本号');
  ok(!!polRow && /v\d+\.\d+/.test(polRow.t), '隐私政策那行显示了版本号');
  await page.screenshot({ path: 'C:/project/Reachly/_verify/tmp_legal_settings.png' });

  console.log('\n=== 点这一行能进全文 ===');
  if (tosRow) {
    await page.mouse.click(tosRow.x, tosRow.y);
    await sleep(3200);
    n = await sem(page);
    ok(n.map((x) => x.t).join(' ').includes('This agreement'),
        '从设置页能打开用户协议全文');
  } else {
    ok(false, '无入口可点');
  }

  console.log('\n=== 隐私与数据页：回显同意版本 + 指向全文 ===');
  await page.goto(BASE + '/#/settings/privacy', { waitUntil: 'domcontentloaded', timeout: 180000 });
  await sleep(16000);
  await page.evaluate(() => {
    const p = document.querySelector('flt-semantics-placeholder');
    if (p) p.click();
  });
  await sleep(2500);

  n = await sem(page);
  const joined = n.map((x) => x.t).join(' ');
  const echo = (joined.match(/You agreed to[^.]*\./) || ['(未找到)'])[0];
  ok(/agreed to v1\.0 on [A-Z][a-z]{2} \d+, \d{4}/.test(joined),
      '回显了「同意的版本 + 日期」', echo);
  ok(joined.includes('Read the Privacy Policy'), '有通往完整隐私政策的入口');
  ok(joined.includes('Read the Terms of Service'), '有通往完整用户协议的入口');
  ok(joined.includes('What we collect') && joined.toLowerCase().includes('agora'),
      '摘要页已按实际数据流更新（含第三方服务）');
  await page.screenshot({ path: 'C:/project/Reachly/_verify/tmp_legal_privacy.png' });

  console.log('\n──────────────────────────────');
  console.log(fails.length === 0
    ? '✅ 全部通过'
    : `❌ 未通过 ${fails.length} 项:\n  - ${fails.join('\n  - ')}`);
  await browser.close();
})();
