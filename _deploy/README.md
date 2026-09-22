# Reachly 线上服务（静态站点 + Agora token 签发）

这个目录是**部署单元**：一个 Node 服务，在同一个端口上同时提供

- Flutter Web 构建产物（`web/`）
- Agora RTC 入会 token 签发（`/api/agora/token`）

## 为什么合成一个服务

两条约束决定了必须这样：

1. **部署环境只暴露一个公网端口** —— 静态站点和 token server 无法各占一个端口。
2. **客户端用相对路径取 token** —— `reachly_app/lib/core/config/env.dart` 里
   `agoraTokenEndpoint` 的默认值是 `/api/agora/token`，运行时按页面 origin 补全。
   这要求 token 端点与站点**同源**。

同源带来三个好处：不需要 CORS 配置；HTTPS 证书复用站点的；**同一份客户端产物
本地/线上通用**，不必为每个环境重新编译。

> 最后一点是被事故逼出来的：曾经用绝对地址 + 构建参数注入，漏传参数时把开发机的
> `http://127.0.0.1:8787/api/agora/token` 编译进了线上产物 —— 用户访问自己的本机地址
> 必然失败，而产物里看不出任何异常。改成相对路径后这个陷阱被彻底消除。

## 环境变量

| 变量 | 必填 | 默认 | 说明 |
|---|---|---|---|
| `PORT` | ✅ | `3000` | 监听端口（部署平台注入） |
| `AGORA_APP_ID` | ✅ | — | 声网 App ID：`c83e644f0ca8412ca4299f6fed96222e` |
| `AGORA_APP_CERTIFICATE` | ✅ | — | App Certificate。**服务端机密** |
| `TOKEN_EXPIRE_SECONDS` | | `3600` | token 默认有效期（秒） |
| `STATIC_ROOT` | | `web` | 静态产物目录 |

服务固定监听 `0.0.0.0`（部署平台要求）。

## 本地运行

```bash
cd _deploy
PORT=8124 \
AGORA_APP_ID=c83e644f0ca8412ca4299f6fed96222e \
AGORA_APP_CERTIFICATE=<App Certificate> \
node server.js
```

## 接口

### `GET /api/agora/health`

探活 + 确认证书已注入。`ok` 为 `true` 才算真正可签发。

```json
{"ok":true,"appIdSet":true,"certSet":true}
```

### `GET /api/agora/token`

| 参数 | 必填 | 说明 |
|---|---|---|
| `channelName` | ✅ | 频道名，`^[A-Za-z0-9_]{1,64}$`。Reachly 规则：`reachly_<好友id>_<YYYYMMDD>` |
| `uid` | ✅ | 用户 uid（整数）。同一频道内必须唯一 |
| `role` | | `publisher`（默认）/ `subscriber` |
| `expireSeconds` | | 有效期（秒） |

**响应**：`200` + `text/plain`，body 为 token 字符串（以 `007` 开头 = AccessToken2）。

**错误**：`400` 缺/非法 `channelName`；`500` 证书未配置或签发失败。

## 静态资源响应策略

| 文件 | Cache-Control | 原因 |
|---|---|---|
| `index.html`、`flutter_bootstrap.js` | `no-cache` | 必须回源校验，否则用户一直拿到上一版构建 |
| 其余（含 `main.<hash>.js`） | `public, max-age=86400` | 文件名自带内容哈希，可安全长缓存 |

`index.html` 里的入口脚本是**内容哈希命名**（`main.<sha256前16位>.js`，由
`reachly_app/tool/postbuild_cachebust.py` 生成）。这是为了绕开 CDN 按路径缓存的
行为 —— 详见 `reachly_app/DEPLOY_WEB.md` 的「CDN 缓存事故」。

## 重新部署流程

```bash
# 1. 构建客户端（不要传 AGORA_TOKEN_ENDPOINT，默认值就是线上要用的相对路径）
cd reachly_app
export PUB_HOSTED_URL=https://pub.flutter-io.cn
export FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn
/c/flutter/bin/flutter build web --release
"C:/Users/谈谈谭宝宝/.workbuddy/binaries/python/envs/default/Scripts/python.exe" \
    tool/postbuild_cachebust.py build/web

# 2. 同步产物到部署目录
cd ..
rm -rf _deploy/web && mkdir -p _deploy/web
cp -r reachly_app/build/web/* _deploy/web/

# 3. 部署 _deploy 目录，并确保 AGORA_APP_ID / AGORA_APP_CERTIFICATE 已注入
```

## 上线后必须验证

```bash
# ① 服务活着且证书已注入（ok 必须为 true）
curl https://<站点域名>/api/agora/health

# ② 能签发 token（必须是 007 开头）
curl "https://<站点域名>/api/agora/token?channelName=reachly_test_20260920&uid=123"
```

拿不到 `007` 开头的 token，通话一定连不上，且网关报错**不会提示「端点配错了」**：

- `CAN_NOT_GET_GATEWAY_SERVER: dynamic use static key` → 没带 token
- `invalid token, authorized failed` → token 无效

所以要用上面的 curl 先排除端点问题，再去查客户端。

## 安全说明

- **App Certificate 只通过环境变量注入**，不要写进任何提交到仓库的文件。
  当前实现里它只出现在 `server.js` 的运行时读取，不落盘。
- **当前未做调用方身份校验**：任何知道该端点的人都能为任意频道签发 token。
  生产环境建议在签发前校验调用方的登录态（如 Firebase ID token），
  并把 `channelName` 限制为调用者确实有权限的关系对应的频道。
- 已做的收窄：`channelName` 强制 `^[A-Za-z0-9_]{1,64}$`；未知 `/api/*` 路径不回退到
  首页而是明确 404。

## 目录结构

```
_deploy/
├── server.js              # 服务入口：静态托管 + token 签发
├── src/
│   ├── AccessToken2.js    # 声网官方 AccessToken2 实现
│   └── RtcTokenBuilder2.js
└── web/                   # Flutter Web 构建产物（由上述流程同步）
```

> `src/` 这层目录不能省：`RtcTokenBuilder2.js` 内部以 `../src/AccessToken2` 相对引用，
> 平铺到根目录会因解析不到模块而启动失败。
