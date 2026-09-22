# Reachly — 产品设计说明书与开发规格库

> **产品**：Reachly（暂定名）— 面向欧美用户的 iOS 视频通话应用
> **核心理念**：用"任务 + 成就 + 奖励"机制，鼓励用户与朋友进行规律的一对一视频通话，对抗手机沉迷、重建真实连接。
> **技术栈**：Flutter（客户端）＋ Firebase（Firestore / Auth，**无 Cloud Functions**）＋ Agora RTC（**有证书模式**，token 由同域 Node 服务签发）
> **架构基线**：无自建服务器、无 Cloud Functions —— 数据与权限由 Firestore + Security Rules 承载，音视频由 Agora 承载。
> 唯一需要运维的服务是一个几十行的 Node 进程，负责**签发 Agora token** 与托管静态站点（见下方配置清单第 3 节）。

> **📌 只接手代码的技术人员：直接跳到「[技术人员配置清单](#技术人员配置清单上线前必读)」。**
> 上面是产品设计库（`docs/` + `config/`），实际可运行的应用在 `reachly_app/`，
> Web 构建与发布流程在 `reachly_app/DEPLOY_WEB.md`。

---

## 技术人员配置清单（上线前必读）

代码已经能跑，但下面几项**必须由人在控制台侧配置**，代码里改不了。
每一项都标了「不配置会怎样」，便于判断优先级。

### 0. 上线前的两个硬开关

| 开关 | 位置 | 取值 | 不处理会怎样 |
|---|---|---|---|
| `kEnableEmailLogin` | `reachly_app/lib/core/services/email_auth.dart:32` | 上线前置 **`false`** | 登录页会保留一条**测试用**的邮箱登录入口。它是为了「两台设备各开一个稳定账号」做双设备互拨测试用的，**不应随包上架** |
| 友链测试数据 | 本地 `SharedPreferences` | 无 | 不需要处理：所有数据按 Firebase uid 隔离，换账号即换空间 |

### 1. Apple 登录（Sign in with Apple）

**代码位置**：`reachly_app/lib/core/services/apple_auth.dart`、`lib/core/config/env.dart`

| 平台 | 需要什么 | 在哪里配 |
|---|---|---|
| iOS / macOS | 开启 **Sign in with Apple** capability（entitlement） | Xcode → Signing & Capabilities；以及 Apple Developer → Identifiers → 该 App ID 勾选此能力 |
| Web / Android | **Service ID** + **Return URL** | Apple Developer → Identifiers → **Services IDs** |

Web / Android 走的是 Apple 的 JS 授权弹窗，两项缺一不可：

1. **Service ID**（形如 `app.reachly.signin`）—— **不是** App ID（`com.xxx.yyy`）。
   两者混用会被 Apple 以 `invalid_client` 拒绝。
2. **Return URL** —— 必须与下面 `APPLE_REDIRECT_URI` **逐字符一致**，
   且 **不能是 localhost 或 IP**（Apple 只接受域名）。
3. **域名归属验证** —— 把 Apple 提供的
   `apple-developer-domain-association.txt` 放到
   `https://<你的域名>/.well-known/` 下并能被公网访问，
   然后在 Apple 后台点 Verify。

构建时注入（两个都要给）：

```bash
flutter build web --release \
  --dart-define=APPLE_SERVICE_ID=app.reachly.signin \
  --dart-define=APPLE_REDIRECT_URI=https://<你的域名>/callback
```

**不配置会怎样**：Web / Android 上点「Continue with Apple」会明确提示
“Apple sign-in is not available in this build”，**不会**再退化成任何形式的
假登录（这一点是刻意的：见 `apple_auth.dart` 的类注释）。

> ⚠️ 本地 `localhost` 无法验证 Web 端 Apple 登录 —— Apple 不接受 IP/localhost
> 作为 Return URL。要验证必须有一个已备案的域名。

### 2. Firebase

**代码位置**：`reachly_app/lib/core/config/env.dart`（默认值已指向共享项目）

| 项 | 值 / 操作 |
|---|---|
| 项目 | `emouse-b2ee7`（**与其他应用共享**，靠命名空间隔离） |
| 命名空间 | `apps/reachly/**` —— 改动时不要越界写到别的 app 的数据 |
| Authentication → 提供方 | 开启 **Apple** 与 **Email/Password**（后者仅供测试通道使用） |
| Firestore 规则 | 部署脚本在 `_tools/deploy_reachly_rules.py`；改规则后必须重新部署并跑一遍 `_tools/attack_reachly.py` |
| iOS 端 | 需要 `GoogleService-Info.plist`（**不入库**，由技术人员放入 `reachly_app/ios/Runner/`） |

**不配置会怎样**：客户端能启动，但读写云端数据全部 403，表现为「登录后一片空白」。

### 3. Agora RTC + token 服务

**代码位置**：`reachly_app/lib/core/config/env.dart`（`agoraAppId` / `agoraTokenEndpoint`）、
服务实现 `_deploy/server.js` + `_deploy/src/AccessToken2.js`

**这是本项目唯一需要运维的服务。** 因为 App ID 开了证书，
客户端**不能**持 App Certificate，token 只能由服务端签发
（Agora 会以 `CAN_NOT_GET_GATEWAY_SERVER: dynamic use static key` 拒绝无 token 入会）。

| 环境变量 | 说明 |
|---|---|
| `AGORA_APP_ID` | Agora 控制台的项目 App ID |
| `AGORA_APP_CERTIFICATE` | 该项目的 App Certificate（**机密**，只放服务端） |
| `TOKEN_EXPIRE_SECONDS` | 可选，默认 3600 |
| `PORT` | 可选，默认 3000 |
| `STATIC_ROOT` | 可选，默认 `web`（Web 静态站点目录） |

启动前把这几项写进 `_deploy/.env`（`index.js` 会读取并注入；
缺失时启动日志会明确警告「静态站点仍可访问，但音视频通话会失败」）。

客户端默认打**同域相对路径** `/api/agora/token` —— 把服务挂在站点同一域名下，
天然同源、不用配 CORS。本地联调时用
`--dart-define=AGORA_TOKEN_ENDPOINT=http://127.0.0.1:8787/api/agora/token` 覆盖。

**不配置会怎样**：应用能打开、能登录，但**发起通话会失败**并在通话页给出明确报错。

### 4. Cloudinary（头像上传）

**代码位置**：`reachly_app/lib/core/services/cloudinary_service.dart`

客户端只能用**无签名 preset**（签名密钥不能进客户端包体）。

| 项 | 默认值 | 覆盖方式 |
|---|---|---|
| cloud name | `abryxtbg` | `--dart-define=CLOUDINARY_CLOUD=` |
| 无签名 upload preset | `ml_default` | `--dart-define=CLOUDINARY_PRESET=` |
| 目录 | `reachly/avatars` | `--dart-define=CLOUDINARY_FOLDER=` |

**不配置会怎样**：更换头像会失败（界面给出通用错误，不会崩）。

### 5. Web 构建与发布

完整流程与踩坑记录在 **`reachly_app/DEPLOY_WEB.md`**。要点：

```bash
cd reachly_app
flutter build web --release
python tool/postbuild_cachebust.py build/web   # ★ 必须：重命名入口为 main.<hash>.js
python tool/check_web_plugins.py               # 校验 Web 插件桥接脚本
# 把 build/web/ 同步到 _deploy/web/ 后启动服务
```

**两条不能省的**：
1. **`postbuild_cachebust.py` 必须跑**。CDN 按**路径**缓存且忽略查询串，
   入口名不变就会永远拿到旧版本。
2. **任何 `flutter pub get` 之后都要重跑 cachebust** —— 它会把
   `build/web/index.html` 重置回 `main.dart.js`（项目里有守卫测试会抓到）。

站点还需要宿主页面引入两个 vendor 脚本（已在 `reachly_app/web/index.html` 里）：
`vendor/iris-web-rtc.js`（声网 Web 桥接）与 `vendor/AgoraRTC_N-4.24.8.js`。
**缺任何一个，Web 端通话都不可用**，而页面不会崩 —— 只在通话页明确提示能力不可用。

### 6. iOS 打包

| 项 | 值 |
|---|---|
| Bundle ID | `com.reachly.app`（以 Apple Developer 里实际登记的为准） |
| 需要的 Info.plist 键 | `NSCameraUsageDescription`、`NSMicrophoneUsageDescription` |
| **必须不存在**的键 | `NSContactsUsageDescription`、`NSUserTrackingUsageDescription` —— 隐私政策里明确声明不申请通讯录权限、不做追踪，加了就与协议矛盾 |
| 最低系统版本 | 见 `reachly_app/ios/Podfile` 的 `platform :ios` |
| 签名 | 正式 Distribution 证书 + App Store provisioning profile |

---

## 目录结构

```text
Reachly/
├── README.md                        # 本文件：入口 + 技术人员配置清单
├── reachly_app/                     # ★ 可运行的 Flutter 应用
│   ├── lib/                         #   源码（features/ 按页面域划分，core/ 放模型与服务）
│   ├── test/                        #   400+ 条测试，多数是「冻结不变量」的源码断言
│   ├── tool/                        #   构建后处理（cachebust、Web 插件校验、法律文本导出）
│   ├── web/                         #   宿主页面 + 两个 vendor 脚本（缺了通话不可用）
│   └── DEPLOY_WEB.md                #   Web 发布流程 + 历次踩坑
├── _deploy/                         # 部署单元：静态站点 + Agora token 服务
│   ├── server.js                    #   静态托管 + /api/agora/token
│   ├── index.js                     #   读 .env 后启动（缺 AGORA_* 会警告）
│   └── src/                         #   Agora 官方 AccessToken2 / RtcTokenBuilder2
├── _tools/                          # 运维与诊断脚本（规则部署、只读探针、文本校验）
├── _verify/                         # 真浏览器验收脚本（Puppeteer，语义树断言）
├── docs/                            # 产品设计说明书与规格
│   ├── product-design-spec.md       #   主产品设计说明书（含 Mermaid 图）
│   ├── task-system-spec.md          #   任务系统规格（任务模型、判定、防刷、数值表）
│   ├── achievement-system-spec.md   #   成就系统规格
│   ├── data-model-spec.md           #   数据模型规格（表结构、枚举、写入约束）
│   ├── tech-architecture-spec.md    #   技术架构规格
│   ├── ui-design-spec.md            #   UI 设计说明书
│   └── legal/                       #   用户协议 / 隐私政策的 md + html 导出件
└── config/                          # 机器可读配置（任务、成就、数据模型、设计令牌）
```

## 给开发 Agent 的使用指引

1. **所有任务第一站**：先读 `docs/product-design-spec.md` 的「第 0 章 文档导航」与全局术语表，统一术语（quest / achievement / ember / streak / bond 等）。
2. **按模块读取对应规格**：
   - 数据库建模 / Flutter Model / API 设计 → `docs/data-model-spec.md` + `config/data-models.json`
   - 任务系统（含判定与防刷）→ `docs/task-system-spec.md` + `config/tasks.json`
   - 成就系统 → `docs/achievement-system-spec.md` + `config/achievements.json`
   - 客户端架构 / RTC / 后端部署 → `docs/tech-architecture-spec.md`
   - UI 设计 / 设计图输出 → `docs/ui-design-spec.md` + `config/design-tokens.json`
3. **数值一致性规则**：`config/*.json` 是机器可读的**权威数据源**，md 表格与其保持一致；任何调整必须双写并保持 version 递增。
4. **命名约定**：全库使用 snake_case 标识（quest_id / code / condition_type），与 JSON 字段一一对应。
5. **产品名可替换**：Reachly 为暂定名，上架前需商标检索；代码内可用常量/配置集中管理，便于全局替换。

## 产品快照（30 秒速览）

- **定位**：反沉溺社交健康工具 + 关系维护助手（不是又一个视频通话工具）。
- **核心循环**：任务提醒 → 一键发起 1 对 1 视频通话 → 客户端判定 + 规则校验完成 → Ember/XP/连击奖励 → 关系档案沉淀 → 触发下一次。
- **任务**：每日 1 主任务 + 1-2 副任务；每周 3 任务；每月 1 挑战；全部按用户本地时区刷新。
- **成就**：MVP 22 个（含隐藏成就），覆盖首次/连击/深度/关系/社交/时刻六类。
- **防作弊**：客户端判定 + Firestore 安全规则约束（时长/双向/质量/摄像头/频控；无自建后端，等级为中，详见 tech-architecture-spec §7）。
- **远程推送**：不可用（无 Functions）；提醒走本地通知 + 前台 Firestore 监听，产品依赖预约式通话。
- **合规**：GDPR / CCPA / COPPA；不存储通话内容；13 岁以下禁注册。
- **商业化**：Freemium + Reachly Plus 订阅（建议 $4.99/月）。

## 当前状态

**产品设计（`docs/` + `config/`）**

- [x] 产品设计说明书 v1.0（评审稿）
- [x] 任务/成就/数据模型/技术架构规格 v1.0
- [x] 机器可读配置 v1（tasks / achievements / data-models）
- [x] UI 设计说明书 v1.1（MVP 简化版，27 页）+ 设计令牌 v1
- [ ] 产品名商标检索（上架前）
- [ ] 市场定价验证（上架前）
- [ ] 数值策划校准（MVP 开发期）

**应用实现（`reachly_app/`）**

- [x] 完整页面流（欢迎 → 登录 → 资料 → 首页/通话/好友/成就/设置）
- [x] 任务与成就系统（客户端判定 + Firestore 规则约束）
- [x] 1 对 1 音视频通话（Agora，含 token 服务、去电回声、挂断双端同步）
- [x] 好友关系与 Bond 等级（≥60 秒的真实通话计入）
- [x] 用户协议与隐私政策（应用内 + `docs/legal/` 导出件）
- [x] 测试 408 条、`flutter analyze` 无告警
- [x] Web 端可部署（`reachly_app/DEPLOY_WEB.md`）
- [ ] **Apple 登录的 Service ID / Return URL 配置**（见上方清单第 1 节）
- [ ] **上线前关闭 `kEnableEmailLogin`**（见上方清单第 0 节）
- [ ] iOS 真机构建与提审
- [ ] Web 端回铃音之外的**原生回铃音**（iOS 端目前静音，见 `ringtone_impl_native.dart`）
