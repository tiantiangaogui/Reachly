# Reachly MVP 闭环 — 实现完成报告

日期：2026-09-20
工程：`C:\project\Reachly\reachly_app`
范围：最小闭环（非 27 页全量），UI 以 `design-prototype/` 为权威视觉基线

---

## 1. 交付内容

### 1.1 代码规模

| 层 | 文件 | 说明 |
|---|---|---|
| 模型 | 5 | quest / achievement / friend / call_record / user |
| 数据 | 1 | `reachly_store.dart`（SharedPreferences，键前缀 `reachly.`） |
| 算法 | 3 | quest_generator / quest_judge / achievement_engine |
| 状态 | 1 | `reachly_providers.dart`（5 个 Provider） |
| 组件 | 3 | animated_widgets（5 种动效）/ common（8 个基础件）/ flame_logo |
| 页面 | 28 | onboarding 3 + auth 1 + home 1 + friends 3 + call 5 + quests 1 + rewards 1 + achievements 3 + profile 1 + settings 5 + shell 2 + error 1 |
| 测试 | 1 | `test/quest_judge_test.dart`，37 个用例 |

**合计：`lib/` 48 个 Dart 文件 / 12036 行**

### 1.2 已实现的业务能力

**账号与引导**
- 启动路由决策：`splash → welcome → signin → age-gate → permissions → today`
- 年龄门 13+ 硬拦，无任何绕过路径（COPPA 合规）
- 权限页：camera / microphone 必需，notifications 可选
- Apple 登录（MVP 为 mock，点击直进，保留完整入口与合规声明）

**任务系统**
- 每日 1 主 + 1~2 副（Lv ≥ 11 解锁副任务槽）
- 每周 3 个（不重复）、每月 2 个（累计型）
- 生成按日期确定性（同一天多次生成结果一致），支持时段窗口与跨零点

**判定管线（8 步全实现）**

| 步 | 判定 | 阈值 |
|---|---|---|
| ① | 基础有效性 | 时长 > 0 |
| ② | 时长门槛 | ≥ duration_sec × 0.9（累计型走窗口累计值） |
| ③ | 双方在场 | 静音比 ≤ 0.3 |
| ④ | 通话质量 | RTT ≤ 500ms 且丢包 ≤ 15% |
| ⑤ | 媒体要求 | 视频任务双方摄像头开启 ≥ 50% |
| ⑥ | 目标匹配 | 好友符合任务目标类型 |
| ⑦ | 频控预检 | 同好友 ≤ 2/日、≤ 5/周；用户 ≤ 3/日、≤ 10/周 |
| ⑧ | 批量写入 | 全部通过才落库 |

每一步都写入 `JudgementStep` 并在结算页逐条展示（含实测数值），失败时给出人性化原因：

- `5 more min would have done it.`（时长不足）
- `Turn your camera on next time to count this quest.`（摄像头未开）
- `You have reached your quest limit — try again tomorrow.`（频控）

**激励系统**
- 奖励公式：`base × streak 系数`（<7 天 1.0 / ≥7 天 1.5 / ≥30 天 2.0）
- 等级曲线：`levelUpXP(n) = 80 × n^1.35`
- 段位：bronze 1–10 / silver 11–20 / gold 21–35 / platinum 36–50 / diamond 51+
- 22 个徽章，三态（locked / unlocked / luminescent，发光门槛为条件的 2 倍）
- Bond 系统：3 / 10 / 50 / 100 次通话切换等级

**合规三件套**
- 举报（5 类原因 + 同时拉黑选项）
- 拉黑管理（可解除）
- 账号删除（二次确认 + 后果清单 + 勾选确认 → 清空本地全部数据）

---

## 2. 验证结果

### 2.1 静态与单元

| 项目 | 结果 |
|---|---|
| `flutter analyze` | **No issues found** |
| `flutter test` | **38 / 38 通过**（37 判定用例 + 1 widget smoke） |

单元测试覆盖：
- 8 步判定每一步的**边界值**（269/271 秒、静音比 0.3 边界、RTT 500ms 边界、频控第 3 次）
- 累计型任务的窗口累加（3400 + 200 = 3600 达标）
- 奖励系数三档（1.0 / 1.5 / 2.0）与「仅 daily + streakEligible 生效」
- 等级曲线（Lv1 = 80 XP、Lv10 ≈ 1795 XP、段位 10/11、20/21、35/36、50/51 边界）
- Bond 门槛（3 / 10 / 50 / 100）
- 任务生成器确定性（同日结果一致、30 天内不越界）
- 频控计数器语义（`countsAsQuest` 开关）

### 2.2 浏览器实跑（Puppeteer + 无障碍树）

| 场景 | 结果 |
|---|---|
| 注册闭环 → 首页 | **7 / 7** |
| 正向路径（4:49 通话全程） | **4 / 4** |
| 反向路径（0:08 通话） | 正确拒绝 |
| 第⑤步专项（语音 292 秒） | 正确拦截 |
| 运行时错误 | 0 |

**首页实测渲染内容**
```
Good afternoon / Friend 👋 / Lv 1 / Call now
Friends to call: Tom(Best Friend·红) / Mia(Close Friend·橙) / Jake(Friend·绿)
Weekly Progress 0/3 · Monthly: People Person 0/8 min
```
好友顺序与 Bond 分（Tom 88 > Mia 62 > Jake 28）完全一致。

**未达标结算（琥珀卡）**
```
Call ended / 00:08 / You both stayed / Great connection
Almost there!  5 more min would have done it.
QUEST CHECK: ✓ Call connected 0:08 | ✕ Long enough — 0 min of 5 min needed
```

**达标结算（绿卡）— 8 步逐条留痕**
```
Call ended / 04:49 / You both stayed / Great connection
Quest completed!  Daily Hello with Tom — 4 min 49 sec
QUEST CHECK:
  ✓ Call connected      4:49
  ✓ Long enough         4 min of 5 min needed
  ✓ Both stayed         You both stayed on the call
  ✓ Connection quality  86 ms · 2.1% loss
  ✓ Camera on           100% on camera
  ✓ Right person        Tom fits this quest
  ✓ Daily limit         0 / 3 quests today
```

**一次"失败"反而是最强证据**：语音通话实验（通话 292 秒，时长充裕）被第⑤步正确拦截，理由 `Turn your camera on next time to count this quest.` —— 证明多重门槛真实串联，不是摆设。

**奖励页实测**
```
+10 Ember / +20 XP earned
Balance           10 Ember · 20 XP
🏆 New badge unlocked! Tap to see
Awesome! 🎉
```

**徽章解锁页实测（首次通话触发 First Light）**
```
ACHIEVEMENT UNLOCKED
👋 First Light
Complete your very first video call
✨ Reward earned   +50 Ember · +80 XP
Nice! 🎊
```
徽章奖励 `+50 Ember · +80 XP` 与 `config/achievements.json` 配置一致。

---

## 3. 过程中发现并修复的缺陷

| # | 位置 | 问题 | 影响 | 修复 |
|---|---|---|---|---|
| 1 | `age_gate_page.dart` | 守卫条件写反：`if (!_confirmed)` | 选中 13+ 后 Continue **静默失效**，无法注册 | 改为 `if (!_confirmed) return;` |
| 2 | `common.dart` `PrimaryButton` | 缺 `Semantics` 包裹 | Web 无障碍树 `role=null`；**读屏用户与自动化均无法激活** | 加 `Semantics(button: true, label: ...)` |
| 3 | `common.dart` `CircleIconButton` | 同上，且纯图标无标签 | 14 个返回按钮无播报文本 | 加 `semanticLabel` 参数并全站补齐 |
| 4 | `animated_widgets.dart` | 导入路径 `../app/theme/` | 编译失败 | 改 `../theme/` |
| 5 | `achievement.dart` | `_pow(level, 1.35)` 传 int 给 double | 编译失败 | `level.toDouble()` |
| 6 | `user.dart` | `QuestProgress.empty` 用非 const DateTime | 编译失败 | 改 `static get` |

> 缺陷 #1、#2 都是**只有在浏览器里真跑才会暴露**的问题，静态分析与单元测试均无法发现。#2 尤其值得注意：**自动化点不到的按钮，读屏用户同样点不到**，一次修复同时解决无障碍合规与可测性。

---

## 4. 关键技术结论（可复用）

1. **Flutter Web localStorage 编码不统一**：键名 `flutter.<prefsKey>`（应用键原样接在后面）；bool 存裸 `true`；String 存 `JSON.stringify` 后的带引号形式。预置状态写错**不报错**，只表现为"落回欢迎页"。
2. **无障碍树是内容级验收的基础**：`flt-semantics-placeholder.click()` 激活后文字才进 DOM；可点元素是 `[role="button"]`；嵌套 `textContent` 会串味，精确匹配需按 `\n` 拆行。
3. **点击无效的分诊判据**：控件在语义树里 `role=null` 且三种点击方式（mouse / 语义节点 .click() / CDP touch）**全部无效** → 是控件缺 `Semantics`，不是脚本问题。
4. **release 构建的 Web 异常被压缩**成无堆栈的 `Error`，排查需用 `--profile` 构建。

---

## 5. 待办（阶段 3 剩余）

| 项 | 说明 |
|---|---|
| Agora RTC 接入 | 当前 `ActiveCallPage` 用本地模拟质量采样；真实接入后需替换 RTT / 丢包 / 摄像头占比的来源 |
| Firestore 替换 SharedPreferences | 集合与 Rules 已就绪于 `apps/reachly/`，客户端写入待接入 |
| 本地通知调度 | 偏好（`notifyEnabled` / `doNotDisturb`）已落盘，尚未接 `flutter_local_notifications` |
| Apple Sign-In 真实接入 | 当前为 mock |
| iOS 打包配置 | Bundle ID `com.reachly.app`，待注册 Firebase iOS app |

---

## 6. 复现方式

```bash
cd C:\project\Reachly\reachly_app

# 静态检查
flutter analyze

# 单元测试（37 判定用例 + 1 smoke）
flutter test

# 本地预览
flutter build web --profile
cd build/web && python -m http.server 8099
# 浏览器打开 http://127.0.0.1:8099
```
