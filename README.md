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

## 1.2.0 功能进展（2026-12-09）

> 本轮做了两件事：把设计稿从「Stitch 自动生成的 M3 主题」对齐回应用自己的设计令牌，
> 并按新稿重做 5 个页面；同时把「看人 / 通话」从好友关系里解耦。
> 版本号仍是 `1.1.0+26`（未升版），`flutter analyze` 干净，**571 项测试全绿**（49 个文件）。

### 设计稿：40 个色值里只有 2 个是应用令牌

Stitch 生成的是 Material 3 自动调色板：主色被算成深焦橙 `#A73A05`，真正的 `#FF7A45` 只落在
`primary-container` 上；正文墨色 `#1C1C1A`（应用是暖棕 `#2B2622`）、底色 `#FCF9F5`（应用 `#F5F2EE`）、
描边 `#DFC0B5`（应用 `#E6E0D8`）各偏一档，还夹带一整套青色系 —— 与
`reachly_app/assets/config/design-tokens.json` 里写的 `anti_keywords: cold blue/purple palette` 直接冲突。
**照着这份 config 实现，就会把青色带进产品。**

处理：7 屏全量替换为令牌色板（**外来色 0 个**）、字体统一为自托管的 **Plus Jakarta Sans**
（`ui-design/assets/fonts/`，27 KB 可变字体）、画布 390×844 → **393×852**（令牌基准 iPhone 15 Pro）、
底部导航改回「纯图标 + 中键 54pt 圆形通话键」（与 `home_shell.dart` 一致，这是产品的识别点）。

### 五个页面（其余页面维持原 UI）

| 页面 | 文件 | 关键变化 |
|---|---|---|
| **用户首页** | `features/home/today_page.dart` | 主任务卡改竖版：标签 + 连击倍数 → 标题 → 时长进度条 → 奖励胶囊 → 整宽 CTA；新增「最近私信」单行入口（没聊过就整条不出现） |
| **用户列表** | `features/friends/friends_page.dart` | 搜索框 + `全部/線上/親近/家人` 胶囊；卡片补回 Bond 徽标（浅底变体）与消息、通话双入口 |
| **用户个人页** | `features/friends/friend_detail_page.dart` | 浅暖渐变封面 + 叠压头像（96）+ 状态胶囊 + Bond/Calls/Days 三格 + **等宽等高**的 Message/Call 双按钮；下方保留关系进度、通话历史、里程碑、约定通话 |
| **聊天窗口** | `features/chat/`（新建） | 头部（头像 + 在线态 + 通话/更多）、文本与图片气泡、日期分隔、输入栏；路由 `/chat?friendId=` |
| **1v1 通话** | `features/call/active_call_page.dart` | 顶部补对方姓名 + 计时；底部控件收进贴着按钮的深色胶囊（不再是整宽黑带） |

聊天目前**只能发出、收不到**：`ChatThreadController` 每个好友一个 SharedPreferences key，
消息本地持久化，图片存 base64（Web 的 blob 地址刷新即失效）。声网 RTM 接通后只需换数据源，界面不动。

### 对外用户 ID（新）

女性 `L` + 7 位数字，男性 `M` + 7 位数字，首次进首页时选一次性别后生成，**之后不可修改**。

- 性别选择不可跳过：跳过等于这个 ID 永远不存在，而它是用户互相报号码的唯一凭据
- 生成后写入 `SessionState.publicId` 与云端 `users/{uid}`
- ⚠️ **强唯一性需要服务端唯一索引**（`public_ids/{id}` create-only 规则）。当前是客户端生成：
  同账号幂等，跨账号撞号概率约 1/1000 万 × 同性别用户数

### 「看人 / 通话」不再要求好友关系

之前只有好友能打开个人页，在线目录里点陌生人只弹一句「先加好友」——而产品里**没有好友申请流程**，
那条提示等于把唯一能联系陌生人的入口封死了。

现在：

- `Friend.guest` 工厂 + `isGuest` 标记承载「还不是好友的人」；个人页 / 聊天页 / 通话页共用同一条链路
- 非好友的个人页**隐藏全部关系区块**（Bond、通话次数、关系进度、通话历史、里程碑、邀请）——
  显示 `Bond 0 · 0 calls` 读起来像认识很久却毫无往来，而真实情况是根本不认识
- 删掉 6 处 `isCallable` 门禁（列表 / 个人页 / 首页 / 聊天头部 / 通话中心 / 在线目录）：
  离线也照拨，接不接是通话结果，不该由按钮替人提前拒绝
- 路由 `friendDetail` / `chat` / `callSetup` 增加可选 `name` / `avatar`，把非好友的资料带过去
- 非好友通话**不会**自动变成好友（`BondRules.advance` 只更新已有好友）；通话记录仍会写入，可在通话中心重拨

### 本轮修掉的 8 个真实缺陷

1. **任务完成状态跨天不重置** —— `QuestProgress.periodStart` 从 1.1.0 起只写不读，`completedCount`
   实际是历史累计：昨天做完的日任务今天仍算完成，首页于是误显示「今天都完成了」。
   日任务的 questId 是按时间窗挑的固定 id，所以这个错误一旦发生就永久成立、不会自愈。
2. **拨号无上限，网络不通时按钮永久卡死** —— 真机复现：点「立即通話」后停在「正在連線…」，
   logcat 是 `Firestore … ECONNREFUSED`（`set()` 既不成功也不报错，一直在重连）。
   现在 12 秒上限 + 超时撤销那份 `ringing` 文档（避免网络恢复后给对方一个幽灵来电）+ 重置按钮。
3. **取消拨号返回后按钮卡在「正在連線…」** —— `push` 之后没有复位 `_started`，只能退出重进。
4. **私信气泡整体居中** —— 外层 `Column` 默认 `center`，按内容宽度居中；改 `stretch` 才贴右。
5. **键盘收不起来** —— 补「点空白处 unfocus」+「拖动列表收起」（短会话没有可滚内容，光靠拖动收不掉）。
6. **头像加载中一片空白** —— `ReachlyAvatar` 缺 `loadingBuilder`，卡片看起来像缺了东西。
7. **「0 人在線」与列表自相矛盾** —— 头部数的是「好友里声明了活跃档位且此刻在档位内的人」
   （好友基本没设过档位，恒为 0），「線上」分页数的是云端目录；现在两处同源。
8. **`chat_bubble` 图标在 20px 下像黑方块** —— Material 的 `chat_bubble` 是无尾圆角方块，
   统一换成带尾的 `chat_rounded`。

### 1.2.0 待办

| 事项 | 阻塞点 |
|---|---|
| 聊天真正互通 | 声网 RTM 未接通；当前只有本地持久化 |
| 用户 ID 绝对唯一 | 需要 Firestore `public_ids/{id}` 的 create-only 规则 |
| 非好友通话的规则放行 | 若 `calls` 规则限制「只有好友可写」，非好友呼叫会被服务端拒绝（仓库内没有 rules 文件） |
| 会话列表 | 底部第 4 个 Tab 仍是「徽章」，Chats 未进导航 |

---

## 1.1.0 功能进展（2026-12-03）

> 本轮把 v1.1 的四项功能全部落地，并把多语言从 2 种扩到 **8 种**。
> 当时版本 `1.1.0+26`，`flutter analyze` 干净，**555 项测试全绿**（1.2.0 的进展见上一节）。

### 新增功能（对应产品说明书 §13.5）

| 功能 | 用户能看到什么 | 关键实现 |
|---|---|---|
| **周任务挑战赛** | 首页一张 `本週挑戰 · 2/3 · 剩 4 天` 卡；3/3 后可领 `+80 Ember / +120 XP` | 主题只决定「用哪 3 个周任务」，不新增任务池；完成度由 `questProgress` 派生，只额外记「已发奖的 weekKey」做幂等 |
| **连击加成 ×1.5 / ×2** | 连击条后缀 `· 1.5×`（第 7 天起）、`· 2.0×`（第 30 天起）；任务卡显示加成后实发值 | 只乘 `daily` 且 `streak_eligible` 的任务；**先乘后向下取整**（15×1.5 = 22，不是 23） |
| **Ember 商店** | 个人页「空間商店」→ 12 件装扮，余额不足显示「還差 600」 | 买断 + 装备；**先写库存再扣余额**（中断最多白送一件，不会付钱没东西）；离线可买（余额是本地权威） |
| **预约任务** | 好友详情「約定通話」→ 选日期时间；首页出现 `今天 20:00 · Alex · 等待對方確認` | 提前 30min–30 天、同时最多 3 个、同好友每天 1 个；UTC 存储 + 各自时区展示；T-60/T-10/T0 本地提醒 |
| **Bond 里程碑** | 好友详情 10 张卡，未解锁显示名字 + 百分比，解锁即发 Ember | 全部是计数的纯函数视图（不单独存进度）；幂等键 `(friendId, milestoneId)` |

### 多语言

- **已完成 8 种**：English / 繁體中文 / 简体中文（繁体基底）/ Español (LatAm) / Português (Brasil) / Français / Deutsch / Italiano
- 加一个语种 = 三步：写 `lib/l10n/app_<loc>.arb` → `language_picker.dart` 加一行 → `flutter gen-l10n`
- **登录页也能切语言**：语言入口原来只在设置里（需登录），看不懂英文的人会被卡死在登录页

### 本轮修掉的真实缺陷

1. **语言回落会覆盖手动选择** —— `localeResolutionCallback` 的第一个参数是「请求的 locale」，不是系统语言。原实现无脑 `return en`，导致「设置里选西语、界面还是英文」。
2. **连击取整错误** —— `round()` 让 15×1.5 变成 23（规范要求 22），属于用户能自己算出来的错。
3. **连击条 0 天时隐藏** —— 新用户永远看不到这个控件的存在，感知不到「连击」是产品主线；改为常驻灰态 `🔥 0`。
4. **通知复用「每日重复」模式** —— 预约提醒直接复用每日提醒的 `zonedSchedule(matchDateTimeComponents: time)` 会导致「昨天的约今天还在响」；改为独立的一次性方法。
5. **结算重建丢字段** —— 打完一通电话，首页的挑战卡/商店/预约会消失，因为重建 `ReachlyData` 时没带上新字段。

### 待办（需要非代码配置或后续版本）

| 事项 | 阻塞点 |
|---|---|
| 预约的**对方确认** | 需 Firestore `apps/reachly/appointments` 集合 + 安全规则（字段与规则要求见 `docs/1.1.0_技术交接.md` 附录） |
| 预约的**对方提醒** | 同上；真正跨设备提醒还需 FCM + Functions |
| 剩余 5 个语种（ja / ko / vi / tr / hi） | 纯翻译工作量，代码已就绪 |
| 法律全文 | 按产品决定保持英文（App Store 接受） |

---

## 1.1.0 迭代状态（2026-11-26，历史）

> 交接细节见 **[`docs/1.1.0_技术交接.md`](docs/1.1.0_技术交接.md)** —— 含人工合并清单、
> 必须由技术团队执行的部署项，以及"哪项已验证 / 哪项还没验"。

**已同步 1.0.0（已上架版）**

- 生产环境：Firebase 项目 `reachly-8c81f`、Agora **双 App ID**（debug/release 按 `kDebugMode` 切）、iOS Bundle `com.mutell.realchlypackapp`
- iOS 工程：`Podfile`、`Runner.entitlements`（Sign in with Apple）、`pbxproj`（含 `CODE_SIGN_ENTITLEMENTS`）、生产 `GoogleService-Info.plist`
- `apple_auth` 增强（可用性预检 / 错误映射 / `isNewUser`）、首页「Talk about next」

**1.1.0 新增**

- **路由守卫**：未登录 / 未过年龄门 / 未过权限页不能再靠深链直达（原年龄门可被 URL 绕过）
- **Friends ▸ Online**：按心跳排序的在线列表（新上线在前）+ 「可被发现」开关（**设置 → Privacy & Data**，默认开、可关，关掉立刻隐藏）
- 通话控制：**外放/听筒**、**前后摄像头切换**（仅原生端）
- 修复：通话结束后摘要页可能卡在 "Working out your results…"（结算竞态）
- 隐私政策：补「昵称与头像会向其他用户展示」并指出开关位置；删掉已下线功能的失实承诺

**⚠️ 提审前必须完成（按阻塞顺序）**

1. **token 服务恢复 + 换 release 证书** —— 当前 `/api/agora/*` 不可用（见下方第 3 节警告）
2. `reachly-8c81f` 部署 `apps/reachly/directory` 的 Firestore 规则（否则 Online 列表为空）
3. `lib/core/services/rtc_service.dart` **人工合并**（双方都改过，不能整份覆盖）
4. iOS 真机出包 + Apple 登录验证（Windows 上无法出 iOS 包）

---

## 需要技术人员接着做的事（2026-12-03 交接）

> 这一节回答三个问题：**哪些账号是"借的"要切回自己名下、还差哪些技术动作、交接文档在哪。**
> 结论都基于当前代码与配置实测（`Env` 默认值 / iOS plist / 构建脚本），不是凭文档推测。

### A. 账号与配置：现状与是否需要切换

| 项 | 现在实际用的 | 要切吗 | 怎么切 | 不切的后果 |
|---|---|---|---|---|
| **Firebase 项目** | `reachly-8c81f`（iOS `GoogleService-Info.plist` 与 `Env` 默认值一致） | 项目本身是**专属**的，不用换；但 **Android / Web 没有独立注册 App** | 控制台分别注册 Android / Web App，拿新 `appId`，用 `--dart-define=FIREBASE_APP_ID=` 注入 | 目前 Android/Web 借用的是 **iOS 的 appId**（`1:…:ios:…`）。能跑，但排查推送/埋点/Firestore 权限时会互相干扰 |
| **Firebase 用户池** | 代码注释仍写"复用 `emouse-b2ee7`"，与运行时 `reachly-8c81f` **不一致** | 必须先确认以哪个为准 | 以 `Env.firebaseProjectId` + plist 为准；若确定要回共享池，改 `Env` 六项并重测注册 | 若真是共享池：用户邮箱被别的 App 占用 → 注册报 `EMAIL_EXISTS`，表现为"怎么都注册不了" |
| **Agora App ID** | 客户端已统一为 `60b7e899…`（debug/release 同值，构建脚本默认也传它）；token 服务当前仍是 `c83e644f…` 的证书 | **必须把服务端证书换成 `60b7e899…` 对应项目**，否则通话仍失败 | 拿到 `60b7e899…` 项目的 `AGORA_APP_CERTIFICATE` → 写入 `_deploy/.env` → 重启/重部署 token 服务 | App ID 与证书不匹配时，token 会被网关拒绝，通话仍表现为"双方都没有画面" |
| **Agora token 服务域名** | `reachly-live.app.workbuddy.host`（**临时托管域名，2026-12-03 已恢复**；WorkBuddy 要求 URL 带 `sharecode`，已写进构建默认值） | **必须迁到自有域名** | 部署 `_deploy/` → 配自有域名 + HTTPS → 去掉 sharecode → `--dart-define=AGORA_TOKEN_ENDPOINT=` 指向它 | 域名回收或分享码变化会让所有通话立刻失败（登录、好友、任务都还正常，只有通话挂） |
| **Cloudinary（头像）** | 共享 cloud（见配置清单 §4） | 建议独立 | 新建 cloud_name + 无签名 upload preset | 配额与图片混在一起，无法单独统计与限流 |
| **代码里的 Firebase API Key** | 硬编码在 `lib/core/config/env.dart` | 建议移出 | 用 `--dart-define=FIREBASE_API_KEY=` 注入 | Firebase 客户端 key 不算机密（安全靠规则），但硬编码会让"换项目"变成改代码而不是改配置 |

### B. 必须由技术完成的动作（按阻塞顺序）

1. **Agora 服务端证书同步** —— 客户端已切到 `60b7e899…`；需拿到该项目 Certificate 写入 `_deploy/.env` 并重部署 token 服务
2. **Firestore 规则部署** —— 含新增 `apps/reachly/appointments`（字段与规则要求见 `docs/1.1.0_技术交接.md` 附录）
3. **Android 出包确认** —— 仓库里没有 `google-services.json`，当前靠 `Env` 显式 `FirebaseOptions` 初始化；换机 / 换项目时要复测
4. **远程推送（FCM + Functions）** —— 预约的「对方提醒」依赖它；在此之前只有发起方本机提醒
5. **剩余 5 个语种**（ja / ko / vi / tr / hi）—— 纯翻译，代码与流程已就绪（见 `i18n-交接.md`）

### C. 交接文档在哪

| 文档 | 内容 | 什么时候看 |
|---|---|---|
| [`docs/1.1.0_技术交接.md`](docs/1.1.0_技术交接.md) | 1.1.0 人工合并清单、必须由技术执行的部署项、**预约 Firestore 附录** | 接手第一站 |
| [本文件「技术人员配置清单」](#技术人员配置清单上线前必读) | 上线前 8 项配置：Apple / Firebase / Agora / Cloudinary / Web / iOS / Android | 准备出包时 |
| [`docs/product-design-spec.md`](docs/product-design-spec.md) §13.5 | v1.1 四项功能的完整需求：规则、状态机、数据模型、边界、验收 | 要改功能口径时 |
| [`docs/history/DEVELOPMENT_PLAN.md`](docs/history/DEVELOPMENT_PLAN.md) | 阶段 0–4 的开发计划与 8 条技术决策 | 想知道"为什么这么定" |
| [`DEPLOY_LOG.md`](DEPLOY_LOG.md) | 部署流水与踩过的坑 | 部署排障 |
| [`i18n-交接.md`](i18n-交接.md) | 多语言现状、加语种三步、语言解析的坑 | 做多语言时 |
| [`reachly_app/DEPLOY_WEB.md`](reachly_app/DEPLOY_WEB.md) | Web 构建与发布流程 | 发 Web 预览 |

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

> **2026-12-03 现状：token 服务已恢复，但客户端 App ID 刚切到 `60b7e899…`。**
> `_deploy/` 已重新发布到原发布位，带 sharecode 访问时
> `/api/agora/health` 返回 `ok:true`，`/api/agora/token` 返回 200 + 163 字节 token。
> 两条约束必须同时记住：① WorkBuddy 托管链接现在**必须带 sharecode**，不带会被网关挡成 403，
> 所以 `_tools/build_apk.py` 的默认 token 端点已带上它；② 客户端已统一使用 `60b7e899…`，
> 但 `_deploy/.env` 里仍是 `c83e644f…` 项目的 App ID/Certificate。
> **必须把该项目的 `AGORA_APP_CERTIFICATE` 换给服务端并重新部署**，否则签出的 token 与客户端 App ID 不匹配。

**代码位置**：`reachly_app/lib/core/config/env.dart`（`Env.agoraAppId` / `agoraTokenEndpoint`）、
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

### 7. Android 打包（APK）

一条命令：`python _tools/build_apk.py`（自检 → 构建 → 校验 → 产物收进 `dist/`）。

| 项 | 值 / 说明 |
|---|---|
| applicationId | `com.reachly.app`（**与 iOS Bundle ID 一致**；两边不一致会出现「iOS 能登、Android 不行」） |
| 产物 | `dist/Reachly-<版本>-com.reachly.app-release.apk` |
| 签名 | 当前是 **debug 签名**（`CN=Android Debug`）：可安装自测，**不能**上架。上架需 release keystore + `signingConfigs.release` |
| 权限 | Manifest 已声明 CAMERA / RECORD_AUDIO / MODIFY_AUDIO_SETTINGS / INTERNET / BLUETOOTH_CONNECT（12+）/ POST_NOTIFICATIONS（13+） |
| 运行时权限 | Android 6+ 需运行时申请，否则通话**黑屏无麦且无报错**。实现在 `MainActivity.kt` 的原生 MethodChannel（`reachly/call_permissions`），纯语音通话只申请麦克风。**刻意不用 `permission_handler`**：它具备申请定位/通讯录的能力，与上架清单「不读通讯录、不收集定位」冲突（`listing_claims_probe_test` 会拦） |
| core library desugaring | `flutter_local_notifications` 22.x 的硬要求，已在 `android/app/build.gradle.kts` 开启（`isCoreLibraryDesugaringEnabled` + `desugar_jdk_libs:2.1.4`） |
| **入会 token 端点** | `_tools/build_apk.py` 会注入 `--dart-define=AGORA_TOKEN_ENDPOINT=https://…/api/agora/token`。**必须是绝对地址**：`Env.agoraTokenEndpoint` 的默认值是相对路径（`/api/agora/token`，为 Web 设计、靠页面 origin 补出主机名），而**原生包没有「当前页面」这个概念** —— 解析不出主机名就拿不到 token，本项目 App ID 是证书模式，空 token 入会必被网关拒绝，表现为**通话两端都没有画面**（2026-09-23 首次出包踩过，构建脚本现已默认注入并自检） |
| Apple 登录 | Android 走 Web 式 OAuth，需要 `--dart-define=APPLE_SERVICE_ID=…` 与 `APPLE_REDIRECT_URI=…`；未注入时按钮会明确提示改用邮箱，不会崩 |

**验收路径（1.1.0 起）**：只走 **Android APK**，Web 预览不再作为验收手段（来电推送、运行时权限在 Web 上无法验证）。

```bash
python _tools/build_apk.py     # 出包 → dist/
python _tools/serve_apk.py     # 生成下载页 + 起服务，打印手机可访问地址（同一 Wi-Fi 扫码装包）
```

页面会显示版本 / 大小 / 签名 / 安装步骤 / 本轮验收清单，并自动跟随最新产物（每次出包重跑一次即可）。
下载页可以单独发布成静态站，但**不要**往 `reachly-live` 那个发布位发 —— 它是 token 服务的生产单元。

**构建环境的两个硬约束**（踩过坑，脚本已内置自检）：

1. **Android SDK 必须在纯 ASCII 路径**（当前 `C:\android-sdk`）。NDK 的 CMake/Ninja 经 `cmd.exe` 拉子进程，中文路径会被转成乱码 → `clang: error: unable to execute command: unspecified system_category error`。**不要用 junction/软链接代替**：Gradle 会把链接规范化回真实中文路径，等于没改。
2. **`PUB_CACHE` 也必须在 ASCII 路径**（当前 `C:\pub_cache`）。`iris_method_channel`（agora 的传递依赖）会把 pub 缓存路径写进 AGP 生成的 JSON，中文路径的 GBK 字节遇 0x5C 会破坏转义 → `MalformedJsonException: Invalid escape sequence`。

另注意：`flutter config --android-sdk` 的持久化值会**覆盖** `ANDROID_SDK_ROOT` 与 `android/local.properties`，换机器后先跑一次 `flutter config --android-sdk C:\android-sdk`。

---

## 维护流程

代码已纳入 GitHub：<https://github.com/tiantiangaogui/Reachly>（**当前为公开库**，见文末建议）。
发布台账在 **`DEPLOY_LOG.md`**：一行 = 一次线上发布，记录「提交 → 入口文件 → 链接」，
回滚与对账都靠它。

### 日常改动

| 步骤 | 命令 | 说明 |
|---|---|---|
| 1 | `git pull` | 先同步 |
| 2 | 改代码 | 改完必须 `flutter analyze` + `flutter test` |
| 3 | `git commit` | 一次提交一件事；信息里写清**为什么**，以及**验收证据**（跑了什么、结果如何） |
| 4 | `git push` | 推 `main` 会自动跑 CI（`flutter analyze` + `flutter test`） |

危险改动（重构、批量替换）开短分支：`git switch -c fix/xxx`，CI 绿了再合。

### 新增 / 修改测试的纪律

本项目的历史教训是**假绿**：断言写着、看着在测，但把缺陷做进去它也不会红
（真实案例：在剥完注释的源码里找 `///` 定界 → 必为 -1；断言一个已改名的方法名
「不出现」→ 恒真）。因此：

1. **新断言必须能被证明会红**：跑 `python _tools/mutation_check.py`
   —— 它往生产代码注入缺陷、期望相关测试失败、再自动还原。不红就不是断言，是装饰。
2. **不得把当前缺陷冻成「期望行为」**。要记录现状时，注释里注明「这是待修缺陷」并留编号。
3. 源码型断言别依赖**缩进 / 字面量 / 固定行窗口**，一格式化就误报；
   用 `indexOf(x, 起点)` 或花括号配平取值。
4. 别测「测试自己复刻的逻辑」：规则抽到生产代码里（见 `BondRules.advance`、
   `FriendSyncRules.decideOnEmpty`），测试盯那一份。

### 发布 Web

```bash
python _tools/release_web.py     # 前置测试 → 构建 → 入口改哈希名 → 同步 _deploy/web
# 然后把 _deploy 部署到云端（appId: wbapp_jIiVHDKA9331hv3nKhErGm）
python _tools/release_web.py --record https://reachly-live.app.workbuddy.host/
```

入口改哈希名这步**不能省**：CDN 按路径缓存且忽略查询串，入口名不变就永远拿到旧产物。
台账必须在部署**成功之后**记 —— 先记就会变成假账，回滚按它 checkout 会跑偏。

### 回滚

1. 在 `DEPLOY_LOG.md` 找到上一次可用的**提交**；
2. `git switch --detach <提交>`（要接着修就 `git switch -c hotfix/xxx`）；
3. 重跑 `python _tools/release_web.py` 并重新部署；
4. 补一行台账（回滚也是一次发布）。

### 密钥

- `_deploy/.env` 含 **Agora App Certificate**，**不入库**（`.gitignore` 已拦截）。
  它只存在本地 —— **丢了线上就签不出 token、通话全废**，请另行备份到受控位置。
- 入库前自检：`git check-ignore -v _deploy/.env` 应命中忽略规则。

---

## 目录结构

```text
Reachly/
├── README.md                        # 本文件：入口 + 技术人员配置清单 + 维护流程
├── DEPLOY_LOG.md                    # 发布台账：提交 → 入口文件 → 链接（回滚依据）
├── .github/workflows/ci.yml         # CI：analyze + test（手动触发含变异测试）
├── reachly_app/                     # ★ 可运行的 Flutter 应用
│   ├── lib/                         #   源码（features/ 按页面域划分，core/ 放模型与服务）
│   ├── test/                        #   49 个文件 / 571 条测试（多为源码契约探针）
│   ├── tool/                        #   构建后处理（cachebust、Web 插件校验、法律文本导出）
│   ├── web/                         #   宿主页面 + 两个 vendor 脚本（缺了通话不可用）
│   └── DEPLOY_WEB.md                #   Web 发布流程 + 历次踩坑
├── _deploy/                         # 部署单元：静态站点 + Agora token 服务
│   ├── server.js                    #   静态托管 + /api/agora/token
│   ├── index.js                     #   读 .env 后启动（缺 AGORA_* 会警告）
│   └── src/                         #   Agora 官方 AccessToken2 / RtcTokenBuilder2
├── _tools/                          # 运维脚本（release_web 一键发布、mutation_check 变异测试、诊断探针）
├── _verify/                         # 真浏览器验收脚本（Puppeteer，语义树断言）
├── docs/                            # 产品设计说明书与规格
│   ├── product-design-spec.md       #   主产品设计说明书（含 Mermaid 图）
│   ├── task-system-spec.md          #   任务系统规格（任务模型、判定、防刷、数值表）
│   ├── achievement-system-spec.md   #   成就系统规格
│   ├── data-model-spec.md           #   数据模型规格（表结构、枚举、写入约束）
│   ├── tech-architecture-spec.md    #   技术架构规格
│   ├── ui-design-spec.md            #   UI 设计说明书
│   ├── legal/                       #   用户协议 / 隐私政策的 md + html 导出件
│   └── history/                     #   ★ 开发过程记录（历次诊断 / 修复 / 当轮验收方案）
│       └── README.md                #     索引：结论演进链 + 仍未闭环的开放项
├── ui-design/                       # 1.2.0 设计稿（HTML 源 + 净图 + 自托管字体 + 修正脚本）
│   ├── screens/                     #   7 屏 HTML（Tailwind + 应用设计令牌）
│   ├── clean/                       #   7 张净图（393×852）
│   ├── assets/                      #   Plus Jakarta Sans 可变字体 + Tailwind 运行件
│   ├── _tools/                      #   令牌对齐 / 导航 / 首页 / 列表的修正脚本
│   ├── 验收总览.html                #   7 屏一页看全（点击开原尺寸）
│   └── 设计规范-Design-System.md    #   令牌对照表与实现约束
└── config/                          # 机器可读配置（任务、成就、数据模型、设计令牌）
```

**根目录只放「现行」文档**：`README.md`（入口）、`DEPLOY_LOG.md`（发布台账）、
`代码全面审查报告.md`（待办清单）、`文件清单.md`（交付包清单）。
过程记录一律进 `docs/history/`（`_tools/build_delivery.py` 会在有人搬回根目录时警告）。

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
- [x] **路由守卫**（未登录 / 年龄门 / 权限页不可被深链绕过）
- [x] **Friends ▸ Online**（在线列表 + 心跳 + 「可被发现」开关，默认开）
- [x] 通话外放/听筒、前后摄像头切换（仅原生端渲染）
- [x] **1.2.0 五页 UI 按设计令牌重做**（首页 / 用户列表 / 个人页 / 聊天窗口 / 1v1 通话，其余页面未动）
- [x] **对外用户 ID**（女性 `L` / 男性 `M` + 7 位数字，首次生成后不可修改）
- [x] **看人与通话不再要求好友关系**（`Friend.guest` 兜底 + 移除 6 处 `isCallable` 门禁）
- [x] 测试 **571** 条、`flutter analyze` 无告警
- [x] 测试登录入口改为构建期开关（生产包默认关；测试包由 `build_apk.py` 注入）
- [x] 已同步 1.0.0 的生产环境与 iOS 工程（见顶部「1.1.0 迭代状态」）
- [ ] **token 服务恢复 + release 证书**（当前通话不可用，见第 3 节警告）
- [ ] 聊天真正互通（声网 RTM 未接通，当前只有本地持久化）
- [ ] `public_ids/{id}` 的 create-only 规则（用户 ID 的绝对唯一性）
- [ ] `calls` 规则确认放行非好友呼叫
- [ ] `reachly-8c81f` 的 `directory` Firestore 规则部署
- [ ] `rtc_service.dart` 人工合并（双方都改过）
- [ ] iOS 真机构建与提审
- [ ] Web 端回铃音之外的**原生回铃音**（iOS 端目前静音，见 `ringtone_impl_native.dart`）
