# Reachly — Agora RTC Token 服务部署说明

## 为什么需要这个服务

Reachly 使用的声网 App ID（`c83e644f0ca8412ca4299f6fed96222e`）**开启了 App Certificate**（有证书模式）。

由此产生两条硬约束：

1. **客户端不能没有 token**。实测 `token: ''` 入会会被声网网关直接拒绝，报错是
   `CAN_NOT_GET_GATEWAY_SERVER: dynamic use static key` —— 这个提示完全不提「缺 token」，
   极具误导性，排查时容易误判成网络或 App ID 问题。
2. **App Certificate 绝不能进客户端产物**。它一旦泄露，任何人都能签发任意频道、任意 uid
   的合法 token，等于通话权限完全失控。所以 token 只能由服务端签发。

结论：**Web 端要能打通音视频，就必须有一个可公网访问的 token 签发端点。**

---

## 客户端是怎么找这个端点的

代码位置：`reachly_app/lib/core/config/env.dart` 的 `agoraTokenEndpoint`。

默认值是**同域相对路径**：

```
/api/agora/token
```

客户端在运行时用当前页面的 origin 补全成绝对地址
（实现在 `reachly_app/lib/core/services/rtc_token_source.dart` 的 `_resolve()`）。

这样做的好处：

- **天然同源** → 不需要配 CORS，不需要额外域名，HTTPS 证书直接复用站点的。
- **地址不随环境变化** → 同一份构建产物本地、测试、线上都能用。

> ⚠️ **踩过的坑**：之前用绝对地址 + 构建参数注入，结果漏传参数时把
> `http://127.0.0.1:8787/api/agora/token` 编译进了产物 —— 线上用户访问本机地址必然失败。
> 改成相对路径默认值后，这类「漏配参数就静默发布错误配置」的陷阱被彻底消除。

**本地联调**时用绝对地址覆盖默认值即可（两种形态都支持）：

```bash
flutter run \
  --dart-define=AGORA_TOKEN_ENDPOINT=http://127.0.0.1:8787/api/agora/token
```

---

## 部署方式：必须挂在站点同域名下

因为客户端默认请求 `/api/agora/token`（相对路径），**token server 必须与 Web 站点同域**。

推荐做法是在站点前面放一层反向代理（Nginx / Caddy / CloudStudio 的网关），
把 `/api/agora/token` 转发到这个服务。

### 1. 启动服务

服务代码在 `_tokenserver/`，无第三方依赖（token 生成用声网官方 `AgoraDynamicKey`，
已内置于 `src/`）。

```bash
cd _tokenserver
AGORA_APP_ID=c83e644f0ca8412ca4299f6fed96222e \
AGORA_APP_CERTIFICATE=<App Certificate> \
HOST=0.0.0.0 \
PORT=8787 \
node server.js
```

**环境变量说明**

| 变量 | 必填 | 默认 | 说明 |
|---|---|---|---|
| `AGORA_APP_ID` | ✅ | — | 声网 App ID |
| `AGORA_APP_CERTIFICATE` | ✅ | — | App Certificate。**只放服务端环境变量，不要写进代码或提交到仓库** |
| `PORT` | | `8787` | 监听端口 |
| `HOST` | | `127.0.0.1` | 监听地址。置于反向代理后时用 `0.0.0.0` |
| `TOKEN_EXPIRE_SECONDS` | | `3600` | token 默认有效期（秒） |
| `CORS_ORIGIN` | | `*` | 允许的跨源来源。同域部署用不到；若改成跨域部署，**务必收窄到站点域名** |

### 2. 反向代理

Nginx 示例：

```nginx
location /api/agora/ {
    proxy_pass http://127.0.0.1:8787;
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
}
```

同域同源之后，浏览器不会再发 CORS 预检，`CORS_ORIGIN` 保持默认即可。

### 3. 验证

服务内置健康检查端点，先确认服务活着、证书已注入：

```bash
curl https://<你的域名>/api/agora/health
# {"ok":true,"appIdSet":true,"certSet":true}
```

再确认能签发 token：

```bash
curl "https://<你的域名>/api/agora/token?channelName=test_ch&uid=123&role=publisher"
# 应返回一串以 007 开头的 base64 token
```

`007` 前缀表示这是 AccessToken2（当前版本）。若拿到的是 `006` 开头，说明用错了
token 生成实现（那是已废弃的 v1），声网网关会拒绝。

---

## 接口约定

### `GET /api/agora/token`

| 参数 | 必填 | 说明 |
|---|---|---|
| `channelName` | ✅ | 频道名。Reachly 的规则是 `reachly_<好友id>_<YYYYMMDD>` |
| `uid` | ✅ | 用户 uid（整数）。同一频道内必须唯一，声网会拒绝重复 uid 入会 |
| `role` | | `publisher`（默认）/ `subscriber` |
| `expireSeconds` | | 有效期（秒），默认取 `TOKEN_EXPIRE_SECONDS` |

**响应**：`200` + `text/plain`，body 为 token 字符串。

**错误**：`400` 缺 `channelName`；`500` 证书未配置或签发失败。

### `GET /api/agora/health`

**响应**：`200` + JSON `{"ok":bool,"appIdSet":bool,"certSet":bool}`。
`ok` 为 `true` 才算真正可签发。

---

## 关于频道名与 uid 的一条重要说明

Reachly 的频道名只用 **好友 id + 日期** 推导，**不包含自己的 userId**。

这不是随意选择，而是一个必须遵守的约束：**频道名必须只由「双方共享的信息」推导**，
两端各自计算都要得到同一个字符串。

历史上有两次错误实现，症状完全相同 —— **两端都 join 成功、都在推流，但互相看不见，
且没有任何报错**，极难排查：

1. 频道名带了 `Random.secure()` 随机后缀 → 两端后缀必然不同。
2. 修掉随机后缀后，又把 `userId` 拼了进去 → 两端 userId 本来就不同，频道名依旧不同。

**把自己的 id 写进共享频道名是概念性错误。** 唯一能保证两端一致的是「这段关系」本身
（好友 id），或由服务端统一下发频道名。

uid 才需要区分两端，规则见 `reachly_app/lib/core/services/rtc_factory.dart` 的 `buildRtcUid()`。

---

## 安全注意事项

- App Certificate **只通过环境变量注入**，不要写进任何提交到仓库的文件。
- `CORS_ORIGIN` 若因跨域部署需要放开，请收窄到站点具体域名，不要长期留 `*`。
- 当前实现未做调用方身份校验：**任何知道该端点的人都能为任意频道签发 token**。
  生产环境建议在签发前校验调用方的登录态（如 Firebase ID token），
  并限制频道名的合法前缀（`reachly_`）。
