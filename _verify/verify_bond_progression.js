const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const BASE = (process.argv[2] || 'http://127.0.0.1:8123').replace(/\/$/, '');

// Flutter Web 的 String pref 在 localStorage 里是「JSON 编码过的字符串」，
// 所以要双重 stringify（见用户记忆里的踩坑记录）。
const S = (v) => JSON.stringify(v);

const FRIENDS = [
  // ① 有 totalCallCount：应显示 62 / 100，等级 Best Friend
  {
    id: 'probe-best', name: 'Bestie', bondLevel: 'bestFriend', bondScore: 124,
    status: 'available', avatarUrl: '', tags: [], lastCallAt: null,
    availableHint: '', isFamily: false, totalCallCount: 62,
  },
  // ② 老数据：**没有** totalCallCount 键，等级 closeFriend
  //    → 迁移应回填到 10（= closeFriend 下限），显示 10 / 50
  {
    id: 'probe-legacy', name: 'Legacy', bondLevel: 'closeFriend', bondScore: 40,
    status: 'available', avatarUrl: '', tags: [], lastCallAt: null,
    availableHint: '', isFamily: false,
  },
  // ③ 新好友：0 次，应显示 0 / 3
  {
    id: 'probe-new', name: 'Newbie', bondLevel: 'acquaintance', bondScore: 0,
    status: 'offline', avatarUrl: '', tags: [], lastCallAt: null,
    availableHint: '', isFamily: false, totalCallCount: 0,
  },
];

const fails = [];
const ok = (c, label, extra = '') => {
  console.log(`  ${c ? '✅' : '❌'} ${label}${extra ? '  ' + extra : ''}`);
  if (!c) fails.push(label);
};

const sem = (page) => page.evaluate(() => {
  const out = [];
  document.querySelectorAll('flt-semantics').forEach((el) => {
    const r = el.getBoundingClientRect();
    if (r.width === 0 || r.height === 0) return;
    const t = ((el.textContent || '').trim()) || (el.getAttribute('aria-label') || '');
    if (!t) return;
    out.push({ t, role: el.getAttribute('role') || '',
      x: Math.round(r.x + r.width / 2), y: Math.round(r.y + r.height / 2) });
  });
  return out;
});

async function boot(page, hash) {
  await page.goto(BASE + hash, { waitUntil: 'domcontentloaded', timeout: 180000 });
  await sleep(17000);
  await page.evaluate(() => {
    const p = document.querySelector('flt-semantics-placeholder');
    if (p) p.click();
  });
  await sleep(2500);
}

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--disable-setuid-sandbox',
      '--proxy-server=http://127.0.0.1:7897',
      '--proxy-bypass-list=127.0.0.1;localhost', '--ignore-certificate-errors'],
  });
  const page = await browser.newPage();
  await page.setViewport({ width: 430, height: 932, deviceScaleFactor: 1 });
  const errs = [];
  page.on('pageerror', (e) => errs.push(String(e && e.stack ? e.stack : e).slice(0, 600)));
  page.on('console', (m) => {
    if (m.type() === 'error') errs.push('[console] ' + m.text().slice(0, 300));
  });

  await page.evaluateOnNewDocument((friendsJson, displayName, userId, termsVer) => {
    localStorage.setItem('flutter.reachly.signed_in', 'true');
    localStorage.setItem('flutter.reachly.age_verified', 'true');
    localStorage.setItem('flutter.reachly.permissions_done', 'true');
    localStorage.setItem('flutter.reachly.display_name', displayName);
    localStorage.setItem('flutter.reachly.user_id', userId);
    localStorage.setItem('flutter.reachly.terms_version', termsVer);
    localStorage.setItem('flutter.reachly.terms_accepted_at', '1790000000000');
    localStorage.setItem('flutter.reachly.friends', JSON.stringify(friendsJson));
  }, JSON.stringify(FRIENDS), S('Tester'), S('probe-user-1'), S('1.0'));

  console.log('\n=== 好友列表 ===');
  await boot(page, '/#/friends');
  let n = await sem(page);
  let joined = n.map((x) => x.t).join(' | ');
  console.log('  语义项:', joined.slice(0, 320));

  for (const name of ['Bestie', 'Legacy', 'Newbie']) {
    ok(joined.includes(name), `列表里出现 ${name}`);
  }
  // 旧数据必须读得出来（迁移在 getter 里发生），不能整条丢掉
  ok(!joined.includes('0 friends') && !joined.includes('No friends'),
     '三个好友都渲染出来了（迁移没有让老数据整条消失）');

  console.log('\n=== Close 列表（本轮最初的疑问）===');
  const closeTab = n.find((x) => x.t === 'Close');
  if (closeTab) {
    await page.mouse.click(closeTab.x, closeTab.y);
    await sleep(2500);
    n = await sem(page);
    joined = n.map((x) => x.t).join(' | ');
    console.log('  语义项:', joined.slice(0, 260));
    ok(joined.includes('Bestie'), 'Best Friend 出现在 Close 列表');
    ok(joined.includes('Legacy'), 'Close Friend（迁移回填的）也出现');
    ok(!joined.includes('Newbie'), 'Acquaintance 不出现在 Close 列表');
  } else {
    ok(false, '找不到 Close 分段');
  }

  console.log('\n=== 好友详情：进度与迁移值 ===');
  // 回到 All 再点 Bestie
  n = await sem(page);
  const allTab = n.find((x) => x.t === 'All');
  if (allTab) { await page.mouse.click(allTab.x, allTab.y); await sleep(2000); }
  n = await sem(page);
  const row = n.find((x) => x.t.includes('Bestie'));
  if (row) {
    await page.mouse.click(row.x, row.y);
    await sleep(3500);
    n = await sem(page);
    joined = n.map((x) => x.t).join(' | ');
    console.log('  语义项:', joined.slice(0, 420));
    ok(joined.includes('Best Friend'), '等级显示 Best Friend');
    ok(joined.includes('62 / 100 calls'), '进度显示 62 / 100（旧实现最多只能到 31）');
    ok(joined.includes('38 more calls'), '剩余次数是 38（100 - 62）');
    ok(joined.includes('62'), 'Calls together 卡片显示 62');
  } else {
    ok(false, '列表里点不到 Bestie');
  }

  console.log('\n=== 详情：迁移回填的那位 ===');
  // 直接重进列表（点返回按钮要猜语义节点，不可靠）
  await boot(page, '/#/friends');
  n = await sem(page);
  const legacyRow = n.find((x) => x.t.includes('Legacy'));
  if (legacyRow) {
    await page.mouse.click(legacyRow.x, legacyRow.y);
    await sleep(3500);
    n = await sem(page);
    joined = n.map((x) => x.t).join(' | ');
    console.log('  语义项:', joined.slice(0, 420));
    ok(joined.includes('Close Friend'), '等级仍是 Close Friend（迁移未降级）');
    ok(joined.includes('10 / 50 calls') || joined.includes('10 / 50'),
       '老数据被回填到 10，进度显示 10 / 50');
  } else {
    ok(false, '回不到列表或点不到 Legacy');
  }

  console.log('\n=== 页面异常 ===');
  // 已知且与本轮无关的一条：本脚本用的是**编造的 user_id**，
  // 而 main() 会做匿名登录 → 云端同步。拿一个不在 participants 里的身份
  // 去调 Firestore 必然被规则拒绝，fire-and-forget 的调用就变成一条
  // `Error: Error`。已实测对照：**把好友列表换成空数组，这条错误照旧出现**，
  // 所以它来自合成状态本身，不是好友/Bond 这条链路。
  //   node _verify/diag_page_error.js http://127.0.0.1:8123 empty  → 1 条
  const KNOWN = (t) => t.includes('Error: Error');
  const unexpected = errs.filter((e) => !KNOWN(e));
  ok(unexpected.length === 0, '没有**新增**的未捕获异常',
     unexpected.length ? unexpected.slice(0, 2).join(' / ') : '');
  if (errs.length !== unexpected.length) {
    console.log(`  ℹ️ 另有 ${errs.length - unexpected.length} 条已知的合成状态错误（编造 uid 导致的云端拒绝写入）`);
  }

  console.log('\n──────────────────────────────');
  console.log(fails.length === 0
    ? '✅ 全部通过'
    : `❌ 未通过 ${fails.length} 项：\n  - ${fails.join('\n  - ')}`);
  await browser.close();
})();
