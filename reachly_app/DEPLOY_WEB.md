# Web 构建与云端部署

Reachly Web 版的**正式线上地址**是 `https://reachly-live.app.workbuddy.host/`。

> `https://reachly-app.app.workbuddy.host/` 是早期部署遗留的地址，指向的产物
> **缺少声网 Web 桥接脚本**，通话功能在那里不可用。请使用 `reachly-live`。

部署是**两段式**：先构建 Flutter 产物，再同步到 `_deploy/` 一起发布
（`_deploy` 是一个 Node 服务，同端口同时提供静态站点与 Agora token 签发）。
完整说明见 `../_deploy/README.md`。

本文件记录构建步骤、必须的后处理，以及一次踩坑事故的完整根因。

## 一键构建 + 部署

```bash
cd C:/project/Reachly/reachly_app

# 1. 构建（国内镜像 + 代理）
export PUB_HOSTED_URL=https://pub.flutter-io.cn
export FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn
export HTTP_PROXY=http://127.0.0.1:7897
export HTTPS_PROXY=http://127.0.0.1:7897
/c/flutter/bin/flutter build web --release

# 2. 必须执行：入口脚本改内容哈希名（绕开 CDN 路径缓存）
"C:/Users/谈谈谭宝宝/.workbuddy/binaries/python/envs/default/Scripts/python.exe" \
    tool/postbuild_cachebust.py build/web

# 3. 同步产物到部署单元（_deploy 里含着 token 服务，必须一起发）
cd ..
rm -rf _deploy/web && mkdir -p _deploy/web
cp -r reachly_app/build/web/* _deploy/web/

# 4. 部署 _deploy 目录（Node 服务，启动命令 node index.js）
#    详见 ../_deploy/README.md
```

**第 2 步不能省**。详见下文「CDN 缓存事故」。

> **部署目标必须是 `wbapp_jIiVHDKA9331hv3nKhErGm`（`reachly-live`）。**
> 工作区里有**两个都叫 Reachly 的 app**，容易选错：
>
> | appId | 域名 | 说明 |
> |---|---|---|
> | `wbapp_jIiVHDKA9331hv3nKhErGm` | `reachly-live.app.workbuddy.host` | ✅ **正式地址** |
> | `wbapp_tr5PHTJhERNVbP1txV25JU` | `reachly-app.app.workbuddy.host` | ❌ 早期遗留，缺声道 Web 桥接 |
>
> 选 app 时不要靠名字或目录猜，**在 `~/.workbuddy/logs/sites/sites-deploy-<date>.log`
> 里搜域名**，那里有 `resolvedId=... domain=...` 的确定性配对。

> **`_deploy/` 必须有 `package.json`。** 平台会先跑 `npm install`；没有
> `package.json` 会直接 `ENOENT /workspace/package.json` 失败。本服务只依赖
> Node 内置模块（`http`/`fs`/`path`/`crypto`/`zlib`），所以 `dependencies` 留空即可。

> **注意 `_deploy` 的启动命令是 `node index.js`**（不是 `server.js`）。
> `index.js` 负责加载 `.env` 里的 Agora 凭据；直接用 `server.js` 会导致
> `AGORA_APP_ID` / `AGORA_APP_CERTIFICATE` 缺失，表现为静态站点正常、
> 但通话取不到 token（健康检查返回 `ok:false`）。

> **部署后必须验证线上真正加载的是新产物。** 本项目踩过一次真实事故：
> `index.html` 引用的入口名与浏览器实际加载的入口名不一致（旧 app 的 CDN
> 缓存把整个产物钉住了）。判别方法见「约束 5」。
>
> 2026-09-20 起可直接跑 `_verify/live/verify_signin_live.js` —— 它用真实浏览器
> **不清缓存、不加查询串**打开 `reachly-live`，并同时断言「实际加载的入口是
> 内容哈希新名」且「未加载旧的无哈希入口」，6 条一起给结论。


> **注意构建命令里不要传 `AGORA_TOKEN_ENDPOINT`。** 端点默认值就是
> 线上要用的同域相对路径 `/api/agora/token`，不传才是正确行为。详见「约束 4」。

### 本地联调（走与线上相同的链路）

本地预览必须**带反代**，否则验证的是另一条代码路径：

```bash
# 窗口 1：token server
cd C:/project/Reachly/_tokenserver
AGORA_APP_ID=c83e644f0ca8412ca4299f6fed96222e \
AGORA_APP_CERTIFICATE=<App Certificate> node server.js

# 窗口 2：静态托管 + /api/agora/* 反代（模拟线上同域形态）
cd C:/project/Reachly/_tools && node serve.js   # http://127.0.0.1:8123/
```

直接 `flutter run` 联调时，才需要把端点覆盖成本机绝对地址：

```bash
/c/flutter/bin/flutter run -d chrome \
  --dart-define=AGORA_TOKEN_ENDPOINT=http://127.0.0.1:8787/api/agora/token
```

## 五条硬约束

### 1. 入口脚本必须带内容哈希名

CloudStudio 边缘节点按**路径**缓存资源，**忽略查询串**。也就是说
`main.dart.js?v=123` 会命中 `main.dart.js` 的旧缓存，重新部署不生效。
`tool/postbuild_cachebust.py` 把 `main.dart.js` 重命名为
`main.<sha256前16位>.js` 并同步改写 `index.html` 里的 `mainJsPath`，
新路径从未被缓存过，因此每次部署都立即生效。

该脚本同时会清掉上一次构建遗留的 `main.<旧hash>.js`，避免部署包堆积死文件。

### 2. 外部 CDN 依赖必须本地化

发布在公网，**不能依赖 gstatic**（无外网/被墙环境下应用直接白屏）。已本地化两项：

| 资源 | 原本 | 现在 |
| --- | --- | --- |
| CanvasKit | `https://www.gstatic.com/flutter-canvaskit/...` | `canvaskit/`（站点内） |
| Firebase JS SDK | `https://www.gstatic.com/firebasejs/12.19.0/*.js` | `firebase/*.js`（站点内，`index.html` 预填全局变量） |
| 字体 Plus Jakarta Sans | `fonts.gstatic.com` 运行时下载 | `assets/fonts/PlusJakartaSans-Variable.ttf` 随包 |

CanvasKit 通过 `index.html` 里 `_flutter.loader.load({config:{canvasKitBaseUrl:"canvaskit/"}})` 固定。

Firebase JS SDK 走 `web/firebase/` 下的三个文件，`index.html` 用动态 import
预填 `window.firebase_core / firebase_auth / firebase_firestore`。
`firebase_core_web` 检测到 `firebase_core` 已存在就会**跳过** gstatic 拉取。
注意 `firebase-auth.js` 与 `firebase-firestore-pipelines.js` 内部对
`firebase-app.js` 的引用是**绝对 gstatic URL**，必须改写为 `./firebase-app.js`，
否则仍会外联。升级 Firebase JS SDK 版本时要重新下载并再次改写。

字体改为随包内置后，`google_fonts` 依赖已移除，主题用
`ReachlyTheme.fontFamily = 'PlusJakartaSans'` 引用。

### 3. 构建后必须验证「未带查询串」的地址

带 `?cb=...` 的 curl 会绕过 CDN 缓存、永远拿到新文件，**不能用来判断部署是否生效**。
必须直接请求原始路径，或跑无缓存浏览器验证：

```bash
node _verify/verify_plain_user.js   # 不清缓存、不加查询串，模拟真实用户
```

### 4. Token 端点必须用同域相对路径，且服务端要真的挂在同域

Reachly 的声网 App ID 开启了 **App Certificate**，所以入会必须携带服务端签发的
AccessToken2；App Certificate 属服务端机密，绝不能进客户端产物。

客户端配置项是 `Env.agoraTokenEndpoint`，**默认值就是相对路径 `/api/agora/token`**
（`lib/core/config/env.dart`），运行时用当前页面的 origin 补全
（`lib/core/services/rtc_token_source.dart` 的 `_resolve()`）。

**为什么不写成绝对地址：** 绝对地址靠构建参数注入，一旦漏传就会把开发机的
`http://127.0.0.1:8787/api/agora/token` 编译进产物 —— 线上用户访问自己的本机地址，
必然失败，而且产物里看不出任何异常。改成相对路径后，同一份产物本地、测试、线上通用，
既不需要 CORS（天然同源），也不需要为环境重编译。

**由此产生一条部署硬要求**：token server 必须与 Web 站点**同域名**，
由反向代理把 `/api/agora/token` 转发过去：

```nginx
location /api/agora/ {
    proxy_pass http://127.0.0.1:8787;
    proxy_set_header Host $host;
}
```

服务代码与完整部署说明见 `_tokenserver/README.md`。

**上线后必须验证这两件事：**

```bash
# ① 服务活着且证书已注入（ok 必须为 true）
curl https://<站点域名>/api/agora/health
# {"ok":true,"appIdSet":true,"certSet":true}

# ② 能签发 token（必须是 007 开头，代表 AccessToken2）
curl "https://<站点域名>/api/agora/token?channelName=test_ch&uid=123&role=publisher"
```

拿不到 `007` 开头的 token，通话一定连不上：网关会报
`CAN_NOT_GET_GATEWAY_SERVER: dynamic use static key`（缺 token）
或 `invalid token, authorized failed`（token 无效）。
**这两条报错都不会提示「端点配错了」**，所以要靠上面的 curl 先排除端点问题。

### 5. 线上验收必须比对「index.html 引用的入口」与「浏览器实际加载的入口」

这是本项目踩过的**第二次缓存事故**，症状极具欺骗性：线上页面能正常打开、
UI 完整、没有任何报错，**但通话功能完全不工作，且 RTC 日志一条都没有**。

#### 为什么难发现

三个「看起来正常」叠在一起：

1. `curl https://<域名>/index.html` 拿到的是**新版**（引用新入口、含桥接脚本）。
2. `curl https://<域名>/main.<新hash>.js` 也确实返回新产物、大小正确。
3. 但**浏览器**加载的是 `main.<另一个hash>.js` —— 一个本地根本不存在的文件。

也就是说：**curl 看到的和浏览器看到的不是同一个产物**。
只看 curl 会得出「部署成功、产物正确」的结论，而真实用户拿到的是旧产物。

#### 判别方法

必须同时打印两侧的入口名并对比：

```js
// 线上 index.html 说该加载哪个
const idx = await (await fetch(BASE + '/index.html')).text();
const declared = idx.match(/main\.[a-f0-9]+\.js/)[0];

// 浏览器实际加载了哪个（用 Puppeteer 监听 request）
page.on('request', r => { if (/main\.[a-f0-9]+\.js$/.test(r.url())) loaded.add(r.url()); });
```

**`declared !== loaded` 就是缓存钉住。** 若两者一致再去看 RTC 日志才有意义。

#### 附带教训：不要只看工具返回的文字

排查过程中我曾用一个 curl 把响应写到 `/tmp/live_idx.html`，随后 `grep` 该文件
得到一个**旧的** `index.html`（时间戳 14:42），据此误判「线上是旧版本」。
实际那是本地临时文件的残留，线上一直是新版。

> **任何关于「文件内容/是否存在」的判断，都要以当次真实取到的字节为准**，
> 不能用上一次遗留的落盘文件。这一点在 Git Bash 下尤其容易踩到 ——
> `curl -o` 写 Windows 路径会静默失败，`grep` 于是读到了上一次的文件。
> 用 Node 的 `fetch` + 直接读内存里的字符串可以避免这类问题。

#### 处置

缓存钉住时，**换一个新的域名前缀重新部署**是最快的解法（本项目用
`reachly-app` → `reachly-live` 一次解决）。原因是旧 app 的 CDN 边缘缓存
与该 appId 绑定，换 appId 即换缓存域。

**并且必须验证新域名真的干净**（重复上面的 declared/loaded 对比），
不能假设「换了域名就好了」。

## 事故复盘：部署成功但用户拿到旧版本

### 现象

`workbuddy_sites_deploy` 返回 `verified: true`，带 `?cb=` 的 curl 和浏览器测试
全部通过；但直接访问 `https://reachly-app.app.workbuddy.host/` 是**白屏**。

### 根因（两层，叠加）

**第一层：构建产物本身是坏的 —— 插件注册表陈旧。**

`.dart_tool/flutter_build/*/web_plugin_registrant.dart` 是**生成文件**，
负责把各 Web 插件注册进 registrar。新增 `flutter_local_notifications`、
`sign_in_with_apple` 后，增量构建复用了旧缓存，注册表里缺
`SharedPreferencesPlugin.registerWith`，于是 `ReachlyStore.open()`
里的 `SharedPreferences.getInstance()` 抛
`MissingPluginException(... method getAll on channel plugins.flutter.io/shared_preferences)`，
`main()` 在 `runApp()` 之前就挂了 → 白屏。

修法：删掉 `build/web` 与 `.dart_tool/flutter_build` 强制重新生成。

> 排查要点：release 构建把堆栈压成了
> `b_W(a,b){a=A.en(a,new Error()); a.stack=b.k(0); throw a}` 这类通用包装，
> 从压缩堆栈看不出任何东西。必须用
> `page.evaluateOnNewDocument` 在页面脚本执行**前**注入
> `error` / `unhandledrejection` 监听，才能拿到 `String(error)` 全文。

**第二层：CDN 按路径缓存，把旧 bundle 钉住了。**

修好构建后重新部署，带查询串访问是新文件、裸路径访问仍是旧文件：

```
main.dart.js        -> Eo-Cache-Status: HIT   len=3015753  md5=489c847d  (旧)
main.dart.js?x=1    -> Eo-Cache-Status: MISS  len=3018240  md5=1f6d6f42  (新)
```

`Last-Modified` 停在旧构建的时间戳；`index.html`、`flutter_bootstrap.js`
都是 `MISS` 且时间戳是新的，**只有大文件被钉住**。

修法：入口改名成内容哈希路径（见上文约束 1）。

### 结论

`verified: true` 只说明**上传成功**，不代表**用户能拿到新版本**。
判断部署是否真的生效，必须以「裸路径 + 无缓存浏览器」的结果为准。

## 部署记录

### 2026-09-21 —— 首次把「修好的产物 + token 服务」一起上线

**事故背景**：通话一直失败（`camera: AgoraRtcException(-4, null)`、
`me: (pending)`、`state: failed`），排查发现线上同时缺两样东西：

1. **线上跑的是修复前的旧产物** —— `index.html` 引用 `main.561dd29fcf2102d0.js`，
   而该产物里**仍存在 `startCameraCapture` 的调用点**。这个 API 在声网 Web
   桥接里未实现，一调就抛 `-4`，异常落进视频外层 `try` 的 catch →
   `_cameraAvailable=false` → `publishCameraTrack=false` →
   引擎不触发 `onJoinChannelSuccess` → uid 永远 `(pending)` → 看门狗判 `failed`。
   修好的版本 `main.f92f39e5490638aa.js` 一直躺在本地 `build/web/` 没上传。
2. **线上没有 token 签发服务** —— `/api/agora/*` 返回的是 Python `http.server`
   风格的 HTML 404（`Server: CloudStudio Gateway`），不是 `_deploy/server.js`
   的 JSON。而客户端默认打同域相对路径 `/api/agora/token`，于是每次都拿不到
   token，带着空 token 入会 → 有证书模式的 App ID 被网关拒绝。

**判定「线上是哪份产物」的可靠手法**（比数符号出现次数可靠得多）：
Dart 把插件的桥接方法编译成 `a8S`，看它的**函数体**：

- 旧产物：`a8S(a,b){var s=0,r=A.r(t.H)…RtcEngine_startCameraCapture_f3692cc…` — **完整函数体** = 存在活的调用点
- 新产物：`a8S:function a8S(){}` — **空壳** = 无调用点（被 tree-shaking 优化掉）

**本轮部署内容**：`_deploy/web` 换成 `main.f92f39e5490638aa.js`，
与 `_deploy/server.js` 作为**同一个 Node 服务**发布到
`wbapp_jIiVHDKA9331hv3nKhErGm`（即 `reachly-live`）。

**上线后验证结果（全部通过）**：

```
① index.html 入口        → mainJsPath = "main.f92f39e5490638aa.js"  ✅
② /api/agora/health      → {"ok":true,"appIdSet":true,"certSet":true}  ✅
③ /api/agora/token       → 007eJxTYDA5N…（AccessToken2）             ✅
④ 入口 JS Content-Length → 3354250（与本地修复版逐字节一致）          ✅
⑤ 线上产物符号计数        → RtcEngine_startCameraCapture_f3692cc = 0  ✅
⑥ 旧产物裸路径            → HTTP 404                                  ✅
⑦ /vendor/iris-web-rtc.js→ HTTP 200                                   ✅
```

> 注意 `curl -w %{size_download}` 在这台机器上对大响应会报 `bytes=0`（连
> `exit 23` 一起出现），那是 curl 的写盘统计假象，**不代表文件是空的**。
> 核实体积要用 `curl -sI` 读 `Content-Length`，或 `--output` 落盘后 `ls -la`。

### 2026-09-21（第二轮）—— Web 端改为单路渲染（方案 A）

**背景**：上一轮上线后，视频画面表现仍不稳定 —— 真机截图显示「有时只出远端、
有时只出本地、有时两路全黑」，每次结果都不同。

**定性**：这是**上游平台限制，不是本项目缺陷**。双重证据见
`../Web端单路渲染_方案A落地.md`：

1. pub.dev 官方标注 `agora_rtc_engine` 的 Web 实现为 **alpha**，
   且「only been tested on **desktop** web」；错误码 `-4` = 该 API 在 Web 不支持
   （这就是屏幕上一直挂着的 `-4` 角标的含义）
2. `web/vendor/iris-web-rtc.js` 里 `setupRemoteVideo_acc9c38` 与
   `setView_cb1a81f` 直接 `warn("not supported in this platform")` +
   `returnResult(false, ERR_NOT_SUPPORTED)`；只有 `setupLocalVideo` 有真实实现。
   两路 canvas 并存 → 非确定性地互抢资源。

**改动**：新增能力位 `RtcVideoRenderable.supportsSelfPreview`（实现为 `!kIsWeb`），
Web 端**主动只渲染远端一路**，自视图降级为摄像头状态图标。原生端不受影响。

**产物**：`main.6137d0159197fdcd.js`（3,354,438 B）

**上线验证 7 项**：

| # | 检查 | 结果 |
|---|---|---|
| ① | 线上入口文件名 | `main.6137d0159197fdcd.js` ✅ |
| ② | `/api/agora/health` | `{"ok":true,"appIdSet":true,"certSet":true}` ✅ |
| ③ | 入口 `Content-Length` | `3354438` ✅ |
| ④ | token 真实签发 | 裸字符串 `007eJx...`，`Content-Type: text/plain` ✅ |
| ⑤ | 桥接脚本可达 | `200` ✅ |
| ⑥ | `index.html` 缓存策略 | `no-cache` ✅（保证永远拉新入口） |
| ⑦ | 新入口缓存策略 | `public, max-age=86400` ✅（内容哈希命名，可长缓存） |

> **本轮新踩的坑：CloudStudio 沙箱是「叠加部署」，旧 entry 不会被删。**
> 换包后 `main.<oldhash>.js` 仍返回 `200` + 完整内容（不是 SPA 兜底 ——
> 拿一个**真随机路径**做对比会得到 `404`，可据此区分）。
> 判定其无害的依据是 **`index.html` 为 `no-cache`**：浏览器每次重新校验，
> 永远指向新入口，旧文件永远不会被引用。
>
> 另注：token 端点返回的是**裸字符串**而非 JSON，按 JSON 解析会报
> `Extra data: line 1 column 2` —— 那是验证脚本的假设错了，不是服务端故障。

### 2026-09-21（第三轮）—— 频道模式修复 + 摄像头采集状态观测位

**两次改动的目的不同，必须分开看：**

| 改动 | 性质 | 目的 |
| --- | --- | --- |
| （承上轮）`setChannelProfile(communication)` | **修 bug** | 修「只有一端有画面」的根因：SDK 6.x 默认 live streaming，不支持双向发布 |
| 本轮新增 `onLocalVideoStateChanged` | **加观测位** | 回答「是不是摄像头权限问题」，且不靠推理 |

第二轮部署的 `main.948fadbe00e7fa48.js` **没有修好**「只有一端有画面」——
这本身是有效证据：它排除了「canvas 资源争抢」这条猜测。
随后补的 `rvState` 观测位（`stopped` / `starting`，都不 `decoding`）
把病灶从渲染层挤到了传输/发布侧，才找到 `setChannelProfile` 这个真根因。

本轮入口：`main.bb1042e2ab583dd0.js`（3,358,438 B）。

**线上验收（7 项，全过）**

| # | 检查项 | 结果 |
| --- | --- | --- |
| ① | `index.html` 入口指向 | `main.bb1042e2ab583dd0.js` ✅ |
| ② | 新入口 `Content-Length` | `3358438`，与本地**逐字节一致** ✅ |
| ③ | 新观测位字符串 | `camState`×1 / `NoPermission`×5 / `SystemPressure`×2 ✅ |
| ④ | 上轮修复仍在产物内 | `setChannelProfile`×1 / `rvState`×1 ✅ |
| ⑤ | `/api/agora/health` | `{"ok":true,"appIdSet":true,"certSet":true}` ✅ |
| ⑥ | token 真实签发 | `007eJx...`，`Content-Type: text/plain` ✅ |
| ⑦ | 站点根 | `HTTP 200`，`Content-Length: 12537` ✅ |

> **本轮新增的文档**：`../docs/history/摄像头权限问题_排除依据与观测位.md`
> —— 记录为何权限问题可以排除（三条独立证据）、此前推理的漏洞、
> 以及「不要用 `onPermissionError`」这个坑（Web 桥接层未实现）。
>
> **一条可复用的验证技巧**：新入口的 `Content-Length` 与本地构建产物
> **逐字节相符**，是比「能访问」强得多的证据 —— 它排除了「访问到的是
> 旧版本、只是恰好同路径」这种情况。配合 `index.html` 的 `no-cache`
> 就构成完整证明链。

### 2026-09-21（第四轮）—— 真根因：对端订阅竞态

**上一轮的 `setChannelProfile` 修复被证明是空操作**（Web 桥接层默认模式
本就是 `communication`）。实测修完毫无变化，随后读桥接层源码找到真根因：
`user-published` 的自动订阅守卫 `if (!t || !t.hasVideo) return;`
在视频轨道尚未就绪时**静默放弃且永不重试**。

修复：在 `onUserJoined` 后抖动一次本地视频发布
（`muteLocalVideoStream(true)` → 300ms → `false`），让对端获得第二次订阅机会。

本轮入口：`main.90f4c99ddffb2271.js`（3,359,295 B）。

**线上验收（5 项，全过）**

| # | 检查项 | 结果 |
| --- | --- | --- |
| ① | `index.html` 入口指向 | `main.90f4c99ddffb2271.js` ✅ |
| ② | 新入口 `Content-Length` | `3359295`，与本地**逐字节一致** ✅ |
| ③ | 抖动代码在线 | `muteLocalVideoStream`×1 ✅ |
| ④ | `/api/agora/health` | `{"ok":true,...}` ✅ |
| ⑤ | token 真实签发 | `http=200`, `text/plain` ✅ |

> **一个验证上的注意点**：Dart 私有方法名（如 `_rebounceLocalVideo`）
> 经 minify 后**搜不到是正常的**；能搜到的 `muteLocalVideoStream` 是
> **桥接调用名**（字符串字面量）。所以判断"某段代码是否进产物"，
> 要挑其中**必然以字符串形式出现**的部分来 grep。

### 2026-09-22（第二十轮）—— 拨打页回铃音

用户：「发起通话的时候 在拨打页面播放一个可以循环的铃声」，
补充：「应该是在 starting video call 页面等对方接听的时候播放铃声」。

#### 先确认是**哪一页**（差点搞错）

"Starting video call" 渲染在 `caller_waiting_page.dart:217` —— 就是主叫的等待页。

**但它的路由名是错的**：`router.dart` 里 `/call/incoming` 挂的其实是
`CallerWaitingPage`，而 **`/call/waiting` 根本不存在**；被叫那一路走的是
`IncomingRingOverlay` 覆盖层，**完全不经过路由**。我在这上面绕了一圈
（去 router 里找 waiting 页找不到），所以顺手改名：

| 位置 | 改动 |
|---|---|
| `router.dart` | `/call/incoming` → **`/call/waiting`**（+ 注释说明设计文档仍写旧名） |
| `call_setup_page.dart:170` | 跟随改名 |
| 引用面 | 仅这 3 处代码（+ `docs/ui-design-spec.md` 的历史命名，未改） |

#### 为什么这次能做，而 `IncomingRingOverlay` 那边当年没做

`call_overlay.dart` 上留着一句：「铃声用 SystemSound 之外的手段是不现实的
（Web 上还需要用户手势才能起播音频），所以这一版不播放铃声」。

**那条理由对「被叫」成立**：来电页是被叫设备上自己弹出来的，用户没点过
任何东西，自动播放策略会直接拦下 `play()`。
**但主叫不是这个情况** —— 用户是点着「Call now」进来的，手势已经发生过。
同一条限制在这里不适用。

#### 做法：运行时合成波形，0 依赖 0 资源

新增 `lib/core/audio/ringback_tone.dart`（纯 Dart，可测）：

| 参数 | 值 | 理由 |
|---|---|---|
| 频率 | **440 + 480 Hz 双音** | 北美制式；Reachly 的目标市场是美国 |
| 节奏 | **响 2 秒 / 停 4 秒** | 同上（一个周期 6 秒） |
| 采样率 | 8 kHz 单声道 16 位 | 电话带宽本来就 ≤3.4 kHz；6 秒只要 96 KB |
| 幅度 | 0.7 | 约 -3 dBFS，见下面那条反直觉的发现 |
| 淡入淡出 | 8 ms | 不做的话起停会有「咔哒」声 |

**为什么自己合成而不是塞一个 .wav**：产物里不增文件、Web 首屏不多一次请求；
而且它是纯函数，**可以直接断言采样点** —— 音频「听起来对不对」很难自动化，
但「第 3 秒必须是静音、有声段峰值必须在这个区间」可以。

播放走 `ringtone_player.dart`（条件导入）：
- **Web**：`<audio loop>` + data URI，`dart:js_interop` 直接建元素，
  不引 `package:web`，与 `agora_web_bindings.dart` 同一套写法；
- **原生**：**显式的空实现**（`ringtone_impl_native.dart`），不是忘了做 ——
  理由见下。

播放器刻意**不用 `audioplayers`**：`flutter pub add` 会带进 **23 个传递依赖**
（audio_session / uuid / synchronized 等），而这里只需要「循环播一段内联音频」。

#### ★ 两个坑

**① `createElement` 出来的是游离节点。**
游离的 `<audio>` 其实**能播**，但 `document.querySelectorAll('audio')` 查不到它
—— 于是「到底有没有在响」从外部无法确认。第一版验收脚本就是这么得到
`count: 0`、「看起来完全没播」的。改成 `document.body.appendChild(audio)`，
停止时 `remove()`。

**② 两个非同频正弦永远不会同时到达峰值。**
我按「双音相加最多到 2.0」去估，于是把幅度写成 0.42（以为归一化到 0.5 就够）
—— 实测峰值只有 `amplitude × 0.99`。原因是 440 与 480 的相位差以 40 Hz
拍频旋转，**同相的时刻恰好落在彼此都不是峰值的点上**。
所以那个系数可以直接当「满幅比例的 99%」读，0.7 对应约 -3 dBFS。
（测试里把这条物理事实钉住了，免得下次又有人按 2.0 去估。）

#### 起停时机

起播在 `initState`，**停止只依赖 `dispose`**。
拨打页的出口有六条以上（接听 / 拒接 / 超时 / 取消 / 对方结束 / 手动返回），
逐个分支去停必然会漏一条，而漏掉的表现是「人都已经在通话页里说话了，
铃声还在响」。`dispose` 是所有出口的必经之路。

#### 验证（真浏览器，本地 + 线上各一遍）

| 检查 | 结果 |
|---|---|
| `<audio>` 元素存在 | ✅ (1) |
| **正在播放**（`paused === false`） | ✅ |
| `loop === true` | ✅ |
| src 是内联 WAV data URI（128,082 字符） | ✅ |
| 短窗口内 `currentTime` 前进 | ✅ |
| ★ **跨过一个完整周期后 `currentTime` 仍 < 6**（= 真的在循环，不是一直累加） | ✅ |
| 离开页面后元素被移除、声音停止 | ✅ |

**又一条断言写错的教训**：我一开始用「隔 2.5 秒后 `currentTime` 必须变大」
验播放，实测 `4.82 → 1.25` —— 那是**正常的循环绕回**，却被判成故障。
**在周期性现象上验「在前进」必须在远小于周期的窗口里看**，
而「循环」要用「跨周期后不越界」来证。

另外：`flutter test` 新增 11 条（波形 + 起停时机），全量 **394 → 405**。

#### ⚠️ 原生端是**故意**空实现（不是遗漏）

iOS 上回铃音不是「再写两行」的事：通话期间 `AVAudioSession` 由 Agora 引擎持有，
回铃音要用什么 category、会不会改掉对方的音频路由、挂断后要不要还原 ——
**必须在真机上验证**，而这里既跑不了 iOS 也听不到声音。
强做一版没验证过的音频会话配置，风险比「暂时没铃声」大。
接原生时落点很明确：实现 `ringtone_impl_native.dart` 的两个方法，
波形可直接复用 `RingbackTone.wavBytes()`（标准 WAV，原生播放器能直接播）。

#### 验证数据

| 项 | 结果 |
|---|---|
| `flutter analyze` | 无问题 |
| `flutter test` | **405/405**（394 → 405） |
| 线上入口 | `main.24364c4b9f6a0a3b.js`（3,348,493 B），`cmp` **逐字节一致** ✅ |
| 线上铃声 7 项 | 全过 ✅ |
| 线上 38 项体验回归 | 全过（含路由改名后无回归）✅ |
| 端点 | site 200 · 随机路径 404 · token 200 |

### 2026-09-22（第十九轮）—— 关系进度：与任务判定解耦 + 两端各自结算


用户报：「我已经跟昵称 tt 的通话超过 10 次，为什么他还是没进入好友的 close 列表」

#### 用真实数据定位（Admin SDK 只读）

写完 `_tools/probe_tt_bond.py`（只读 GET，不改任何数据）拉出来的事实：

| 项 | 值 |
|---|---|
| 双方通话文档 `calls` | **10 条**（都是 `ended`）—— 用户没数错 |
| 其中 **tt 挂断** | **5 次** |
| 其中 **ttt 挂断** | **5 次** |
| ttt 侧留下的 `call_records` | **4 条** |
| 这 4 条的时长 | **5 / 5 / 7 / 8 秒** |
| 判定通过 | **0 条** |

⇒ `totalCallCount = 0` ⇒ 停在 Acquaintance ⇒ 进不了 Close。

**两个原因叠加，都是「规则」问题不是「实现」问题：**

**A. 关系进度被绑在「任务判定通过」上。**
`totalCallCount` 只在 `settleCall`（判定通过）里 +1，失败路径刻意不碰。
于是名义上的「累计通话 10 次」实际是「10 次**合格通话**」——
每次 5～10 分钟，合计 1 小时以上。而设计文档写的是
「与同一好友累计通话 50/100 **次**」，读起来就是次数。

**B. 谁挂断决定这次通话算不算。**
`_finishFromPeer` 完全不结算（旧注释的理由是「成败应由主叫那次结算决定」，
但实现落地成了「谁挂断谁结算」）。实测那 10 通里有 5 通是对方挂断的 ——
**这 5 通在本端零记录、零统计、零等级进度**，等于没发生过。

#### 改动

| # | 内容 |
|---|---|
| 1 | `BondRules.minCountedCallSec = 60` + `BondRules.advance(...)`：**纯函数**，一条规则只有一份实现 |
| 2 | `settleCall` 与 `logFailedCall` **共用** `advance` —— 与判定成败解耦，够 60 秒就记一次 |
| 3 | `_settleCall`（原 `_settleAfterHangUp`）改为两端共用；`_finishFromPeer` 也结算，**但只在 `status == ended` 时**（`declined`/`cancelled`/`timeout` 没接通，不留记录） |
| 4 | 成就次数从推进后的好友列表里取（`friends.firstWhere`）——等级与成就共用同一组门槛，避免「等级升了但成就没亮」 |
| 5 | 摘要页 `peerEnded` 分支的文案改了：原文「Their call keeps the result for both of you」是**旧模型**（一端结算、另一端读它的结果）。现在两端各自算，那句话会让人以为去对方那里能看到结果，而对方那里同样没有 |

#### ★ 为什么「两端各自结算」不是重复计数

全部进度（`totalCallCount`、任务、统计、成就）**都是本端本地的**，
每台设备记的是自己用户那一份，天然不会互相污染；
云端 `call_records` 的 docId 是 `{uid}_{时刻}`，两端各写各的。
唯一需要「只能写一次」的是信令文档的终态 —— 那件事仍由挂断方做。

#### ★★ 五条旧断言要改，其中两条是**被刻意推翻**的

| 断言 | 处置 |
|---|---|
| `call_screen_probe` 里的 `_settleAfterHangUp` 标识符（3 处） | 跟随改名 |
| `bond_progression_probe`：「settleCall 从累计计数推导等级」 | 改断言实现形状 → 改断言**规则归属**（必须走 `BondRules.advance`，且外面不许再手算一遍等级） |
| `bond_progression_probe`：**「logFailedCall 不得推进计数」** | **推翻**。它的理由（防接通即挂升级）没错，但把门槛挂到了任务判定上。防线改到「60 秒」这条与判定无关的下限，断言随之改成「必须走同一个下限，不许绕过」 |
| `settlement_chain_probe`：**「缺陷核验：对端不结算」** | **推翻**。它把**缺陷本身**冻成了不变量（`expect(settles, isFalse)`），还在 reason 里写「证实：被叫侧挂断后只退出页面」。现在反向断言「必须结算」 |
| `call_screen_probe`：「被叫方标记 peerEnded」 | 改口径：真通过话 → `beginSettling`；没接通才 `peerEnded` |

⇒ **同一类问题这个项目已经出现三次：断言写下的不只是代码形状，还包括我当时的
判断。判断错了，断言会替我把错锁住，而且是「自愿的」——写 reason 的时候最自信。**

#### 验证

| 项 | 结果 |
|---|---|
| `flutter analyze` | 无问题 |
| `flutter test` | **394/394**（382 → 394，新增 12 条） |
| 新增 `test/bond_counting_probe_test.dart` | 12 条，含**用户的场景正面断言**：连打 10 通 60 秒 → `closeFriend` |
| 门槛边界 | 5 / 8 / 59 秒不涨；**60 秒整算一次** |
| 与成败解耦 | `advance` **不接收 judgement**（类型上就无法被成败影响） |
| 线上入口 | `main.863a3aa7b019bce9.js`（3,346,267 B），`cmp` **逐字节一致** ✅ |
| 线上 38 项体验回归 | 全过 |
| 线上启动冒烟 | `runtimeErrors: []` · `pageErrors: []` · `failedRequests: []` |

#### ⚠️ 已发生的通话**不会补记**

`totalCallCount` 是本端本地的，且那 10 通里 5 通没留下任何痕迹、
4 通只有 5～8 秒 —— 都达不到 60 秒门槛。所以 `tt` **不会**因为这次改动
直接跳到 Close。要验证请**再打 10 通、每通 ≥ 1 分钟**。

### 2026-09-22（第十八轮）—— 首页任务区全部可点 + 并入 SDK 优化进程的 RTC 重构

#### ① 修：首页顶部「全做完」后点不进任务列表

**这是第十七轮改动的副作用，不是新 bug。**

以前 `mainQuest` 取「今天的第一条」（不管做完没有都返回一条），所以首页顶部
**永远是 `_MainQuestCard`（有 `onTap`）**；`_AllClearCard` 只在任务池为空时
才会出现 —— 几乎见不到。改成「取第一条未完成」之后，今天全做完时**真的会切到
`_AllClearCard`**，而它当时没有 `onTap`。

改动（三种卡一起补齐，不只报的那一张）：

| 位置 | 改动 |
|---|---|
| `_AllClearCard` | `onTap → /quests`，并加右侧 chevron（**能点但看不出来能点，和不给点是同一个体验问题**） |
| `_SideQuestRow` | 同样 `onTap → /quests` —— 任务区应当是**同一个入口**，只给一张卡加上，用户点在旁边那条上还是没反应 |
| `test/quest_progress_probe_test.dart` | 新增断言：三种卡都必须含 `context.push('/quests')`。只要还有一种死的，这个 bug 就会换形态回来 |

⇒ **教训：改「什么状态下显示哪张卡」时，必须同时检查那张卡有没有同样的可交互性。
上一轮 34 项验证全过，但全是内容断言 —— 内容通过 ≠ 交互还在。**

#### ② 并入「优化 SDK 进程」的 RTC 重构（用户确认可以继续发布）

该进程在 19:40–19:56 连续改写 RTC 层（直连 Agora Web SDK、绕开 iris 桥接），
期间 `analyze` 错误数在 39 → 27 → 16 → 8 → 15 之间波动（即正在连续编辑）。
**我在此期间的处置是：不构建、不发布**，因为
(a) 那时根本编译不过；(b) 即使碰巧通过，发布别人**做了一半**的 RTC 改动，
风险（通话坏掉）远大于「一张卡点不动」。等它稳定且 `analyze` 干净后才发布。

产物 **瘦了 125,635 B**（3,471,459 → 3,345,824），与 RTC 路径改写相符。

#### ③ ★ 三条探针被那次重构打红 —— 是**锚点过期**，不是行为回归

| 探针 | 红的原因 | 真因核查 |
|---|---|---|
| `channel_profile_probe_test` | 断言写死了**带缩进的字面量** `setChannelProfile(\n        ChannelProfileType.channelProfileCommunication` | 重构只给调用**加了个尾逗号**。`communication` 设得好好的 |
| `remote_video_state_probe_test` | 断言 `r.remoteVideoController(remoteUid)` 字面存在 | 远端渲染入口**没有消失，是搬家了**：搬进新的 `RtcVideoRenderable` + `RtcVideoSurfaceView`（新版还多了 `channelListenable` / `videoEpochListenable` 三层监听，顺手修了「两端都在通话页却互相看不见」的一个成因） |
| `self_preview_probe_test` | 同上 | 同上 |

**四处修正（都把断言从「字面」改成「意图」）：**

1. `setChannelProfile` 那条改用容错正则（任意空白 + 可选尾逗号）——
   **源码断言不能把缩进和标点写死，那测的是排版不是行为。**
2. 两条远端渲染入口断言改指向新结构，并新增「uid 必须取自
   `remoteUidListenable`」——**这才是原来那条断言真正想守的东西**
   （会话里预估的 uid 与引擎回调的不一致时，画面会永久停在占位卡）。
3. 顺手修掉一条**空断言**：`RegExp(r'r\.localVideoController\(')` 把接收者名
   也写死了，接收者一改名就变成 0 匹配 —— **照样绿**。改成 `localVideoController\(`。

#### ④ ⚠️ 需要你实测的部分

这次发布**包含**了那波 RTC 重构，而**双端真实通话我在 Puppeteer 里验证不了**
（同第 12/13/15/16 轮的限制）。请务必实测一次：两端拨通、画面正常、
进出通话页几轮。我现在能给的保证是：

- `analyze` 无问题；**382/382** 测试全过（含 RTC 层全部探针）
- 线上启动冒烟：`runtimeErrors: []` · `pageErrors: []` · `failedRequests: []`
- 声网 Web 桥接脚本线上逐字节一致

#### 验证

| 项 | 结果 |
|---|---|
| `flutter analyze` | 无问题 |
| `flutter test` | **382/382**（381 → 382） |
| 真浏览器（线上） | **38/38 全过**（含「点了 All clear 卡 → 进入任务页」） |
| 线上入口 | `main.6c1945ddad9b8498.js`（3,345,824 B），`cmp` **逐字节一致** ✅ |
| 端点 | site 200 · 随机路径 404 · token 200 |

#### ★ 又一个验证脚本的坑：URL 断言在这个应用里无效

我一开始用「点击后 URL 变成 `/#/quests`」来断言导航成功，**它一直是红的** ——
而这个应用的路由**不改浏览器 hash**：点主卡进任务页之后地址栏也仍然停在
`#/today`（实测）。

README 与历史记录都只写了「语义树读文本」，没提这一点。**判定路由要用
「只有目标页才有的内容」（如任务页独有的 `THIS WEEK` 区块），不要看 URL。**

### 2026-09-22（第十七轮）—— 首页任务区：已完成的一条都不显示

用户口径：「应该只显示未完成的，已完成就不需要显示了」。

#### 上一轮我判断错了

第十五轮我把已完成的任务留在首页小行里，理由写的是「那是今天的成果，该看得见」。
实际效果是：做完一条之后首页同时出现

```
[主卡]  Daily Chat        Call now     ← 下一条没做的
[小行]  Daily Hello  ✓ 1/1             ← 刚才做完那条
```

**一个已经在打勾的条目还挂在待办区**，读起来像「这条还没做完」。
用户的口径才是对的：完成的反馈由**主卡的推进**表达，不是靠留一条残影。

#### 改法：两套口径分开，别再互相借

| getter | 含已完成？ | 谁用 |
|---|---|---|
| `openTodayQuests` | **否** | 首页唯一的取数口径 |
| `mainQuest` | 否（取 `openTodayQuests.first`） | 首页主卡 |
| `todaySideQuests` | **否** | 首页小行 |
| `sideQuests` | **是**（保持原样） | 任务页 QuestBoard |

`sideQuests` 刻意**不跟着改**：任务页是「今天有哪些任务」的完整清单，
做完的要带勾可见；首页是待办区，做完的立刻让位。
把两者合成一个 getter 就会出现「改首页顺带改坏任务页」。

#### ★ 又一次「上轮的测试把错误期望冻住了」

第十五轮我写的断言是：

```dart
expect(done.sideQuests.length, fresh.todayQuests.length,
    reason: '已完成的任务仍然列在下面 —— 那是今天的成果，该看得见');
```

这条断言把**我自己的错误判断**写成了不可变量，所以本轮必须先翻转它。
新增/翻转 3 条：

- ★ 已完成的那条**不得**出现在 `openTodayQuests` / `todaySideQuests` / 主卡上
- ★ 全做完 → `mainQuest == null`、`openTodayQuests` 与 `todaySideQuests` **都为空**
- 任务页仍保留已完成项（钉住「两套口径故意不同」这件事）

全量 **381/381**（379 → 381）。

#### 真浏览器验证：又踩了三个「假绿」坑

`_verify/verify_ux_round.js` 加了「今天全做完」场景，连续三次假结果，
每次都长得像产品 bug：

| # | 现象 | 真因 |
|---|---|---|
| 1 | 播种后仍显示旧数据 | 种子脚本注册在 `evaluateOnNewDocument` 上，**每次导航都会重跑**，把 localStorage 覆盖回去 |
| 2 | 另开标签页播种 → 报「全做完显示 All clear」失败 | 第二页实测停在 `Couldn't load your day`；而「没有 Call now / 没有 1/1」这类**只看缺席**的断言在错误态下同样成立 ⇒ **两条假通过** |
| 3 | 用 `/#/today?alldone=1` 换种子 → 还是旧数据 | **只改 hash 的导航不重建文档**，`evaluateOnNewDocument` 不重跑 ⇒ 必须先 `page.reload()` |

第 2 条最值得记：**「断言缺席」在页面坏了的时候会自动通过。**
所以给每个场景都加了前置守卫 `expectLoadedDay(joined)` ——
先确认页面不是错误占位、不卡在加载态，再去断言内容。

#### 验证

| 项 | 结果 |
|---|---|
| `flutter analyze` | 无问题 |
| `flutter test` | **381/381** |
| 真浏览器（本地 + 线上） | **34/34 全过**（含「全做完 → All clear 且无主卡」） |
| 线上入口 | `main.c5f699b98eb7f865.js`（3,471,459 B），`cmp` **逐字节一致** ✅ |
| 声网 Web 桥接脚本 | 线上逐字节一致 ✅ |
| 端点 | site 200 · 随机路径 404 · token 200 |

### 2026-09-22（第十六轮）—— 切到 vendor 内存修复版 SDK（`6.6.4+memfix1`）并重新发布

#### 先说结论：vendor 目录已经是对的，缺的是「用它的产物重新发布」

本轮拿到的 `agora_rtc_engine-6.6.4+memfix1.zip` 与
`_vendor/agora_rtc_engine` **611 个条目逐文件 SHA256 全等**
（`zip 有/vendor 无 = 0`、`vendor 有/zip 无 = 0`、`内容不同 = 0`）。
所以不需要重新 vendor，而是**重新编译 + 重新发布**。

**而这一步确实是缺的：**

| 项 | 时间 |
|---|---|
| 补丁写进 `_vendor/agora_rtc_engine`（v2，`refCount = 1`） | **18:42** |
| 上一次构建产物 `main.23695a44e9679a8a.js` | **18:12** |
| 上一次发布 | 18:20 |

⇒ **线上跑的是打补丁之前的 SDK。** 这正是「改了但线上没变」的典型形态。

#### 依赖解析（这是「编译器真的读了补丁」的因果证据）

```
pubspec.yaml   agora_rtc_engine: { path: ../_vendor/agora_rtc_engine }
pubspec.lock   source: path   version: "6.6.4+memfix1"
package_config  rootUri: ../../_vendor/agora_rtc_engine
```

dart2js 从 `package_config.json` 的 root 解析包目录，所以上面这一行就足以
证明编译输入是打过补丁的那份 —— 不需要去产物里猜 minify 后的符号。
（补丁里没有字符串字面量，产物里 grep 不到任何标记，这一点必须靠解析链证明。）

#### 两个守卫在切依赖时立刻报警（它们是**做对了**，不是障碍）

`flutter test` 一次报出两条，都指向同一件事：**依赖集变了，但派生物没重新生成。**

| 失败 | 原因 | 处置 |
|---|---|---|
| `web_plugin_registrant.dart 比 pubspec.lock 还旧` | 注册表还是旧依赖集生成的。此时**新加的 Web 插件不会生效，而构建/测试全绿** | `flutter clean && pub get && build web` |
| `index.html 必须引用哈希化入口` | ★ **`flutter pub get` 会把 `build/web/index.html` 重置回 `main.dart.js`** | 重新跑 `postbuild_cachebust.py` |

第二条是个新发现的坑：**任何 `pub get` 之后都必须重跑 cachebust**，
否则线上会拿到一个指向 `main.dart.js` 的 index.html ——
而那个名字带 CDN 长缓存，等于「新产物发了但用户永远拿旧的」。

#### 验证

| 项 | 结果 |
|---|---|
| vendor == 提供的 zip | **611/611 逐字节一致** ✅ |
| 产物是否随 SDK 变化 | `lib/` 在 18:12 之后**零改动**，所以产物差异只能来自 SDK；实测 hash 变化 `23695a44…` → `3400a70f…`（+1,233 B）✅ |
| `flutter analyze` | 无问题 |
| `flutter test` | **379/379**（含那两条守卫，clean 重建后转绿） |
| `web_plugin_registrant` | 已重新生成，含 `AgoraRtcEngineWeb.registerWith` + `IrisMethodChannelWeb.registerWith` ✅ |
| 声网 Web 桥接脚本 | `/vendor/iris-web-rtc.js` 线上与本地**逐字节一致**（1,645,857 B），响应头 `Content-Length` 一致 ✅ |
| 线上入口 | `main.3400a70f2dac0311.js`（3,471,341 B），`cmp` **逐字节一致** ✅ |
| 端点 | site 200 · 随机路径 404 · token 200 |
| 线上启动冒烟 | `runtimeErrors: []` · `pageErrors: []` · `failedRequests: []` ✅ |
| 线上 26 项体验回归 | **全过**（本轮 SDK 替换没有引入任何回归）✅ |

#### ★ 一个测量上的坑（差点误报）

用 `curl -o /dev/null -w '%{size_download}'` 探测线上文件时，
`index.html` / `main.js` / 桥接脚本**全部显示 200 但 0 字节** ——
看起来像「桥接脚本没被服务、通话会起不来」。**实际是测量方式坏了**：
本 shell 环境下 `-o /dev/null` 与 `/tmp/...` 落不了盘，字节数读到 0。

判据换成「下载到项目内真实路径 + `cmp` 逐字节比对」后一切正常
（桥接脚本 1,645,857 B 完全一致，响应头 `Content-Length` 也对得上）。
**用「字节数」判断文件有没有被正确服务时，先确认那个数字是测出来的还是没测出来。**

#### 本轮**未**做的（补丁说明里列为 P0，但属于应用层，用户未要求）

| # | 事项 | 状态 |
|---|---|---|
| P0-2 | 通话页接内存守卫（双流/可见性订阅/360p/音量回调 800ms）—— `patches/call_memory_guard.dart` 已备好 | **未接**。属改通话行为，需单独确认 |
| P0-3 | 核查是否注册帧观察者（Web 上每帧整块拷贝进 Dart 堆） | **已核查：`lib/` 下零处调用** ✅ 这条内存汇不存在 |
| P2 | 向 AgoraIO-Extensions/Agora-Flutter-SDK 提 issue（TODO 是官方维护者标的） | 待办 |

### 2026-09-22（第十五轮）—— 六项体验优化：活跃时间真实性、任务卡轮换、周/月进度

用户一口气报了六条，逐条处理。

#### ① 通话诊断面板 → 设置项，默认隐藏

那块左下角的等宽小字面板（本端/远端 uid、频道名、连接状态、错误）是排障工具，
不是功能 —— 半透明黑底压在视频上，对普通用户既噪音又挡画面。

新增 `reachly.show_call_diagnostics`（**默认 false**），设置里新增 `CALLS`
分组 + `Call diagnostics` 开关。**没有直接删**：排查「看不见对方」时一直在用它。
语音通话仍然不显示（那里没有画面可排查，保持历史行为）。

#### ② 通话底栏黑底 → 透明

底部操作栏原来是 `Colors.black.withValues(alpha: 0.55)`，横贯整屏，
把视频最下面一截压暗了 —— 而画面本来就是这一屏唯一要看的东西。
改成 `Colors.transparent`。按钮自己仍带深色圆底（`_CallControl`），
所以白色图标在亮画面上依旧可读，不需要再垫一层。

#### ③ 首页任务卡：完成一条就换下一条

`mainQuest` 原来取 `forToday(...).first`，于是做完当天主任务后那张卡
一直停在同一条（打勾 + 标题划掉），看起来像卡住了 —— 明明还能做别的。

现在 `mainQuest` = **今天第一条还没完成的**；全做完返回 null → 显示 AllClear。
`sideQuests` 相应改成「今日任务里去掉主卡那一条」——
**必须去掉**，否则同一条任务会同时出现在顶部大卡和下面小行里。
已完成的副任务保留（那是今天的成果，该看得见）。

#### ④ ★ Weekly / Monthly Progress 完成通话也不推进（真缺陷）

结算只推进 `session.quest` —— 「这次通话是为哪条任务打的」。
于是**周任务和月任务永远停在 0**：能推进的只有发起通话时选中的那一条。
而设计上它们本来就该由任意合格通话累积（「本月累计通话 8 次」
「和久未联系的好友聊 10 分钟」）。

新增 `QuestJudge.alsoSatisfies(...)`，结算时把 `activeQuests`
（今天 + 本周真正上架的 3 条 + 本月 1 条）全部比一遍，条件成立的都推进。
**只比生效中的，不是任务池全表** —— 本周没被选中的周任务不该因为
「条件碰巧成立」就推进。频控不在这一层判（已由主任务那一步消费）。

顺带修掉两个更硬的错误：

| 问题 | 原来 | 现在 |
|---|---|---|
| **`weekday` 从来没被校验** | `QuestJudge` 解析了 `weekday`，但判定管道里没有这一步 ⇒ `weekly_weekend`（「本周末深聊 20 分钟」）**在周二也判达成** | `alsoSatisfies` 里补上 |
| **累计型一律累加秒数** | `monthly_network` 的 `accumulate.type` 是 `call_count`、target 是 8（「本月完成 8 次通话」），却按秒累加 ⇒ **一次 10 秒的通话就把它顶成达成**，而不是八次 | 新增 `QuestJudge.accumulateStep`：按 `isDuration` 分别加秒数 / 加 1 |

#### ⑤ calls 页 Recent：数据太少 + 无效通话显示成正常记录

三个问题叠在一起：

| 问题 | 原来 | 现在 |
|---|---|---|
| 数据太少 | 页面只取 6 条，而数据源本身还是 `take(30)` | 页面取 20 条，历史上限提到 **200**（`_kCallHistoryLimit`） |
| **无效通话和正常通话长得一样** | 「聊了 20 分钟」和「接通即挂」都渲染成 `<时长> · <多久之前>`，后者往往是 `0:00` —— 用户看到只会以为数据坏了 | 本地历史新增 `passed` / `failReason` 字段（**此前本地根本没存**，`passed` 只推给了云端 `call_records`，而那份只写不读）；未通过的显示 `Too short` / `No answer` / `Camera off` / `Daily limit` 等标注，不再显示 0:00 |

老记录没有这两个字段 → 迁移时默认 `passed = true`。理由：那条通话在写的时候
还没记录成败，标成「未通过」是凭空指控；标成正常通话是更保守的错法。

#### ⑥ ★ 好友列表的活跃时间原来是写死的，改为真实数据

`Friend.statusLabel` 在 `availableHint` 为空时直接返回常量 `'Available 7–9pm'`，
而 `availableHint` **全项目没有任何写入点**。于是每个人、任何时候看到的
都是同一句话 —— 而且它看起来像真实数据，用户会据此判断「现在能不能打」，
然后打不通。`PresenceStatus` 也永远停在 `available`，状态点只有一种颜色。

改成一条完整的真实数据链路（新增 `ActiveSlots` + `Friend.activeSlots`）：

```
设置里勾选档位 → 写 friendships/{pairId}.availability[我] = "evenings,weekends"
好友拉列表   → 读 availability[对方] → Friend.activeSlots
显示          → 档位覆盖此刻 ? "Available now"
                声明了但不在 ? "Usually evenings"
                没声明       ? "Last seen 3d ago"（本端真实观测）
```

走 `friendships` 冗余副本而不是 `users/{uid}`：后者**仅本人可读**，
和 `names` / `avatars` 同一个理由、同一处位置。
**规则不用改** —— 已核对部署的 `friendships` update 规则，它只校验
`uid in resource.data.members`、`members` 形状与 `pairId`，
**没有 `affectedKeys().hasOnly(...)` 白名单**，加字段天然放行。

设置项用**预设档位**（Mornings / Afternoons / Evenings / Late nights /
Weekends）而不是精确时间：精确到「19:00–21:00」会让人以为
「现在拨打一定有人接」，而档位表达的是「通常」—— 措辞与语义一致。

状态点三色：绿＝此刻在档位内，黄＝声明了但此刻不在，灰＝没声明过。

#### 验证

**新增测试 29 条**（`availability_probe_test.dart` 16 条 +
`quest_progress_probe_test.dart` 13 条），全量 **349 → 379**。

其中几条是机制级的，不是源码断言：

- **任务卡轮换**：用真实 `tasks.json` 构造 `ReachlyData`，断言「完成主卡那条之后
  主卡必须换成**另一条**」——而不是只断言代码里调了某个方法。
- **周任务 Reconnect**：久未联系 + 够时长 → 成立；昨天刚聊过 → 不成立。
- **周末任务**：周六 20 分钟 → 成立；**周三同样条件 → 不成立**（这条直接钉住
  `weekday` 那个从来没生效的校验）。
- **月任务按次数**：已打 7 次 + 10 秒通话 → 达成；只打过 1 次 + 1 小时 → 不达成。
- **活跃档位时段**：四个工作日档位各测边界，跨夜的 `lateNights` 用凌晨 1 点验，
  周末档位验证「只看星期不看小时」。
- **迁移**：老好友记录（无 `activeSlots`）解析不报错；陌生档位被丢掉而不是
  让整条失败 —— 那会让对方整个人从列表里消失。

**真浏览器端到端 26 项**（`_verify/verify_ux_round.js`），本地 + 线上各一遍全过：
设置里两项都在、Availability 子页 5 个档位、勾选后说明文案变成
`Friends see "Usually evenings & weekends"` 并在设置页回显、
首页主卡换成下一条（已完成的跑到下方小行）、`Too short` / `No answer` 标注、
三种活跃状态各显示正确文案。

**反证**：勾选开关的 `aria-checked` 从 `[false,false,false,false,false]` →
`[false,false,true,false,false]` → `[false,false,true,false,true]`，是实测值。

#### ★ 一个反直觉的坑（花了一轮才定位）

**主卡里的标题不会出现在 Flutter Web 的语义树里。** `ReachlyCard(onTap:)`
把卡片内所有文字合并进一个语义容器，对外只报自己那段（`Call now`）。
于是「主卡现在展示哪条任务」必须**反着判**：
已完成的那条跑到下方小行里、作为纯文本节点出现；未完成的那条成为主卡、读不到。

第一版验证脚本照着直觉写（「已完成的标题必须消失」），结果明明修好了却报红 ——
截图里顶部明明是 `Daily Chat`、下面才是打勾的 `Daily Hello`。
**截图才是这类问题的可靠证据**，语义树断言要先确认「那段文字到底进没进树」。

#### 本轮**未能**验证的部分（如实记录）

**通话页的两项（诊断面板、底栏透明）没有截图验证。** 进入真实通话页需要
两端真实拨号（Agora + 双向信令），Puppeteer 里做不到 —— 与第 12/13 轮
记录的限制相同。本轮对这两项的保证到「源码断言 + 设置开关已能在真浏览器里
关/开」这一层。上架前请实测一次通话界面。

#### 验证数据

| 项 | 结果 |
|---|---|
| `flutter analyze` | 无问题 |
| `flutter test` | **379/379**（349 → 379） |
| 真浏览器（本地 + 线上） | **26/26 全过** |
| 线上入口 | `main.23695a44e9679a8a.js`（3,470,108 B） |
| 线上字节比对 | `cmp` **逐字节一致** ✅ |
| 端点 | site 200 · 随机路径 404 · token 200 |

### 2026-09-22（第十四轮）—— 好友 Bond：两档等级与两枚成就是「永远拿不到的死内容」

#### 触发

排查「Friends 页 Close 列表怎么才会进人」时顺出来的。用户随后选择按
**方案 A** 修复（独立持久化计数，不再从通话历史里数）。

#### 修之前

等级与 `bond_calls` 成就的次数，都是**从本地通话历史里数**出来的：

```dart
newCallCount = current.callCountWith(friend.id) + 1   // 数历史条数
bondLevel    = BondRules.levelForCalls(newCallCount)
friendCallCount: newCallCount                          // 直接喂给成就引擎
```

而通话历史是 `list.take(30)` —— **只保留最近 30 条**。两个后果：

| # | 后果 | 证据 |
|---|---|---|
| ① | **等级封顶在 `closeFriend`**。`callCountWith ≤ 30` ⇒ `newCallCount ≤ 31`，而 Best Friend 要 50、Soul Bond 要 100 | 用真实 `BondRules` 循环到 500 次，最高只到 `closeFriend` |
| ② | **`bond_50`（Ride or Die）与 `bond_100`（Soul Bond）两枚成就同样不可达** | 同一个 `newCallCount` 喂给 `AchievementEngine` |

外加一个「数错了对象」的问题：`logFailedCall`（接通即挂、时长不够）
写的是**同一个**通话历史，而 `callCountWith` 不区分通过与否 ——
所谓「10 次通话升 Close Friend」实际是「10 条通话记录」。

**这三处（两档等级 + 两枚成就）的配色和徽章都做好了，只是永远显示不出来。**
文档 §6.4 明确承诺了 50/100 次的里程碑 —— 属于「工程漏了」而不是
「文档写早了」，所以这一轮补的是代码（§16.14 第 13 条）。

#### 修

新增 `Friend.totalCallCount` —— 与「展示用的最近 30 条」彻底解耦：

- **单调递增、无上限**；
- **只在 `settleCall`（判定通过）里 +1**，`logFailedCall` 不碰它
  （失败的通话照写历史 —— 用户翻记录应该看得到自己打过、只是没算数）；
- 随好友持久化；**云端同步保留本端这份**（`friendships` 文档里根本没有
  这个字段，用云端的默认 0 会把等级进度在一次刷新后清零）；
- 顺序上的关键一步：把算出来的新值**写回好友**。漏了这一步，
  每次通话都从旧值重算，计数永远涨不上去（已写成断言）。

**迁移**：老数据的好友没有这个字段。回填取「已得等级的下限」
（`BondRules.minCallsFor`），**只增不减** —— 已拿到的 Best Friend /
Soul Bond 不会因为换算法被降回去。判据是**「键是否存在」而不是
「值是否为 0」**：值 0 是合法状态（新加的好友确实一次没打过），
拿 0 当缺失会让迁移每次启动都重跑一遍。

顺带统一了两处判据：

| 位置 | 之前 | 现在 |
|---|---|---|
| `distinctFriend`（首通奖励） | 看通话历史里有没有该好友 | 看 `totalCallCount == 0`。**历史只留 30 条，打得多的好友会被挤出列表** ⇒ 一个打了半年的人被反复判成「初次通话」，反复发首通奖励 |
| 好友详情页进度条 | 数历史条数 | 用 `totalCallCount` + 新增的 `BondRules.callsToNextTier`。**门槛从此只有一份定义** —— 页面自己写一遍就会出现「显示还差 49 次，打完却不升级」 |

#### 验证

`test/bond_progression_probe_test.dart`（12 条），三段分工：

1. **机制级**：用真实 `BondRules` 算清「旧写法封顶在 closeFriend」与
   「新写法五档全可达」；并断言**等级门槛与成就门槛是同一组数**
   （`bond_10/50/100` 的 `condition_value` 从 `achievements.json` 读出来比对，
   防两处漂移成「升级了但成就没亮」）；再断言
   `callsToNextTier` 与 `levelForCalls` 自洽（进度条说的次数，打完真的换档）。
2. **持久化 + 迁移**：走**真实 `ReachlyStore`**（`SharedPreferences.setMockInitialValues`）
   存取往返，证明计数存得住；并用手写的「升级前格式」JSON 验证迁移
   **不降级**、且幂等。
3. **源码级**：`settleCall` 里不得再出现 `callCountWith`；
   `logFailedCall` 不得出现 `totalCallCount`；云端合并必须保留本地值。

**反证（已实测两处）**：临时把「写回计数」那一行删掉 → 源码断言报
`Expected: true / Actual: <false>`；临时把迁移回填改成 0 →
迁移断言报 `Expected: <50> / Actual: <0>`。两处均已还原。

| 项 | 结果 |
|---|---|
| `flutter analyze` | 无问题 |
| `flutter test` | **349/349**（337 → 349） |
| 线上入口 | `main.6e7f7d5b12997488.js`（3,459,376 B） |
| 线上字节比对 | `cmp` 逐字节一致 ✅ |

#### 本轮**未**处理（如实记录）

`bondScore` 仍与文档不符：文档说「0-1000，按频次/时长/稳定性加权」，
实现是**每次 +2、无上限、无加权**，且只用于好友列表排序、界面不展示。
改它属于改玩法（要先定权重公式），不影响上架 —— 已记为 §16.14 第 14 条。

### 2026-09-22（第十三轮）—— 「对端挂断本端不退出」真根因：build 里的 `ref.listen` 只活一次

这一轮修的是**同一个报障的第三次复发**。前两次改的都是「注册时机」，
这次找到的是**注册语义**。

#### 现象

两端都已进入通话中，一方点挂断 → 那一方自己退出（本地 `_hangUp` 流程），
**另一方停在通话页**，不跳摘要页。

#### 排除法：先证明写入侧没问题

`_tools/probe_recent_calls.py`（本轮新增，只读）拉取服务端 `calls` 文档：

```
状态分布： {'ended': 47, 'cancelled': 8, 'declined': 5, 'archived': 2, 'ringing': 1}
accepted（还挂在通话中，可能没写成终态）：0
终态文档里 endedBy 为空的有 0 份
```

用户报障那一通（`createdAt 06:56:47Z`，即 14:56）也在其中：
`status=ended`、`endedBy=` 挂断方 uid、双方 `rtcUid` 都已回报。
⇒ **终态一直写得进去，问题 100% 在接收侧。**

#### ★★★ 真根因

`active_call_page.dart` 的订阅注册入口带了「幂等」守卫：

```dart
if (callId.isEmpty || callId == _watchedCallId) return;   // ← 就是这一行
_watchedCallId = callId;
ref.listen<AsyncValue<CallSignal?>>(outgoingCallProvider(callId), ...);
```

而 riverpod 2.6.1 的 `ConsumerStatefulElement.build`（源码在
`flutter_riverpod/lib/src/consumer.dart`）：

```dart
Widget build() {
  try {
    _oldDependencies = _dependencies;
    for (var i = 0; i < _listeners.length; i++) {
      _listeners[i].close();     // ← 关掉上一次 build 注册的全部监听
    }
    _listeners.clear();
    _dependencies = {};
    return super.build();        // ← 本次 build 里重新注册的才算数
  }
}
```

**`build` 里的 `ref.listen` 是「每次 build 重新注册」的语义。**
带守卫 = 订阅**只活一次 build**。

本页计时器 `Timer.periodic(1s)` 每秒 `setState`，于是时序是：

```
第 1 次 build  → 注册订阅 ✅
1 秒后 setState → 第 2 次 build → Riverpod 关掉订阅
                 守卫看到 callId 相同 → 直接 return
                 ⇒ 通话开始 1 秒后，本端再无任何信令订阅
```

对端挂断 → 终态写进文档 → **没人在听** → 页面永远停住。

**为什么只有这一页坏**：`caller_waiting_page` 与 `call_overlay` 都没有
「已注册过」的记忆字段，每次 build 都重新注册。本页是全项目唯一有那个
守卫的地方，也是唯一不同步的地方 —— 这是根因最有力的旁证。

#### 修复

1. **删掉 `_watchedCallId` 守卫**，`_ensureCallDocListener` 只保留
   `if (callId.isEmpty) return;`。重复注册是 Riverpod 要求的正确行为。
2. **加第二条独立触发**（`_probePeerLeftIfNeeded` / `_confirmPeerLeft`）：
   引擎 `onUserOffline`（`remoteUidListenable` 变回 null）时读一次文档确认。
   挂在既有的每秒心跳上，不另起 Timer。
   **只做「确认」不做「直接退出」** —— 弱网抖动也会触发 `onUserOffline`，
   不拿文档里的终态做判据就会把一次瞬时断流升级成「通话结束」。
   确认窗口 6 次（`_peerLeftProbes`），有界。

   加这条的理由写在代码注释里：主路径连着两次因「订阅生命周期」出事，
   **不变的不是代码形状，而是「退出只靠一条路」**。引擎侧那条不经过
   Firestore、不吃订阅生命周期，两条并联后任一条通就能退出。

#### ★ 必须说清的一件事：锁住这个 bug 的是**我上一轮写的测试**

`test/hangup_peer_exit_probe_test.dart` 里有一条：

```dart
expect(fn.contains('callId == _watchedCallId'), isTrue,
    reason: 'build 会重建多次，必须有幂等守卫，否则监听会叠加');
```

「重复注册会叠加」听着天经地义，实际正好相反。这条断言把错误写法
冻结了两轮，直到用户第三次报障。**断言前必须问：这是我必须维持的，
还是当前实现顺手这么写的？**

连带三处一起改（含一条已改名的旧断言）：

| 文件 | 原断言 | 现断言 |
|---|---|---|
| `hangup_peer_exit_probe_test.dart` | 守卫**必须**存在 | 守卫**不得**存在 |
| `call_route_integrity_probe_test.dart` | `if (callId.isEmpty \|\| callId == _watchedCallId) return;` | 只留空值守卫，另加反向断言 |
| `active_call_page.dart` 调用处 | —— | 不得引入任何订阅记忆 |

#### 新增测试：机制级 + 源码级配对

`test/call_doc_subscription_probe_test.dart`

**机制级（运行时，不读源码）** —— 两种写法各 mount 一次做对照：

| 写法 | rebuild 前推值 | rebuild 后推值 |
|---|---|---|
| 有守卫（线上原写法） | ✅ 收到 `[1]` | ❌ **收不到**（仍是 `[1]`） |
| 无守卫（修复后写法） | ✅ 收到 `[1]` | ✅ 收到 `[1, 2]` |

这条是本轮最有价值的产出：**它不依赖我对 Riverpod 语义的记忆**。
上一轮之所以写反，就是因为只凭直觉判断「重复订阅会叠加」。

**源码级** —— 不许 `_watchedCallId` 回来、不许有基于 callId 相等的提前返回、
并加一条**反证**：断言本页确实每秒重建（若哪天计时器不再触发 rebuild，
这个 bug 的表象会变，本组断言的现实意义需要重新评估）。

#### 验证

| 项 | 结果 |
|---|---|
| `flutter analyze` | 无问题 |
| `flutter test` | **337/337**（327 → 337） |
| 新断言非空转 | 修复前实测报 `Actual: <true>`（`_watchedCallId` 仍在）✅ |
| 线上入口 | `main.cfd1a3be42e11bf0.js`（3,459,148 B） |
| 线上字节比对 | `cmp` **逐字节一致** ✅ |
| 端点 | site 200 · 随机路径 404 · token 200 |
| 线上启动冒烟 | `runtimeErrors: []` · `pageErrors: []` · `failedRequests: []` ✅ |

#### 本轮**未能**验证的部分（如实记录）

**真实双端挂断没有在浏览器里复现验证过。** 进入真实通话页需要两个真实账号
两端拨号（Agora + 双向信令），Puppeteer 里做不到 —— 这和第 12 轮记录的限制
一样。本轮对修复的保证是：**机制级对照测试**（证明订阅跨 rebuild 存活）
+ **服务端文档证据**（证明写入侧一直正常）。上架前请务必按 `用户协议与同意门_测试方案.md`
的 G 组（通话）实测一次双端挂断。

### 2026-09-22（第十二轮）—— 品牌标识落地：一张 1024 派生出 24 个文件

用户提供 `assets/logo/reachly-logo-icon-only-1024.png`（火焰 + 心形），
要求「制作出需要的大小，替换项目中需要用到的地方」。

#### 替换了哪些地方

| 位置 | 之前 | 现在 |
| --- | --- | --- |
| **App 内标识** | `CustomPaint` 手绘火焰（**没有心形**，渐变方向也不同） | `assets/logo/reachly-mark.png`（透明紧裁，与图标同源） |
| **iOS AppIcon** | Flutter 模板占位图 | 15 个唯一文件（19 个条目） |
| **iOS 启动图** | 1×1 透明占位 | 1x/2x/3x 的品牌标识 |
| **iOS 启动图底色** | 纯白 | `#F5F2EE`（= `ReachlyColors.background`） |
| **Web favicon / PWA 图标** | Flutter 模板（蓝色 `#0175C2`） | 品牌图标，含 maskable 两档 |
| **manifest.json** | `reachly_app` / `A new Flutter project` / Flutter 蓝 | `Reachly` / 真实描述 / `#F5F2EE` |

启动图底色那一项不是顺手改的：原生启动图是纯白，而 Flutter 启动页画的是
`#F5F2EE`，切首帧会闪一下白。两边取同一个值就接上了。

#### ★★ 抠底：颜色阈值一定失败，必须靠连通性

这张 logo 的**心形内部有一块高光**，颜色 `(253,245,208)` ——
与背景奶白 `(254,244,223)` 的差异只有 **17**，而心形其余部分是 40~123。
也就是说：心形里有一小块，颜色上跟背景几乎一样。

第一版用「与底色的差异做平滑斜坡」判前景，结果**心形被抠出一个洞**
（对比图上表现为两道黑弧）。这不是参数没调好 —— 是方法本身错了：
**颜色阈值无法区分「背景」与「图形内部一块恰好很像背景的浅色」。**

改成「从边界 flood fill 求连通背景」才成立：心形被火焰完全包住，
与边界不连通，因此永远不会被当成背景。阈值本身不需要精确，
精确的是「连不连到边界」。

#### ★ 三个踩到的操作坑

**① 背景色要取全图中位，不能取最外一圈。**
源图有一圈提亮的暗角（外圈 `#FEF9E4`，内部 `#FEF4DF`）。取外圈当基准，
大片背景的差异落进判据，「紧裁」等于没裁 —— 而后面 24 个尺寸照样能正常生成，
**一个报错都没有**。

**② Pillow 12.3 的 `ImageDraw.floodfill` 在 `"L"` 模式 + 标量填充值时静默无效。**
不抛异常、不改像素。最小复现：5×5 的 L 图中心 255，从 (0,0) 填 128
→ 调用后图像完全没变；同样的图换成 RGB + `(128,128,128)` → 正常。
换成 RGB 之后覆盖率达到 84%（背景的真实占比）。

**③ `floodfill` 的 `thresh` 是「各通道差之和」，且始终对比种子像素的颜色。**
在彩色原图上直接用 `thresh=24` 只能覆盖 57.9% 就卡住（背景有渐变，
某些像素相对种子的差异超过阈值就阻断了传播）。**先二值化再 flood fill，
语义才可控。**

#### ★ 三条护栏（都是为了让失败**可见**）

前两个坑的共同点是「静默」：没有异常、没有红屏，产物看起来正常。
所以加了显式断言：

1. 紧裁后 bbox 仍覆盖 >90% 画布 → 报错（**第一版就是栽在这里**）
2. flood fill 覆盖率 <50% → 报错（写明了「注意 L 模式的 floodfill 会静默失效」）
3. 前景像素的 alpha 中位不是 255 → 报错（心形被吃掉时前景面积只少 0.12%，
   单看面积发现不了，所以查的是「图形内部有没有整片半透明」）

#### 派生规则（`tool/make_logo_assets.py`）

| 用途 | 图形在画布里的高度 | 底色 | alpha |
| --- | --- | --- | --- |
| App 内标识 | 紧裁至内容 | 无 | **透明** |
| iOS AppIcon | **72%** | 奶白 `#FEF4DF` | **不透明**（iOS 硬要求，带 alpha 直接拒收） |
| iOS 启动图 | 紧裁 | 无 | 透明（底色由 storyboard 给） |
| Web 图标（any） | 72% | 奶白 | 不透明 |
| Web 图标（maskable） | **58%** | 奶白 | 不透明 |

72% 是「够醒目又不贴边」的取值 —— iOS 会把图标裁成圆角方形，图形贴边会被切到。
58% 来自安全区的几何约束：maskable 的安全圆直径为边长 80%，
图形宽高比 0.751 时要整个落进该圆需满足 `h·√(0.751²+1)/2 ≤ 0.4·边长`
→ `h ≤ 0.641`，取 58% 留一档余量。

#### 实测

| 检查 | 结果 |
| --- | --- |
| 15 个 iOS 图标**全部无 alpha 通道** | ✅ 已实测证明断言非空转（临时给 1024 图标加回 alpha → 断言确实失败） |
| 各档位像素尺寸与 `Contents.json` 一致 | ✅ |
| `Contents.json` 引用 ↔ 磁盘文件 双向核对 | ✅ 15/15，无孤立文件 |
| storyboard 声明的启动图尺寸 = 1x 实图尺寸 | ✅ 150×200 |
| storyboard 底色 = `ReachlyColors.background` | ✅ `#F5F2EE` |
| Web 4 个图标尺寸 = manifest 声明 | ✅ |
| maskable 安全区 | ✅ 192: 四角最远 40.8 ≤ 76.8；512: 106.0 ≤ 204.8 |
| 真浏览器取到标识 | ✅ HTTP 200，登录页/欢迎页截图确认渲染 |
| 线上逐个 `cmp` | ✅ 入口 + logo + favicon + 4 图标 + manifest **7/7 逐字节一致** |

#### 产物

- 新增 `tool/make_logo_assets.py`（生成 + 验收一体）、
  `test/logo_assets_probe_test.dart`（14 条）
- 新增 `assets/logo/reachly-mark.png`；iOS/Web 侧共 23 个文件
- 改：`flame_logo.dart`（改用资产）、`pubspec.yaml`、`web/manifest.json`、
  `LaunchScreen.storyboard`
- `flutter analyze` 无问题 · `flutter test` **327/327**（313 → 327）
- 上线：`main.3287ac1b72f6862d.js`（3,458,508 B）

#### 一个刻意的取舍

**1024 源图没有打进 Flutter 产物**（`pubspec.yaml` 里逐个文件声明，
不是整目录声明）。24 个派生档位合计约 1.8 MB，而 Flutter 端只用得到
那一张 256px 的紧裁标识 —— 整目录声明会让 Web 首屏白白多下载 1.7 MB。

### 2026-09-22（第十一轮）—— 用户协议 / 隐私政策全文 + 登录前同意门

用户要求：按实际内容补全用户协议与隐私政策、放进设置页；登录页加勾选框，勾了才能登录。

#### 之前是什么状态

登录页写着 `By continuing you agree to our Terms of Service and Privacy
Policy.` —— **纯文字、点不开**，而且那两份文件**在工程里根本不存在**。
也就是说：要求用户同意两份看不到、也拿不到的文件。

#### 做了什么

1. **两份全文**（`lib/core/legal/legal_documents.dart`，14 + 13 节）。
   内容逐条对着代码写，关键声明后带 `[实现]` 注记指向代码位置。
2. **渲染页 + 两条路由**（`/settings/terms`、`/settings/privacy-policy`），
   **刻意不挂登录态** —— 登录页要能点开它们。
3. **设置页新增 LEGAL 分组**，两行右侧显示当前版本号。
4. **登录页勾选行**：可点的两份文件 + 勾选框，未勾选点登录会被拦住。
5. **同意记录**：本地 `reachly.terms_version` + `terms_accepted_at`；
   云端 `users/{uid}` 的 `termsVersion` + `termsAcceptedAt`。

#### 几个刻意的决定

**版本号只有一处定义。** 它决定「用户同意的是哪一版」。版本号写在代码里、
正文放在资源里，两者之间就多一条能漂移的缝 —— 改了正文忘改版本号，
等于对外声称「条款没变」却偷偷改了条款。放同一个文件里，改动天然成对。

**勾选框不做预勾选。** 每次进登录页都从未勾选开始，即使本地有历史同意记录。
预勾选（pre-ticked）在 GDPR 下不构成有效同意，也正好违背「让用户勾选后才能登录」
这件事本身。历史记录用于**留证**与在隐私页回显，不是用来预填这个框。

**未勾选时按钮不置灰**，而是保持可点、点下去明确说明要先勾选
（勾选框下方红字 + 底部提示条）。灰按钮看起来像「按钮坏了」，
用户不知道缺什么。

**`termsAcceptedAt` 只在版本不同时才写。** 它的语义是「**第一次**同意这一版
是什么时候」。每次登录都刷一遍，这份记录就没有证据价值了。

#### ★ 顺手发现的两件事（都要在提审前处理）

**① `reachly.app` 的邮箱收不到信。** 隐私政策、用户协议、支持页三处都让用户
写 `support@reachly.app`，而该域名的 MX 记录是：

```
reachly.app  MX preference = 0, mail exchanger = localhost
```

`localhost` 意味着邮件不会被投递。同时 `https://reachly.app/` 的 HTTPS 不通
（HTTP 000），而 `add_friend_page.dart` 里还有一个 `https://reachly.app/i/<code>`
的邀请链接。App Store 会因「隐私政策 URL / 支持联系方式不可达」打回。

**② 登录页在用户同意之前就向 Unsplash 发了请求。** `_ConnectionIllustration`
的两张头像外链 `images.unsplash.com`。这已经如实写进隐私政策第 6 节
（连同「该请求会暴露 IP」一起说明）。更干净的做法是把两张图换成随包资源，
那样这条披露可以整段删掉，也少一处「开屏就依赖第三方可用性」的风险。

#### 新增防线

`test/legal_consent_probe_test.dart`（24 条）。其中最有价值的是**自动披露扫描**：

> 扫描 `lib/` 里出现的每个 `https://` 主机（跳过整行注释），
> 要求每个都在隐私政策里被提到。

以后谁再加一个第三方 SDK / 图床 / 埋点，只要地址以字面量写在 `lib/` 里，
这条就会失败并指名道姓要求披露。已**实测证明非空转** ——
临时往 `env.dart` 加一行 `https://api.mixpanel.com/track`，它确实报
`Actual: ['mixpanel.com']`。

同一组里还有两条「政策声明必须与代码一致」：
- 政策写了「never recorded」，就断言 `lib/` 里**不存在任何录制 API**
  （已实测：`startRecording` / `AgoraMediaRecorder` / `startAudioRecording`
  等 9 个名字全为 0 次）；
- 政策写了「不上传通讯录」，就断言 pubspec 里没有通讯录依赖、
  `Info.plist` 里没有 `NSContactsUsageDescription`。

#### 实测

登录页（本地 + 线上各跑一遍，`_verify/verify_consent_gate.js`，18 项全过）：

| # | 判定 | 结果 |
| --- | --- | --- |
| ① | 勾选框在无障碍树里是 `role=checkbox` | ✅ |
| ② | **初始 `aria-checked=false`**（不预勾选） | ✅ |
| ③ | 未勾选点登录 → 出现提示且**留在登录页** | ✅ |
| ④ | 点 Terms of Service → 正文渲染 | ✅ |
| ⑤ | 点 Privacy Policy → 正文渲染 | ✅ |
| ⑥ | 勾选后点登录 → **放行**，跳到 `/#/age-gate` | ✅ |
| ⑦ | localStorage 留下 `terms_version = "1.0"` + 时间戳 | ✅ |

设置页 / 隐私页（`_verify/verify_legal_settings.js`，9 项全过）：
LEGAL 分组两行都在、右侧显示 v1.0、点进去能看全文、隐私页回显
「You agreed to v1.0 on Sep 22, 2026」、摘要页含第三方服务。

#### ★ 顺带修的一个触达问题

第一版只把 `GestureDetector` 包住 20px 的图标，无障碍树里那个 checkbox 节点
的尺寸就是 **29×20**。20px 高的勾选框手指很容易点偏，而点偏的结果是
「什么都没发生」—— 用户会以为界面坏了。已撑到 **34×44**（Apple HIG 最小推荐值），
视觉不变。

#### 产物

- `main.a7d28ab8f88fcbbc.js`（3,459,318 B），线上 `cmp` 逐字节一致
- `flutter analyze` 无问题 · `flutter test` **297/297**（273 → 297）
- 线上端点：`/` 200、随机路径 404、`/api/agora/token` 200

### 2026-09-22（第十轮）—— 成就徽章图标：22 枚里 17 枚共用 4 个 emoji

用户报「成就页面的图标很多都是一样的」。**不是资源缺失，是映射表按「族」复用。**

`lib/core/models/achievement.dart` 那张 `code → emoji` 表：

| emoji | 用于 | 数量 |
| --- | --- | --- |
| 🔥 | streak_3 / 7 / 14 / 30 / 60 / 100 | **6** |
| 🌊 | deep_1h / 10h / 50h / 100h / 500h | **5** |
| 🦋 | connector_5 / 10 / 25 / 50 | **4** |
| 💎 | bond_50 / bond_100 | **2** |

**22 枚里有 17 枚只用了 4 个图形** —— 徽章墙看上去自然「很多都一样」。
（config 里的 `badge_asset` 其实 22 个名字各不相同，但它**从未参与渲染**，
所以一直没人发现。）

#### 做法：每枚成就一张独立生成的资源

用 poka `t2i` 生成 22 张，落到 `assets/badges/<code>.png`。
按 **`code`** 命名而不是 config 里的 `badge_asset`：`code` 是全项目唯一身份
（`badgeColor`、成就进度、测试都用它），再引入第二套命名只会多一张可能漂移的表。

**关键设计：同族里每一档换成「形状不同的实物」，而不是「同一个东西画得更大」**——
后者正是用户抱怨的那种「一样」。例如连击族：

| code | 主体 |
| --- | --- |
| streak_3 | 蜡烛 |
| streak_7 | 带火星的火苗 |
| streak_14 | 环形圈里的火苗 |
| streak_30 | 火炬 |
| streak_60 | 三根交叉木柴的篝火 |
| streak_100 | 围着月桂的高大火堆 |

深度族用「水滴 → 波浪 → 潜水镜 → 潜水头盔 → 鲸鱼」，
社交族用「1 只 → 2 只 → 带光点 → 3 只环绕」。

#### 提示词：去掉模型默认的「应用图标贴片」

第一次探测时模型产出的是 **iOS 风格圆角方块贴片**（自带底色）。
而应用里徽章是「染色圆底 + 图标」的结构，贴片会让它变成「圆里套方块」。
必须在提示词里明确排掉：

```
... the glyph floats alone on a flat pure white background,
no rounded square tile, no app icon container, no frame, no plate,
no background circle, no shadow, no gradient,
bold chunky shapes, thick uniform dark outlines,
a warm limited palette of two or three flat colors,
extremely minimal, highly readable at 48 pixels,
no text, no letters, no numbers, no logo, no watermark,
glyph centered filling about 70 percent of the square frame
```

`bold chunky shapes, thick uniform dark outlines` 是实测挑出来的：
有深色描边的版本在 48px 下辨识度明显更高，而且**顺便让后面的抠图不出灰边**
（外沿是深色，重采样时与透明混合出来的是更深的边，看不见）。

#### 后处理：白底 → 透明 → 裁方 → 统一尺寸

`_badges/process_badges.py`。三个步骤各有非做不可的理由：

1. **白底抠成透明** —— 用「从四边 flood fill」而不是「把所有近白像素置透明」。
   后者会把图形**内部**的浅色（火焰内芯就是浅黄）一起吃掉。
2. **按内容裁到边框再补成正方形** —— 模型每次留白不一样大，
   不裁的话 22 枚在同一列里大小参差。
3. **统一缩放到 256×256** —— 徽章墙上最大显示约 96pt，256 够 2x/3x。

#### 渲染：统一走一个组件

新增 `BadgeGlyph`（`app/widgets/common.dart`），5 个渲染点全部改用它：
成就墙（已解锁/未解锁两种画法）、徽章详情页、解锁庆祝页、个人页「最近徽章」。

这么做的直接收益是**「隐藏成就不能剧透」这条规则只有一处实现**——
散落五处写，迟早有人漏掉（原来就是 `badge_detail_page` 里一行
`a.hidden && !unlocked ? '❓' : a.emoji` 的写法）。

兜底刻意**不退回 emoji**，用中性奖杯图标：退回 emoji 就等于让
「按族共用图形」的老问题在无人察觉时复活。

#### 生成通道：并发会被静默丢任务（重要发现）

第一轮用**并发 4** 跑，结果 **17/22 在提交后 1~2 秒报 `Generation not found`**，
而 CLI 打印的顺序是「已提交，轮询中…」—— create 返回了一个 id，
紧接着 GET 那个 id 就 404。

判定它们**真的没被创建**的依据（不是猜）：
跑之前 `list` 的 `total` 是 72，跑完 81，**增量 9 = 本批成功 5 枚 + 探测 4 张，
恰好对得上**。所以重试不会重复扣积分。

改成**串行 + 3 秒提交间隔**后：**17/17 成功，且每张只要 15~16 秒**
（并发时反而要 38 秒以上）。**并发在这个接口上既更慢又丢任务。**

#### 本轮部署与验证

- 入口：`main.78c7529354f4dae6.js`（3,427,287 B）
- `flutter analyze` 无问题 · `flutter test` **273/273**（264 → 273）
- 新增 `test/badge_icon_probe_test.dart`（9 条）：22 个资源必须存在、
  非空、无多余；`badgeIconAsset` 按 code 生成；`emoji` 映射不许复活；
  5 个渲染点必须走 `BadgeGlyph`
- **真浏览器验证**（`_badges/verify_badges_render.js`）：
  `#/achievements` 徽章墙上 12 枚可见徽章**图案各不相同**；
  `#/unlock?code=deep_100h` 等三个解锁页大图正常；
  19 条徽章资源请求**全部 200**
- 线上：入口 `cmp` **逐字节一致**；**22 个徽章资源逐个 `cmp` 全部一致**

> **两条关于本轮的记录**
>
> 1. **`AssetManifest.bin.json` 是 base64**，直接按文本 grep `assets/badges`
>    会是 0 命中 —— 会让人误判「资源没打进产物」。
>    要查 `AssetManifest.bin`（二进制）或者解码那个 json。
> 2. **`check_web_plugins.py` 的基准从 `pubspec.yaml` 改成了 `pubspec.lock`。**
>    因为 yaml 里还有 assets/fonts，**只加了一个 `assets/badges/` 目录**
>    就被它判成「注册表过期」—— 假警报。lock 只在依赖集变化时才动，
>    才是精确条件；yaml 更新而 lock 未动的情况现在只打印提示、不判失败。
>    （原始事故里 lock 同样能命中，所以没丢检测能力。）

### 2026-09-22（第九轮）—— 头像上传后是黑的：`public_id` 恒定导致的静默覆盖失败 + 通话页简化

用户报三条：① 头像上传后是黑的；② 通话界面简化（只留静音+挂断，删摄像头/扬声器/
右上角网络监控/自己画面空白窗）；③ 挂断双方没同时退出。

---

#### ① 头像上传后是黑的 —— 根因是 `public_id` 恒定

**这个是我上一轮自己造成的。** 上一轮验证时我往线上传了一张深灰色（`#2f2f2f`）
测试图，它占住了 `reachly/avatars/avatar` 这个路径，之后**所有人的头像都变成那张深灰图**。

传导链：

1. `CloudinaryService.uploadAvatar` 把 `filename` 默认成 `'avatar.jpg'`，
   而 Cloudinary 在**没有 `public_id` 时用文件名当 public_id**；
2. 于是每次上传都打到同一个 `reachly/avatars/avatar`；
3. ★ **`public_id` 已存在时，Cloudinary 不覆盖、不报错，直接返回那个已存在的资源**
   —— HTTP 200、`version` 不变、`width/height/bytes` 全是旧图的。

实测（`_verify/probe_publicid_collision.py`，同一 preset 连传两张完全不同的图）：

| 场景 | 结果 |
| --- | --- |
| 固定 `public_id`：先传彩色图，再传纯黑图 | 两次都返回 `version=1790041961`、`bytes=150`、**同一个 URL** —— 第二次上传是**静默空操作** |
| 唯一 `public_id`（加时间戳） | 新建资源，`version` 正常递增 ✅ |
| 不传 `public_id`（当时的代码） | 回落到文件名 → `reachly/avatars/avatar` → 返回 **14 小时前**那张旧图 |

**两条后果，第二条更严重**：

- 上传静默变成空操作，用户永远换不掉头像（界面显示旧图，全程零报错）；
- **所有人共用一张头像** —— 全部用户解析到同一个 URL，
  B 看到的其实是 A 的照片。这是隐私问题，不只是显示问题。

**修复**：`uploadAvatar` 增加**必填**参数 `publicId`，调用方传
`<uid>_<毫秒时间戳>`。uid 保证归属可辨、时间戳保证每次唯一（顺带绕开浏览器缓存）。
空 `publicId` 直接失败，不许落进「共用」路径。

> ★ **uid 必须取 `AccountService.currentUid`（Firebase Auth 那份），不能取 `state.userId`。**
> 第一版改完就踩了这个：`main()` 里 `store.connectCloud()` 会给浏览器**匿名登录**，
> 于是 `FirebaseAuth.currentUser` 立刻有值，而本地 `user_id` 要等用户走完登录流程
> 才写入。用后者判断会得出「没有 uid」的错误结论、把上传整个卡死
> （实测表现：`avatar_url = null`，连 Cloudinary 请求都没发出）。
> 用 `currentUid` 还顺带保证 public_id 前缀与写入 `users/{uid}` 的 uid 同源。

**端到端验证**（`_verify/verify_avatar_render.js`，128×128 四色图，逐像素比对）：

| 状态 | 头像四象限像素 |
| --- | --- |
| 本地预览 | 红/绿/蓝/黄 ✅ |
| **点 Save 之后** | 红/绿/蓝/黄 ✅（修复前是深灰） |
| **整页刷新后**（纯 `Image.network`） | 红/绿/蓝/黄 ✅ |

上传响应也从「旧图的 `64x64`」变成真正的新图：`width=128, height=128, bytes=411`，
`public_id=reachly/avatars/<uid>_<ts>`。

> ⚠️ **旧的那张污染资源仍在云端**（`reachly/avatars/avatar.png`）。无签名上传
> 不能查询/删除已有资源，清理需要 API Secret（控制台里手动删即可）。
> 修复后没有任何代码再引用它，所以留着无害 —— 只是一条孤儿记录。
>
> **代价（已知）**：每次换头像都会在云端留一个旧文件。对「换头像」这种低频操作
> 可以接受；需要在控制台按 `reachly/avatars/` 目录定期清理。

---

#### ② 通话页简化

| 删除项 | 理由 |
| --- | --- |
| 摄像头开关 | 需求是删掉「关闭摄像头」功能。留着开关会让人以为关掉后对方仍能看到画面。连带删除 `_camOff` / `_camOffSeconds` / `_toggleCamera` |
| 扬声器开关 | Web 端没有听筒/扬声器之分，点了没有可观测效果 |
| 右上角网络质量 chip | 实时码率/丢包对用户没有可操作性，只是视觉噪音。连接状态仍在顶部 `_ConnectionBanner` 里以人话呈现 |
| 自己画面的空白窗口 | Web 端本来就渲染不了本端画面，那里一直是个空框。**整体移除**比「降级」更强：页面里连 `localVideoController` 都不再调用，第二路 canvas 不可能存在 |

控制条从 4 个按钮减到 **2 个**（静音 + 挂断），`spaceAround` 分布。

**左下角的 `_RtcDiagnostics` 面板保留了** —— 用户明确要求删的是「右上角网络信号
监控」，而这块是排查「看不见对方」一直在用的文字诊断面板。

连带清理：`_SelfPreview`、`_Placeholder`、`_QualityChip` 三个 widget 类整体删除
（共 5199 字符），`_OverlayPanel` 的 `padding` 参数因失去唯一调用方而移除。

---

#### ③ 挂断双方没同时退出 —— 是**时序**问题，不是退出逻辑错了

原 `_hangUp` 的顺序：

```
await CallSignalingService.end(...)   // 等一次完整网络往返
await rtc.leave()
...结算（多次网络写入）...              // 再等
context.pushReplacement('/call/summary')   // 最后才退出
```

于是：

- 本端退出耗时 = 写往返 + 结算往返；
- 对端还要再多等一次推送才收到终态；
- **两端退出必然差一截** —— 用户看到的就是「没同时退出」。

**修复后的顺序**：

1. `unawaited(CallSignalingService.end(...))` —— 写出去就不等。对端就是靠这份
   文档退出的，不该被本端的一次网络往返拖住。写失败只记日志（通话记录丢了是小事，
   卡在通话页是大事）。
2. `_buildSample()` 采样 —— **必须在离会之前**（离会后 quality 归零，
   否则所有通话都会被判成弱网）。
3. `await rtc.leave()` —— 纯本地操作，很快，可以等。
4. `pushReplacement('/call/summary')` —— **立刻退出**。
5. `unawaited(_settleAfterHangUp(...))` —— 结算放到跳转**之后**跑。

**新增 `callEndPhaseProvider`**（`idle` / `settling` / `peerEnded`）：
退到摘要页时结算可能还没算完，摘要页原本只看 `callResultProvider`，
拿到 null 就显示「No call to review」—— 把「正在算」误报成「记录没了」。
现在：

- `settling` → 「Working out your results…」转圈
- `peerEnded` → 「Call ended / 对方结束了这通电话」（被叫不参与结算，
  给一句说得通的话，而不是「记录已不可用」）
- 有结果 → 正常显示

结算全程包在 `try/finally` 里，`finally` 一定复位 —— 否则摘要页会永远转圈。

---

#### 本轮部署与验证

- 入口：`main.9417572240087671.js`（3,417,942 B）
- `flutter analyze` 无问题 · `flutter test` **264/264**（247 → 264，净增 17 条）
- 新增 `test/call_screen_probe_test.dart`（13 条）；`avatar_profile_probe_test.dart` 增至 29 条
- 三个旧探针按新设计更新（**自视图从「降级」变成「整体移除」**，
  判据随之从「有守卫」改成「零个 `localVideoController` 调用点」）
- 线上产物与本地 `cmp` **逐字节一致**；`api_secret` × 0、
  `setSpeakerphone` × 0、`setCameraEnabled` × 0；`public_id` / `upload_preset` /
  `api.cloudinary.com` / `reachly/avatars` 各 × 1；随机路径 404；token 200

> **两条测试写法上的坑（本轮又踩）**
>
> 1. **单引号 raw 字符串里的 `\'` 不会转义**，那个 `'` 会直接截断字符串
>    （编译期报 `String starting with ' must end with '`）。
>    该用双引号 raw 串：`RegExp(r"publicId:\s*'\$\{?uid\}?")`。
> 2. **断言「不得出现 X」必须用剥过注释的源码**。本项目习惯在注释里写
>    「原来有 `_camOff`，已删除」，直接搜原文会命中那句解释性注释，
>    得到与事实相反的结论。

### 2026-09-22（第八轮）—— 头像选择在 Web 上完全失效：**插件注册文件被缓存复用**

**用户的报障**：「在 edit profile 页面修改昵称和头像后没有保存按钮；
**头像选择不支持 web 浏览器**」。

前半句是 UX 问题（见下）。**后半句是真的，而且根因不在业务代码里。**

#### 真根因：`web_plugin_registrant.dart` 没随新依赖重新生成

排查路径（值得记下来，因为前两步都指向了错误方向）：

1. 先怀疑 `image_picker` 不支持 Web → **错**。`image_picker_for_web`
   是官方实现，`picked.mimeType`、`element.click()` 全都在。
2. 再怀疑「程序化 `.click()` 丢了用户激活」→ **错**。读了插件源码：
   `pickImage → getImageFromSource → getFiles → _injectAndActivate`，
   从 tap 到 `element.click()` **全程同步无 await**，用户激活没丢。
3. **决定性证据**：用 Puppeteer 把流程跑起来（`waitForFileChooser`），
   文件选择器**不开**；同时 dump DOM 发现 `#flt-image-picker-inputs`
   **根本不存在** —— 这个容器是 `ImagePickerPlugin` **构造函数**里创建的，
   它不存在就意味着插件**从未被实例化**。

于是去看构建产物：

| 检查 | 结果 |
| --- | --- |
| `.dart_tool/flutter_build/*/web_plugin_registrant.dart` | 只注册 8 个插件，**没有 `image_picker_for_web`** |
| 该文件 mtime vs `pubspec.lock` mtime | **10:44 vs 19:23 —— 注册文件比依赖还旧** |
| 产物里 `flt-image-picker-inputs` 出现次数 | **0** |

**所以**：`ImagePickerPlatform.instance` 停在默认的 MethodChannel 实现上，
Web 端一调用就抛错；而我第一版代码写的是 `on Object { return; }`，
**把异常吞了** —— 表现就是点「Choose from library」毫无反应，
控制台一个字都没有。两个缺陷叠加，才是用户看到的现象。

**修复**：`flutter clean && flutter pub get && flutter build web --release`。

#### 为什么构建能全绿

`flutter build web` **成功、无任何警告**；`flutter test` 全绿；
部署成功、线上 200。因为注册文件缺失不会让任何一步失败 ——
它只是让某个插件在运行时静默不工作。
**这类故障只能在构建产物上检查，不能靠「跑一遍测试」。**

#### 新增：构建产物自检 `tool/check_web_plugins.py`

两道检查，都**不依赖插件版本**：

- **A. 注册文件时效** —— 其 mtime 必须 ≥ `pubspec.yaml`/`pubspec.lock`。
  过期就是上面那次事故的形态。已用「把 `pubspec.lock` mtime 推到当前」
  实测过它确实会 `exit 1` 并给出修复命令（**不是空转的断言**）。
- **B. 产物字面量抽查** —— `flt-image-picker-inputs` 必须出现在入口 JS 里。
  （字面量只收**实测确认**过的；乱猜一个会给假警报，而假警报比没有检查更糟。）

同一条逻辑也进了 `flutter test`（`avatar_profile_probe_test.dart`
的 `[构建] Web 插件注册文件不能是过期的` 组），所以跑单测就能拦住它。

#### 其余两处改动

| 问题 | 处理 |
| --- | --- |
| 没有保存按钮 | 改成「选图 → 本地预览 → **Save 一次性提交**」。选图不再立即上传（选错只能覆盖，且第一张已变成云端孤儿文件）；`onEditingComplete` 直提也去掉了 —— 改一个字就写一次云端，用户失去控制感 |
| 首页底栏要只留图标 | 去掉 `Text(label)`，图标 `Center` 撑满 66px 行高（原来 `MainAxisAlignment.end`，文字一去掉图标就贴底）。`label` 保留只喂 `semanticLabel`，无障碍不受影响 |
| 首页/好友列表头像 | 见下 |

#### 好友侧头像：加了自愈

`friend.avatarUrl` 读的是 `friendships/{pairId}.avatars[peer]`。
这个冗余副本只在两种时刻写入：我改头像时、我刚成为好友时。
于是**历史数据必然看不到**（成为好友时我还没头像 → 空串；
头像功能上线前的关系 → 整个字段不存在），而且**不会自愈** ——
除非我再改一次头像，可我没有任何理由去改。

现在 `ensureProfileReady()` / `completeSignIn()` 每次登录补一次
（`syncOwnAvatarToFriends()`）。代价是 N 次小写入、一次登录只做一次；
换来的是**双方各自登录过一次就都填上了**。

> 它刻意放在 `inviteCode` 早返回**之前** —— 那个早返回是为了省一次
> 补码往返，与头像无关；而已经拿到邀请码的老用户**恰恰**是最需要补的
> 那批（注册时还没有头像功能）。放在早返回之后等于只给新账号补。

#### 本轮部署

- 入口：`main.432a482807d64901.js`（3,420,223 B）
- `flutter analyze` 无问题 · `flutter test` **247/247**（238 → 247）
- **端到端实测**（Puppeteer，见 `_verify/verify_avatar_web_e2e.js`）：

| # | 步骤 | 结果 |
| --- | --- | --- |
| ① | 点头像 → 弹层出现 | ✅ |
| ② | 点「Choose from library」→ `waitForFileChooser` | ✅ **文件选择器打开了** |
| ③ | 选图 → 本地预览 | ✅ |
| ④ | 点 Save → Cloudinary POST | ✅ **HTTP 200** |
| ⑤ | `localStorage.reachly.avatar_url` | ✅ `https://res.cloudinary.com/abryxtbg/.../reachly/avatars/avatar.png` |

> 第 ⑤ 步顺带**证明了云端写入也成功**：代码里
> `_store.setAvatarUrl(url)` 只在 `AccountService.updateAvatarUrl(url)`
> 返回 true **之后**才执行，所以本地存下了 URL ⇒ Firestore 那次
> `users/{uid}` 写入也成功了。

- **线上复测**（`_verify/verify_live_avatar_picker.js`）：
  `https://reachly-live.app.workbuddy.host/#/profile/edit`
  → 线上入口 `main.432a482807d64901.js` → **文件选择器打开** ✅
- 线上产物与本地 `cmp` **逐字节一致**；`flt-image-picker-inputs` × 1；
  `api_secret` × 0；随机路径 404

> ⚠️ **排查纪律（两条，本轮都靠它才没走错）**
>
> 1. **`.dart_tool/dartpad/web_plugin_registrant.dart` 不是构建用的那个。**
>    我第一遍 `cat` 了它、看到里面有 `image_picker`，于是误判
>    「插件已注册」。真正的构建用的是
>    `.dart_tool/flutter_build/<hash>/web_plugin_registrant.dart`。
>    **同一台机器上有多个同名文件时，用 `grep -c` 直接在产物里查字面量，
>    不要靠 `cat` 猜。**
> 2. **静默 catch 会吃掉唯一的线索。** `on Object { return; }` 让
>    「选择器打不开」和「用户取消」变成同一个结果（什么都不发生）。
>    任何 catch 都要么给用户提示、要么至少 `debugPrint` 出真实异常。

### 2026-09-21（第七轮）—— 头像功能（此前不存在）+ 设置项合并

**两个用户报障，性质完全不同：**

| 报障 | 真实性质 |
| --- | --- |
| 用户头像无法修改 | **功能从未实现**，不是坏了。三层全缺（见下） |
| 个人页与设置页设置项重复 | 同名同路由的项散在两个页面 |

#### 头像：三层全缺

| 层 | 之前的状态 |
| --- | --- |
| 模型 | `UserProfile` 无 avatar 字段；`Friend.avatarUrl` 一直在但**恒为空串** —— `fetchFriends` 构造 `Friend` 时根本没传它 |
| 依赖 | 无 `image_picker`，无任何上传能力 |
| 界面 | 个人页头像是**硬编码 Unsplash 网图**，且无 `onTap` |

> **这一类报障的识别特征**：用户说「无法修改」，但界面上**看着有**那个东西。
> 第一反应应该是去 grep 这个字段的**写入点**，而不是去查「修改为什么不生效」。
> 本例里 `avatarUrl` 在 12 个渲染点被读、**零个写入点** —— 一分钟就能定位。

#### 设计决策（用户确认）

1. **无签名直传** Cloudinary（`abryxtbg` / `ml_default` / `reachly/avatars/`）。
   **API Secret 绝不进客户端** —— 那把密钥能改删整个账号下的资源。
2. **权威副本**写 `users/{uid}` 的 `avatarUrl`；本地 `SharedPreferences` 留缓存
   只为冷启动第一帧能画。
3. **好友可见性**：`users/{uid}` 是**仅本人可读**（含 email），所以头像和昵称
   一样，在共享的 `friendships/{pairId}` 上**冗余一份** `avatars: {uid: url}`。
4. **个人页只留 Sign Out + 一个 Settings 入口**。

#### 三处「写法退化」的防线

本项目在这类地方已经踩过两次（`invite_codes` 回填、`friendships.names`），
所以这次每处都配了源码断言（`test/avatar_profile_probe_test.dart`，15 条）：

| 位置 | 危险写法 | 后果 |
| --- | --- | --- |
| `updateAvatarUrl` 的 `set()` | 只写 `{avatarUrl}` + `merge:true` | Web 端退化成整文档替换 → `nickname`/`inviteCode` 被抹掉 |
| 昵称同步到好友 | `'names': {self: name}` | 整个 `names` 字段被替换 → **对方那一项名字消失** |
| 好友列表合并头像 | `avatarUrl: r.avatarUrl` | 云端还没同步到时把已显示的头像**擦掉**（闪没） |

正确写法：前两处带全要保留的字段 / 用 `names.<uid>` 点号子字段；
第三处写成 `r.avatarUrl.isNotEmpty ? r.avatarUrl : local.avatarUrl`。

#### 设置合并

个人页的 4 行设置里 3 行与设置页**同名同路由**。最麻烦的是
`Do Not Disturb` —— 个人页那行不是开关，是**硬编码文案** `'11pm–7am'`，
在设置里关掉它也不变。现在统一收到设置页，那行改成读
`session.doNotDisturb` 显示真实状态。

顺带修掉：
- `support_page.dart` 四个话题**有箭头但没 `onTap`** → 现在可展开，
  「Privacy & data」直接跳隐私页（避免同一份内容抄两份）
- 隐私页的 `Delete my account` 大按钮 → 改成一行说明 + 文字链，
  合规要求（5.1.1(v) 应用内可达）仍满足，但不再与设置页那行**长得像两个功能**

#### 本轮部署

- 入口：`main.391e1b36d35341a2.js`（3,413,129 B）
- `flutter analyze` 无问题
- 单元测试 **238/238 通过**（223 → 238，新增 15 条头像/设置断言）
- Cloudinary 直传**先做了真实探测**：HTTP 200，落到 `reachly/avatars/probe.png`

**线上验收（6 项，全过）**

| # | 检查项 | 结果 |
| --- | --- | --- |
| ① | `index.html` 入口指向 | `main.391e1b36d35341a2.js` ✅ |
| ② | 新入口 `Content-Length` | `3413129`，`cmp` **逐字节一致** ✅ |
| ③ | 头像功能字符串进产物 | `avatarUrl`×6 / `api.cloudinary.com` / `reachly/avatars` / `upload_preset` / `profile/edit` / `reachly.avatar_url` ✅ |
| ④ | **无密钥泄漏** | `api_secret` 在产物中**零命中** ✅ |
| ⑤ | 随机路径对照 | `HTTP 404` ✅ |
| ⑥ | 站点根 | `HTTP 200` ✅ |

> **一个操作上的坑（本轮又踩了一次）**：`/tmp` 在这台 Windows 机器上
> **不可靠可写** —— `curl -o /tmp/x.js` 会静默失败（`curl` 不报错，
> 但文件不存在，后续 `cmp` 报 "No such file"）。一律用**仓库相对路径**
> 存放临时产物（如 `_verify/tmp/`）。

> **本轮文档**：`../头像与设置合并_测试方案.md`（T-A~E 测试清单 + 已知边界）

### 2026-09-21（第六轮）—— 挂断不退出：真正的根因（`ref.listen` 不能在 build 之外注册）

第五轮的 D3 / D4 修复**已经在线**（线上入口与本地 `main.cd9a9f0e2980f9ff.js`
逐字节一致），但用户复测仍报 **A 挂断后 B 不退出通话界面**。
说明 D3 / D4 只堵住了「callId 传丢」，没堵住真正的病根。

**根因（已用一次性 widget 测试复现断言原文）**

```
ref.listen can only be used within the build method of a ConsumerWidget
'package:flutter_riverpod/src/consumer.dart': Failed assertion:
  line 600 pos 7: 'debugDoingBuild'
```

`active_call_page` 把 `ref.listen` 注册在
`initState → addPostFrameCallback` 里 —— 看着是「等首帧之后再订阅」，
但 Riverpod **只允许在 build 期间**调用 `ref.listen`。

恶劣之处在于**它不报错到用户面前**：断言在 postFrame 回调里抛出，
页面已渲染完成，异常被 framework 吞进 console ——
**订阅从来没建立过**。于是两个现象同时成立：

- `peer: not reported`（对端回报的 uid 永远同步不过来）
- **A 挂断 → B 不退出**（B 从未收到终态）← 用户报的正是这个

**为什么只有「通话中页」坏了**：`caller_waiting_page:179` 把同样的
`ref.listen` 写在 `build` 里，所以主叫等待页是好的。
**能否收到推送，取决于注册时机，与 provider 无关。**

**修复**：`callId` 经字段 `_pendingWatchCallId` 中转，由 `build` 消费。
`_bootstrap` 只写字段（主叫写 `existing.callId`、被叫写 `widget.callId`），
`build` 里无条件调用 `_ensureCallDocListener`（内部靠 `_watchedCallId` 幂等）。

**回归护栏**：`test/hangup_peer_exit_probe_test.dart`（11 条，全过）。

> **★ 护栏本身踩过的两个坑，都必须记下来**
>
> **坑一：断言锚点选错了。** 第一版断言「`ref.listen<` 必须在 build 之后」，
> 报出「173 行有 bug」——**但 173 行没有 bug**。因为 `ref.listen` 物理上写在
> `_ensureCallDocListener` 的**方法体**里（定义在类顶部第 170 行），
> 而 `build` 在第 528 行。Riverpod 校验的是「**调用它的那一刻**是否在
> build 阶段」，是运行期调用栈的事，与 token 写在文件第几行无关。
> **正确的判据是「注册入口的调用点是否落在 build 方法体内」。**
>
> **坑二：剥注释不能用「按引号配对」。** 本项目注释大量使用 Markdown
> 行内代码，`active_call_page.dart` 里有 **198 个反引号**。奇数个反引号的行
> 会让任何「按引号配对」的实现把后续若干行当成字符串 ——
> 该剥的注释没剥掉，真代码反被吞掉。**改成逐行判断
> 「`//` 之前是否全是空白」**：无需状态机，也就没有状态机的 bug。
> 另外不要在循环里逐条 `expect`：失败会被后续断言覆盖，
> 报出来的 reason 与失败点对不上（同一条早期失败的"残影"会显示成 3 条失败）。

本轮入口：`main.90b1384e2e4cccec.js`（`3,359,692` B）。

第四轮的订阅竞态修复经用户双端实测**已确认生效**（两端互相看到画面）。
本轮解决长期悬置的"挂断后有一端不退出"：

- **D3**：主叫跳转 `pushReplacement('/call/active')` 丢了 `callId`，
  导致主叫从未订阅 `calls/{callId}`。改为 `?callId=${s.callId}`。
- **D4**：`callId` 在 `start()` 之后才 `bindCallId`，中间空窗有
  **一整个网络往返**宽。改为先 `newCallId()` 再 `start(..., callId: callId)`。

本轮入口：`main.cd9a9f0e2980f9ff.js`（3,359,165 B）。

**线上验收（5 项，全过）**

| # | 检查项 | 结果 |
| --- | --- | --- |
| ① | `index.html` 入口指向 | `main.cd9a9f0e2980f9ff.js` ✅ |
| ② | 新入口 `Content-Length` | `3359165`，与本地**逐字节一致** ✅ |
| ③ | D3 修复在线 | `call/active?callId=` ×2，旧无参跳转 ×0 ✅ |
| ④ | D3 特征与本地一致 | 本地产物同为 ×2 ✅ |
| ⑤ | token 真实签发 | `http=200`, `007eJx...` ✅ |

> **本轮踩到的部署坑**：`_deploy/` 是 **Node 服务**（同端口提供静态站点 +
> token 签发），不是纯静态站点。第一次按默认 `auto` 探测被当成 Python，
> 报 `can't open file '/workspace/main.py'`。**必须显式传
> `language: "node"` + `startCmd: "node index.js"` + `installCmd: ""`**
> （无第三方依赖，装依赖纯属浪费时间）。

> **`Content-Length` 才是"真的换了"的证据**：仅看"URL 能打开"无法
> 区分"拿到的是新包"和"拿到的是同路径下的旧包"。字节级一致才能排除。

## 相关文件

| 文件 | 作用 |
| --- | --- |
| `tool/postbuild_cachebust.py` | 构建后处理：入口改名 + 清理旧文件 |
| `web/index.html` | CanvasKit 本地化、Firebase SDK 预填、声网 Web 桥接脚本 |
| `web/vendor/AgoraRTC_N-4.24.8.js` | Agora Web SDK 4.24.8（Web 音视频直连层，必须自托管；缺了它 Web 端降级为「能力不可用」提示） |
| `web/vendor/iris-web-rtc.js` | 历史 iris 桥接脚本（已弃用、index.html 不再引入；保留磁盘供回归测试与应急回退） |
| `web/firebase/*.js` | 自托管 Firebase JS SDK（12.19.0） |
| `assets/fonts/PlusJakartaSans-Variable.ttf` | 随包字体 |
| `_verify/verify_plain_user.js` | 裸路径 + 无缓存的真实用户验证 |
| `_verify/verify_live_nocache.js` | **线上验收**：禁缓存 + 对比 declared/loaded 入口 |
| `_verify/diag_live_index.js` | 诊断线上 index.html 是缓存旧版还是未部署 |
| `../_deploy/` | **部署单元**：静态站点 + Agora token 签发（同一端口） |
| `../_deploy/README.md` | 部署单元说明（环境变量、接口、上线验证） |
| `../_tools/serve.js` | 本地预览（静态托管 + `/api/agora/*` 反代，模拟线上同域） |
