// 验证 P0-2 / P0-3 / P1-1 的真实行为（不是看代码，是看跑起来的页面）。
//
// 用法：node verify_block_report.js [baseUrl]
//
// 覆盖三件事：
//   A. P1-1 深链：直接冷启动到 `#/friends/detail?friendId=...`
//      —— 这正是 extra 传参撑不住的场景（刷新/链接直达）。页面必须认出是谁。
//   B. P0-2 举报真的落库：走完举报 → 结果页文案 + localStorage 里
//      `flutter.reachly.reports` 真的有这条记录（含 reasonCode / blocked）。
//   C. P0-3 屏蔽名单是真的：列表里出现刚举报的人，且**不再出现**假数据 Emma；
//      解除屏蔽后名单为空、但举报记录仍在（只翻屏蔽位）。
//
// 说明：Flutter Web 是 canvas 渲染，DOM 里拿不到文字，必须先点一下
// `flt-semantics-placeholder` 把无障碍树镜像出来；且文本节点 pointer-events:none，
// 可点的是兄弟节点。所以点击一律走「找到文本 → 找最近带 role 的可点节点 → 点它」。
const puppeteer = require('C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/workspace/node_modules/puppeteer');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const BASE = (process.argv[2] || 'http://127.0.0.1:8123').replace(/\/$/, '');
const S = (v) => JSON.stringify(v);

const FRIEND_ID = 'u_probe_friend';
const FRIEND_NAME = 'Probe Friend';
const OTHER_ID = 'u_probe_other';
const OTHER_NAME = 'Other Probe';

const STATS = {
  streakDays: 3, maxStreakDays: 5, totalCalls: 9, totalDurationSec: 5400,
  distinctFriendsCalled: 3, emberBalance: 300, totalEmberEarned: 900, totalXp: 200,
};

const FRIENDS = [
  {
    id: FRIEND_ID, name: FRIEND_NAME, bondLevel: 'close', bondScore: 260,
    status: 'online', avatarUrl: '', tags: [], lastCallAt: null,
    availableHint: 'Usually evenings', isFamily: false, totalCallCount: 12,
    activeSlots: '',
  },
  {
    id: OTHER_ID, name: OTHER_NAME, bondLevel: 'acquaintance', bondScore: 10,
    status: 'online', avatarUrl: '', tags: [], lastCallAt: null,
    availableHint: '', isFamily: false, totalCallCount: 1, activeSlots: '',
  },
];

let _page = null;
const logs = [];

async function openA11y() {
  await _page.evaluate(() => {
    const ph = document.querySelector('flt-semantics-placeholder');
    if (ph) ph.click();
  });
  await sleep(1200);
}

async function a11yTexts() {
  return _page.evaluate(() => {
    const out = [];
    document.querySelectorAll('flt-semantics').forEach((el) => {
      const r = el.getBoundingClientRect();
      if (r.width === 0 || r.height === 0) return;
      const t = (el.textContent || '').trim();
      if (t) out.push(t.slice(0, 80));
    });
    return out;
  });
}

async function hasText(needle) {
  const list = await a11yTexts();
  return list.some((t) => t.includes(needle));
}

/** 点「带 role 的可点节点」——文本节点本身 pointer-events:none，点不动。
 *
 * 这里踩过一个坑：先前用「textContent 包含关键词」找节点，会先命中
 * **页面级的容器**（它的 textContent 是整页文字），于是点到了整屏中心 ——
 * 表现为「按钮没反应」，看起来像产品缺陷，实际是探针自己选错了节点。
 * 所以必须：只认有 role 的节点、优先精确匹配、多个命中取**面积最小**的那个。
 */
async function clickText(needle) {
  const box = await _page.evaluate((needle) => {
    const nodes = Array.from(document.querySelectorAll('flt-semantics'))
      .filter((el) => el.getAttribute('role'));
    const exact = nodes.filter((el) => ((el.textContent || '').trim()) === needle);
    const fuzzy = nodes.filter((el) => ((el.textContent || '').trim()).includes(needle));
    const pool = exact.length ? exact : fuzzy;
    if (!pool.length) return null;
    pool.sort((a, b) => {
      const ra = a.getBoundingClientRect();
      const rb = b.getBoundingClientRect();
      return ra.width * ra.height - rb.width * rb.height;
    });
    const r = pool[0].getBoundingClientRect();
    if (r.width === 0 || r.height === 0) return null;
    return { x: r.x + r.width / 2, y: r.y + r.height / 2 };
  }, needle);
  if (!box) return false;
  await _page.mouse.click(box.x, box.y);
  await sleep(1400);
  return true;
}

async function storageReports() {
  return _page.evaluate(() => {
    const raw = localStorage.getItem('flutter.reachly.reports');
    if (!raw) return null;
    try {
      // shared_preferences Web 会对字符串值再编码一层，剥掉后才是真 JSON。
      let v = JSON.parse(raw);
      if (typeof v === 'string') v = JSON.parse(v);
      return v;
    } catch (e) {
      return 'PARSE_FAIL:' + String(raw).slice(0, 120);
    }
  });
}

async function gotoHash(hash) {
  await _page.evaluate((h) => { location.hash = h; }, hash);
  await sleep(2200);
  await openA11y();
}

(async () => {
  const browser = await puppeteer.launch({
    headless: 'new',
    args: ['--no-sandbox', '--disable-setuid-sandbox',
      '--proxy-server=http://127.0.0.1:7897',
      '--proxy-bypass-list=127.0.0.1;localhost', '--ignore-certificate-errors'],
  });
  const page = await browser.newPage();
  _page = page;
  await page.setViewport({ width: 430, height: 932 });
  page.on('console', (m) => logs.push(m.text().slice(0, 200)));
  page.on('pageerror', (e) => logs.push('PAGEERROR ' + String(e).slice(0, 160)));

  await page.evaluateOnNewDocument((stats, name, uid, friends) => {
    localStorage.setItem('flutter.reachly.signed_in', 'true');
    localStorage.setItem('flutter.reachly.age_verified', 'true');
    localStorage.setItem('flutter.reachly.permissions_done', 'true');
    localStorage.setItem('flutter.reachly.display_name', name);
    localStorage.setItem('flutter.reachly.user_id', uid);
    localStorage.setItem('flutter.reachly.terms_version', '"1.0"');
    localStorage.setItem('flutter.reachly.stats', JSON.stringify(stats));
    // 字符串值要双层编码：shared_preferences Web 自己还会再 encode 一次。
    localStorage.setItem('flutter.reachly.friends', JSON.stringify(friends));
    localStorage.removeItem('flutter.reachly.reports');
  }, JSON.stringify(STATS), S('Probe User'), S('u_probe_self'), JSON.stringify(FRIENDS));

  // ── A. 深链直达（P1-1）────────────────────────────────
  console.log('A) 冷启动直达 #/friends/detail?friendId=' + FRIEND_ID);
  await page.goto(BASE + '/#/friends/detail?friendId=' + FRIEND_ID,
    { waitUntil: 'domcontentloaded', timeout: 180000 });
  await sleep(15000);
  await openA11y();
  const detailTexts = await a11yTexts();
  const detailShowsFriend = detailTexts.some((t) => t.includes(FRIEND_NAME));
  const detailNotFound = detailTexts.some((t) => /not found/i.test(t));
  console.log('   页面文本:', JSON.stringify(detailTexts.slice(0, 12)));
  console.log(`   认出好友 (${FRIEND_NAME}) : ${detailShowsFriend ? '✅' : '❌'}`);
  console.log(`   出现 not found        : ${detailNotFound ? '❌' : '✅(无)'}`);

  // ── B. 举报真的落库（P0-2）──────────────────────────────
  console.log('B) 点 Report → 选原因 → Submit');
  const clickedReport = await clickText('Report');
  console.log(`   进入举报页: ${clickedReport ? '已点击' : '未找到按钮'}`);
  const reportTitleOk = await hasText('What happened with ' + FRIEND_NAME);
  console.log(`   标题带上对方名字: ${reportTitleOk ? '✅' : '❌'}`);
  await clickText('Harassment or bullying');
  const clickedSubmit = await clickText('Submit report');
  await sleep(2000);
  await openA11y();
  const afterSubmit = await a11yTexts();
  const blockedCopy = afterSubmit.some((t) => /have been blocked/i.test(t));
  const fakeSla = afterSubmit.some((t) => /24 hours/i.test(t));
  console.log('   结果页文本:', JSON.stringify(afterSubmit.slice(0, 10)));
  console.log(`   结果页说「已屏蔽」      : ${blockedCopy ? '✅' : '❌'}`);
  console.log(`   还在承诺 24 小时审核    : ${fakeSla ? '❌ 假承诺仍在' : '✅(已移除)'}`);

  const r1 = await storageReports();
  const stored = Array.isArray(r1) ? r1 : [];
  const entry = stored.find((e) => e.targetId === FRIEND_ID) || null;
  console.log('   localStorage reports :', JSON.stringify(stored));
  console.log(`   举报记录已持久化       : ${entry ? '✅' : '❌'}`);
  console.log(`   带上了 uid            : ${entry && entry.targetId ? '✅' : '❌'}`);
  console.log(`   标记为已屏蔽           : ${entry && entry.blocked === true ? '✅' : '❌'}`);
  console.log(`   带上了原因 code        : ${entry && entry.reasonCode === 'harassment' ? '✅' : '❌'}`);

  // ── C. 屏蔽列表是真的（P0-3）────────────────────────────
  console.log('C) 打开 设置 → 屏蔽名单');
  await gotoHash('#/settings/blocked');
  const blockedTexts = await a11yTexts();
  const showsFriend = blockedTexts.some((t) => t.includes(FRIEND_NAME));
  const showsEmma = blockedTexts.some((t) => t.includes('Emma'));
  const showsReason = blockedTexts.some((t) => /Harassment/i.test(t));
  console.log('   页面文本:', JSON.stringify(blockedTexts.slice(0, 12)));
  console.log(`   名单里有刚屏蔽的人     : ${showsFriend ? '✅' : '❌'}`);
  console.log(`   假数据 Emma 还在        : ${showsEmma ? '❌ 假数据未清' : '✅(已清)'}`);
  console.log(`   显示了举报原因          : ${showsReason ? '✅' : '❌'}`);

  console.log('D) 点 Unblock → 名单应清空、举报记录应保留');
  await clickText('Unblock');
  await sleep(1600);
  await openA11y();
  const afterUnblock = await a11yTexts();
  const emptyState = afterUnblock.some((t) => /No blocked accounts/i.test(t));
  // 判「行已消失」要按**整行文本等值**比，不能用 includes：
  // 解除后的提示语是「Probe Friend is unblocked」，也含这个名字，
  // 用包含判定会把「已经删掉了」误报成「还在」。
  const goneFromList = !afterUnblock.some((t) => t.trim() === FRIEND_NAME);
  console.log('   页面文本:', JSON.stringify(afterUnblock.slice(0, 10)));
  console.log(`   回到空态               : ${emptyState ? '✅' : '❌'}`);
  console.log(`   名单里已无此人          : ${goneFromList ? '✅' : '❌'}`);

  const r2 = await storageReports();
  const kept = (Array.isArray(r2) ? r2 : []).find((e) => e.targetId === FRIEND_ID);
  console.log(`   举报记录仍保留          : ${kept ? '✅' : '❌'}`);
  console.log(`   屏蔽位已翻回 false      : ${kept && kept.blocked === false ? '✅' : '❌'}`);

  console.log('');
  console.log('E) 对照：加载**未改动**的 /#/today，看同类 pageerror 是否也出现');
  const before = logs.length;
  await gotoHash('#/today');
  const fresh = logs.slice(before).filter((l) => l.startsWith('PAGEERROR'));
  console.log(`   未改动页面本次 pageerror: ${fresh.length} 条 ${fresh.length ? JSON.stringify(fresh[0]) : ''}`);
  console.log('   （两边都有 = 环境噪音，与本次改动无关；只有举报页有 = 需要查）');

  console.log('');
  console.log('=== 结论 ===');
  const pass = detailShowsFriend && !detailNotFound && reportTitleOk && blockedCopy &&
    !fakeSla && !!entry && entry.blocked === true &&
    entry.reasonCode === 'harassment' && showsFriend && !showsEmma &&
    emptyState && goneFromList && !!kept && kept.blocked === false;
  console.log(pass ? '✅ 全部通过' : '❌ 有未通过项');

  const errs = logs.filter((l) => l.startsWith('PAGEERROR'));
  if (errs.length) {
    console.log('   页面异常:');
    errs.slice(0, 5).forEach((l) => console.log('    ' + l));
  }

  await browser.close();
  process.exitCode = pass ? 0 : 1;
})();
