# Reachly 1.2.0 · UI 设计规范

> 来源：Stitch 生成 + 令牌对齐修正（2026-12-07 第二轮）
> 画布：**393×852**（iPhone 15 Pro，与 `design-tokens.json` 的 `canvas.pt_width/height` 一致）
> 交付：`clean/*.png` 净图 + `验收总览.html` + 本规范

---

## 0. 本轮对齐结果

第一版设计稿由 Stitch 用 Material 3 自动调色板生成，40 个色值里只有 2 个命中 Reachly 令牌。
本轮已全部收敛，可用下面两条命令复核：

```bash
# 非令牌色值应为 0
grep -oh '#[0-9A-Fa-f]\{6\}' screens/*/screen-01.html | sort -u
```

| 项 | 修正前 | 修正后 |
|---|---|---|
| 色值 | 40 个，命中令牌 2 个 | **全部命中令牌，0 个外来色** |
| 主色 | `#A73A05` 深焦橙（M3 自动生成） | `#FF7A45` |
| 页面底色 | `#FCF9F5` | `#F5F2EE` |
| 正文墨色 | `#1C1C1A` 中性黑 | `#2B2622` 暖棕黑 |
| 在线点 | `#2E9E6B` 翡翠绿 + 一整套青色系 | `#7BA05B` 橄榄绿 |
| 字体 | Inter + Plus Jakarta 混排 | **Plus Jakarta Sans 单一字族**（自托管可变字体） |
| 画布 | 390×844 | **393×852** |
| 底部导航 | 图标 + 文字标签，无中键 | **纯图标 + 中键 54pt 圆形通话键** |
| 首页 | 搜索 + 在线 + 最近会话（社交目录） | **任务循环优先**，私信降为单行入口 |

---

## 1. 设计原则

- **延续 Reachly 现有视觉**：暖米底、橙色主色、深墨色文字、白色卡片、20px 圆角。
- **任务循环是首页主线**：连击 → 今日任务 → 副任务 → 想聊的人。IM 是次级能力，不占首屏主体。
- **不区分主播身份**：1.2.0 所有用户看到同一套首页与个人页。
- **通话页不出现收益/金币/钻石**：只保留通话控制。
- **每个可见控件都要撑起自己的位置**：搜索只放在用户列表，不重复放首页。

---

## 2. 色板（严格取自 `design-tokens.json`）

| Token | 色值 | 用途 |
|---|---|---|
| primary | `#FF7A45` | 主按钮、激活态、未读徽标 |
| primary_soft | `#FFE3D4` | 激活胶囊底、浅色强调 |
| secondary | `#7BA05B` | 在线点、Bond「Close」 |
| secondary_soft | `#E4EDDD` | Bond 徽标底 |
| background | `#F5F2EE` | 页面底色 |
| surface | `#FFFFFF` | 卡片、输入框、弹层 |
| surface_alt | `#EFEBE4` | 标签胶囊、次级按钮底 |
| ink | `#2B2622` | 标题、正文主色 |
| ink_secondary | `#6B645E` | 次要文字、时间 |
| ink_tertiary | `#9A928A` | 未激活图标、占位 |
| stroke | `#E6E0D8` | 分割线、描边 |
| success | `#3E8E5A` | 在线状态点 |
| danger | `#D64545` | 挂断、退出、错误 |
| warning | `#E8A33D` | 忙碌/提醒 |
| bond_best | `#FF6B6B` | Bond「Best」 |

**派生色（仅两处，均在文档登记）**

| 用途 | 值 | 来源 |
|---|---|---|
| Bond「Best」徽标底 | `#FFE9E9` | `bond_best` 的 12% 浅底 |
| 错误容器底 | `#FBE9E9` | `danger` 的 10% 浅底 |

---

## 3. 字体

**单一字族：Plus Jakarta Sans**（自托管可变字体 `assets/fonts/PlusJakartaSans-var.woff2`，字重 200–800）。
Flutter 端 `ReachlyTheme.fontFamily = 'PlusJakartaSans'`，两端一致。

| 层级 | 字号 | 字重 | 对应 `theme.dart` |
|---|---|---|---|
| display | 34 | 700 | `displaySmall` |
| display-lg-mobile | 28 | 700 | `appBarTheme.titleTextStyle` |
| headline-lg | 22 | 700 | `titleLarge` |
| headline-md | 20 | 600 | — |
| headline-sm | 17 | 600 | `titleMedium` |
| title-md | 15 | 600 | `bodyMedium` + w600 |
| body-md | 15 | 400 | `bodyMedium` |
| label-lg | 13 | 600 | `bodySmall` |
| label-sm | 11 | 500 | 辅助 |

数字（计时、计数）用 `tabular figures`。

---

## 4. 间距与圆角

| 项 | 值 | 令牌 |
|---|---|---|
| 页面左右边距 | 20 | `spacing.page_margin_pt` |
| 卡片内边距 | 20 | `spacing.card_padding_pt` |
| 小圆角 | 12 | `radius_pt.sm` |
| 卡片圆角（次级） | 16 | `radius_pt.md` |
| 卡片圆角（主卡） | 20 | `radius_pt.lg` |
| 胶囊/头像 | 999 | `radius_pt.full` |
| 卡片阴影 | `0 8 24 rgba(43,38,34,0.10)` | `shadows[card]` |
| 抬升阴影 | `0 16 32 rgba(43,38,34,0.14)` | `shadows[elevated]` |

---

## 5. 组件

### 状态栏
高度 47，时间居左，信号/Wi-Fi/电池居右。通话页全屏可隐藏。

### 顶部导航
- 一级 Tab 页：大标题（28px）在左，操作图标在右。
- 二级页：返回箭头在左，更多在右。
- **不再有「品牌头」**（小头像 + Reachly），一级页只保留大标题。

### 底部 Tab Bar
- 高度 **66** + 12 下方 home indicator。
- 5 项：Today / People / **Call（中键）** / Chats / Profile。
- **纯图标，无文字标签**（与 `home_shell.dart` 一致，label 只喂 `semanticLabel`）。
- 图标 26；激活 `#FF7A45` + FILL 1，未激活 `#9A928A` + FILL 0。
- 中键：**54pt 圆形**，`#FF7A45` 底 + 白色 videocam，`elevated` 阴影。
- 白底 + 顶部 `stroke` 描边。

> **待定**：原第 4 个 Tab 是「徽章/成就」，1.2.0 换成 Chats。成就入口需另行安置（建议并入 Profile），否则奖励闭环断开。

### 卡片
- 白底、20 圆角、20 内边距、`card` 阴影。
- 列表卡片高度约 72–88。

### 头像与状态
- 头像 48（列表）/ 64（个人页）。
- 在线点 12，贴右下，2px 白描边；在线 `#7BA05B`，忙碌 `#F5A623`，未声明 `#9A928A`。

### 按钮
- Primary：橙色填充、白字、高 52、圆角 26。
- Secondary：白底、`stroke` 描边、墨色字、高 48、圆角 24。
- 圆形图标按钮：40（列表行内）/ 44–48（页面级）。

### 消息气泡
- 对方：白底、深墨字、左上小圆角。
- 我方：橙色底、白字、右上小圆角。
- 图片消息：16 圆角，宽度不超过屏宽 60%。
- 时间：11px，气泡下方，靠对应方向。

### 输入栏
底部固定，白底，顶部细描边。结构：`+` / 输入框 / 橙色发送按钮，高约 56。

### 通话页
- 远端视频全屏，暖色渐变占位（接入后替换为 `AgoraVideoView`）。
- 顶部：最小化、姓名、计时、HD。
- 右上：本地小窗，16 圆角。
- 底部：静音、关摄像头、切换摄像头、扬声器、红色挂断（5 项）。
- **不显示金币/钻石/每分钟收益。**

---

## 6. 页面清单

| 文件 | 页面 | 说明 |
|---|---|---|
| `clean/01-home.png` | 用户首页 | 问候 + 连击/等级、今日任务卡、副任务、想聊的人、私信单行入口 |
| `clean/02-people.png` | 用户列表 | 搜索、All/Online/Close/Family、Bond 徽标、消息/通话双入口 |
| `clean/03-profile.png` | 用户个人页 | 封面、头像、标签、Bond 统计、Message/Call |
| `clean/04-chats.png` | 会话列表 | 搜索、All/Unread/Pinned、未读、置顶 |
| `clean/05-chat.png` | 聊天窗口 | 文本/图片气泡、输入栏、已读回执 |
| `clean/06-call.png` | 通话页 | 全屏视频占位、本地小窗、5 项控制 |
| `clean/07-settings.png` | 个人资料/设置 | 资料卡、设置分组、在线开关、退出 |

验收总览：`C:\project\Reachly\ui-design\验收总览.html`

---

## 7. 已知偏差（Flutter 实现时处理）

1. **聊天页图片消息是渐变占位**，真实实现替换为图片消息组件。
2. **通话页远端是渐变占位**，真实实现接 Agora `AgoraVideoView`。
3. **设置页版本号固定为 v1.2.0**，Flutter 端从 `package_info` 读取。
4. **People 页有搜索框、首页没有** —— 有意为之，搜索只服务「找人」场景。
5. Stitch 产出是 HTML/CSS 设计参考，不是 Flutter 代码；实现时按本规范映射到 `ReachlyColors` / `ReachlySpacing` / `ReachlyRadius`。
6. 设计稿里所有图标是 Material Symbols，Flutter 端用 `Icons.*_rounded`，形状接近但不逐像素一致。
