// Agora RTC token server。
//
// 依据声网官方 AgoraDynamicKey (AccessToken2 / RtcTokenBuilder2) 实现，
// 不是第三方包 —— 官方文档明确警告第三方 token 包可能生成 v1 token 导致不兼容。
//
// 用法：
//   AGORA_APP_ID=xxx AGORA_APP_CERTIFICATE=yyy node server.js
//   GET /api/agora/token?channelName=ch&uid=123&role=publisher&expireSeconds=3600
//
// 环境变量：
//   AGORA_APP_ID           必填，声网 App ID
//   AGORA_APP_CERTIFICATE  必填，App Certificate（服务端机密，绝不能进客户端）
//   PORT                   监听端口，默认 8787
//   HOST                   监听地址，默认 127.0.0.1（本地联调）
//                          线上置于反向代理后时用 0.0.0.0，由代理转发
//   TOKEN_EXPIRE_SECONDS   默认 token 有效期，默认 3600
//   CORS_ORIGIN            允许的跨源来源，默认 *。
//                          同域部署时用不到；跨域时务必收窄到站点域名。
const http = require('http');
// 官方 AgoraDynamicKey：src/RtcTokenBuilder2.js 内部以 ../src/AccessToken2 相对引用，
// 所以要保持 `src/` 这层目录结构，不能平铺到根。
const { RtcTokenBuilder, Role } = require('./src/RtcTokenBuilder2.js');

const APP_ID = process.env.AGORA_APP_ID || '';
const APP_CERT = process.env.AGORA_APP_CERTIFICATE || '';
const PORT = Number(process.env.PORT || 8787);
const HOST = process.env.HOST || '127.0.0.1';
const DEFAULT_EXPIRE = Number(process.env.TOKEN_EXPIRE_SECONDS || 3600);
const CORS_ORIGIN = process.env.CORS_ORIGIN || '*';

const server = http.createServer((req, res) => {
  // CORS：Flutter Web 从另一个端口（如 8123）取 token，属跨源请求。
  // 缺这两个头时浏览器会直接 ERR_FAILED，客户端只能拿到「没 token」，
  // 最终表现为网关报 `dynamic use static key` —— 一个完全误导的报错。
  // 同域部署（站点与 token server 同域名）时这些头用不上，但留着无害。
  res.setHeader('Access-Control-Allow-Origin', CORS_ORIGIN);
  res.setHeader('Access-Control-Allow-Methods', 'GET, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type');

  if (req.method === 'OPTIONS') {
    res.writeHead(204);
    res.end();
    return;
  }

  const url = new URL(req.url, `http://${req.headers.host || `${HOST}:${PORT}`}`);
  // 健康检查：让部署环境能探活，也方便上线后确认服务真的起来了
  // （这次排查中最耗时的一类问题就是「服务看着起了、其实连不上」）。
  if (url.pathname === '/api/agora/health') {
    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({
      ok: Boolean(APP_ID && APP_CERT),
      appIdSet: Boolean(APP_ID),
      certSet: Boolean(APP_CERT),
    }));
    return;
  }
  if (url.pathname !== '/api/agora/token') {
    res.writeHead(404); res.end('not found'); return;
  }
  const channelName = url.searchParams.get('channelName') || '';
  const uid = Number(url.searchParams.get('uid') || 0);
  const role = url.searchParams.get('role') === 'subscriber'
    ? Role.SUBSCRIBER : Role.PUBLISHER;
  const expire = Number(url.searchParams.get('expireSeconds') || DEFAULT_EXPIRE);

  if (!channelName) { res.writeHead(400); res.end('missing channelName'); return; }
  if (!APP_ID || !APP_CERT) { res.writeHead(500); res.end('AGORA_APP_ID / APP_CERTIFICATE not set'); return; }

  try {
    const token = RtcTokenBuilder.buildTokenWithUid(
      APP_ID, APP_CERT, channelName, uid, role, expire, expire);
    // 不要缓存 token 响应：token 含签发时间，缓存会导致临近过期时反复拿到同一枚。
    res.writeHead(200, {
      'Content-Type': 'text/plain',
      'Cache-Control': 'no-store',
    });
    res.end(token);
  } catch (e) {
    res.writeHead(500); res.end('token build failed: ' + e.message);
  }
});

server.listen(PORT, HOST, () => {
  console.log(`token server on http://${HOST}:${PORT}/api/agora/token`);
  console.log(`  health   http://${HOST}:${PORT}/api/agora/health`);
  console.log(`  appId=${APP_ID ? APP_ID.slice(0, 8) + '...' : '(missing)'}`);
  console.log(`  cert=${APP_CERT ? '***set***' : '(missing)'}`);
  console.log(`  expire=${DEFAULT_EXPIRE}s  cors=${CORS_ORIGIN}`);
});
