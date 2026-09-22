# Reachly 技术架构规格（Tech Architecture Spec）

> 版本：v1.1（无 Cloud Functions 基线）
> 平台：iOS 首发（App Store）｜ 技术栈：Flutter + Firebase（Firestore/Auth）+ Agora RTC
> **架构基线**：无自建服务器、无 Cloud Functions —— 纯客户端 + Firebase 托管服务（Firestore / Auth / Storage）+ Agora 音视频即服务。
> 本文件是客户端与数据架构的权威说明，供架构评审与开发落地使用。

---

## 1. 技术选型决策记录

| 领域 | 选型 | 备选 | 理由 |
|---|---|---|---|
| 客户端框架 | Flutter 3.x（Dart 3） | React Native | 跨平台复用、自绘渲染性能稳定、RTC 生态成熟 |
| 状态管理 | Riverpod 3.x | Bloc | 类型安全、易测试、无 BuildContext 依赖 |
| 音视频 | Agora RTC SDK（**无证书模式**，App ID 直连） | Twilio | 免后端即可加入频道；海外节点覆盖好；免费额度 10K 分钟/月 |
| 认证 | Firebase Auth（Apple / Google / Email） | 自建 | 托管服务，免后端 |
| 云端数据 | **Firestore**（实时监听兼作信令） | 自建 PG | 免后端；实时能力替代 WebSocket 信令 |
| 对象存储 | Firebase Storage | S3 | 头像、装扮资源 |
| 本地存储 | Drift（SQLite）+ Hive | shared_preferences | 关系型缓存 + KV 偏好 |
| 网络 | Firebase SDK + Dio | http / graphql | REST（外部 API）+ Firestore SDK |
| 推送 | **本地通知（flutter_local_notifications）**；FCM 远程推送**不可用**（需可信服务端，列为未来扩展） | — | 见 §3.4 |
| 云 | Firebase（区域：EU 用户 eur3 / 北美 us-central1） | — | 合规数据驻留 |

> **版本变更说明（v1.0 → v1.1）**：原自建后端方案（Go + PostgreSQL + Redis + WebSocket + APNs）整体替换为 Firebase 无服务器方案。产品功能、任务/成就数值、数据模型字段保持不变；判定与防作弊的实现方式由"服务端强裁决"降级为"客户端判定 + Firestore 安全规则约束"，详见 §3.3 与各规格文件。

---

## 2. Flutter 客户端架构

### 2.1 分层架构（Clean Architecture）

```mermaid
graph LR
    subgraph Presentation["Presentation（Widgets / Pages / Controllers）"]
        P1["Riverpod StateNotifier / AsyncNotifier"]
    end
    subgraph Domain["Domain（UseCases / Entities / Repo 接口）"]
        D1["纯 Dart，无 Flutter 依赖，可单测"]
    end
    subgraph Data["Data（Repository 实现 / DTO / Local DB / RTC）"]
        D2["Firestore SDK / Drift / flutter_webrtc 封装"]
    end
    Presentation --> Domain
    Domain --> Data
```

### 2.2 推荐目录结构

```text
lib/
├── main.dart
├── app/
│   ├── app.dart                 # MaterialApp、路由、主题
│   ├── router.dart              # go_router 配置
│   ├── theme/                   # 设计令牌（颜色/字体/圆角）
│   └── di.dart                  # Riverpod Provider 装配
├── core/
│   ├── firestore/               # Firestore 封装（集合路径常量、转换器）
│   ├── config/                  # 环境配置（Agora App ID、Firebase 项目）
│   ├── rules/                   # 客户端判定管道（任务/成就增量判定）
│   └── utils/                   # 时区、格式化、日志
├── features/
│   ├── auth/                    # 登录（Apple/Google/Email，Firebase Auth）
│   ├── friends/                 # 好友列表、Bond、邀请
│   ├── call/                    # 通话页、Agora RTC 封装、质量采样
│   ├── quests/                  # 今日任务卡、任务进度、奖励庆祝
│   ├── achievements/            # 成就墙、解锁弹窗
│   ├── rewards/                 # Ember 余额、装扮商店
│   └── profile/                 # 个人空间、等级、设置、订阅
├── data/
│   ├── db/                      # Drift 表与 DAO（本地缓存）
│   ├── repo/                    # Repository 实现（Firestore + 本地）
│   └── dto/                     # Firestore 文档模型
└── l10n/                        # arb 国际化资源（en-US 首发）
```

### 2.3 关键实现约束

- **RTC 引擎生命周期**：`CallEngine` 为 App 级单例（Riverpod `Provider`），与 UI 解耦；通话状态通过 `Stream` 广播。
- **信令走 Firestore**：`calls` 集合文档驱动（invite → accept/reject → active → ended），客户端用 `snapshotStream` 监听；前台即时，后台依赖本地通知兜底（见 §3.4）。
- **本地通知**：任务提醒、连击预警、预约提醒用 `flutter_local_notifications` 本地调度（按用户时区）；**远程呼叫提醒不可用**（无 Functions），产品依赖"预约式通话"。
- **i18n**：`flutter gen-l10n` 生成；所有文案走 arb，禁止硬编码。
- **质量上报**：通话中每 5s 采样 RTT/丢包/码率（Agora `onRtcStats`），通话结束写入 `call_records` 文档。

---

## 3. 音视频通话方案（Agora 无证书模式）

### 3.1 架构

```text
Caller App ──► Agora RTC Channel（视频+音频，SRTP 加密）──► Callee App
    │
    └─ Firestore `calls` 集合驱动信令（邀请/接听/挂断/通话事件）
```

### 3.2 无证书模式说明（关键决策）

- **模式**：Agora 控制台**不启用 App Certificate**，客户端持 App ID 直接加入频道，**无需 Token、无需签发服务**。
- **约束与风险**：
  1. App ID 泄露后，任何人可加入任意频道 → **channel 名必须使用不可猜测的随机 ID**（`call_id = UUID`），且频道名只在 `calls` 文档中按参与者可见。
  2. 无证书模式同时在线人数受 Agora 限制（单 App 10,000 并发），MVP 阶段足够。
  3. 上架前强烈建议升级为"开启 App Certificate + Token 签发"（届时需补 Cloud Functions 或最小后端）；本架构已预留 `channel_token` 字段，升级不破坏数据模型。
- **升级路径**：`CallEngine` 增加 `getToken(channelId)` 抽象，当前返回 null（无证书）；接入 Functions 后替换为真实 Token，客户端逻辑不变。

### 3.3 信令协议（Firestore 文档驱动）

```mermaid
stateDiagram-v2
    [*] --> inviting: 主叫创建 calls/{call_id}
    inviting --> ringing: 被叫在线收到
    inviting --> ended: 被叫拒绝 / 30s 超时
    ringing --> active: 被叫接听，双方加入 Agora 频道
    active --> ended: 任一方挂断（写 duration_sec + quality）
    ended --> [*]
```

**文档权限（Security Rules）**：创建仅主叫（`request.auth.uid == caller_id`）；更新仅 caller_id / callee_id 可写，`status="ended"` 为终态不可再改；读取仅 caller_id / callee_id。

### 3.4 推送与提醒（降级说明）

| 场景 | 实现 | 说明 |
|---|---|---|
| 任务提醒 / 连击预警 / 预约提醒 | **本地通知**（flutter_local_notifications，客户端本地调度） | 按用户时区，无需服务端 |
| 好友请求 / 邀请 | Firestore 监听（App 打开/前台时） | 冷启动不弹远程通知；打开 App 后可见 |
| 被叫提醒 | 前台 Firestore 监听 → 本地通知；**冷启动/后台不可达** | 产品依赖"预约式通话"（见 product-design-spec 6.3） |
| FCM 远程推送 | **不可用**（发送需可信服务端） | 列为未来扩展（补 Functions 后启用） |

---

## 4. Firebase 数据与服务设计（替代原后端）

### 4.1 Firestore 集合结构（与 data-model-spec 对应）

```text
users/{uid}                  # 用户资料（含 user_stats 内嵌或独立集合）
friendships/{pairId}         # 好友关系（pairId = 排序后的 user_a_user_b）
call_records/{callId}        # 通话记录（不可变，创建即终态）
quests/{questId}             # 任务模板（只读配置）
quest_progress/{progressId}  # 任务进度（用户×周期×任务）
achievements/{code}          # 成就模板（只读配置）
user_achievements/{uaId}     # 用户成就（含进度/解锁时间）
user_stats/{uid}             # 用户统计（连击/累计时长/余额/等级）
inventories/{inventoryId}    # 装扮/道具
counters/{counterId}         # 频控计数（替代原 Redis 键，见 §4.3）
```

### 4.2 Security Rules 设计要点（防作弊的核心防线）

> 无 Functions 时，**安全规则是唯一服务端强制约束**。目标：防普通用户篡改/伪造，明确不防逆向客户端的高阶攻击者。

| 集合 | 规则要点 |
|---|---|
| `users` / `user_stats` | 仅本人读写；`user_stats` 增量受控（见下） |
| `friendships` | 仅双方可读；创建需对方存在且本人为参与方 |
| `call_records` | **创建即终态（不可 update/delete）**；仅 caller/callee 可创建；字段校验：`duration_sec ∈ [0,7200]`、`media_type ∈ {video,audio}`、`avg_rtt_ms ∈ [0,2000]`、`packet_loss ∈ [0,100]`；`started_at`/`ended_at` 间隔与 duration 一致性（差值 ≤ 容差） |
| `quest_progress` | 仅本人写；`completed_count` 增量 = 1；`status` 取值合法 |
| `user_achievements` | 仅本人写；`progress` 只增不减 |
| `counters` | 频控计数：`count` 增量 = 1 且新值 ≤ 上限（规则读旧值判定，见 §4.3） |

### 4.3 频控与防刷（Firestore 计数器替代 Redis）

```text
counters/{pairDaily}_{pairId}_{yyyyMMdd}   # 同一好友对每日计次，规则：+1 且 ≤ 2
counters/{pairWeekly}_{pairId}_{yyyyww}    # 同一好友对每周计次，规则：+1 且 ≤ 5
counters/{userDailyQuests}_{uid}_{yyyyMMdd}# 用户单日计任务，规则：+1 且 ≤ 3
counters/{userWeeklyQuests}_{uid}_{yyyyww} # 用户单周计任务，规则：+1 且 ≤ 10

规则实现（增量校验）：
  request.resource.data.count == resource.data.count + 1
  && request.resource.data.count <= LIMIT
```

- **限制**：Firestore 单文档 1 写/秒 → 单对好友高频通话会触发写争用（概率极低，可接受）；规则无法做跨文档聚合，复杂风控（如 24h ≥ 12h）**无法实现**，删除该规则。
- **客户端判定管道**（见 task-system-spec §3）：客户端在通话结束后按判定顺序执行，全部通过才写 `call_records`（valid_for_quest=true）并更新 `quest_progress` / `user_stats` / `counters`；任一步失败则不写。**此判定可被逆向客户端绕过，属已知降级。**

### 4.4 客户端判定管道（替代原服务端判定服务）

```text
通话结束（客户端）：
  ① 基础有效性：status==active 且 duration_sec > 0
  ② 时长判定：duration_sec ≥ quest.duration_sec × 0.9（或累计值达标）
  ③ 双向判定：双方均在 active 状态离开（对端未中途挂断 > 总时长 30%）
  ④ 质量判定（Agora onRtcStats 采样）：avg_rtt_ms ≤ 500 且 packet_loss ≤ 15%
  ⑤ 媒体判定：视频任务要求双方摄像头开启累计均 ≥ 50% 时长（本地统计）
  ⑥ 对象匹配：target 条件（与 task-system-spec §3.2 一致）
  ⑦ 频控（写 counters 前本地预检 + 规则最终强制）
  ⑧ 通过 → 批量写入：call_records（valid_for_quest=true）+ quest_progress + user_stats + counters
```

### 4.5 API 草案（Firestore 直连，无 REST 网关）

| 操作 | Firestore 路径 | 说明 |
|---|---|---|
| 登录 | Firebase Auth | signInWithApple / Google / Email |
| 好友列表 | `friendships` 查询 | 按 bond_score 排序 |
| 今日任务卡 | `quests`（模板，本地缓存）+ `quest_progress`（今日） | 客户端组合 |
| 发起呼叫 | 创建 `calls/{call_id}` | 含被叫、media_type |
| 接听/挂断 | 更新 `calls/{call_id}` | 状态机流转 |
| 通话记录 | 创建 `call_records/{call_id}` | 终态 |
| 成就列表 | `achievements` + `user_achievements` | 客户端合并进度 |
| 举报 | 创建 `reports/{reportId}` | 新集合（见 §6） |

---

## 5. 性能与质量验收标准

| 指标 | 目标 | 测量方式 |
|---|---|---|
| App 冷启动（P50 / P95） | ≤ 2s / ≤ 4s | 埋点 |
| 通话建立延迟（P50） | ≤ 3s（含信令+媒体协商） | call_records 时间戳 |
| 首帧显示（P50） | ≤ 1.5s | 客户端埋点 |
| 接通率 | ≥ 98%（正常网络） | call_records |
| 通话中断率 | ≤ 1%（4G/Wi-Fi） | call_records |
| 崩溃率 | ≤ 0.2% 日活 | Crashlytics |
| 奖励到账延迟（通话结束→UI 更新） | ≤ 3s | 客户端埋点 |

---

## 6. 安全清单

- 传输加密：TLS 1.3（Firestore/Agora 默认）；媒体面 SRTP（Agora 默认）。
- 认证：Firebase Auth（Apple/Google/Email）；Firestore 规则强制 `request.auth != null`。
- **Agora 无证书模式风险**：App ID 内置客户端可被提取 → 必须使用随机频道名（UUID）；上架前评估开启 App Certificate + Token（需 Functions）。
- 服务端不记录/不存储通话内容（合规底线）；仅存元数据。
- 客户端参数不可信原则：所有关键字段由 Security Rules 二次校验（合法值域、增量、终态）。
- 举报：`reports` 集合（规则：仅本人创建，含 call_id / reason）；违规处理为人工流程（后台读取，需受限访问）。
- 上线前：依赖扫描（Dependabot）+ Firebase 规则单元测试（`firebase emulators` 或规则测试套件）。

---

## 7. 已知降级与未来升级路径（决策记录）

| 能力 | 当前（v1.1） | 未来升级 | 触发条件 |
|---|---|---|---|
| 任务判定防作弊 | 客户端判定 + 规则约束（防普通用户） | Cloud Functions 判定管道（服务端裁决） | 用户规模增长 / 发现刷量 |
| 远程推送 | 不可用（本地通知+前台监听） | 补 Functions + FCM | 预约式通话不满足留存时 |
| Agora Token | 无证书（App ID 直连） | 补 Functions 签发 Token | 上架前安全评审要求 |
| 复杂风控（24h≥12h 等） | 不可实现 | Functions 或自建 | 出现滥用迹象 |
| 频控强度 | 计数器文档 + 规则 | Redis 类强原子计数 | 高并发通话场景 |
