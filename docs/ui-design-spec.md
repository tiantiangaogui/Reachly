# Reachly UI 设计说明书 · MVP 简化版（UI Design Spec for Design Agent）

> **文档类型**：UI/UX 设计规格，供「设计类 Agent」据此输出设计图、供「开发类 Agent」据此还原实现
> **产品**：Reachly（暂定名，欧美市场 · iOS 首发 · Flutter）
> **版本**：v1.1（MVP 简化版）｜ 更新日期：2026-09-19
> **关联文件**：`config/design-tokens.json`（设计令牌）、`docs/product-design-spec.md`（产品机制，本文件的核对基准）、`config/tasks.json` / `config/achievements.json`（任务/成就权威数据）
> **设计基调**：温暖极简（Warm Minimalism）—— 暖色、呼吸感、反信息流审美
> **与产品说明书的一致性**：本文件所有文案/数值均以 `config/tasks.json`、`config/achievements.json` 与 `docs/product-design-spec.md` 为唯一来源；核对结论见「§9 一致性核验」。

---

## 0. 使用协议（设计 Agent 必读）

### 0.1 MVP 范围声明（简化说明）

本版本按产品说明书 §13.1 MVP 范围精简，**只保留核心闭环页面**：

```text
核心闭环：登录 → 今日任务 → 选择好友 → 视频通话 → 判定结算 → 奖励/连击 → 成就解锁 → 关系沉淀 → 触发下一次
```

**已裁掉的非核心页面**（延期到 v1.1+，见附录 B 延期清单）：Onboarding 后 2 屏（保留 1 屏欢迎）、独立周任务视图、独立月度挑战页、装扮商店、My Room、独立邀请弹窗、独立超时页、独立弱网页。被裁内容均已并入核心页面（作为状态或卡片），不丢失功能信息。

### 0.2 三层分工

| 层 | 文件 | 谁用 | 作用 |
|---|---|---|---|
| 视觉参考层 | 设计图（设计 Agent 输出） | 设计师/评审 | 确认风格、氛围、信息层级 |
| 规范层 | 本文件 + `config/design-tokens.json` | 设计 Agent / 开发 Agent | **权威**：颜色/字号/尺寸/文案/布局以规范为准 |
| 实现层 | Flutter 代码 | 开发 Agent | 按「§6 设计→实现映射」还原 |

**关键原则**：设计图是"视觉确认物"，不是"实现蓝图"。图像模型生成的设计图无法保证像素精确与文字准确——**所有可度量信息一律以 Tokens 与页面规格为准；设计图只做视觉确认。**

### 0.3 输出规格速查（详见 §5）

- 画布：**1179×2556 px**（iPhone 15 Pro @3x；设计坐标 393×852 pt）
- 主页面必须同时输出 **Light + Dark** 双版（P0）
- 命名：`{module}_{page}_{state}_{theme}.png`
- 图中文字：最多 3 个短英文词（标题级），其余一律灰色占位块
- 状态栏：简化绘制（"9:41" + 信号/Wi-Fi/电池）

---

## 1. 品牌与视觉方向

### 1.1 一句话视觉主张

> **像日落时分的阳台聊天：温暖、安静、有人气。** 不用信息流产品的冷色高饱和蓝紫，不制造"刷不完"的密度感。

### 1.2 视觉关键词

| 关键词 | 视觉转译 |
|---|---|
| Warm 温暖 | 主色 Ember Orange #FF7A45（琥珀/落日橙），大面积暖白底 |
| Authentic 真实 | 插画人物圆润、友好、无夸张表情；照片真实生活感 |
| Light 轻盈 | 4pt 网格大留白、卡片轻阴影、低信息密度 |
| Cozy 舒适 | 圆角 20pt 卡片、柔和渐变（琥珀→珊瑚）、奶油色背景 |
| Breathable 呼吸感 | 页面边距 20pt、卡片间距 16pt、行高 1.4 |

### 1.3 风格禁忌

- ❌ 冷蓝/紫高饱和渐变（TikTok/Instagram 即视感）
- ❌ 暗黑电竞霓虹、赛博朋克
- ❌ 高密度卡片网格、拥挤信息墙
- ❌ 玻璃拟态/重拟物（庆祝场景轻量光效除外）
- ❌ 表情包化插画、夸张五官

---

## 2. Design Tokens（设计令牌）

> **权威文件**：`config/design-tokens.json`。以下为"人话版"，数值以 JSON 为准。

### 2.1 色彩系统

**浅色模式（默认）**

| Token | 色值 | 用途 |
|---|---|---|
| primary | #FF7A45 | 主按钮、Ember 币、任务卡强调、Streak 火焰 |
| primary_soft | #FFE3D4 | 主色浅底（标签、选中态） |
| secondary | #7BA05B | 成功态、Bond Friend 级、完成对勾 |
| background | #F5F2EE | 页面底色（暖白） |
| surface | #FFFFFF | 卡片、弹窗、输入框 |
| ink | #2B2622 | 主文字 |
| ink_secondary | #6B645E | 次级文字 |
| ink_tertiary | #9A928A | 占位、禁用 |
| stroke | #E6E0D8 | 分割线、描边 |
| danger | #D64545 | 挂断、删除、举报 |
| streak_gradient | #FFB35C→#FF7A45→#F0453B | 连击火焰渐变 |

**暗色模式**：背景 #1C1A18 / 卡片 #262321 / 主文字 #F2EDE8 / 次级 #A89F96 / 主色提亮 #FF8A5C。

**Bond 等级色（5 档）**：Acquaintance 灰 #8A827A → Friend 绿 #7BA05B → Close Friend 琥珀 #F5A623 → Best Friend 珊瑚 #FF6B6B → Soul Bond 紫橙渐变 #A56BFF→#FF7A45。

### 2.2 字体

- SF Pro（Flutter 回退 Roboto）；数字/计时用 Tabular figures。
- 字号阶梯：display 34 / title1 28 / title2 22 / title3 20 / headline 17 / body 17 / subhead 15 / footnote 13 / caption 12 / caption2 11。
- 字重：regular / medium / semibold / bold；标题 semibold 以上。

### 2.3 间距与圆角

- 4pt 网格：4/8/12/16/20/24/32/40/48/64；页面边距 20pt、卡片内边距 20pt、卡片间距 16pt。
- 圆角：sm 12 / md 16 / lg 20（卡片）/ xl 28（弹窗）/ full 999（胶囊、头像）。

### 2.4 阴影与层级

- card：`0 8 24 rgba(43,38,34,0.10)`；elevated：`0 16 32 rgba(43,38,34,0.14)`。
- 层级：页面底 < 卡片 < 底部导航 < 弹窗 < 庆祝动效。

### 2.5 图标与插画

- 图标：线性圆角风格，描边 1.8pt，基准 24pt；SF Symbols（flame.fill / video.fill / rosette 等）。
- 插画：暖色扁平 + 柔和渐变、圆润有机形状、极简友好五官。
- 插画场景：欢迎页、空状态、奖励庆祝、成就解锁。

### 2.6 动效

| 场景 | 时长 | 说明 |
|---|---|---|
| 标准交互 | 300ms | easeOutCubic |
| 页面转场 | 400ms | 平滑推进 |
| 奖励庆祝 | ≤1200ms | 发光/粒子/徽章弹出，之后安静 |
| 连击火焰 | 持续 | 呼吸式微动 |

### 2.7 无障碍

- 对比度 ≥4.5:1；触控目标 ≥44pt；动态字体至 XXXL；VoiceOver 全量标注。

---

## 3. 核心组件规格（Component Spec）

| 组件 | 规格 | 状态 | 视觉要点 |
|---|---|---|---|
| **Bottom Tab Bar** | 高 49pt，5 Tab；中间 Call 凸起圆钮（直径 56pt） | normal | 图标+文字；选中主色，未选 ink_tertiary |
| **Quest Card 主卡** | 高 168pt，圆角 20 | pending / in_progress / completed | 左圆形主色浅底图标；标题 headline、时长/对象 footnote、奖励琥珀小字；右 [Call now] 主按钮；completed 态：绿勾 + "Today's quest complete!" |
| **Quest Row 副任务** | 高 96pt，圆角 16 | pending / completed | 图标 + 标题 + 时长 + 右侧小进度环 |
| **Friend Card** | 高 72pt，圆角 16 | online / available / offline | 头像 48pt + 状态点（绿=可聊/琥珀=可通话时段/灰=离线）+ 名字 + Bond 徽标 + 电话按钮 |
| **Streak Flame** | 高 32pt | active / at_risk / broken | 火焰渐变 + 天数；at_risk 加琥珀警示环 |
| **Bond Badge** | 高 22pt 胶囊 | 5 级 | 等级色底 + 白色等级名 |
| **Badge 徽章** | 直径 72pt | locked（灰+进度环）/ unlocked（彩）/ luminescent（流光） | 圆形，内嵌成就图标 |
| **Ember Coin** | 直径 20pt | — | 琥珀渐变圆币 + 火焰凹印 |
| **Level Ring** | 直径 64pt | — | 段位色进度环 + 中央等级数字 |
| **Primary Button** | 高 52pt，圆角 26 | default / pressed / disabled | 主色底白字；disabled 30% 灰 |
| **Call Controls** | 圆钮；普通 56pt、挂断 64pt | — | 静音 / 摄像头 / 切换语音 / 挂断（红）；半透明白或深色底 |
| **Avatar** | 直径 48pt | — | 圆头像 + 2pt 状态环 |
| **Empty State** | 高约 320pt | — | 插画 + 标题 + 说明 + 行动按钮 |
| **Snackbar** | 高 52pt，圆角 14 | — | 底部浮条 |
| **Progress Bar** | 高 6pt，圆角 3 | — | 轨道 stroke，填充主色/段位色 |

> MVP 裁剪：不设计贴纸按钮、装扮商店组件、Share 分享组件（P1 起再做）。

---

## 4. 页面设计（MVP 页面集，27 个页面）

> 使用方式：`STYLE_ANCHOR`（§7.2）+ 页面 `LAYOUT_PROMPT` + `OUTPUT_SPEC`（§7.4）拼装。
> 数值/文案来源：tasks.json / achievements.json / product-design-spec（详见 §9 核对表）。

### 4A. 认证（Auth，4 页）

#### p01_welcome · 欢迎（Welcome）
- 入口：冷启动。目的：一句话说清价值。
- 布局：顶部插画（40%：两人隔屏视频通话，中间连接心形）→ title1 "Turn 'we should catch up' into an actual call." → body 次级占位 → 底部 Primary "Get Started"。
- 状态：normal。
- LAYOUT_PROMPT:
```text
LAYOUT_p01: Full-screen iOS onboarding, warm off-white background (#F5F2EE), top 40% warm flat illustration of two young adults on opposite sides having a cozy video call with a soft glowing heart connecting their screens, rounded organic shapes, amber-orange gradient. Below: large dark-ink heading "Turn 'we should catch up'" then "into an actual call.", one muted secondary line as blurred placeholder. Bottom: full-width amber pill button (#FF7A45) with white text "Get Started". Generous whitespace, flat front view, calm cozy atmosphere.
```

#### p04_age_gate · 年龄门（Age Gate）
- 入口：注册前。目的：COPPA 合规（13 岁以下禁止）。
- 布局：居中品牌（火焰图标 + "Reachly"）→ title "How old are you?" → 大数字选择卡（13+）→ [Continue] → footnote 合规占位。
- 状态：normal / under_13_blocked（友好拒答）。
- LAYOUT_PROMPT:
```text
LAYOUT_p04: iOS age-gate, warm off-white background, centered small brand mark (flame icon + "Reachly" wordmark). Title "How old are you?". Large rounded white card with a vertical number picker (13-25, ink text). Full-width amber pill "Continue". Small muted legal footnote placeholder. Minimal, calm.
```

#### p05_sign_in · 登录（Sign In）
- 入口：注册/登录。目的：Apple / Google / Email 一键登录。
- 布局：顶部品牌 → title "Welcome" → 三个堆叠登录按钮（Apple 黑底 / Google 白底描边 / Email 主色浅底）→ footnote 隐私占位。
- 状态：normal / signing（按钮转圈）。
- LAYOUT_PROMPT:
```text
LAYOUT_p05: iOS sign-in, warm off-white background. Centered brand: flame icon + "Reachly". Heading "Welcome". Three stacked full-width buttons: black "Continue with Apple" (white apple icon), white outlined Google button, soft-amber "Continue with Email". Muted legal footnote placeholder. High-trust, calm.
```

#### p06_permissions · 权限请求（Permissions）
- 入口：首次任务生成后。目的：相机/麦克风/通知。
- 布局：插画（摄像头+麦克风）→ title "Make your first call" → 三个权限卡（Camera / Microphone / Notifications，状态点）→ Primary "Continue" + 次级 "Not now"。
- 状态：normal / denied_any。
- LAYOUT_PROMPT:
```text
LAYOUT_p06: iOS permission screen, warm off-white background. Top illustration: two rounded icons (camera, microphone) with amber/sage accents. Heading "Make your first call". Three stacked permission cards with icon, one-line description, status dot (blurred placeholder). Bottom amber pill "Continue" and plain "Not now". Calm, no pressure.
```

### 4B. 主框架（5 Tab，5 页）

#### p10_home_today · 今日首页（Today）★
- 入口：默认落地页。目的：今天打给谁、聊多久、拿什么，一眼可见。
- 布局（自顶向下）：状态栏 → 问候行（"Good morning, Sam" + Streak Flame "6" + 等级小徽标）→ 今日主任务卡（图标 / "Daily Hello" / "5 min · Any friend" / "+10 Ember +20 XP" / [Call now]）→ 副任务行（1-2 条，带进度环）→ "Friends to call" 3 张好友卡（状态点+名字+Bond 徽标+电话钮）→ 进度区卡（"Weekly 1/3" 进度条 + 月度挑战细进度条）→ Tab Bar。
- 状态：normal（未完成）/ completed（主卡绿勾+奖励位）/ empty（无好友/无任务，见 p70）。
- LAYOUT_PROMPT:
```text
LAYOUT_p10: iOS home screen "Today", warm off-white background (#F5F2EE), 4pt grid. Top row: left greeting "Good morning, Sam" (dark ink headline), right a small streak flame badge with number "6" and a tiny level chip. Below: one large white 20pt-radius quest card: circular amber-soft icon, title "Daily Hello", caption "5 min · Any friend", amber line "+10 Ember +20 XP", right-aligned amber pill "Call now". Then one compact side-quest row with small progress ring. Section label "Friends to call" followed by three white friend cards (72pt): 48pt round avatar, status dot (first green, second amber, third grey), name, small colored bond badge, right phone icon. Bottom: white progress card "Weekly 1/3" with thin amber progress bar and a slimmer monthly bar. Bottom tab bar with raised amber center call button. Soft shadows, generous whitespace, calm cozy.
```

#### p11_friends · 好友列表（Friends）
- 入口：Tab 2。目的：谁可聊、按 Bond 排序、添加。
- 布局：大标题 "Friends" + 右上 "+" → 分组段控（All / Close / Family）→ 好友卡列表（Bond 排序）→ Tab Bar。
- 状态：normal / empty（见 p70）。
- LAYOUT_PROMPT:
```text
LAYOUT_p11: iOS friends list, warm off-white background. Large bold title "Friends" with "+" top-right. Segmented control (All / Close / Family, second segment amber). Vertical list of 4-5 white friend cards sorted by bond: round avatar with status dot, name, colored bond badge (grey/green/amber/coral), right phone button. Bottom tab bar, center amber call button. Airy, soft shadows.
```

#### p12_call_center · 通话中心（Call Center）
- 入口：Tab 3（中间凸起）。目的：快速发起 + 最近回拨。
- 布局：大标题 "Calls" → 两个大圆钮（[Video call] 主色 / [Voice call] 次级色）→ "Recent" 列表（3-5 条：头像+名字+时长+时间+回拨图标）→ Tab Bar（中间高亮）。
- 状态：normal / empty。
- LAYOUT_PROMPT:
```text
LAYOUT_p12: iOS call center, warm off-white background. Large title "Calls". Row of two big round buttons: left amber "Video call" (video icon), right sage "Voice call" (phone icon). Section "Recent" with 4 white rows (avatar, name, duration, relative time, small replay icon). Bottom tab bar with center call button highlighted amber. Minimal, cozy.
```

#### p13_achievements · 成就墙（Achievements）
- 入口：Tab 4。目的：徽章、进度、隐藏成就。
- 布局：大标题 "Achievements" → 总进度卡（"12/22 unlocked" + 小进度条）→ 分类段控（All / Streak / Deep / Bond / Social / Moments）→ 3 列徽章网格（解锁彩 / 锁定灰+进度环 / 隐藏 "???"）→ Tab Bar。
- 状态：normal / hidden_unlocked。
- LAYOUT_PROMPT:
```text
LAYOUT_p13: iOS achievements wall, warm off-white background. Large title "Achievements". Thin summary card "12/22 unlocked" with small amber progress bar. Segmented control (All/Streak/Deep/Bond/Social/Moments). 3-column grid of 72pt circular badges: colorful unlocked (amber/sage/coral gradients), grey locked with thin progress ring, one card "???" as mystery placeholder. Bottom tab bar. Collectible, rewarding.
```

#### p14_profile · 我的（Profile）
- 入口：Tab 5。目的：等级/段位/Ember/徽章墙预览/设置。
- 布局：顶部个人卡（头像 72pt + 名字 + Level Ring "12" + "Level 12 · Silver"）→ Ember 余额卡（🔥 "1,240 Ember"，无商店入口）→ 徽章墙预览（横向 6 枚）→ 列表入口（Settings）→ Tab Bar。
- 状态：normal。
- LAYOUT_PROMPT:
```text
LAYOUT_p14: iOS profile, warm off-white background. Top white card: 72pt round avatar, name "Sam", level ring (60pt) showing "12" with silver accent, caption "Level 12 · Silver". White card with amber flame icon and "1,240 Ember" (no shop link in MVP). Horizontal row of 6 small badges (mixed color/grey). One list row "Settings" with chevron. Bottom tab bar. Personal, warm, collected.
```

### 4C. 好友与关系（2 页）

#### p20_friend_detail · 好友详情（Friend Profile）
- 入口：点好友卡。目的：Bond 档案、通话历史、发起通话。
- 布局：顶部大卡（头像 88pt + 名字 + Bond 徽标 + Bond 进度条 + 可通话时段 chip）→ 按钮行：[Video call] [Voice call] → 里程碑小卡（"First call · Jun 3" / "50 calls together"）→ "Calls together" 历史（3 条）→ 底部次级操作（Report）。
- 状态：normal / no_history。
- LAYOUT_PROMPT:
```text
LAYOUT_p20: iOS friend profile, warm off-white background. Top white card: 88pt avatar with online dot, name "Mia", amber bond badge (Close Friend), thin bond progress bar, availability chip "Available 7-9pm". Two buttons: amber "Video call", sage "Voice call". Milestone card with two mini-cards ("First call · Jun 3", "50 calls together"). "Calls together" list of 3 rows (date, duration, amber check when quest counted). Bottom quiet "Report" text. Warm relationship feel.
```

#### p21_add_friend · 添加好友（Add Friends）
- 入口：好友页 "+"。目的：通讯录/邀请链接/邀请码（原独立邀请弹窗并入本页）。
- 布局：大标题 "Add Friends" → 搜索框（占位）→ 通讯录推荐（3 人，[Invite]）→ 两个入口卡：Share invite link / Enter invite code → 点击后底部弹出系统分享或输入。
- 状态：normal / empty。
- LAYOUT_PROMPT:
```text
LAYOUT_p21: iOS add-friends, warm off-white background. Title "Add Friends". Rounded search field placeholder. 3 suggested contacts (avatar, name, amber "Invite" chip). Two lower cards: "Share invite link" (copy icon) and "Enter invite code" (small input). Bottom tab bar. Friendly, clear.
```

### 4D. 通话全流程（6 页）★核心

#### p30_call_setup · 发起呼叫（Call Setup）
- 入口：任务卡 Call now / 好友详情 / 通话中心。目的：确认对象与媒体类型，**MVP 仅立即通话（预约功能 v1.1 再做）**。
- 布局：任务关联小条（"Daily Hello · 5 min · +10 Ember"）→ title "Call Mia" → 媒体类型两卡（Video 选中主色描边 / Voice 中性）→ [Call now] 大主按钮 → 奖励小字。
- 状态：normal。
- LAYOUT_PROMPT:
```text
LAYOUT_p30: iOS call setup, warm off-white background. Small quest chip top: "Daily Hello · 5 min · +10 Ember". Title "Call Mia". Two media cards: "Video" (camera icon, amber selected outline) and "Voice" (phone icon, neutral). Large amber pill "Call now". Reward caption below. Clean, confident.
```

#### p31_incoming_call · 来电/呼出（Incoming & Outgoing）
- 入口：被叫收到邀请 / 主叫等待。目的：接听/拒绝、等待、超时收场。
- 布局：全屏暖橙渐变底 → 对方头像（160pt，白色脉冲光环）→ 名字 + 状态行（"is calling you" / "calling…" / "may be busy"）→ 媒体图标 → 底部两圆钮（拒绝红 / 接听绿；主叫等待时：Keep ringing / Cancel）。
- 状态：incoming（被叫）/ outgoing（主叫等待）/ missed（30s 超时，显示 "Missed call · Call Mia back?" + [Call back]）。
- LAYOUT_PROMPT:
```text
LAYOUT_p31: iOS call screen, full warm amber-orange gradient (#FF7A45 to #FFB35C). Center 160pt round avatar with soft white pulsing ring. Name "Mia" in large white bold, status line below in translucent white ("is calling you" / "calling…" / "may be busy"). Small media icon. Bottom: left red (#D64545) round button with white phone-down icon, right green (#3E8E5A) with white phone-up icon (incoming); for outgoing state, secondary "Keep ringing" + primary "Cancel"; missed variant shows card "Missed call · Call Mia back?" with amber "Call back". High contrast, warm.
```

#### p32_in_call · 通话中（Active Call）★
- 入口：接通。目的：视频/语音通话 + 计时 + 任务进度 + 控制。
- 布局：全屏对方视频（占满）→ 左上：计时器（Tabular "00:04:32"）+ 任务提示小条（"3 min to go"）→ 右上：弱网提示位 → 右下：本地小窗（120×160pt，圆角 16）→ 底部半透明控制条（**4 钮**：静音 / 摄像头 / 切换语音 / 挂断红 64pt）。
- 状态：normal / muted / camera_off / weak_network（顶部琥珀提示条："Network is shaky — switch to voice?" + [Switch]，非阻断）。
- LAYOUT_PROMPT:
```text
LAYOUT_p32: iOS active video call, full-screen remote video of a friendly person (warm indoor light), full-bleed. Top-left: white tabular timer "00:04:32" on translucent dark chip, below a small amber chip "3 min to go". Top-right: reserved translucent chip for network hint. Bottom-right: small rounded self-view thumbnail (120x160pt, 16pt radius, thin white border). Bottom: frosted translucent control bar with four round buttons: mute, camera flip, switch-to-voice, and larger red hang-up (64pt). Weak-network state adds a soft amber banner top: "Network is shaky — switch to voice?" with small white "Switch" and "×". Warm, not distracting.
```

#### p33_call_summary · 通话结束（Call Summary）
- 入口：挂断。目的：时长、质量、判定结果。
- 布局：顶部 "Call ended" → 时长大字（Tabular "08:42"）→ 双小徽标（"You both stayed" 绿勾 / "Great connection"）→ 判定结果卡：success（绿勾 "Quest completed!"）/ not_met（琥珀 "Almost there — 3 more minutes"，温和）→ [View reward]（成功）/ [Done]。
- 状态：success / not_met。
- LAYOUT_PROMPT:
```text
LAYOUT_p33: iOS call-end summary, warm off-white background. Text "Call ended" (ink). Big tabular "08:42" display size. Two small chips: sage check "You both stayed", muted "Great connection". Center result card: success = sage check "Quest completed!"; almost = soft amber card "Almost there — 3 more minutes" (gentle). Bottom amber pill "View reward" (success) or secondary "Done". Warm, positive.
```

#### p34_reward_celebration · 奖励庆祝（Reward Celebration）★
- 入口：判定成功。目的：Ember/XP/连击/成就的多巴胺时刻。
- 布局：全屏浅暖渐变 → 中央火焰/Ember 币光效（数字飞入）→ 大字 "+10 Ember · +20 XP" → 连击卡（🔥 "7-day streak! 1.5× bonus" 琥珀）→ 成就解锁横幅（可选，若有）→ [Awesome] 主按钮。
- 状态：normal / streak_bonus / achievement_unlocked。
- LAYOUT_PROMPT:
```text
LAYOUT_p34: iOS reward celebration, soft warm gradient (peach to cream). Center glowing amber flame/ember coin with light particles, big bold ink text "+10 Ember · +20 XP" sliding in. White rounded card below: flame icon "7-day streak! 1.5× bonus" in amber. Optional achievement banner if unlocked. Bottom amber pill "Awesome". Joyful ≤1.2s feel, not loud.
```

#### p35_quest_completed · 任务完成态（Quest Completed）
- 入口：庆祝页返回首页。目的：主卡完成态 + 明日预告（无惩罚感）。
- 布局：首页同 p10，主任务卡变绿勾 + "Today's quest complete!" + "Come back tomorrow for a new quest." + 明日预告小卡（模糊图标占位）。
- 状态：normal。
- LAYOUT_PROMPT:
```text
LAYOUT_p35: iOS home with completed quest, warm off-white background. Greeting row unchanged. Main quest card shows large sage-green check, "Today's quest complete!", muted "Come back tomorrow for a new quest." Small preview card below with blurred icon ("Tomorrow's quest"). No negative messaging.
```

### 4E. 任务系统（1 页，合并周/月视图）

#### p40_quest_board · 任务面板（Quest Board）
- 入口：首页点任务区。目的：今日主+副、本周 3、月度挑战，一页总览（原独立周视图/月度页并入）。
- 布局：大标题 "Quests" → "Today" 区（主任务卡 + 1-2 副任务行带进度环）→ "This week" 区（3 行：图标+标题+进度条+完成勾+右上 reroll 图标，已用置灰）→ "Monthly challenge" 卡（"Bond Builder" + 进度条 "32/60 min" + "12 days left"）→ Tab Bar。
- 状态：normal / all_completed。
- LAYOUT_PROMPT:
```text
LAYOUT_p40: iOS quest board, warm off-white background. Title "Quests". Section "Today": one large main quest card (amber icon, title, duration, reward, Call now) + one compact side-quest row with small progress ring. Section "This week": three rows (icon, title, thin progress bar, small check; first row has amber reroll arrow top-right, others greyed). Large monthly card bottom: "Bond Builder", progress bar "32/60 min", caption "12 days left". Bottom tab bar. Organized, motivating.
```

### 4F. 成就（2 页）

#### p50_badge_detail · 徽章详情（Badge Detail）
- 入口：点成就墙徽章。目的：名称、条件、进度、奖励。
- 布局：底部弹窗：大徽章（88pt）→ 名称（title2）→ 说明 → 进度条（"7/10 calls"）→ 奖励行（"+100 Ember +150 XP"）→ 关闭。
- 状态：locked / unlocked。
- LAYOUT_PROMPT:
```text
LAYOUT_p50: iOS badge detail bottom sheet, white card 28pt top radius. Large circular badge center (colorful if unlocked, grey with progress ring if locked). Title "7-Day Flame", muted description, thin progress bar "7/10 calls", amber reward "+100 Ember · +150 XP". Sheet handle. Simple.
```

#### p51_unlock_celebration · 解锁庆祝（Unlock Celebration）★
- 入口：成就达成瞬间。目的：惊喜时刻（隐藏成就更强）。
- 布局：全屏深暖渐变 → 徽章从光点放大（流光）→ 名称大字 → "+250 Ember · +350 XP" → [Nice!]。
- 状态：normal / hidden（问号碎裂动效）。
- LAYOUT_PROMPT:
```text
LAYOUT_p51: iOS achievement unlock, deep warm gradient (coral to dark amber). Glowing badge scales up from spark with soft light rays, title "Lucky Saturdays" large white bold, reward "+250 Ember · +350 XP" in gold. Bottom white pill "Nice!". Hidden variant adds broken question-mark particles. Exciting, tasteful.
```

### 4G. 设置与合规（4 页）

#### p60_settings · 设置（Settings）
- 入口：Profile → Settings。目的：通知、勿扰、隐私、注销。
- 布局：分组列表：Account（头像+名字）→ Notifications / Do Not Disturb（时段）→ Privacy & Data → Sign out（红）→ Delete account（深红，底部）。
- 状态：normal。
- LAYOUT_PROMPT:
```text
LAYOUT_p60: iOS settings grouped list, warm off-white background. Top account cell (avatar, name, chevron). Rows: "Notifications", "Do Not Disturb" (time caption), "Privacy & Data". Red rows: "Sign Out", "Delete Account". Standard grouped table, warm ink text.
```

#### p61_notification_settings · 通知设置（Notification Settings）
- 入口：设置→通知。目的：开关 + 配额说明。
- 布局：标题 "Notifications" → 总开关 → 子项（"Today's quest (9:00)" / "Streak warning (9pm)" / "Scheduled call reminders" / "Friend & call activity"）→ 底部说明（"We keep it to 2 reminders a day by default."）。
- 状态：normal。
- LAYOUT_PROMPT:
```text
LAYOUT_p61: iOS notification settings grouped list. Title "Notifications". Master toggle + four iOS-style switch rows: "Today's quest (9:00)", "Streak warning (9pm)", "Scheduled call reminders", "Friend & call activity". Muted footnote "We keep it to 2 reminders a day by default." Clean system-like list.
```

#### p62_privacy_data · 隐私与数据（Privacy & Data）
- 入口：设置→隐私。目的：GDPR/CCPA 权利入口。
- 布局：标题 "Privacy & Data" → 信息卡（盾牌图标 "We never store your call content. Only metadata."）→ 列表（Privacy Policy / Terms / Export my data / Delete my data / Do Not Sell 开关）。
- 状态：normal。
- LAYOUT_PROMPT:
```text
LAYOUT_p62: iOS privacy screen grouped list, warm off-white. Title "Privacy & Data". Soft info card with shield icon: "We never store your call content. Only metadata." Rows: Privacy Policy, Terms, Export my data, Delete my data, switch "Do Not Sell My Personal Information". Trustworthy, calm.
```

#### p63_report_sheet · 举报（Report Sheet）
- 入口：通话结束 24h 内 / 好友详情。目的：安全举报（MVP 合规基础）。
- 布局：底部弹窗：标题 "Report Mia?" → 原因单选（Harassment / Inappropriate content / Spam / Other）→ 补充说明占位 → [Submit] 红主按钮 + [Cancel]。
- 状态：normal / submitted。
- LAYOUT_PROMPT:
```text
LAYOUT_p63: iOS report bottom sheet, white card 28pt top radius. Title "Report Mia?" muted subtitle. Four radio rows (Harassment / Inappropriate content / Spam / Other). Small multiline input placeholder. Red pill "Submit", plain "Cancel". Serious but calm.
```

### 4H. 系统与异常态（3 页）

#### p70_empty_states · 空状态（Empty States）
- 入口：无好友/无任务/无成就。目的：给下一步行动。
- 布局（模板）：居中暖色插画 → 标题 → 说明 → 行动按钮。三变体：无好友（"No friends yet" / "Invite someone you miss" / [Invite a friend]）；今日完成（"All done for today" / "Come back tomorrow" / [See achievements]）；无成就（"Your wall is waiting" / "Make your first call" / [Call a friend]）。
- 状态：no_friends / all_done / no_achievements。
- LAYOUT_PROMPT:
```text
LAYOUT_p70: iOS empty state, warm off-white background. Centered warm flat illustration (variants: two people waving across screens / sun setting / dim badge). Title headline, one muted caption, single amber pill action button. No clutter, inviting.
```

#### p71_offline_error · 断网/错误（Offline & Error）
- 入口：网络失败。目的：温和说明 + 重试。
- 布局：居中插画（断云）→ "You're offline" → 说明（"Check your connection and try again."）→ [Try again] 主 + [Back] 次级。
- 状态：offline / retry。
- LAYOUT_PROMPT:
```text
LAYOUT_p71: iOS offline screen, warm off-white. Centered soft illustration of small cloud with gentle broken line. Title "You're offline", muted "Check your connection and try again.", amber pill "Try again", plain "Back". Friendly, non-alarming.
```

#### p74_splash_loading · 启动与加载（Splash & Loading）
- 入口：冷启动/加载。目的：品牌露出。
- 布局：暖白底 → 居中品牌（火焰图标 + "Reachly"）→ 琥珀加载环。
- 状态：splash / loading。
- LAYOUT_PROMPT:
```text
LAYOUT_p74: iOS splash, warm off-white background. Centered brand mark: rounded amber-gradient flame icon with "Reachly" wordmark in dark ink below, small amber loading ring beneath. Minimal, calm, on-brand.
```

---

## 5. 设计图交付规范（输出契约）

### 5.1 画布与比例

| 项 | 值 |
|---|---|
| 设计基准 | iPhone 15 Pro（393×852 pt） |
| 像素画布 | 1179×2556 px（@3x） |
| Safe Area | 顶部 59pt / 底部 34pt |
| Tab Bar | 49pt + 底部安全区 |
| 明暗双版 | **必出**（每个主页面 light + dark） |

### 5.2 命名规范

```text
{module}_{page}_{state}_{theme}.png
模块：auth/home/friends/call/quest/achievement/profile/settings/system
页面：见 §4 ID（p10 → today 等）
状态：normal/completed/empty/error/offline/incoming/active/...
主题：light / dark
```

### 5.3 必交清单

- **首批（核心闭环 10 张）**：p10 today、p32 active call、p34 reward、p51 unlock、p31 incoming、p33 summary、p30 setup、p40 quests、p05 sign-in、p70 empty——light 版先行，dark 版随第二批。
- **第二批（其余 17 页）**：light + dark。
- 组件图（透明底）：Tab Bar、Quest Card（3 态）、Friend Card、Badge（3 态）、Streak Flame、Call Controls、Empty 模板。
- 每图附「设计图→规范对照表」（所用 Token/文案来源/状态）。

### 5.4 图内文字规则（防乱码）

- 每图最多 3 个短英文词（标题级），必须来自 §4 规格文案。
- 其余文字一律灰色占位块；实现时由开发 Agent 从 l10n 填充。
- 生图工具若支持可靠英文渲染，用 `"..."` 标注；否则不放真实文本。

### 5.5 自检清单

1. 背景色 = background token（#F5F2EE / dark #1C1A18）。
2. 主按钮 = primary（#FF7A45 / dark #FF8A5C），胶囊圆角。
3. 卡片圆角 20pt，阴影符合 card 阴影。
4. 间距符合 4pt 网格（页边 20 / 卡距 16）。
5. 文字仅标题级 1-3 个，其余占位块，无乱码。
6. 状态栏简化（9:41 + 信号/Wi-Fi/电池），无无关装饰。
7. 触控目标视觉 ≥44pt。
8. 1179×2556 整图，无设备外壳/透视/mockup 背景。
9. 命名符合 5.2，明暗双版齐全（主页面）。
10. 附对照表：所用 Token/文案/状态。

---

## 6. 设计 → 实现映射（给开发 Agent）

### 6.1 Design Token → Flutter ThemeData

| Token | Flutter 位置 | 示例 |
|---|---|---|
| colors.* | `ThemeData.colorScheme` + `ReachlyColors` | primary → colorScheme.primary |
| typography.scale | `ThemeData.textTheme` | display → displayLarge，headline → titleLarge |
| spacing / radius | `ReachlySpacing` / `ReachlyRadius` | `EdgeInsets.all(ReachlySpacing.lg)` |
| shadows | `ReachlyShadows` | card / elevated |
| motion | `ReachlyMotion` | `Duration(milliseconds: ReachlyMotion.standardMs)` |
| canvas.safe_* | `MediaQuery.padding` | 不硬编码 |

### 6.2 页面 → 路由/文件映射（MVP）

| 页面 ID | 路由 | Flutter 文件 |
|---|---|---|
| p01/p04/p05/p06 | /welcome, /age-gate, /sign-in, /permissions | features/auth/ |
| p10-p14 | /home, /friends, /calls, /achievements, /profile | features/{home,friends,call,achievements,profile}/ |
| p20/p21 | /friends/:id, /add-friends | features/friends/ |
| p30-p35 | /call/setup, /call/incoming, /call/active, /call/summary, /reward | features/call/ features/rewards/ |
| p40 | /quests | features/quests/ |
| p50/p51 | /achievements/:code | features/achievements/ |
| p60-p63 | /settings, /settings/notifications, /settings/privacy, /report | features/profile/ |
| p70/p71/p74 | 组件级（EmptyState / ErrorView / Splash） | features/*/widgets/ |

### 6.3 组件 → Widget

| 组件 | Widget |
|---|---|
| Tab Bar（中间凸起） | `ReachlyTabBar` |
| Quest Card | `QuestCard`（main/side 变体，状态驱动） |
| Friend Card | `FriendCard`（online dot + bond badge） |
| Bond Badge | `BondBadge`（5 档） |
| Streak Flame | `StreakFlame`（呼吸动画） |
| Badge | `AchievementBadge`（3 态） |
| Ember Coin | `EmberCoin` |
| Call Controls | `CallControlBar`（静音/相机/切换/挂断） |
| 庆祝页 | `RewardCelebration`（≤1.2s） |

### 6.4 还原工作流

```text
1. 读设计图（确认布局/层级/氛围）→ 不读图内文字（占位块）
2. 按 §4 取文案（来自 tasks.json / achievements.json / l10n）
3. 按 6.1-6.3 映射 Theme + Widget 骨架
4. 对照 5.5 自检清单逐项核对
5. 状态由数据驱动（progress 状态机），不硬编码
```

---

## 7. 提示词工程指南

### 7.1 拼装公式

```text
完整提示词 = STYLE_ANCHOR（§7.2）+ LAYOUT_{id}（§4）+ OUTPUT_SPEC（§7.4）
```

### 7.2 STYLE_ANCHOR（全系列复用）

```text
STYLE_ANCHOR: "Warm-minimal iOS app UI for a social-wellbeing product named Reachly. Cozy, calm, breathable: warm off-white background, generous whitespace, large 20pt-radius rounded cards with very soft shadows, amber-orange (#FF7A45) primary, sage green (#7BA05B) secondary, dark-warm ink text. Flat front-facing mobile screen, perfectly centered, full-bleed, no device frame, no mockup, no perspective, no watermark. Clean modern sans-serif (SF Pro feel). Only short English title-level labels rendered; all other text is a soft grey placeholder bar."
```

### 7.3 正例 vs 反例

| | 示例 |
|---|---|
| ✅ | `STYLE_ANCHOR + LAYOUT_p10: ... greeting "Good morning, Sam" ...` |
| ❌ | "做一个好看的社交 App 首页，蓝色科技感"（无锚点/布局/令牌色值） |
| ❌ | 提示词里写满英文长句（必乱码，改为占位块） |

### 7.4 OUTPUT_SPEC

```text
OUTPUT_SPEC: "iPhone 15 Pro screen, 1179x2556 px portrait, light theme (or dark if specified), status bar simplified with '9:41' and signal/wifi/battery icons, content within safe areas, no extra decorative elements."
```

### 7.5 一致性技巧

- 全系列复用同一 STYLE_ANCHOR。
- 组件（Quest Card 等）首次确认后，后续页面只改位置，不重绘样式。
- 建议以 p10 首页为风格基准；支持参考图时用 image_edit 基于首张延展。
- 每图对照 §5.5 自检，偏离令牌立即修正。

---

## 8. 交付检查表

- [ ] `config/design-tokens.json` 与 §2 色值/字号/尺寸一致
- [ ] §4 全部 27 个页面均有设计图（首批 10 张优先）
- [ ] 主页面 light + dark 双版
- [ ] 图内文字 ≤3 个短英文词，无乱码
- [ ] 组件图（Tab Bar / Quest Card 3 态 / Friend Card / Badge 3 态 / Streak / Call Controls / Empty）已交付
- [ ] 命名符合 `{module}_{page}_{state}_{theme}.png`
- [ ] 每图附「设计图→规范对照表」
- [ ] 自检清单（§5.5）10 项通过
- [ ] 文案/数值与 tasks.json / achievements.json / product-design-spec 一致（见 §9）

---

## 9. 与产品说明书的一致性核验（权威对照表）

> 核验基准：`docs/product-design-spec.md`、`config/tasks.json`、`config/achievements.json`。设计说明中的**所有展示文案与数值均出自下表**，后续修改任何一侧必须同步。

### 9.1 任务（10 个模板，来源 tasks.json）

| quest_id | UI 标题 | UI 条件展示 | 奖励 | 设计说明引用位置 |
|---|---|---|---|---|
| daily_hello | Daily Hello | 5 min · Any friend | +10 Ember +20 XP | p10/p30/p40 主任务卡示例 ✓ |
| daily_chat | Daily Chat | 10 min · Any friend | +15 Ember +30 XP | 副任务行示例 |
| morning_sunrise | Morning Sunrise | 5 min · 6-9am | +15 Ember +25 XP | 晨间任务卡 |
| night_wind_down | Wind Down | 10 min · after 9pm | +15 Ember +25 XP | 晚间任务卡 |
| weekly_reconnect | Reconnect | 10 min · friend 7+ days | +40 Ember +60 XP | 本周任务行示例 |
| weekly_icebreaker | Icebreaker | 5 min · new friend | +30 Ember +50 XP | 本周任务行 |
| weekly_weekend | Weekend Adventure | 20 min · close friend · weekend | +60 Ember +100 XP | 本周任务行 |
| weekly_family | Family Time | 15 min · family | +50 Ember +80 XP | 本周任务行 |
| monthly_bond | Bond Builder | 60 min this month | +120 Ember +200 XP | p40 月度卡（示例进度 32/60 min）✓ |
| monthly_network | People Person | 8 calls this month | +150 Ember +250 XP | 月度备选 |

### 9.2 成就（22 个，来源 achievements.json）

- 徽章网格总数：**22**（p13 示例 "12/22 unlocked" ✓）；隐藏成就 **1 个**（lucky_7 "Lucky Saturdays"）。
- 徽章 3 态（locked / unlocked / luminescent）与 product-design-spec §5.3 一致 ✓。
- 段位色（Bronze/Silver/Gold/Platinum/Diamond）与 achievements.json `levels.tiers` 一致 ✓（p14 示例 "Level 12 · Silver" = 11-20 段 ✓）。
- 成就奖励示例（p50 "+100 Ember +150 XP" 对应 streak_7 ✓；p51 "+250 Ember +350 XP" 对应 lucky_7 ✓）。

### 9.3 激励与机制数值

| 项 | 值 | 来源 | 设计说明引用 |
|---|---|---|---|
| 每周任务数 | 3 | product-design-spec §4.3 | p10 "Weekly 1/3" ✓ |
| 单日计任务上限 | 3 | tasks.json anti_cheat | 副任务行 ≤2（1 主+1-2 副）✓ |
| 连击加成 | ≥7 天 ×1.5；≥30 天 ×2 | tasks.json reward_rules | p34 "7-day streak! 1.5× bonus" ✓ |
| 每日推送上限 | ≤2 条 | product-design-spec §6.3 | p61 "2 reminders a day" ✓ |
| 勿扰时段 | 23:00-07:00（可配置） | tasks.json push_rules | p60 Do Not Disturb ✓ |
| 提醒时间 | 今日任务 09:00 / 连击预警 21:00 | tasks.json push_rules | p61 两项 ✓ |
| Bond 等级 | 5 档（Acquaintance→Soul Bond） | product-design-spec §3.2 | p11/p20 Bond Badge ✓ |
| 通话判定 | 时长 90% 容差 / 双向 / 质量 / 摄像头 | product-design-spec §4.4 | p33 判定结果卡 ✓ |

### 9.4 本版修正的不一致项（v1.1 已处理）

| # | 位置 | 原表述 | 修正为 | 依据 |
|---|---|---|---|---|
| 1 | product-design-spec §13.1 | "成就：首期 20 个（含隐藏 2 个）" | "成就：22 个（含隐藏成就，见 achievements.json）" | achievements.json 实际 22 个、hidden 1 个 |
| 2 | README 产品快照 | "MVP 22 个（含 2 隐藏）" | "MVP 22 个（含隐藏成就）" | 同上 |
| 3 | product-design-spec §8.1 | 建议另行输出 `docs/ui-design-tokens.md` | 已输出 `docs/ui-design-spec.md` + `config/design-tokens.json` | 本文件实际交付 |

### 9.5 已知设计占位（非错误）

- 页面中的示例人名（Sam / Mia）、日期（Jun 3）、数值（1,240 Ember / 12/22 / 36/60 min）为**视觉演示占位**，实现时由真实数据替换。
- p05 登录页隐私文案、p06 权限说明为占位块，上线前由合规文案填充。

---

## 附录 A · MVP 页面索引（27 页）

| ID | 页面（EN UI） | 中文 | 模块 | 关键状态 | 优先级 |
|---|---|---|---|---|---|
| p01 | Welcome | 欢迎 | auth | normal | P0 |
| p04 | Age Gate | 年龄门 | auth | normal/blocked | P0 |
| p05 | Sign In | 登录 | auth | normal/signing | P0 |
| p06 | Permissions | 权限请求 | auth | normal/denied | P0 |
| p10 | Today | 今日首页 ★ | home | normal/completed/empty | P0 |
| p11 | Friends | 好友列表 | friends | normal/empty | P0 |
| p12 | Call Center | 通话中心 | call | normal/empty | P0 |
| p13 | Achievements | 成就墙 | achievement | normal/hidden | P0 |
| p14 | Profile | 我的 | profile | normal | P0 |
| p20 | Friend Profile | 好友详情 | friends | normal/no_history | P0 |
| p21 | Add Friends | 添加好友 | friends | normal/empty | P0 |
| p30 | Call Setup | 发起呼叫 | call | normal | P0 |
| p31 | Incoming/Outgoing | 来电/呼出 | call | incoming/outgoing/missed | P0 |
| p32 | Active Call | 通话中 ★ | call | normal/weak_network | P0 |
| p33 | Call Summary | 通话结束 | call | success/not_met | P0 |
| p34 | Reward Celebration | 奖励庆祝 ★ | reward | normal/streak | P0 |
| p35 | Quest Completed | 任务完成态 | home | normal | P0 |
| p40 | Quest Board | 任务面板 | quest | normal/all_completed | P0 |
| p50 | Badge Detail | 徽章详情 | achievement | locked/unlocked | P1 |
| p51 | Unlock Celebration | 解锁庆祝 ★ | achievement | normal/hidden | P0 |
| p60 | Settings | 设置 | profile | normal | P0 |
| p61 | Notification Settings | 通知设置 | profile | normal | P0 |
| p62 | Privacy & Data | 隐私与数据 | profile | normal | P0 |
| p63 | Report Sheet | 举报弹窗 | profile | normal/submitted | P1 |
| p70 | Empty States | 空状态 | system | 3 变体 | P0 |
| p71 | Offline & Error | 断网错误 | system | offline/retry | P0 |
| p74 | Splash & Loading | 启动加载 | system | splash/loading | P0 |

## 附录 B · 延期页面清单（v1.1+，非 MVP）

| 原页面 | 归属版本 | 处理 |
|---|---|---|
| p02/p03 Onboarding 2-3 屏 | v1.1 | 数据洞察与方案说明后置，MVP 保留 1 屏欢迎 |
| p22 Invite Sheet 独立邀请弹窗 | 并入 p21 | 系统分享面板承载 |
| p42 Weekly View 独立周视图 | 并入 p40 | 本周区承担全部信息 |
| p43 Monthly Challenge 独立月度页 | 并入 p40 | 月度挑战卡承担 |
| p52 Ember Shop 装扮商店 | v1.1（product-design-spec §13.2） | MVP 无装扮消费 |
| p53 My Room 我的装扮 | v1.1 | 同上 |
| p72 Weak Network 独立弱网页 | 并入 p32 | 弱网提示条状态 |
| p73 Call Timeout 独立超时页 | 并入 p31 | missed 状态 |
| 贴纸（Call 内互动贴纸） | v1.1（product-design-spec §3.3 P1） | MVP 控制条 4 钮 |
| 预约任务（Schedule） | v1.1（product-design-spec §13.2） | MVP 仅立即通话 |
| Share 分享（奖励/徽章） | v1.1 | MVP 庆祝页仅 Awesome |

## 附录 C · 关联文件

| 文件 | 关系 |
|---|---|
| `config/design-tokens.json` | 权威设计令牌（§2 的机器可读版） |
| `docs/product-design-spec.md` | 产品机制与 MVP 范围，UI 的核对基准（§9） |
| `config/tasks.json` | 任务英文标题/条件/奖励（UI 展示数据） |
| `config/achievements.json` | 成就英文标题/奖励/等级段位（UI 展示数据） |
