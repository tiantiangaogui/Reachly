# Reachly 产品设计说明书（Product Design Specification）

> **文档类型**：产品设计说明书（面向 AI Agent 开发与产品评审）
> **产品名称**：Reachly（暂定名，最终上架前需完成商标检索与可用性核验，名称可全局替换）
> **目标市场**：欧美市场（首期：美国、英国、加拿大、澳大利亚；二期：欧洲泛英语区）
> **首发平台**：iOS（App Store）；技术栈：Flutter（跨平台，预留 Android）
> **文档版本**：v1.2
> **创建日期**：2026-09-18
> **最近更新**：2026-09-22（§16.14 新增第 13/14 条：Bond 关系里程碑的可达性核实）
> **文档状态**：评审稿
> **主要读者**：产品经理、UI/UX 设计师、Flutter 开发工程师、后端开发工程师、测试工程师、AI 开发 Agent

---

## 0. 文档导航（给开发 Agent 的入口说明）

本仓库采用「主说明书 + 模块规格 + 机器可读配置」三层结构，Agent 开发时按需读取：

| 文件 | 内容 | 何时读取 |
|---|---|---|
| `docs/product-design-spec.md`（本文件） | 完整产品设计：定位、功能、任务/成就/激励体系、技术架构、合规、路线图 | 所有任务的第一站 |
| `docs/task-system-spec.md` | 任务系统详细规格：任务类型、周期、判定规则、完整数值表 | 开发任务系统/后端 Quest 服务时 |
| `docs/achievement-system-spec.md` | 成就系统详细规格：成就分类、徽章、等级、完整数值表 | 开发成就系统/徽章墙时 |
| `docs/data-model-spec.md` | 核心数据模型：表结构、字段、枚举、关系 | 数据库建模、Flutter Model、API 设计时 |
| `docs/tech-architecture-spec.md` | Flutter 客户端 + Firebase 无服务器（无 Cloud Functions）+ Agora 音视频方案 | 搭框架、选型、联调时 |
| `docs/ui-design-spec.md` | UI 设计说明书（MVP 简化版）：27 个页面规格、组件、提示词、设计→实现映射 | 设计类 Agent 输出设计图、开发类 Agent 还原 UI 时 |
| `config/tasks.json` | 任务配置（机器可读，可直接作为后端种子数据/本地数据源） | 后端任务服务初始化、Flutter 本地化数据 |
| `config/achievements.json` | 成就配置（机器可读） | 同上 |
| `config/data-models.json` | 数据模型定义（机器可读，JSON Schema 风格） | 数据库表生成、模型类生成 |
| `config/design-tokens.json` | 设计令牌（机器可读：色板/字号/尺寸/圆角/阴影/动效） | 设计 Agent 与 Flutter ThemeData 的权威数值源 |

**全局统一术语（全文、配置、代码须保持一致）**：

| 中文 | 英文术语 | 代码/配置标识 | 说明 |
|---|---|---|---|
| 任务 | Quest | `quest` | 用户可领取/完成的任务 |
| 每日任务 | Daily Quest | `quest.period=daily` | 每天刷新 1 个主任务 |
| 周任务 | Weekly Quest | `quest.period=weekly` | 每周 3 个 |
| 月度挑战 | Monthly Challenge | `quest.period=monthly` | 每月 1 个 |
| 成就 | Achievement / Badge | `achievement` | 长期里程碑，解锁即永久 |
| 徽章 | Badge | `badge` | 成就的可视化载体 |
| 连击 | Streak | `streak` | 连续完成每日任务的次数 |
| 关系纽带 | Bond | `bond` | 用户与某一好友的亲密关系指标 |
| 积分（货币） | Ember | `ember` | 虚拟货币，可兑换装扮 |
| 经验值 | XP | `xp` | 升级用经验 |
| 等级 | Level | `level` | 用户等级（含段位） |
| 通话记录 | Call Record | `call_record` | 每次通话的完整记录 |
| 关系档案 | Bond Profile | `bond_profile` | 与特定好友的互动档案 |

---

## 1. 产品概述

### 1.1 背景与市场洞察

**问题背景**：现代社会用户深度依赖手机，真实社交被碎片化互动替代。

- 美国成年人日均手机使用时间约 **5 小时 1 分钟**（Reviews.org，2025 年调查）。
- 美国用户日均查看手机约 **142 次**（2026 年多源汇总）。
- 美国 Gen Z 群体日均手机使用高达 **6 小时 27 分钟**（Harmony Healthcare IT，2024 年 12 月对 1001 名美国人的调查）。
- 与此同时，真正的"一对一声音/面对面交流"时间被挤压：很多人与最好的朋友数月没有一次超过 10 分钟的通话。

**结论**：人们不是"不想联系"，而是"缺少触发、缺少动力、缺少仪式感"。现有 IM/通话工具（FaceTime、WhatsApp、Skype 等）是"纯工具"，把发起通话的责任完全交给用户，没有任何机制帮助用户建立并维持通话习惯。

### 1.2 产品愿景与使命

- **愿景**：让每一次"改天聊"都变成"现在聊"，重建真实、有温度的人际连接。
- **使命**：用轻量任务与成就机制，鼓励用户与重要的人保持规律的一对一视频通话。

### 1.3 产品定位

Reachly 是**反沉溺的社交健康工具 + 关系维护助手**：

- 不制造新的"刷不完的信息流"，而是制造"该打给谁、聊多久、有回报"的确定性。
- 核心循环：**任务提醒 → 一键发起 1 对 1 视频通话 → 完成获得奖励 → 关系档案沉淀 → 触发下一次**。

### 1.4 目标用户与画像

**核心人群**：欧美 18-35 岁，有异地朋友、家人或伴侣，想维系关系但缺少动力与时间窗口的人。

**Persona 1 —「忙到失联的职场人」Sam，28 岁，纽约产品经理**
- 与大学好友异地，聊天停留在"点赞和表情包"。
- 痛点：知道该联系，但总是"改天"；通话需要预约，麻烦。
- 需求：有明确的提醒和低门槛的发起方式，通话后有正反馈。

**Persona 2 —「想联系却怕打扰」Mia，22 岁，伦敦研究生**
- 有 3-4 个重要密友，但担心对方在忙不敢打视频。
- 痛点：不确定对方是否有空；怕尴尬。
- 需求：任务化的"约定时刻"降低心理门槛；双向有空状态可见。

**Persona 3 —「异地家庭」David，34 岁，悉尼工程师**
- 与父母/妹妹跨时区生活。
- 痛点：时区混乱，总错过通话窗口。
- 需求：固定周期的家庭通话任务、时区感知的提醒、纪念日记录。

### 1.5 核心价值主张

> **"Turn 'we should catch up' into an actual call."**
> （把"我们该聊聊了"变成一次真实的通话。）

- 对用户：**有人提醒、有人期待、有回报**，打电话变成有成就感的习惯。
- 对关系：**通话记录与里程碑被自动沉淀**，关系被"看见"、被庆祝。

### 1.6 产品设计原则

1. **真实优先**：一切机制鼓励真实、双向、有质量的视频通话，杜绝"挂机刷任务"。
2. **轻盈不打扰**：通知克制（默认每日 ≤2 条推送），可配置勿扰时段，绝不制造焦虑。
3. **关系为轴**：功能围绕"关系"组织，而非围绕"内容"。
4. **正向激励**：只奖励、不惩罚；连击断了不扣分，只温和提示。
5. **隐私至上**：通话内容不存储，通话记录仅双方可见，默认最小化采集。

---

## 2. 市场与竞品分析

### 2.1 市场机会

- 全球视频会议/通话市场 2025 年规模约 **186.4 亿美元**，预计 2034 年达 374.5 亿美元，CAGR 约 7.9%（Fortune Business Insights，2026 年报告）。
- 北美为最大市场，占全球约 **39.27%**（同上来源）。
- 欧洲约占全球 **25%–27.6%**（Straits Research / Dataintelo，2025-2026）。
- 用户平均每周约进行 **5.4 次视频通话**（TechKV，2025，调研口径汇总）。
- 市场高度成熟的是"工具型通话"，**尚无主流产品将"关系任务 + 成就激励"作为核心引擎**，这是结构性空白。

### 2.2 竞品对比

| 维度 | FaceTime | WhatsApp | Skype | Zoom | Marco Polo | Discord | **Reachly（本产品）** |
|---|---|---|---|---|---|---|---|
| 定位 | 系统级通话 | 通讯工具 | 通话工具 | 会议工具 | 异步视频消息 | 社群语音 | 关系维护 + 通话激励 |
| 1对1视频通话 | ✅ | ✅ | ✅ | ✅ | 异步 | ✅ | ✅ |
| 任务/打卡机制 | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ✅ **核心** |
| 成就/徽章体系 | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ✅ **核心** |
| 关系档案/里程碑 | ❌ | ❌ | ❌ | ❌ | 弱 | ❌ | ✅ |
| 反沉溺设计 | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ✅ |
| 跨平台 | iOS | 全平台 | 全平台 | 全平台 | iOS/Android | 全平台 | iOS 首发，Flutter 预留 |

**竞品结论**：所有竞品解决"怎么通话"，Reachly 解决"**怎么让用户规律地通话**"。激励层（任务/成就/奖励）是差异化护城河，工具能力（通话质量）是入场券。

### 2.3 差异化定位

- **不是**又一个视频通话工具；**是**一个"社交健康习惯养成产品"。
- 对标的心智模型：`Streaks（习惯打卡）` × `FaceTime（视频通话）` × `Duolingo（成就激励）`。

---

## 3. 核心功能设计

### 3.1 功能架构总览

```mermaid
graph TB
    subgraph 体验层["体验层（用户可见）"]
        A1["一对一视频通话<br/>Call"]
        A2["好友与关系管理<br/>Friends & Bond"]
        A3["关系档案<br/>Bond Profile"]
        A4["任务面板<br/>Quest Board"]
        A5["成就墙<br/>Achievement Wall"]
        A6["个人空间<br/>Profile & Room"]
    end

    subgraph 激励层["激励层（产品核心引擎）"]
        B1["任务系统 Quests<br/>每日/每周/月度"]
        B2["成就系统 Badges<br/>里程碑/徽章"]
        B3["奖励体系 Rewards<br/>Ember/XP/装扮"]
        B4["连击与等级<br/>Streak & Level"]
        B5["关系热度<br/>Bond Score"]
    end

    subgraph 支撑层["支撑层（平台能力）"]
        C1["账号与隐私<br/>Account & Privacy"]
        C2["推送与提醒<br/>Push & Reminder"]
        C3["数据与埋点<br/>Analytics"]
        C4["安全与风控<br/>Safety & Anti-cheat"]
        C5["音视频基础设施<br/>RTC Infra"]
    end

    subgraph 价值层["用户价值"]
        D1["真实连接<br/>Real Connection"]
        D2["通话习惯<br/>Calling Habit"]
        D3["关系可感知<br/>Visible Bonds"]
    end

    A1 --> B1
    A2 --> B5
    A4 --> B1
    A5 --> B2
    A6 --> B3
    B1 --> B2
    B2 --> B3
    B3 --> B4
    B1 --> C2
    B5 --> C3
    A1 --> C5
    C4 --> B1
    B1 --> D1
    B4 --> D2
    B5 --> D3
```

### 3.2 好友与关系管理（Friends & Bond）

**功能点**：

1. **邀请与添加**
   - 通过通讯录、分享链接、邀请码添加好友。
   - 支持"密友"标签（Close Friends）：任务优先推荐密友。
   - 支持家庭分组（Family）、好友分组，便于家庭任务。

2. **双向空闲状态（Availability）**
   - 用户可设置"可通话时段"（如工作日 19:00-21:00），对方可见，降低"怕打扰"的心理门槛。
   - 可选"此刻可聊"临时状态（30 分钟内有效）。

3. **Bond（关系热度）**
   - 每对好友有 Bond Score（0-1000），由通话频次、时长、稳定性（连续周数）加权计算。
   - Bond 等级：Acquaintance（熟人）→ Friend（朋友）→ Close Friend（密友）→ Best Friend（挚友）→ Soul Bond（灵魂伴侣）。
   - Bond 只增不减（或极缓慢衰减），体现"关系只被庆祝，不被惩罚"。

4. **关系档案（Bond Profile）**
   - 与该好友的通话历史：总次数、总时长、首次通话日、连续通话周数。
   - 自动生成的"友谊里程碑"（如 100 次通话、相识纪念日）。
   - 双方可见，可互相"点赞/评论"一次通话（轻互动，不引入信息流）。

### 3.3 一对一视频通话（Core Call Experience）

**发起方式**（全部 ≤2 步到达通话）：

1. 任务卡直接发起：今日任务 → 选好友 → 一键呼叫。
2. 好友列表发起：好友详情 → 视频通话 / 语音通话。
3. 快捷呼叫：通话记录回拨。

**通话中功能**：

| 功能 | 说明 | 优先级 |
|---|---|---|
| 视频/语音切换 | 一键切换，不中断通话 | P0 |
| 摄像头开关 | 支持仅语音模式 | P0 |
| 通话计时器 | 显示已通话时长，接近任务目标时轻提示 | P0 |
| 轻互动贴纸 | 全屏爱心、生日蛋糕等轻量动效（不打断说话） | P1 |
| 共享歌单/一起听 | 通话中一起听音乐（二期） | P2 |
| 静音/扬声器 | 标准通话控制 | P0 |
| 通话质量指示 | 弱网提示（"网络不稳，建议切语音"） | P1 |

**通话质量要求**（验收标准）：
- 接通率 ≥ 98%（正常网络）。
- 首帧显示 ≤ 1.5s（P50）。
- 通话中断率 ≤ 1%（4G/Wi-Fi）。
- 弱网（丢包 30%）下自动降码率，优先保语音清晰。

### 3.4 通话记录与关系档案

- 每次通话自动记录：时间、时长、对象、类型（视频/语音）、是否完成任务。
- 通话记录仅双方可见，不公开、不进入信息流。
- 提供"关系日历"视图：按月查看与每个好友的通话密度。

---

## 4. 任务系统设计（核心章节）

> 详细数值表与完整任务清单见 `docs/task-system-spec.md`；机器可读配置见 `config/tasks.json`。
> 本系统是产品的核心引擎，开发时以本文件 + task-system-spec.md 为准。

### 4.1 设计目标

1. **把"打电话"变成可期待的习惯**：通过每日/每周任务给出确定性的通话理由。
2. **低门槛起步**：任务从 5 分钟起步，不制造压力。
3. **防止机械化刷任务**：所有任务必须满足"真实、双向、有质量"判定。
4. **不制造焦虑**：错过任务不惩罚，连击只加分不扣分。

### 4.2 任务类型体系

任务按 **周期 × 场景 × 对象 × 时长** 四个维度组合生成：

| 维度 | 取值 | 说明 |
|---|---|---|
| 周期 period | `daily` / `weekly` / `monthly` | 刷新周期 |
| 场景 scenario | `quick`（快速）/ `standard`（标准）/ `deep`（深度）/ `morning`（晨间）/ `night`（晚间）/ `weekend`（周末）/ `special`（特殊） | 决定时段与时长门槛 |
| 对象 target | `any`（任意好友）/ `close_friend`（密友）/ `new_friend`（新朋友）/ `old_friend`（久未联系）/ `family`（家人） | 决定目标好友 |
| 时长 duration | 5 / 10 / 15 / 20 分钟 | 完成判定门槛 |

**示例任务模板（种子数据，完整表见 task-system-spec.md）**：

| quest_id | 名称（英文 UI） | 中文说明 | 周期 | 时长 | 对象 | Ember | XP |
|---|---|---|---|---|---|---|---|
| daily_hello | Daily Hello | 今日问候：与任意一位好友完成 5 分钟视频通话 | daily | 5min | any | 10 | 20 |
| weekly_reconnect | Reconnect | 与 7 天以上未通话的好友聊聊近况（10 分钟） | weekly | 10min | old_friend | 40 | 60 |
| monthly_bond | Bond Builder | 本月与同一好友累计通话 60 分钟 | monthly | 累计60min | any | 120 | 200 |
| night_wind_down | Wind Down | 晚间 21:00 后与好友通话 10 分钟，互道晚安 | daily | 10min | any | 15 | 25 |
| weekend_adventure | Weekend Adventure | 周末与密友来一次 20 分钟深度畅谈 | weekly | 20min | close_friend | 60 | 100 |
| new_friend_ice | Icebreaker | 与一位从未通话过的好友完成首次通话 | weekly | 5min | new_friend | 30 | 50 |

### 4.3 任务周期与配额（防疲劳设计）

| 周期 | 主任务数 | 可选任务 | 完成上限 | 刷新时间 |
|---|---|---|---|---|
| 每日 daily | 1 | 1-2 个副任务（随机） | 每日最多计 3 个任务 | 本地时区 00:00 |
| 每周 weekly | 3 | 0 | 每周最多计 10 个 | 周一 00:00 |
| 每月 monthly | 1（挑战） | 0 | 1 个 | 每月 1 日 00:00 |

- 任务按**用户本地时区**刷新（欧美用户跨时区场景多，必须按 user.timezone）。
- 每日推送提醒默认 ≤2 条（上午 1 条"今日任务"，晚间 1 条"连击预警"），可配置。

### 4.4 任务完成判定与防作弊（Anti-cheat）

**完成判定（客户端判定 + Firestore 安全规则约束）**：

> 架构基线为无 Cloud Functions（见 tech-architecture-spec §3.3、§4.2）。判定在客户端执行，关键字段由 Firestore Security Rules 二次强制；可防普通用户篡改，不防逆向客户端的高阶攻击（已知降级，详见 tech-architecture-spec §7）。

1. 通话时长 ≥ 任务要求时长（容差 10%，不足则不计；规则校验 duration_sec ∈ [0, 7200]）。
2. 通话为有效双向通话：双方均以 active 状态离开，且任一方未中途静音超过总时长 30%（客户端统计）。
3. 通话质量达标：平均 RTT ≤ 500ms，丢包率 ≤ 15%（Agora onRtcStats 采样），否则该次不计入任务（避免挂机）。
4. 视频任务（media_type=video）要求双方摄像头至少各开启累计 50% 时长（客户端统计）。
5. 对象匹配：任务指定对象类型时，通话对象须符合 target 条件（如 old_friend 要求该好友 ≥7 天未通话）。

**防刷规则**：

| 规则 | 值 | 强制方式 |
|---|---|---|
| 同一好友每日最多计入任务次数 | 2 次 | Firestore 计数器 + 规则增量校验 |
| 同一对好友每周最多计入任务次数 | 5 次 | 同上 |
| 单日完成 3 个任务后不再计新任务 | 3 个 | 同上 |
| 通话时长单次超过 2 小时仍按 1 次计数（防挂机） | 是 | call_records 字段上限 |
| 复杂风控（24h 通话 ≥ 12h 等） | 不可实现 | 无 Functions，已删除该规则（见 tech-architecture-spec §7） |

### 4.5 任务界面与交互流程

```mermaid
flowchart TD
    S["打开 App → 今日任务卡<br/>（首页顶部，展示主任务 + 连击 + 进度）"] --> C{"今日主任务<br/>是否已完成?"}
    C -- "已完成 ✅" --> D["展示完成态<br/>奖励到账动画 + 明日任务预告"]
    C -- "未完成" --> E["选择目标好友<br/>（智能推荐：空闲中/密友/久未联系）"]
    E --> F["一键发起视频通话<br/>（≤2 步到达通话）"]
    F --> G["通话进行中<br/>（计时器 + 接近目标时长轻提示）"]
    G --> H{"通话时长<br/>≥ 任务门槛?"}
    H -- "否" --> I["温和提示：还差 N 分钟<br/>可继续聊，或选择下次"]
    H -- "是" --> J["服务端自动判定完成<br/>（质量+双向校验）"]
    J --> K["发放奖励<br/>Ember + XP + 连击 +1"]
    K --> L["奖励庆祝页<br/>（徽章/连击动画，可分享）"]
    L --> M["关系档案更新<br/>Bond Score 提升"]
```

**核心页面（Home / Today Tab）**：

- 顶部：连击状态（Streak 火焰图标 + 天数）。
- 中部：今日任务卡（任务名、时长、对象、奖励预览、好友推荐列表）。
- 底部：本周任务进度（3/N）、月度挑战进度条。
- 空态/完成态：庆祝动效 + 明日预告，不出现"惩罚"表达。

---

## 5. 成就系统设计（核心章节）

> 详细成就清单与解锁规则见 `docs/achievement-system-spec.md`；机器可读配置见 `config/achievements.json`。

### 5.1 成就体系结构

```mermaid
graph LR
    A["成就体系<br/>Achievements"] --> B["首次连接 First Light<br/>完成首次通话"]
    A --> C["连续通话 Streak<br/>3/7/14/30/60/100 天"]
    A --> D["深度交流 Deep Talker<br/>累计通话 1h/10h/50h/100h/500h"]
    A --> E["关系里程碑 Bond Milestones<br/>与同一好友 N 次/纪念日"]
    A --> F["社交广角 Connector<br/>连接 5/10/25/50 位好友"]
    A --> G["特殊时刻 Moments<br/>晨间/深夜/节日/跨时区"]
    A --> H["隐藏成就 Hidden<br/>惊喜解锁"]
```

### 5.2 成就分类与示例

| 分类 | 含义 | 示例（code） | 解锁条件 | 奖励 |
|---|---|---|---|---|
| First Light | 首次通话 | `first_call` | 完成首次视频通话 | 50 Ember + 专属徽章 |
| Streak | 连续打卡 | `streak_7` / `streak_30` / `streak_100` | 连续完成每日任务 7/30/100 天 | 100/500/2000 Ember |
| Deep Talker | 深度交流 | `deep_10h` / `deep_100h` | 累计有效通话 10h/100h | 300/1500 Ember |
| Bond Milestones | 关系里程碑 | `bond_50` / `bond_100` | 与同一好友累计通话 50/100 次 | 400/800 Ember + 友谊徽章 |
| Connector | 社交广角 | `connector_10` / `connector_50` | 与 10/50 位不同好友通话过 | 200/1000 Ember |
| Moments | 特殊时刻 | `early_bird` / `night_owl` | 早 7 点前 / 晚 23 点后通话 | 各 100 Ember |
| Hidden | 隐藏成就 | `lucky_7`（隐藏） | 与同一好友在连续 7 个周六通话 | 250 Ember |

> 注：上表为**示例**（非完整清单），完整 22 个成就的权威配置以 `config/achievements.json` 为准（含解锁条件、奖励数值与 hidden 标记）。

### 5.3 徽章、等级与段位

**等级体系（Level，由 XP 驱动）**：

| 段位 | Level 区间 | 段位英文 | 备注 |
|---|---|---|---|
| 青铜 | 1-10 | Bronze | 新手期 |
| 白银 | 11-20 | Silver | 习惯养成期 |
| 黄金 | 21-35 | Gold | 稳定期 |
| 铂金 | 36-50 | Platinum | 深度用户 |
| 钻石 | 51+ | Diamond | 忠实用户 |

- 等级只升不降（鼓励性质）。
- 每升一级解锁：新头像框、任务库扩容（可解锁更多副任务）、装扮商店解锁。

**徽章（Badge）**：
- 每个成就对应 1 枚徽章，徽章有 3 档"点亮度"：灰（未解锁）/ 彩（已解锁）/ 流光（升级版，达成 2 倍条件）。
- 徽章可展示在个人主页（Profile）徽章墙，支持自定义展示顺序。

### 5.4 解锁与进度

- **即时解锁**：条件达成的瞬间弹窗庆祝 + 横幅展示徽章。
- **进度条**：成就墙每个未解锁项显示进度（如"63/100 次通话"）。
- **惊喜成就（隐藏）**：解锁前不显示，解锁时触发"惊喜时刻"动效，提升传播性。

---

## 6. 奖励与激励机制设计

### 6.1 激励闭环（Hook 模型）

产品激励遵循「触发 → 行动 → 奖励 → 投入」的闭环，每一次通话都强化下一次通话的动机：

```mermaid
flowchart LR
    T["Trigger 触发<br/>• 今日任务推送<br/>• 连击预警（还差 1 天满 7）<br/>• 关系洞察（好友 30 天未聊）"]
    A["Action 行动<br/>• 一键发起视频通话<br/>• ≤2 步到达通话"]
    R["Reward 奖励<br/>• Ember 到账<br/>• XP / 等级<br/>• 徽章 / 连击动画"]
    I["Investment 投入<br/>• 关系档案沉淀<br/>• 个人空间装扮<br/>• 自定义任务偏好"]
    T --> A --> R --> I --> T
```

### 6.2 奖励体系

**双货币体系**：

| 货币 | 名称 | 获取 | 用途 |
|---|---|---|---|
| 积分 | Ember（烬） | 完成任务、解锁成就、连击奖励 | 兑换装扮、主题、头像框（不可提现、不可交易） |
| 经验 | XP | 完成任务、成就 | 升级（Level 1-50+），解锁功能与外观 |

**奖励发放规则**：
- 基础奖励：按任务模板发放（见 `config/tasks.json`）。
- 连击加成：连续完成每日任务第 7 天起，奖励 ×1.5；第 30 天起 ×2。
- 成就奖励：一次性发放（见 `config/achievements.json`）。
- 随机惊喜：每周第 1 次完成周任务时，有 10% 概率掉落"幸运奖励"（双倍 Ember 或限时装扮）。

**消耗出口（Ember）**：
- 个人空间装扮：主题壁纸、通话挂件、房间背景。
- 头像框、名字颜色、徽章展示位。
- 语音包/贴纸包（二期）。
- Ember 不可交易、不可赠送（合规与防刷要求）。

### 6.3 反作弊与健康使用机制

> 实现基线：无 Cloud Functions。以下机制由「客户端判定 + Firestore 安全规则 + 本地通知」承载，防作弊等级为中（详见 tech-architecture-spec §7）。

| 机制 | 设计 | 无 Functions 实现方式 |
|---|---|---|
| 防挂机 | 任务判定需双向在线 + 质量达标 + 摄像头规则（见 4.4） | 客户端判定 + call_records 字段规则校验 |
| 频控 | 同一好友每日 ≤2 次、每周 ≤5 次计入任务 | Firestore 计数器 + 规则增量校验 |
| 疲劳上限 | 单日最多计 3 任务、单周 10 任务；超出后仍可正常通话但不计任务 | 同上 |
| 勿扰时段 | 用户可设每日勿扰（默认 23:00-07:00），勿扰时段不推送、不计晨间/晚间任务 | 客户端本地执行 + 本地通知 |
| 青少年保护 | 13-17 岁账号：默认勿扰 22:00-08:00，每日任务上限 2，无随机掉落，无装扮消费 | 客户端本地执行（age_group 由注册时声明） |
| 连续提醒克制 | 连击断掉不弹惩罚，仅温和提示"重新开始" | 客户端本地逻辑 |
| 呼叫可达性 | 被叫不在前台时收不到远程呼叫通知 | **不可用**：依赖预约式通话 + 前台 Firestore 监听（见 tech-architecture-spec §3.4） |

### 6.4 行为心理学依据（设计说明）

1. **多巴胺奖励**：完成任务的即时反馈（动效 + 数值）强化行为。
2. **损失厌恶**：连击（Streak）让用户"舍不得断"，但设计上只加分不扣分，温和而非焦虑。
3. **互惠原理**：通话双方互相受益，Bond 双方可见，鼓励互相"约任务"。
4. **承诺一致**：用户可"预约任务"（提前约定今晚 8 点打给 Mom），履约率更高。
5. **社会认同**：成就徽章墙可分享，好友间可比较（可选开启），驱动社交传播。

---

## 7. 信息架构与核心页面

### 7.1 信息架构（5 Tab 结构）

```mermaid
graph TB
    root["Reachly 底部导航（5 Tab）"] --> t1["今日 Today<br/>• 今日任务卡<br/>• 连击/本周进度<br/>• 智能好友推荐"]
    root --> t2["好友 Friends<br/>• 好友列表（Bond 排序）<br/>• 可用状态<br/>• 邀请/分组"]
    root --> t3["通话 Call（中键）<br/>• 快速发起<br/>• 最近通话"]
    root --> t4["成就 Achievements<br/>• 徽章墙<br/>• 进度/隐藏成就"]
    root --> t5["我的 Profile<br/>• 等级/段位<br/>• 个人空间<br/>• 设置/订阅"]
```

### 7.2 核心页面流转

```mermaid
flowchart TD
    A["启动页<br/>（登录/注册）"] --> B["首页 Today<br/>今日任务卡"]
    B --> C["选择好友<br/>（推荐列表）"]
    C --> D["呼叫中<br/>（等待接听）"]
    D --> E["通话中<br/>（计时/贴纸/切换语音）"]
    E --> F["通话结束<br/>（时长+任务判定）"]
    F --> G["奖励庆祝页<br/>（Ember/XP/连击/徽章）"]
    G --> H["任务完成态<br/>（回首页/查看成就）"]
    B -. "点好友" .-> I["好友详情<br/>（Bond 档案/通话记录）"]
    I -. "发起通话" .-> D
```

### 7.3 关键页面规格

**7.3.1 首页（Today）**
- 顶部：Streak 火焰 + 天数 + 等级进度。
- 主卡：今日任务（图标、英文标题、时长、奖励、[Call Now] 主按钮）。
- 推荐区：3 位推荐好友（排序：可通话中 > 密友 > 久未联系），每人显示 Bond 等级。
- 下方：本周任务进度（3/N）+ 月度挑战进度条。
- 空态：无任务时展示"和某人随便聊聊"入口，避免空屏。

**7.3.2 通话中界面**
- 主区：对方画面（默认大窗），自身小窗（可拖动）。
- 顶部：计时器（接近任务目标时轻提示"3 分钟后完成今日任务"）。
- 底部控制条：静音 / 视频开关 / 贴纸 / 切换语音 / 挂断。
- 弱网提示条（非阻断）。

**7.3.3 成就墙**
- 分类筛选（Tab：全部/连击/深度/关系/社交/特殊）。
- 徽章网格：解锁为彩色，未解锁为灰色 + 进度。
- 隐藏成就：占位为"？？？"。

**7.3.4 个人空间（Room）**
- 展示等级段位、徽章墙、Ember 余额、装扮商店入口。
- 可编辑"可通话时段"与勿扰设置。

---

## 8. UI/UX 设计规范（概要）

> 完整设计规范（Design Token、组件库、Design System）已输出为 `docs/ui-design-spec.md`（UI 设计说明书，含 27 个 MVP 页面规格、组件、提示词工程与设计→实现映射）与 `config/design-tokens.json`（机器可读设计令牌）；本文件仅给出方向性约束。

### 8.1 视觉风格

- **关键词**：温暖（Warm）、真实（Authentic）、轻盈（Light）、不沉迷（Non-addictive）。
- **色彩**：暖色主基调（琥珀/落日橙 #FF7A45 为主色，辅助色为鼠尾草绿 #7BA05B 与柔灰 #F5F2EE）；避免高饱和蓝紫等"信息流产品"配色。
- **字体**：iOS 系统字体 SF Pro（Flutter 中经 Typography 适配，fallback 为 Roboto）；数字使用 Tabular figures 便于计时器稳定。
- **圆角与留白**：卡片圆角 20pt；页面留白充裕，避免信息密度过高（反沉溺产品的视觉"呼吸感"）。
- **明暗模式**：支持深色模式（Dark Mode 为 P0，欧美用户使用比例高）。

### 8.2 交互与动效原则

1. **通话优先**：任何页面发起通话的路径 ≤2 步；通话中的操作层级最低。
2. **轻反馈**：奖励动效 ≤1.2s，不打断对话节奏；庆祝发生在通话结束后。
3. **克制通知**：默认每日 ≤2 条推送；系统权限请求在首次任务生成后（而非冷启动）触发。
4. **无障碍**：VoiceOver 全量标注；动态字体支持到 Accessibility XXXL；触控目标 ≥44pt。

### 8.3 国际化（i18n）

- UI 文案全部走 l10n 资源（`arb` 格式），首发 en-US；预留 en-GB / de / fr / es。
- 时区、日期、时长格式按用户 locale 显示；勿扰/任务刷新严格按 `user.timezone`。

---

## 9. 技术架构设计（Flutter）

> 详细技术规格见 `docs/tech-architecture-spec.md`。

### 9.1 技术选型总览（无 Cloud Functions 基线）

```mermaid
graph TB
    subgraph 客户端["客户端（iOS 首发，Flutter）"]
        UI["UI Layer<br/>Flutter Widgets"]
        State["状态管理<br/>Riverpod"]
        Domain["Domain Layer<br/>用例 + 领域模型"]
        Data["Data Layer<br/>Repository / Firestore SDK"]
        Local[("本地存储<br/>Drift / Hive")]
        RTC["音视频<br/>Agora RTC SDK"]
    end

    subgraph 托管服务["Firebase 托管服务（无 Functions、无自建后端）"]
        AUTH["Firebase Auth<br/>Apple / Google / Email"]
        FS[("Firestore<br/>用户/好友/通话/任务/成就/统计/计数器")]
        STORAGE["Firebase Storage<br/>头像/装扮资源"]
        RULES["Security Rules<br/>权限 + 字段约束 + 频控增量"]
    end

    subgraph 音视频["音视频即服务"]
        AG["Agora RTC<br/>无证书模式（App ID 直连）<br/>channel = 随机 call_id"]
    end

    subgraph 通知["提醒"]
        LOCALNOTI["本地通知<br/>flutter_local_notifications"]
        FCM["FCM 远程推送<br/>（不可用，未来扩展）"]
    end

    UI --> State
    State --> Domain
    Domain --> Data
    Data --> Local
    Domain --> RTC
    RTC --> AG
    Data --> AUTH
    Data --> FS
    Data --> STORAGE
    FS -. 实时监听作信令 .-> Domain
    RULES -. 强制 .-> FS
    Domain --> LOCALNOTI
    FCM -. "预留" .-> Domain
```

### 9.2 Flutter 客户端架构

- **架构模式**：Clean Architecture（presentation / domain / data 三层），配合 Riverpod 做依赖注入与状态管理。
- **目录结构（推荐）**：

```
lib/
├── main.dart
├── app/                  # 应用装配、路由、主题
├── core/                 # 网络、日志、错误处理、工具
├── features/
│   ├── auth/             # 登录注册（Apple Sign-In / Email）
│   ├── friends/          # 好友与 Bond
│   ├── call/             # 通话（flutter_webrtc 封装）
│   ├── quests/           # 任务面板与进度
│   ├── achievements/     # 成就墙
│   ├── rewards/          # Ember/装扮/商店
│   └── profile/          # 个人空间与设置
├── data/                 # Repository 实现（Firestore）、DTO、本地 DB
└── l10n/                 # arb 国际化资源
```

- **状态管理**：Riverpod（`StateNotifier` / `AsyncNotifier`）；通话会话状态独立于 UI 生命周期（建议 `RTC` 引擎在 App 级单例持有）。
- **本地存储**：Drift（关系型，存任务进度缓存、通话记录缓存）；Hive（KV，存偏好）。
- **网络/数据**：Firestore SDK（实时监听兼作信令）+ Dio（外部 API，如 Agora REST 校验）；无自建 WebSocket。

### 9.3 音视频通话方案

| 方案 | 说明 | 决策 |
|---|---|---|
| Agora RTC SDK（**无证书模式**） | App ID 直连免 Token，channel 名用随机 call_id；海外节点覆盖好；免费 10K 分钟/月 | **当前基线** |
| Agora（开启证书 + Token） | 需 Cloud Functions 签发 Token | 上架前升级路径（预留 channel_token 字段） |
| Twilio Video | 生态成熟，成本偏高，仍需 AccessToken 签发服务 | 备选，不推荐 |
| LiveKit（自托管 SFU） | 需运维服务器，与无后端基线冲突 | 不适用当前基线 |

**当前基线决策**：Agora RTC SDK 无证书模式。App ID 内置客户端的泄露风险，通过随机频道名 + Firestore 规则控权缓解；上架前评估开启 App Certificate + Token（见 tech-architecture-spec §3.2）。

- 通话协议：WebRTC（SRTP）；1 对 1 频道（P2P 优先，NAT 穿透失败自动切 Agora 中继）。
- 通话质量上报：客户端通过 Agora `onRtcStats` 每 5s 采样 RTT/丢包/码率，通话结束写入 call_records（供任务判定）。

### 9.4 数据与服务架构（Firebase 无服务器）

> 详细规则与判定管道见 tech-architecture-spec §4。

- **无自建后端、无 Cloud Functions**：数据与权限全部由 Firestore + Security Rules 承载；认证由 Firebase Auth 承载。
- **集合结构**：users / friendships / call_records / quests / quest_progress / achievements / user_achievements / user_stats / inventories / counters（替代原 PostgreSQL 表与 Redis 键，见 data-model-spec）。
- **任务/成就判定（客户端执行 + 规则强制）**：通话结束后客户端运行判定管道（时长/双向/质量/对象匹配/频控）→ 通过后批量写入 call_records（终态）+ quest_progress + user_stats + counters；Security Rules 校验字段合法值域、增量上限与终态不可变。
- **关键约束**：规则无法做跨文档聚合与复杂风控；频控用"计数器文档 + 增量校验"近似实现（弱于原 Redis Lua 方案，属已知降级）。
- **数据驻留**：Firebase 项目区域选择（欧盟用户 eur3 / 北美 us-central1），满足 GDPR。

### 9.5 核心数据模型（概要）

> 完整字段定义与枚举见 `docs/data-model-spec.md` 与 `config/data-models.json`；当前基线已映射为 Firestore 集合（表字段与文档字段一一对应，Redis 键迁移为 counters 集合）。

| 表 | 说明 | 关键字段 |
|---|---|---|
| `users` | 用户 | id, username, email, timezone, tier(age_group), push_token, created_at |
| `friendships` | 好友关系 | id, user_a_id, user_b_id, status, bond_score, bond_level, first_call_at, last_call_at |
| `call_records` | 通话记录 | id, caller_id, callee_id, started_at, ended_at, duration_sec, media_type, avg_rtt_ms, packet_loss, camera_on_a, camera_on_b, status |
| `quests` | 任务模板 | id, quest_id, period, scenario, target, duration_sec, reward_ember, reward_xp, streak_eligible, time_window, enabled |
| `quest_progress` | 任务进度 | id, user_id, quest_id, period_start, period_end, completed_count, status |
| `achievements` | 成就模板 | id, code, category, title_en, condition_type, condition_value, reward_ember, reward_xp, hidden, badge_asset |
| `user_achievements` | 用户成就 | id, user_id, achievement_id, progress, unlocked_at |
| `user_stats` | 用户统计 | id, user_id, streak_days, total_calls, total_duration_sec, total_ember, total_xp, level, tier |
| `inventories` | 装扮/道具 | id, user_id, item_id, acquired_at, used |

### 9.6 推送与提醒（无 Functions 降级）

- 本地通知（可用）：任务临近到期、连击预警、预约任务提醒、前台收到呼叫提醒（flutter_local_notifications，本地调度）。
- 远程推送（**不可用**）：无 Cloud Functions 无法发送 FCM/APNs → 好友呼叫、好友请求仅在 App 打开/前台时经 Firestore 监听到达；**被叫冷启动时不可达**（产品依赖预约式通话，见 6.3）。
- 配额：默认每日 ≤2 条提醒（本地通知），可在设置中关闭。
- 奖励到账：通话结束 → 客户端写入完成后 UI 即时更新（无需推送）。

### 9.7 性能与质量指标

| 指标 | 目标 |
|---|---|
| App 冷启动（P50） | ≤ 2s |
| 通话建立延迟（P50） | ≤ 3s |
| 首帧显示（P50） | ≤ 1.5s |
| 崩溃率 | ≤ 0.2% 日活 |
| 卡顿率（帧掉率） | ≤ 1% 通话时长占比 |
| 后台内存峰值 | ≤ 350MB（含通话） |

---

## 10. 数据指标体系

### 10.1 北极星指标

- **北极星**：周活跃通话对数（Weekly Active Calling Pairs, WACP）= 每周至少完成 1 次有效通话的用户对数量。
- 理由：直接度量"关系连接被真实维系"这一核心价值，且天然双向（防止单人刷量）。

### 10.2 核心指标体系

| 类别 | 指标 | 目标（上线后 3 个月参考值） |
|---|---|---|
| 激活 | 注册 → 添加第 1 位好友转化率 | ≥ 50% |
| 激活 | 添加好友 → 首次通话转化率 | ≥ 40% |
| 习惯 | 每日任务完成率（当日任务用户中） | ≥ 45% |
| 习惯 | 周任务完成率 | ≥ 35% |
| 习惯 | 连击维持率（≥7 天 Streak 用户占比） | ≥ 20% |
| 留存 | D1 / D7 / D30 | ≥ 45% / ≥ 25% / ≥ 12% |
| 深度 | 人均周通话时长 | ≥ 25 分钟 |
| 深度 | 人均周通话次数 | ≥ 1.5 次 |
| 激励 | 成就解锁率（首周 ≥1 成就用户占比） | ≥ 60% |
| 质量 | 通话中断率 / 接通率 | ≤ 1% / ≥ 98% |

### 10.3 埋点与实验

- 核心事件（客户端埋点为准）：`call_started`、`call_ended(quality_tags)`、`quest_completed`、`achievement_unlocked`、`reward_claimed`、`ember_spent`、`reminder_sent`、`reminder_opened`。
- 工具：Firebase Analytics + Crashlytics（无自建事件管道；事件以客户端埋点为准）。
- A/B 实验：任务奖励倍率、任务时长门槛、推送文案、成就呈现样式（首期至少 4 组实验储备）。

---

## 11. 合规、隐私与安全（欧美市场）

### 11.1 App Store 审核要点（上架 Checklist）

| 审核项 | 要求 | 说明 |
|---|---|---|
| 4.1 拷贝 | 原创设计，避免与现有 App 高度雷同 | 竞品均为工具型，差异化明显 |
| 4.2 最低功能 | 功能完整可用 | MVP 即含完整任务闭环 |
| 5.1.1 权限 | 相机/麦克风权限用途声明清晰 | 通话中才请求权限（首次发起通话时） |
| 3.1.1 内购 | 虚拟货币（Ember）与订阅走 Apple IAP | Ember 不可交易、赠送 |
| 1.2 用户生成内容 | 通话内容不存储；举报/拉黑机制 | 需要"报告"入口（P1） |
| 年龄分级 | 建议 12+（无暗示性内容）或 17+（若判定含匿名社交） | 实名制 + 好友制降低风险，倾向 12+ |
| 隐私政策 | 隐私政策 URL + 数据收集清单 | GDPR/CCPA 双模板 |

### 11.2 隐私合规（GDPR / CCPA）

- **数据最小化**：仅采集账号、好友关系、通话元数据（时长/时间/质量），**不采集通话内容**。
- **合法依据**：服务必需（提供通话）→ 合同履行；推送/个性化 → 同意（Consent）或合法利益（经评估）。
- **用户权利**：数据导出（导出/删除 API）、账户删除（30 天内全量删除）、撤回同意。
- **数据驻留**：欧盟用户数据默认存 EU 区域（AWS eu-central-1 或 eu-west-1）；美国存 us-east-1；跨区访问受限。
- **CCPA**：加州用户"不售卖我的数据"开关（默认不售卖任何数据，仍需提供 Do Not Sell 入口）。
- **儿童**：13 岁以下禁止注册（COPPA）；13-17 岁为青少年模式（见 6.3）。

### 11.3 内容与安全

- 通话是实时 P2P/SFU 中继，平台不监听内容；提供：拉黑、举报（通话结束后 24h 内可报告对方）、自动频控。
- 滥用检测：异常呼叫频次、骚扰模式识别（同一对象短时多次被拒）→ 风控服务标记。
- 青少年保护：见 6.3；监护人可设置"通话时间预算"（二期）。

### 11.4 数据安全

- 传输加密：TLS 1.3；媒体面 SRTP（Agora 默认加密）。
- 认证：Firebase Auth（Apple Sign-In / Google Sign-In / Email）；Firestore 规则强制 `request.auth` 校验。
- 密钥管理：Agora App ID 内置客户端属已知风险（以随机频道名 + 规则控权缓解，见 9.3）；无服务端密钥。
- 通话内容不存储（合规底线）；仅存元数据。
- 安全审计：Firestore 规则单元测试 + 上线前依赖扫描（P1）。

---

## 12. 商业化设计

### 12.1 商业模式：Freemium + 订阅

| 层 | 内容 | 价格（建议，需市场验证） |
|---|---|---|
| 免费版 Free | 完整任务/成就闭环、每日任务、基础装扮 | $0 |
| Plus 订阅（月度） | 无限周任务挑战、高级装扮、数据洞察（关系报告）、优先客服 | $4.99/月（建议） |
| Plus 订阅（年度） | 同上，约 2 个月价格 | $29.99/年（建议） |

### 12.2 增值点设计

- **Plus 权益**：
  1. 每周额外 2 个挑战任务（奖励上限不变，解锁更多乐趣）。
  2. 高级主题与装扮（限时/独家）。
  3. "关系年度报告"（年度通话回顾，可分享，强传播点）。
  4. 多设备同时在线（iPad + iPhone）。
- **不卖**：不加频次上限、不卖"完成判定"、不破坏公平性（诚信即产品）。
- **IAP 合规**：Ember 不可购买（仅任务获得），避免与订阅冲突；全部数字内容走 Apple IAP。

### 12.3 收入预测（保守假设，标注为估算）

- 模型：订阅转化率 5%（活跃用户）；月 ARPPU 约 $6.5；LTV/CAC > 3 为健康线。
- 首年目标（估算）：MAU 10 万 → 订阅用户约 5000 → 月收入约 $3 万（仅订阅）。
- **说明**：以上为商业估算，非承诺，需随真实数据校准。

---

## 13. 产品路线图

### 13.1 MVP 范围（P0，v1.0）

- 账号体系（Apple/Google/Email 登录）。
- 好友系统（邀请链接 + 通讯录 + 密友标签）。
- 1 对 1 视频/语音通话（Agora RTC，含质量上报）。
- 任务系统：每日主任务 + 每周 3 任务 + 月度 1 挑战（基础模板 10 个）。
- 任务判定 + 防作弊基础规则（客户端判定 + Firestore 规则约束，见 4.4）。
- 奖励：Ember + XP + 等级（1-50）。
- 成就：22 个（含隐藏成就，见 `config/achievements.json`）。
- 连击（Streak）+ 本地通知提醒（≤2 条/日）。
- 隐私/合规：GDPR/CCPA 基础、隐私政策、举报拉黑（基础）。

### 13.2 v1.1（P1）

- 周任务「挑战赛」、连击加成 ×1.5 —— **详规见 §13.5.1 / §13.5.2**
- 个人空间装扮商店（Ember 消费）—— **详规见 §13.5.3**
- 预约任务（约定时刻 + 双方提醒）—— **详规见 §13.5.4**
- 关系档案升级（Bond 里程碑卡片）—— **详规见 §13.5.5**
- iPad 适配。

### 13.3 v1.2+（P2）

- Reachly Plus 订阅（IAP）。
- 一起听歌（Spotify 联动）、通话贴纸包。
- 多人房间（3-4 人家庭房，评估）。
- Android 版（Flutter 跨平台红利）。
- 年度关系报告（传播物料）。

### 13.4 里程碑时间表（估算，需产品评审确认）

| 里程碑 | 内容 | 周期（估） |
|---|---|---|
| M1 设计与评审 | 设计定稿 + 原型 + 评审 | 2 周 |
| M2 MVP 开发 | Flutter 客户端 + 后端 + RTC 联调 | 8-10 周 |
| M3 内测 | TestFlight 内测 + 合规审核材料 | 2 周 |
| M4 上架 | App Store 提交与过审 | 1-3 周（含审核周期） |
| M5 冷启动 | 种子用户 + 数据验证 | 持续 |

---

### 13.5 v1.1 功能详细需求（开发口径）

> **13.2 是范围清单，本节是可开发的口径**：规则、数值、状态机、边界、验收标准。
> 与 §6.2（连击倍数）、§4.3（配额）不一致时，**以本节为准**，并回写前述章节。
> 共同前提：无 Cloud Functions，判定与排程都在客户端，云端只存结果（见 §9.1）。

---

#### 13.5.1 周任务「挑战赛」（Weekly Challenge）

**是什么**：把每周 3 个周任务打包成**一个有主题的挑战**，3/3 完成额外给一次性奖励。

**为什么不是排行榜**：§1.6 明确「不做社交比较」。这里的「赛」是与自己的完成度赛，不是与他人比名次——1v1 产品一旦引入公开排名，就会把亲密关系变成竞技场。

**规则**

| 项 | 规则 |
|---|---|
| 周期 | 周一 00:00 – 周日 23:59（**用户本地时区**，按 `weekKey` 如 `2026-W49`） |
| 结构 | 1 个主题 + 3 个任务，主题决定任务组合 |
| 与普通周任务的关系 | **替代**，不叠加（避免一周任务量翻倍） |
| 计数 | 沿用 §4.3：每周最多计 10 个任务；同一好友每天最多计 1 次 |
| 奖励 | 每个任务按模板发放（§4.2）；3/3 额外 `bonusEmber 80 / bonusXp 120` |
| 未完成 | **不惩罚**：已完成照常发奖，未完成的下周一消失，不结转 |
| 与连击的关系 | 挑战任务**不**计入每日连击（只有 `daily` 任务计入 streak） |

**主题表（v1.1 上 4 个，按周轮换）**

| themeId | 名称 | 三个任务的组合意图 |
|---|---|---|
| `reconnect` | 重新连上 | 久未联系 + 密友 + 任意（先找一个人，再找最亲的，再随便聊聊） |
| `deep_talk` | 说点真的 | 20min 深度 + 周末 + 任意（把时长拉长） |
| `family` | 家里那通电话 | 家人 + 任意 + 晚间（覆盖长辈时段） |
| `new_people` | 认识新的人 | 新朋友 + 任意 + 密友（扩列与巩固各一） |

**状态机**

```
upcoming ──周一00:00──▶ active ──3/3──▶ completed
                          └──周日23:59──▶ expired
```

- `upcoming`：周日显示预热卡「本周挑战 周一上线」
- `completed`：庆祝动效 + 领取 bonus
- `expired`：周结束后 24h 内可见「已结束」，之后隐藏

**数据模型**

```
apps/reachly/weekly_challenges/{weekKey}
  themeId, questIds[3], bonusEmber, bonusXp, startsAt, endsAt
apps/reachly/users/{uid}/challenge_progress/{weekKey}
  completedQuestIds[], bonusClaimed(bool), updatedAt
```

- `weekKey` 由客户端按本地时区生成（ISO 周），无需服务端定时任务
- `bonusClaimed` 是发奖幂等键；重复进入页面不重复发

**UI**

| 位置 | 内容 |
|---|---|
| 首页 | 挑战卡：主题名 + `2/3` + 剩余天数 |
| 任务页 | 3 个任务归组在「本周挑战」标题下 |
| 完成第 3 个 | 全屏庆祝（复用徽章解锁动效）+ `+80 Ember / +120 XP` |
| 已结束 | 卡片降透明度 + 「已结束」，不可点 |

**边界**

1. **跨时区**：切周以本地周一 00:00 为准；改时区不追溯已发奖励
2. **离线完成**：本地判定 → 联网补写；同一周不重复发奖
3. **改系统时间刷奖励**：判定用 `serverTimestamp`，本地时钟只用于展示
4. **好友被删**：任务仍可换人完成，不因关系变化判失败

**验收标准**

1. 周一 00:00 后首启出现新挑战，`weekKey` 与本地日期一致
2. 3/3 后 bonus 只发一次（杀进程重进、换设备登录均不重复）
3. 周日 23:59 未完成 → 周一自动消失；已完成任务的奖励保留
4. 同一好友一天两次通话只计 1 次

**埋点**：`challenge_view` / `challenge_task_complete` / `challenge_complete` / `challenge_expire`（带 `themeId`、完成数、耗时）

---

#### 13.5.2 连击加成（Streak Multiplier）

**倍数表**（与 §6.2 一致，本节补「作用于什么」）

| 连击天数 | 倍数 |
|---|---|
| 1–6 | ×1.0 |
| 7–29 | ×1.5 |
| 30+ | ×2.0 |

**作用范围（关键，防止通胀）**

| 奖励来源 | 是否乘倍数 |
|---|---|
| `daily` 任务的 Ember / XP | ✅ 是 |
| `weekly` / `monthly` 任务 | ❌ 否 |
| 挑战赛 bonus（§13.5.1） | ❌ 否 |
| 成就 / 徽章奖励 | ❌ 否 |
| Bond 里程碑（§13.5.5） | ❌ 否 |

- 取整：**先乘后向下取整**，最小 1
- 例：base 10 Ember、×1.5 → 15；base 15、×1.5 → 22（不是 23）

**判定**

1. 「今天算完成」= 当天至少 1 个 `daily` 任务通过 §4.4 八步判定
2. 以用户本地日期为准（`lastDailyQualifiedDate` 存 `YYYY-MM-DD` 字符串，避免 UTC 偏移差一天）
3. 断签：当天 23:59 前无有效 daily → 次日 `streakCurrent = 1`
4. **不扣 Ember、不降级、不锁功能**（§1.6「只庆祝不惩罚」）
5. 补签：v1.1 **不做**

**展示**

| 位置 | 文案 |
|---|---|
| 首页连击 chip | `🔥 12 天 · ×1.5` |
| 任务卡奖励 | `+10 ~~10~~ → +15 Ember`（显示加成后实发值） |
| 断签后首启 | 「连击重新开始，今天一通电话就能接上」 |

**数据**

```
apps/reachly/users/{uid}/stats
  streakCurrent, streakLongest, lastDailyQualifiedDate, timezone
```

**边界**

1. 跨时区旅行：按本地日期判定，不回退连击
2. 一天内多次完成：只记录一次 `lastDailyQualifiedDate`
3. 离线完成：本地先记，联网补写；同一天不会因为补写再次 +1
4. 文案里的天数与倍数必须同源计算，避免「显示 ×1.5、实发 ×1.0」

**验收标准**

1. 第 7 天完成 daily → 实发 = `floor(base × 1.5)`；第 30 天 ×2
2. 断签次日 → ×1.0，`streakLongest` 不变
3. 改手机时区不产生「一天领两次加成」
4. 成就/周任务/里程碑奖励**不**被乘

**埋点**：`streak_qualified` / `streak_broken` / `streak_multiplier_applied`（带天数、倍数、base、实发）

---

#### 13.5.3 个人空间装扮商店（Ember Shop）

**定位**：Ember 的**唯一消耗出口**（§6.2）。v1.1 只做外观，不做功能性付费。

**首批商品（12 件）**

| slot | 商品 | 价格（Ember） | 解锁 |
|---|---|---|---|
| `theme` 主题壁纸 | 晨雾、夜航、暖木、雪原 | 600–1200 | Lv1；雪原 Lv10 限定 |
| `callFrame` 通话挂件 | 四款边框光效 | 400–900 | Lv5 起 |
| `avatarFrame` 头像框 | 三款 | 300–600 | Lv1 起 |
| `nameColor` 名字颜色 | 6 色打包 | 500 | Lv8 起 |

**定价锚点**（必须成立，否则经济闭环断裂）

- 日常任务日入 ≈ 10–25 Ember（§4.2）；周任务 40–60
- 一件 600 的壁纸 ≈ **3–4 周**的正常使用
- 首件建议 300（头像框）：让新人在第 1–2 周就能买到第一样东西

**规则**

| 项 | 规则 |
|---|---|
| 货币 | 仅 Ember；**v1.1 不支持现金购买**（涉及现金必须走 IAP，见 §11.1） |
| 买断 | 一次购买永久拥有；不做租赁、不做订阅式外观 |
| 装备 | 每个 slot 同时装备 1 件，同类可随时换 |
| 退款 | 不支持；购买前二次确认 |
| 交易 | 不可赠送、不可转卖（§6.2） |
| 余额不足 | 置灰 + 「还差 120 Ember」+ 去赚取的入口 |

**购买流程（必须原子）**

1. 点商品 → 预览（大图、价格、当前余额）
2. 二次确认「花费 600 Ember 购买？」
3. **单事务**：`ember -= price` 且 `inventory += itemId`（Firestore transaction）
4. 成功 → 庆祝动效 + 「立即装备」

**数据**

```
apps/reachly/shop_items/{itemId}
  slot, nameKey, priceEmber, minLevel, rarity, assetPath, active
apps/reachly/users/{uid}/inventory/{itemId}
  purchasedAt, source(ember)
apps/reachly/users/{uid}/profile
  equipped{theme, callFrame, avatarFrame, nameColor}
```

**边界**

1. **离线可购买（实现已按此调整）**：余额是本地权威（SharedPreferences 为唯一读源），
   离线购买不会产生「本地扣了云端没扣」的分叉；反过来禁止离线购买，会让一个
   纯本地优先的 App 在飞机/地铁上突然失去唯一消费出口。防丢件的措施改为
   **先写库存再扣余额**：两步之间中断最多白送一件，绝不出现「付了钱没东西」。
2. 重复购买：已拥有 → 按钮变「已拥有 / 装备」
3. 商品下架：已购仍可用，未购从列表移除
4. 等级不足：显示 `Lv8 解锁`，不可点
5. 云端余额被其他设备改动：以事务读到的余额为准，不足则失败并刷新余额

**验收标准**

1. 余额 599 买 600 → 拦截并提示差额
2. 购买中断网 → 不扣 Ember、不发货（事务回滚）
3. 已购商品重启后仍在，装备状态保持
4. 连点两次购买 → 只扣一次（幂等）

**埋点**：`shop_view` / `shop_item_view` / `shop_purchase_start` / `shop_purchase_success` / `shop_purchase_fail`（带 reason：`balance` / `offline` / `owned` / `level`）

---

#### 13.5.4 预约任务（Scheduled Call）

**要解决的问题**：§14 风险表第一条——**没有远程推送时，被叫不可达**。预约把「突然打给你」变成「我们说好了」。

**规则**

| 项 | 规则 |
|---|---|
| 提前量 | 至少 30 分钟，最多 30 天 |
| 数量 | 每人同时最多 3 个未完成预约 |
| 频率 | 同一对好友每天最多 1 个预约 |
| 确认 | 发起方创建 → 对方 24h 内接受/拒绝，超时自动 `expired` |
| 取消 | 双方都可取消；30 分钟内取消可选填原因（不强制） |
| 到期 | 开始 +15 分钟未接通 → `missed`，不惩罚、不扣分 |
| 与任务关系 | **不绑定**具体任务；通话达标后照常计任务（避免「约了才算」的压力） |

**提醒（v1.1 无 FCM，全部本地通知）**

| 时点 | 接收方 | 文案 |
|---|---|---|
| T-60min | 双方 | 「20:00 和 Alex 的通话，一小时后」 |
| T-10min | 双方 | 「十分钟后开始」 |
| T0 | 双方 | 「现在可以开始了」+ 一键进入 |

- 用客户端 `zonedSchedule` 排程；**接受预约时**在被邀方设备排程（只有他点了接受才知道这件事）
- 事务性提醒**不计入** §4.3 的「每日 ≤2 条」营销上限，但每次预约最多 3 条

**状态机**

```
pending ──接受──▶ accepted ──接通──▶ completed
   │                  ├──超时15min──▶ missed
   │                  └──取消──────▶ cancelled
   ├──拒绝──▶ declined
   └──24h 无响应──▶ expired
```

**数据**

```
apps/reachly/appointments/{id}
  creatorUid, inviteeUid, startAtUtc, durationMin(15|30|60),
  status, creatorTz, respondedAt, cancelledBy, note?
```

- **存 UTC**，另存 `creatorTz`；展示按各自本地时区换算
- 跨夏令时：以 UTC 为准换算（避免「夏令时那天差一小时」）

**UI**

| 位置 | 内容 |
|---|---|
| 好友详情 | 「约定通话」→ 日期时间选择 → 确认 |
| 首页 | `今天 20:00 · Alex`（T-60 进入「即将开始」区） |
| 通知点击 | 直达通话准备页（带 `friendId` + `appointmentId`） |
| 待确认 | 被邀方首页顶部横幅：接受 / 婉拒 |

**边界**

1. 双方时区不同：显示对方本地时间（「他那边的 21:00」）
2. 预约后改时区：UTC 不变，展示随之变化
3. 对方注销/被拉黑：预约自动取消并通知发起方
4. 同一时段多个预约：允许，首页只高亮最近一个
5. 设备重装：接受的预约从云端拉回并重新排程本地通知

**验收标准**

1. 对方 24h 未响应 → 自动 `expired`，双方列表移除
2. 接受后两台设备各收到 T-60/T-10/T0 三条通知，且不重复
3. 开始 +15 分钟未接通 → `missed`，不产生任务与连击记录
4. 跨时区（LA ↔ Berlin）显示时间正确
5. 预约期间关闭通知权限 → 首页仍有可见倒计时（不依赖通知）

**埋点**：`appointment_create` / `appointment_accept` / `appointment_decline` / `appointment_cancel` / `appointment_missed` / `appointment_call_start`（带 `leadTimeMin`、`durationMin`）

---

#### 13.5.5 关系档案升级（Bond 里程碑卡片）

**现状**：§3.2 / §3.4 已有 Bond Score（0–1000）与基础档案（总次数、总时长、首次通话日）。
v1.1 把它做成**可收藏的卡片墙**——这是产品的情绪落点，也是「不靠信息流也能被截图传播」的素材来源。

**里程碑清单（每对好友各算一套，共 10 张）**

| # | 卡片 | 条件 | 奖励（Ember） |
|---|---|---|---|
| 1 | 初次通话 | 第 1 通 | 20 |
| 2 | 十次陪伴 | 10 通 | 50 |
| 3 | 五十次 | 50 通 | 150 |
| 4 | 一百次 | 100 通 | 300 |
| 5 | 十小时 | 累计 10h | 100 |
| 6 | 五十小时 | 累计 50h | 250 |
| 7 | 连续 4 周 | 与该好友连续 4 周有通话 | 120 |
| 8 | 连续 12 周 | 连续 12 周 | 300 |
| 9 | 一周年 | 首次通话满 365 天且仍有通话 | 365 |
| 10 | 灵魂纽带 | Bond Score 达 1000 | 500 |

**规则**

- 每对好友独立计算：**同一张卡对不同好友各解锁一次**（这是关系叙事，不是账号级成就）
- 只增不减：已解锁永久保留，关系冷却不回收
- 解锁即发奖，**不**受连击倍数影响（§13.5.2）
- 可「置顶」1 张展示在好友详情顶部

**展示**

| 位置 | 内容 |
|---|---|
| 好友详情 ▸ Bond | 横向卡片流：已解锁显示日期 + 当时快照；未解锁显示剪影 + 进度（`63/100`） |
| 解锁瞬间 | 卡片翻转 + 光效（复用徽章解锁动效） |
| 个人页 | `关系里程碑 12 张`（汇总所有好友） |
| 分享 | v1.2 出图；v1.1 仅站内展示 |

**数据（本地优先，云端只做备份）**

```
users/{uid}/bond_milestones/{friendUid}
  unlocked: [{id, at, snapshot{calls, minutes, weeks}}], pinnedId
```

- **从通话记录派生**：通话结算后重算，不为里程碑单独写放大
- 幂等键 `(pairId, milestoneId)`：重复结算不重复发奖

**边界**

1. 删除好友：卡片随关系归档保留在本地；重新加回**不**重复解锁
2. 对方注销：卡片变灰但保留（纪念属性），不再增长
3. 数据损坏：可从 `call_records` 全量重建，无需人工干预
4. 跨设备：以云端快照为准，本地合并取「已解锁并集」

**验收标准**

1. 第 10 通电话结算后立即解锁「十次陪伴」并到账 50 Ember（仅一次）
2. 断网结算 → 联网后补解锁，奖励不重复
3. 卡片按解锁时间排序，置顶生效且跨设备同步
4. 删除好友再加回 → 已解锁卡片仍显示，不二次发奖

**埋点**：`bond_milestone_unlock`（`milestoneId`、`friendId`、`daysSinceFirstCall`）/ `bond_card_view` / `bond_pin`

---

#### 13.5.6 版本边界（明确不做）

| 不做 | 原因 |
|---|---|
| 挑战赛排行榜 / 好友对比 | §1.6 不做社交比较；1v1 产品的价值是亲密，不是竞技 |
| 用现金买 Ember 或外观 | 涉及现金必须走 IAP（§11.1 3.1.1）；留给 v1.2 订阅统一处理 |
| 补签 / 连击保护道具 | 会把「连击」变成付费点，违背「只庆祝不惩罚」 |
| 预约的远程推送 | v1.1 无 Cloud Functions / FCM；本地通知 + 前台监听替代 |
| 外观的交易与赠送 | §6.2 合规与防刷要求 |
| 里程碑出图分享 | 需要图片渲染与分享链路，放 v1.2 |

---

## 14. 风险与对策

| 风险 | 等级 | 对策 |
|---|---|---|
| 任务机械化：用户为奖励而挂机/刷时长 | 高 | 客户端判定 + Firestore 规则约束（质量+双向+摄像头）+ 频控计数 + 单次计次上限（防作弊等级为中，见 tech-architecture-spec §7） |
| 通知疲劳 → 卸载 | 高 | 默认 ≤2 条/日、勿扰时段、可全关；提醒与营销分离 |
| 冷启动被叫不可达（无远程推送） | 中 | 产品依赖预约式通话（预约任务 + 双方提醒）；前台 Firestore 监听；未来补 Functions + FCM |
| 社交压力（被任务绑架） | 中 | 只加分不扣分、错过不惩罚、连击断了温和重启 |
| 冷启动：没有好友则无任务可做 | 中 | 注册引导"添加 3 位好友"激励（新手成就）；邀请双方同得奖励 |
| 通话质量差（欧美跨洋场景） | 中 | Agora 多区节点、自动降码率、语音优先切换（SDK 内置） |
| 合规变化（GDPR/儿童保护收紧） | 中 | 数据最小化默认、法务评审节点、青少年模式默认开启 |
| 竞品抄袭激励模式 | 低-中 | 以关系档案与 Bond 生态建立切换成本；持续迭代激励内容 |
| 商业回报慢 | 中 | 订阅前置（v1.2），先用免费模式验证核心指标再商业化 |

---

## 15. 参考资料与数据来源

| 数据/事实 | 来源 | 年份 |
|---|---|---|
| 美国成年人日均手机使用约 5 小时 1 分钟 | Reviews.org（转引自 shiftyourphone.com 汇总） | 2025 |
| 美国用户日均查看手机约 142 次 | cursedscreen.com 多源汇总 | 2026 |
| Gen Z 日均手机使用 6 小时 27 分钟 | Harmony Healthcare IT 对 1001 名美国人调查（NCHStats 汇总） | 2024.12 |
| 全球视频会议市场 2025 约 186.4 亿美元、北美占 39.27%、2034 年 374.5 亿美元（CAGR 7.9%） | Fortune Business Insights | 2026 报告 |
| 欧洲视频会议市场约占全球 25%-27.6% | Straits Research / Dataintelo | 2025-2026 |
| 用户平均每周约 5.4 次视频通话 | TechKV（调研口径汇总） | 2025 |

> 数据用途说明：以上数据仅作背景支撑（市场机会论证），非核心设计依据；产品机制、数值配置均为设计建议，需在评审与实测中调整。

---

## 16. 上架资料包（App Store Listing Kit）

> **本文所有文案均以工程实际实现为准，不采用前文 PRD 的规划描述。**
> 依据是 App Store 的硬规矩：**描述与实物不符属 Guideline 2.3.1，是高频拒审原因。**
> 前文第 1–15 章是设计意图，本章是**可提交的事实**。两者不一致处已在 §16.14 逐条列出。

### 16.0 ⚠️ 提交前必须先解决的三件事

按严重程度排列。**前两条不解决，提交必被拒或根本没有意义。**

| # | 问题 | 证据 | 处理 |
|---|---|---|---|
| **P0-1** | **测试登录通道仍是开启状态** | `lib/core/services/email_auth.dart:32` → `kEnableEmailLogin = true`；登录页据此渲染出 `Sign in with email` 入口，弹层里写着 `Create a test account` / `For two-device testing only` | 改为 `false`。**App 里出现测试专用入口与文案是明确拒审项**，且它同时是一个绕过 Apple 登录的第二登录方式 |
| **P0-2** | **隐私政策 / 支持邮箱当前不可达** | `reachly.app` 的 MX 记录为 `localhost`（邮件不投递）；`https://reachly.app/` HTTPS 连接失败（HTTP 000）；`add_friend_page.dart` 还有 `https://reachly.app/i/<code>` 邀请链接 | 必须提供**真实可用**的隐私政策 URL 与支持邮箱。App Store 会实际访问这两个地址 |
| **P0-3** | **年龄分级问卷未按新制填写** | 第 11.1 节写的是「12+ / 17+」，**这两个档位已于 2025 年被 Apple 取消** | 按 §16.8 的新五级制填写。未完成新版问卷的 App **无法提交任何新版本** |

---

### 16.1 基础配置速查表

| 字段 | 值 | 来源 / 备注 |
|---|---|---|
| Bundle ID | `com.reachly.app` | `ios/Runner.xcodeproj/project.pbxproj` |
| 显示名（CFBundleDisplayName） | `Reachly` | `ios/Runner/Info.plist` |
| 版本号 | `1.0.0+1` | `pubspec.yaml`（提交时 build 号需 ≥ 已上传的最大值） |
| 主类别 | **Lifestyle** | 按内容属性：这是习惯养成 / 关系维护工具，不是通话工具 |
| 次类别 | **Social Networking** | 承接「和谁聊」的使用场景 |
| 价格 | 免费（Free） | 无内购、无订阅，见 §16.3 |
| 内购 | **无** | 全工程无 `in_app_purchase` / StoreKit；Ember 不可用钱买 |
| 设备支持 | iPhone 为主；iPad 未适配（第 13.2 节列为 v1.1） | 提交时不要宣称 iPad 优化 |
| 语言 | 英语（美国）单语 | 全工程 UI 字符串均为英文，无本地化文件 |

> 类别选择说明：**不要选 Entertainment**。前文第 1.3 节把它定位为「反沉溺的社交健康工具」，
> 而 Entertainment 会把产品送进「休闲内容」流量池，与「帮你放下手机去打电话」的调性直接冲突。

---

### 16.2 App Name（30 字符上限）

**主名称（推荐）**

```
Reachly
```

7 字符。留出的余量不要用来堆关键词 —— App Name 堆词是拉低过审率的行为之一。

**备选（若需在名称内带上品类词，提高搜索命中）**

```
Reachly: Call Your Friends
```

26 字符。`Name: Concept` 单概念词结构，是 Apple 容忍的安全写法。

> ⚠️ 产品名在本文档第 1 页标注为「暂定名」。**提交前必须完成商标检索与 `reachly.app` 域名归属确认**（见 P0-2）——
> 域名不在手里的话，这个名称实际上也用不了。

---

### 16.3 Subtitle（30 字符上限）

副标题的搜索权重仅次于名称，所以它承担**核心差异点**，而不是重复品类词。

**主副标题（推荐）**

```
Daily call quests & streaks
```

27 字符。同时给出品类（call）、机制（quests）与留存钩子（streaks）——
这三样正是与「又一个聊天工具」的分界。

**备选 A（偏向搜索量，牺牲差异性）**

```
Stay in touch with real calls
```

29 字符。主打了 `stay in touch` 这个高搜索量词组，但读起来像一个通用提醒工具。

**备选 B（偏向情感钩子）**

```
Catch up with the friends you miss
```

34 字符，**超限**，需压缩为 `Catch up with friends daily`（27）。

> 取舍建议：**先用推荐版**。副标题里已经含 `call` / `daily` / `streaks`，
> 三个词都进了索引，搜索覆盖并不差；而差异性能直接影响转化率。

---

### 16.4 Promotional Text（170 字符上限，可随时改无需重审）

这是唯一能**在不重新提审的情况下更新**的字段，用来承载阶段性信息。

**首发版**

```
One small mission a day: call someone you actually miss. Reachly turns "we should catch up" into a real call — quests, streaks and badges that reward showing up.
```

**可直接替换的备用（用于换季 / 榜单冲刺）**

```
No feed. No doomscrolling. Just one call a day with someone you love talking to. Reachly keeps score so staying in touch stops being a thing you mean to do.
```

**节日版（用于节假日前后）**

```
The holidays are when "we should catch up" gets said the most. Pick a friend, make the call, keep the streak — Reachly makes it the easy option.
```

---

### 16.5 Description（4000 字符上限）

> 前 3 行（约 150 字符）决定用户在折叠前是否继续读，必须自带完整钩子。

```
Turn "we should catch up" into an actual call.

Reachly gives you one small mission a day: call someone you actually miss — and makes it worth your while.

No feed. No doomscrolling. No strangers.

HOW IT WORKS
1. Get your quest for the day — a quick 5-minute hello, a proper catch-up, or a longer call.
2. Pick a friend and call them right here in the app. Voice or video. You will both need Reachly open.
3. The quest completes when the call really happens. You earn Ember and XP.
4. Keep showing up: your streak grows, badges unlock and your friendships level up.

WHY IT IS DIFFERENT
Most apps are built to keep you on the screen. Reachly is built to get you off it and onto a call with one person — then out of the way.

- No public feed, no posts, no follower counts.
- Badges cannot be bought. You cannot pay your way to one.
- Calls are 1-to-1 only, and connections are made by exchanging a private invite code. There is no way for someone you do not know to reach you.
- We never record your calls. No audio, no video, ever.

WHAT IS INSIDE
- 10 quest types across daily, weekly and monthly challenges
- 22 badges to unlock — including one that nobody has found yet
- 5 friendship levels per friend, from Acquaintance all the way to Soul Bond
- 5 level tiers: Bronze, Silver, Gold, Platinum and Diamond
- Streak bonuses: 1.5x rewards from day 7, 2x from day 30
- Reminders you control, capped at 2 a day, with Do Not Disturb from 11pm to 7am

QUESTS THAT RESPECT THE CALL
A quest only counts if the call was real. Reachly checks that the call actually connected, ran close to its intended length, and that the audio stayed on. For video quests your camera needs to be on for most of the call. There is also a limit on how often the same pair can earn from the same quest. Hanging up on a silent call will not get you there — that is the whole point.

FREE, AND NO CATCH
Reachly is free to use. There is nothing to buy inside the app, and Ember cannot be purchased with money.

YOUR CALLS STAY YOURS
- Calls are never recorded or stored.
- We do not read your contacts.
- We do not collect your location.
- We do not track you across other apps or websites.
- No ads, ever.
- Delete your account and everything in it, at any time, from Settings.

A NOTE ON AGE
Reachly is intended for people 13 and older.

REACHLY IS NOT AN EMERGENCY SERVICE
You cannot use Reachly to reach emergency services. If you need help in an emergency, use your phone app or your local emergency number.

Questions, or something not working? Write to us at support@reachly.app — we read every message.
```

**写作依据（逐条对得上代码）**

| 文案里的说法 | 代码依据 |
|---|---|
| 10 quest types | `assets/config/tasks.json` → `quests` 共 10 条 |
| 22 badges, one unfound | `achievements.json` → 22 条，其中 `hidden: true` 1 条（`lucky_7`） |
| 5 friendship levels | `BondLevel` 枚举 5 项（acquaintance → soulBond） |
| 5 level tiers | `achievements.json` → `levels.tiers`（bronze/silver/gold/platinum/diamond） |
| 1.5x from day 7, 2x from day 30 | `reward_rules.streak_multiplier` = `{gte_7: 1.5, gte_30: 2.0}` |
| capped at 2 a day, DND 11pm–7am | `push_rules.default_daily_push_limit` / `do_not_disturb` |
| camera on for most of the call | `anti_cheat_rules.camera_on_ratio_min` = `0.5` |
| same pair limit | `anti_cheat_rules.same_pair_daily_limit` = `2` |
| 13 and older | `age_gate_page.dart` + 用户协议第 2 节 |

> ⚠️ **第 2 步里的「You will both need Reachly open」不要删。**
> 工程没有集成 `firebase_messaging`，**没有远程推送**：对方 App 没在运行时，是收不到来电提醒的。
> 不写这一句，用户会以为它像电话一样能响铃，进而给出「根本打不通」的一星评价。
> 这是产品事实，不是文案问题（第 14 章「冷启动被叫不可达」风险条已承认此事）。

---

### 16.6 Keywords（100 字符上限）

英文逗号分隔，**逗号后不加空格**（空格计入长度且不参与索引）；不重复 App Name 与 Subtitle 里已有的词。

```
stayintouch,catchup,friendship,reminder,habit,voicecall,videocall,keepintouch,reconnect,checkin,talk
```

| 项 | 值 |
|---|---|
| 字符数 | **100 / 100** |
| 已排除 | `reachly`（名称）、`call` / `daily` / `quests` / `streaks`（副标题已含，重复即浪费） |

> 字符数由 `reachly_app/tool/check_listing_lengths.py` 校验。
> **不要手数** —— 本项目实测：手数这一版时得出 100，脚本量出 101。
> 改任何字段后都要重跑那个脚本。

> **备选方向**（若抓取数据显示自然量不足）：
> 该品类的高意图词还有 `friendship`（已含）、`loneliness`、`social anxiety`、`phone anxiety`、`facetime`。
> 其中 `facetime` 属他人在先商标，**不要用**；`loneliness` / `phone anxiety` 能带来真实需求人群，
> 可用它们替换 `voicecall` / `videocall`（这两个词与副标题的 `call` 高度重叠）。

---

### 16.7 What's New（4000 字符上限，v1.0 首版）

```
Welcome to Reachly.

This is our first release, and it does one thing: it helps you actually call the people you keep meaning to call.

- Daily, weekly and monthly quests, with real call verification
- 22 badges to unlock, including one secret
- Friendship levels for every connection
- Voice and video calls, 1-to-1
- Streaks with bonus rewards
- Gentle reminders you control, with Do Not Disturb

We would love to hear what works and what does not: support@reachly.app
```

---

### 16.8 年龄分级（★ 2025 新五级制）

**Apple 已取消 12+ 与 17+，现行为 4+ / 9+ / 13+ / 16+ / 18+ 五档**
（2025 年随 iOS 26 上线；配套的新版问卷设有提交截止日 2026-01-31，**逾期未填的 App 无法提交新版本**）。
前文第 11.1 节写的「建议 12+ 或 17+」已失效，必须改。

**目标分级：13+**

| 问卷项 | 填写 | 依据 |
|---|---|---|
| 暴力 / 血腥 | 无 | 无此类内容 |
| 性内容 / 裸露 | 无 | 无此类内容；**但实时视频通话本身不设内容过滤**，见下方说明 |
| 粗俗语言 | 无 | 无 |
| 酒精 / 烟草 / 毒品 | 无 | 无 |
| 恐怖 / 惊悚主题 | 无 | 无 |
| 赌博（含模拟） | 无 | 无 |
| 医疗 / 健康主题 | 无 | 产品只做通话习惯，不给任何健康建议 |
| 不受限制的网络访问 | **否** | 不内嵌浏览器，仅用系统能力打开固定链接 |
| 用户生成内容（UGC） | **是** | 昵称与头像对已连接好友可见，双方可互相举报、拉黑 |
| 是否有举报机制 | 是 | `report_page.dart` |
| 是否有拉黑机制 | 是 | `blocked_accounts_page.dart` |
| 是否有广告 | **否** | 全工程无广告 / 归因 SDK |

**两点必须想清楚再填：**

1. **UGC 填「是」是诚实的，也是安全的。** 范围极小（仅昵称 + 头像 + 一对一实时通话，且只对互加好友可见），
   且举报与拉黑都已实现，满足 1.2 的三件套要求。填「否」反而是错的 ——
   你的头像确实对他人可见。
2. **实时视频通话没有自动内容过滤**，这是唯一可能把分级推高的因素。
   如果 Apple 最终给出 **16+**，请注意：**这与 App 内的 13+ 年龄门不一致**。
   二者必须统一 —— 要么把 App 内年龄门提到 16+，要么在 ASC 里说明并接受 16+。
   **不要一边拿着 16+ 分级、一边在 App 里放 13+ 的人进来。**

> 可选加分项：接入 Apple 的 `Declared Age Range API`，让家长共享的年龄区间直接驱动 App 内体验。
> 这属于增强，不是准入条件。

---

### 16.9 App Privacy（隐私营养标签）

**逐项按工程实际勾选。多勾等于自曝，少勾等于 5.1.1 风险。**

| 数据类别 | 是否收集 | 用途 | 是否关联到用户 |
|---|---|---|---|
| Contact Info → Name | 是 | App Functionality | 关联 |
| Contact Info → Email Address | 是（选用 Apple 登录并同意共享时） | App Functionality | 关联 |
| User Content → Photos or Videos | 是（用户上传的头像） | App Functionality | 关联 |
| User Content → Other User Content | 是（通话记录：对象 / 时间 / 时长 / 类型） | App Functionality | 关联 |
| Identifiers → User ID | 是（Firebase Auth uid） | App Functionality | 关联 |
| Usage Data → Product Interaction | 是（任务进度、连击、成就、等级） | App Functionality | 关联 |
| **Location** | **否** | — | — |
| **Contacts** | **否** | — | — |
| **Health & Fitness** | **否** | — | — |
| **Financial Info** | **否**（无内购） | — | — |
| **Purchases** | **否** | — | — |
| **Browsing History** | **否** | — | — |
| **Diagnostics / Usage Data → Advertising Data** | **否** | — | — |
| **追踪（Tracking）** | **否 → 无需 ATT** | — | — |

**关键判断依据（都来自代码，不是来自文档）**

| 判断 | 依据 |
|---|---|
| 不收集 Diagnostics | pubspec 无 `firebase_analytics` / `crashlytics` / 任何崩溃上报 SDK |
| 不追踪、无需 ATT | 无 IDFA / 归因 SDK；`NSUserTrackingUsageDescription` 明确写着不追踪 |
| 不收集 Contacts | 无通讯录依赖；`Info.plist` 无 `NSContactsUsageDescription` |
| 无 Purchases | 全工程无 `in_app_purchase` |
| 有 User ID | `FirebaseAuth` + `users/{uid}` |

**第三方处理者**（须在隐私政策里逐一披露，已落）：
Apple（Sign in with Apple）、Google Firebase（Auth + Firestore，服务器在美国）、Agora（实时音视频承载）、Cloudinary（头像托管）、Unsplash（登录页插画图片来源，见 §16.14 第 6 条）。

---

### 16.10 审核备注（Review Notes，英文，四段式）

```
POSITIONING
Reachly is a 1-to-1 calling app for staying in touch with friends you already have. It is not a dating app, not a public social network, and not an emergency service. There is no public feed, no profile discovery and no advertising. Connections are made only by exchanging a personal invite code, so a user cannot be contacted by someone they do not know.

ACCESS
An account is not required to move through the app's main screens. To test a real call end to end, tap "Continue with Apple", then add the second demo account using the invite code in the Review Information section (a second device or a second Apple ID is needed to complete a call, because calling is 1-to-1).

PREMIUM CONTENT
There is no paid content in Reachly. The app contains no in-app purchases and no subscriptions. Ember and XP are earned only by completing calls and cannot be bought, traded or redeemed for money.

CONTENT RIGHTS AND DATA
All artwork, icons and badge illustrations are original to this app. No third-party copyrighted material is included.
Calls are never recorded and no call audio or video is stored anywhere. Account data is stored with Google Firebase; live calls are carried by Agora. Full data practices: <PRIVACY POLICY URL>. Users can delete their account and all associated data from Settings → Delete my account. Reachly is intended for people 13 and older, as set out in the Terms of Service.
```

> ⚠️ 提交前必须补两处：`<PRIVACY POLICY URL>` 换成真实可用地址；「demo account 邀请码」需要你**实际创建一个测试账号并把它的邀请码填进去**。
> 审核员可能只用一个账号走流程，但**主动给出测试路径能显著降低 2.1 信息请求的概率**。

---

### 16.11 出口合规

| 项 | 选择 |
|---|---|
| 是否使用加密 | 是（标准 HTTPS / TLS） |
| 豁免 | **使用加密并符合豁免** —— App 仅使用操作系统提供的标准加密，未自研算法 |

> 勾选豁免后**不要**再向 BIS 提交自查报告。多交反而会拖慢审核。

---

### 16.12 截图规划

App Store 需要 6.9" 与 6.5" 两组（iPad 未适配则只需 iPhone）。

| # | 画面 | 文案叠层（英文） | 数据依据 |
|---|---|---|---|
| 1 | 今日任务卡 + Streak 火焰 | `One mission a day` | 首页 `today_page` |
| 2 | 任务面板（日 / 周 / 月） | `Daily, weekly and monthly quests` | `quests` 10 条模板 |
| 3 | 通话中界面 | `Voice or video, 1-to-1` | 通话页 |
| 4 | 奖励结算页（含连击加成卡） | `Streaks pay off` | `_StreakBonusCard` |
| 5 | 成就墙（22 枚彩色徽章） | `22 badges. Can you find the secret one?` | 上一轮生成的 22 张徽章图 |
| 6 | 好友列表 + Bond 等级 | `From Acquaintance to Soul Bond` | `BondLevel` |

**两条纪律：**
1. **截图里的界面必须与工程一致。** 前文第 7.3.2 节描述的通话界面（自身小窗可拖动、贴纸、视频开关）
   **已经不是现在的实现了** —— 上一轮按需求删掉了自视图、摄像头与扬声器开关，
   控制条现在只有**静音**与**挂断**两个按钮。截图要截**现在**的界面。
2. **不要放设计稿或原型图。** 必须来自真机运行的真实截图，否则属 2.3.1 描述不符。

---

### 16.13 上架自检清单

**🔴 P0 —— 不满足直接拒审**

- [ ] **`kEnableEmailLogin` 改为 `false`**（★ 当前为 `true`，见 §16.0 P0-1）
- [ ] **隐私政策 URL 真实可达**（★ 当前 `reachly.app` 不可达，见 §16.0 P0-2）
- [ ] **支持邮箱真实可收信**（★ 当前 MX = `localhost`，邮件不投递）
- [ ] App 内设置页有用户协议与隐私政策入口（✅ 已完成）
- [ ] 已集成 Sign in with Apple（✅）
- [ ] App 内可删除账号（✅ Settings → Delete my account）
- [ ] 年龄分级按新五级制填写完成，且与 App 内年龄门一致（见 §16.8）
- [ ] 隐私标签与工程实际一致，无多勾无少勾
- [ ] 无 `print()` 调试输出（✅ 当前 0 处）
- [ ] **无测试专用入口 / 按钮 / 文案**（❌ 当前登录页有「Sign in with email」+「Create a test account」）
- [ ] **无假数据 / 占位内容**：登录页插画用的两张 Unsplash 真人头像，
      容易被读成「这些是产品里的真实用户」，建议换成随包资源（见 §16.14 第 6 条）
- [ ] 告知的无内购与事实一致（ASC 里不要声明 In-App Purchases）

**🟡 P1 —— 影响过审效率与转化**

- [ ] 把测试账号的邀请码写进 Review Information
- [ ] 6 张截图按 §16.12 产出，且为真机截图
- [ ] 隐私政策里所有第三方处理者都已披露（✅ 含 Unsplash）
- [ ] `debugPrint` 共 89 处 —— 不构成拒审，但建议在 Release 下收敛，避免控制台噪音掩盖真问题
- [ ] 补一个「恢复购买」说明？**不适用** —— 本 App 无内购
- [ ] 确认 `.ipa` 的 build 号大于此前已上传的任意版本

**🟢 P2 —— 提审后跟进**

- [ ] 关注是否收到 Guideline 2.1 信息请求（新账号首次提审高频），备好 §16.10 的英文回复
- [ ] 上线后回填第 10 章的数据指标体系，用真实数据校准

---

### 16.14 ★ 本文档与工程实现不一致之处（必须同步修正）

**这一节是本轮最需要你确认的部分。** 前文多处描述的是**规划**，而清单写的必须是**现状**。
下面每一条都给了代码证据，建议按「处置」列直接改文档或改工程。

| # | 位置 | 文档说法 | 工程实际 | 处置 |
|---|---|---|---|---|
| 1 | §11.4 | 认证为 `Apple Sign-In / Google Sign-In / Email` | **只有 Apple**；`google_sign_in` 未引入；邮箱是测试通道且应当关闭 | 改文档为「Apple Sign-In（正式唯一入口）」。**不要在任何对客文案里提 Google / Email 登录** |
| 2 | §13.1 | 好友系统 = `邀请链接 + 通讯录 + 密友标签` | **完全没有通讯录能力**（无依赖、无权限声明） | 改文档。**且这一条与刚落地的隐私政策直接冲突** —— 政策写明「不读通讯录」，文档却宣称要读 |
| 3 | §12.1 / §12.2 | Plus 订阅 `$4.99/月`、`$29.99/年`，权益含无限周任务 / 高级装扮 / 年度报告 / 多设备 | **无任何内购**（无 `in_app_purchase`） | v1.0 上架**不得出现订阅字样**。§12 应标为「v1.2 规划」，并在清单里明确「当前无内购」 |
| 4 | §1 术语表 / §6.2 | Ember「可兑换装扮、主题、头像框」 | **Ember 只增不减**，全工程没有任何消费点；无装扮商店 | 改文档为「v1.0 仅累积与展示，消费点见 v1.1」。**清单里绝不能出现「用 Ember 换装扮」** |
| 5 | §6.2 | 「每周第 1 次完成周任务，10% 概率掉落幸运奖励」 | `reward_rules.weekly_lucky_reward_probability` 配了 0.1，但 `quest_judge.dart:169` 把 `luckyBonus` **硬编码为 `false`** | 未实现。改文档或补实现 |
| 6 | §11.2 | 「欧盟用户数据默认存 EU 区域（AWS eu-central-1 等）」 | 使用共享 Firebase 项目，**未做区域固定** | **与隐私政策冲突**（政策写「服务器在美国」）。必须改文档，否则两个对客文件互相矛盾 |
| 7 | §7.3.2 | 通话界面含「自身小窗（可拖动）、贴纸、切换语音、视频开关」 | 上一轮已按需求删除自视图、摄像头开关、扬声器开关；控制条只剩**静音 + 挂断** | 改文档。否则截图与实物不符 |
| 8 | §3.1 / §11.1 | 支撑层含 `推送与提醒 Push` | **无远程推送**（无 `firebase_messaging`），只有本地通知 | §14 风险表已承认；§3.1 图与 §11.1 需同步改口径 |
| 9 | §11.1 | 年龄分级「建议 12+ 或 17+」 | **档位已取消** | 按 §16.8 新五级制重写 |
| 10 | §6.3 / §11.3 | 青少年模式、监护人「通话时间预算」（二期） | 无实现 | 标为规划，勿在清单中出现 |
| 11 | §6.1 | 触发含「好友 30 天未聊 关系洞察」 | 无实现 | 同上 |
| 12 | 文档头 | 产品名为「暂定名」 | 清单、Bundle ID、隐私政策、用户协议**四处已统一使用 Reachly**；`reachly.app` 域名归属未确认 | 先确认域名与商标，再定名 |
| 13 | §6.4 / §3.2 | 关系里程碑 `bond_50`（Ride or Die）/ `bond_100`（Soul Bond）=「与同一好友累计通话 50/100 次」；Bond 等级含 Best Friend / Soul Bond | **此前不可达**：等级与成就的次数都从「本地通话历史」里数，而历史是 `take(30)` 的滚动窗口 ⇒ 计数上界 31 ⇒ 这两档等级与两枚成就**永远拿不到**；且历史里混着未通过判定的通话，门槛实际是「10 条记录」而非「10 次通话」 | **✅ 已改代码**（本轮）：新增独立的持久化计数 `Friend.totalCallCount`，只在判定通过时 +1，五档全部可达。文档无需改 |
| 14 | §3.2 | 「Bond Score（0-1000），由通话频次、时长、稳定性（连续周数）加权计算」 | 实现是**每次通过判定的通话 +2，无上限、无加权**，且仅用于好友列表排序、界面不展示（详情页展示的是通话次数与等级） | **待定**：若要按文档实现加权与 0-1000 上限，属于改玩法，需先定权重公式。当前不影响上架 |

**处置原则：以工程为准改文档。** 只有当某条不一致是「工程漏了」而不是「文档写早了」时，才反过来补代码 ——
第 2 条（通讯录）与第 6 条（数据驻留）属于必须**明确删掉**的规划，因为它们与已发布的隐私政策冲突；
第 13 条属于「工程漏了」，已在本轮补上代码。

---

## 附录：相关文件索引

| 文件 | 说明 |
|---|---|
| `docs/task-system-spec.md` | 任务系统完整规格（类型、周期、判定、数值表） |
| `docs/achievement-system-spec.md` | 成就系统完整规格（分类、徽章、数值表） |
| `docs/data-model-spec.md` | 核心数据模型完整定义（表、字段、枚举、关系） |
| `docs/tech-architecture-spec.md` | Flutter 客户端 + 后端 + RTC 技术细节 |
| `docs/ui-design-spec.md` | UI 设计说明书（27 个 MVP 页面、组件、提示词、设计→实现映射） |
| `config/tasks.json` | 任务模板机器可读配置 |
| `config/achievements.json` | 成就模板机器可读配置 |
| `config/data-models.json` | 数据模型机器可读定义 |
| `config/design-tokens.json` | 设计令牌机器可读配置（色板/字号/尺寸/动效） |
| `README.md` | 仓库入口与使用说明 |
| `docs/history/README.md` | 开发过程记录索引（历次诊断 / 修复 / 当轮测试方案 / 阶段文档） |
| `docs/history/用户协议与同意门_测试方案.md` | 用户协议 / 隐私政策落地与登录同意门的验收清单 |
| `代码全面审查报告.md` | 代码全面审查结论（55 项待办，含已修/未修状态与处理建议） |
| `reachly_app/lib/core/legal/legal_documents.dart` | 用户协议与隐私政策全文（**权威版本**，版本号在此定义） |

> **文档与代码冲突时的优先级**：`docs/` 下的设计文档描述**意图**，
> `reachly_app/` 下的代码描述**现状**。对客文案（App Store 清单、隐私政策、用户协议）
> **一律以代码为准** —— 见 §16.14。




