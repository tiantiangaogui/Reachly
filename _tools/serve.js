// Reachly 本地预览服务：静态托管 build/web + 把 /api/agora/* 反代到 token server。
//
// 为什么需要反代而不是直接用绝对地址：
//   线上把 token server 挂在站点同域名下，客户端用相对路径 `/api/agora/token` 请求。
//   如果本地用绝对地址（http://127.0.0.1:8787/...）联调，那验证的就是**另一条代码路径**
//   —— 相对路径解析这一步根本没被执行到，一旦解析写错（例如漏补 origin）本地全绿、
//   线上全挂。所以本地也搭一个同域形态，让联调走的就是线上那条路。
//
// 用法：
//   node serve.js                # 默认 8123 端口，反代到 8787
//   PORT=9000 TOKEN_PORT=8787 node serve.js
const http = require('http');
const fs = require('fs');
const path = require('path');

const PORT = Number(process.env.PORT || 8123);
const TOKEN_PORT = Number(process.env.TOKEN_PORT || 8787);
const ROOT = path.resolve(__dirname, '..', 'reachly_app', 'build', 'web');

const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.wasm': 'application/wasm',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.ttf': 'font/ttf',
  '.otf': 'font/otf',
  '.woff': 'font/woff',
  '.woff2': 'font/woff2',
  '.bin': 'application/octet-stream',
  '.map': 'application/json; charset=utf-8',
};

function proxyToken(req, res) {
  const upstream = http.request(
    { host: '127.0.0.1', port: TOKEN_PORT, path: req.url, method: req.method,
      headers: { ...req.headers, host: `127.0.0.1:${TOKEN_PORT}` } },
    (up) => {
      // 原样透传状态码与响应头（含 Content-Type / Cache-Control），
      // 否则客户端拿到的 token 可能被错误地当成 JSON 或网页而解析失败。
      res.writeHead(up.statusCode, up.headers);
      up.pipe(res);
    },
  );
  upstream.on('error', (e) => {
    // token server 没起来时要给出明确信号。若只返回空白，客户端会把它
    // 当成「服务端返回了空 token」，最终被网关报成鉴权失败 —— 排查方向全错。
    res.writeHead(502, { 'Content-Type': 'text/plain' });
    res.end('token server unreachable: ' + e.message);
  });
  req.pipe(upstream);
}

function serveStatic(req, res) {
  let rel = decodeURIComponent(req.url.split('?')[0]);
  if (rel === '/' || rel === '') rel = '/index.html';
  const full = path.join(ROOT, rel);

  // 防目录穿越：解析后必须仍在 ROOT 内。
  if (!full.startsWith(ROOT)) {
    res.writeHead(403); res.end('forbidden'); return;
  }

  fs.readFile(full, (err, data) => {
    if (err) {
      // SPA 回退：未知路径交给 index.html（Flutter Web 前端路由）。
      // 但**带扩展名的资源缺失必须真的 404** —— 否则构建产物少文件时
      // 会被静默返回一段 HTML，浏览器把 HTML 当 JS 解析后报出完全无关的语法错误。
      if (path.extname(rel)) { res.writeHead(404); res.end('not found'); return; }
      fs.readFile(path.join(ROOT, 'index.html'), (e2, html) => {
        if (e2) { res.writeHead(404); res.end('not found'); return; }
        res.writeHead(200, { 'Content-Type': MIME['.html'] });
        res.end(html);
      });
      return;
    }
    res.writeHead(200, {
      'Content-Type': MIME[path.extname(full).toLowerCase()] || 'application/octet-stream',
      // 联调时禁用缓存：Flutter Web 产物文件名带内容哈希，但 index.html 不带，
      // 缓存住 index.html 会让人一直看到上一版构建（这次排查中真实踩过）。
      'Cache-Control': 'no-store',
    });
    res.end(data);
  });
}

http.createServer((req, res) => {
  if (req.url.startsWith('/api/agora/')) { proxyToken(req, res); return; }
  serveStatic(req, res);
}).listen(PORT, '127.0.0.1', () => {
  console.log(`preview  http://127.0.0.1:${PORT}/`);
  console.log(`  root   ${ROOT}`);
  console.log(`  proxy  /api/agora/* -> http://127.0.0.1:${TOKEN_PORT}`);
});
