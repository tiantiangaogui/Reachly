// 诊断线上 index.html 到底是「CDN 缓存旧版」还是「部署未覆盖」。
//
// 判别方法（这是本项目的已知事故模式）：
//   带查询串的请求绕过 CDN 缓存；裸路径请求走缓存。
//   - 若「带参 = 新版、裸路径 = 旧版」→ 纯缓存问题
//   - 若「两者都是旧版」            → 部署根本没覆盖
// 只看其中一种会得出错误结论，所以必须对比。
const URL_BASE = process.env.LIVE_URL || 'https://reachly-app.app.workbuddy.host';

async function probe(label, url) {
  const res = await fetch(url, { headers: { 'Cache-Control': 'no-cache' } });
  const text = await res.text();
  const hasIris = text.includes('iris-web-rtc');
  const mainJs = (text.match(/main\.[a-f0-9]+\.js/) || [])[0] || '(未找到)';
  const len = text.length;
  console.log(`${label}`);
  console.log(`  status=${res.status} len=${len}`);
  console.log(`  cache-status=${res.headers.get('eo-cache-status') || res.headers.get('x-cache') || '(无)'}`);
  console.log(`  last-modified=${res.headers.get('last-modified') || '(无)'}`);
  console.log(`  含 iris-web-rtc=${hasIris}`);
  console.log(`  入口=${mainJs}`);
  return { hasIris, mainJs, len };
}

(async () => {
  const bare = await probe('【裸路径 index.html】', `${URL_BASE}/index.html`);
  console.log('');
  const bust = await probe('【带查询串 index.html】', `${URL_BASE}/index.html?cb=${Date.now()}`);

  console.log('\n===== 判定 =====');
  if (bare.hasIris && bust.hasIris) {
    console.log('线上 index.html 已是新版（含桥接脚本）。');
  } else if (!bare.hasIris && bust.hasIris) {
    console.log('纯 CDN 缓存问题：带参是新版、裸路径是旧版。');
    console.log('→ 需要让 index.html 的缓存失效（改名入口 + 确保 index 不被长缓存）。');
  } else {
    console.log('两种请求都是旧版 → 部署未覆盖，需确认部署目录与启动命令。');
  }
})();
