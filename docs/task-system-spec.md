# Reachly 任务系统规格（Task System Spec）

> 版本：v1.0 ｜ 关联文件：`config/tasks.json`（机器可读配置，开发时以此文件数据为准）
> 本文件是任务系统的权威规格。任何任务数值调整，必须同步更新 `config/tasks.json` 与本文件表格。

---

## 1. 任务定义模型

每个任务（Quest）由以下字段定义（与 `config/tasks.json` 一一对应）：

| 字段 | 类型 | 说明 | 示例 |
|---|---|---|---|
| `quest_id` | string | 唯一标识（snake_case） | `daily_hello` |
| `title_en` | string | 英文 UI 标题 | `Daily Hello` |
| `description_en` | string | 英文 UI 描述 | `Have a 5-minute video call with any friend` |
| `period` | enum | `daily` / `weekly` / `monthly` | `daily` |
| `scenario` | enum | `quick`/`standard`/`deep`/`morning`/`night`/`weekend`/`special` | `quick` |
| `target` | enum | `any`/`close_friend`/`new_friend`/`old_friend`/`family` | `any` |
| `duration_sec` | int | 完成所需有效通话时长（秒）；`0` 表示无时长门槛（如累计型任务另有 `accumulate` 字段） | `300` |
| `accumulate` | object \| null | 累计型任务：`{type: "total_duration_sec"|"call_count", target: number, window: "period"}` | `{"type":"total_duration_sec","target":3600}` |
| `reward_ember` | int | 基础 Ember 奖励 | `10` |
| `reward_xp` | int | 基础 XP 奖励 | `20` |
| `streak_eligible` | bool | 是否计入每日连击（仅 `period=daily` 且 `scenario=quick/standard` 有效） | `true` |
| `time_window` | object \| null | 时段限制：`{start_hour, end_hour}`（用户本地时区） | `{"start_hour":21,"end_hour":23}` |
| `weekday` | array \| null | 限星期几（1=周一 … 7=周日） | `[6,7]` |
| `min_last_called_days` | int \| null | 目标好友须 ≥N 天未通话（用于 old_friend） | `7` |
| `enabled` | bool | 是否启用 | `true` |

---

## 2. 完整任务模板（MVP 种子数据，共 10 个）

| quest_id | title_en | scenario | target | duration_sec | period | time_window | weekday | reward_ember | reward_xp | streak_eligible |
|---|---|---|---|---|---|---|---|---|---|---|
| `daily_hello` | Daily Hello | quick | any | 300 | daily | null | null | 10 | 20 | true |
| `daily_chat` | Daily Chat | standard | any | 600 | daily | null | null | 15 | 30 | true |
| `morning_sunrise` | Morning Sunrise | morning | any | 300 | daily | 06:00-09:00 | null | 15 | 25 | true |
| `night_wind_down` | Wind Down | night | any | 600 | daily | 21:00-23:59 | null | 15 | 25 | true |
| `weekly_reconnect` | Reconnect | standard | old_friend | 600 | weekly | null | null | 40 | 60 | false |
| `weekly_icebreaker` | Icebreaker | quick | new_friend | 300 | weekly | null | null | 30 | 50 | false |
| `weekly_weekend` | Weekend Adventure | weekend | close_friend | 1200 | weekly | null | [6,7] | 60 | 100 | false |
| `weekly_family` | Family Time | standard | family | 900 | weekly | null | null | 50 | 80 | false |
| `monthly_bond` | Bond Builder | deep | any | accumulate 3600s | monthly | null | null | 120 | 200 | false |
| `monthly_network` | People Person | deep | any | accumulate 8 calls | monthly | null | null | 150 | 250 | false |

**每日生成逻辑**：
1. 每日主任务（1 个）：从 `daily` 任务池按用户偏好加权随机（偏好权重：用户自定义 40% > 未完成过的 30% > 最近 3 天未出现的 30%）。
2. 每日副任务（1-2 个）：从 `daily` 池选 1-2 个未在主任务出现的；用户等级 ≥11 解锁 2 个副任务位。
3. 每周任务（3 个）：周一 00:00 从 `weekly` 池生成 3 个（互不重复）；用户可"换一个"（每周 1 次换牌机会）。
4. 月度挑战（1 个）：每月 1 日从 `monthly` 池生成 1 个。
5. 全部按**用户本地时区**生成与过期。

---

## 3. 完成判定规则（客户端判定 + Firestore 规则约束）

> 架构基线：无 Cloud Functions（见 tech-architecture-spec §3.3）。判定在客户端执行，Firestore Security Rules 负责二次强制；可防普通用户篡改，不防逆向客户端的高阶攻击（已知降级）。

### 3.1 判定管道（客户端按序执行，全部通过才写入）

```text
通话结束（客户端，Agora onRtcStats + 通话状态）
  ↓
① 基础有效性：status == active 且 duration_sec > 0
  ↓
② 时长判定：duration_sec ≥ quest.duration_sec × 0.9（10% 容差）
   累计型任务：周期窗口内累计值 ≥ accumulate.target（读取 quest_progress 本地缓存）
  ↓
③ 双向判定：双方均以 active 状态离开；任一方中途挂断/静音 > 总时长 30% → 不计
  ↓
④ 质量判定：avg_rtt_ms ≤ 500 且 packet_loss ≤ 15%（本地采样）；不达标 → 不计
  ↓
⑤ 媒体判定：视频任务要求双方摄像头开启累计均 ≥ 50% 时长（本地统计）
  ↓
⑥ 对象判定：target 匹配（见下表）
  ↓
⑦ 频控预检（本地）：同一好友对今日 ≥2 / 本周 ≥5、本日 ≥3 任务 → 不计
  ↓
⑧ 通过 → 批量写入（Firestore）：
   - call_records/{callId}（valid_for_quest=true，终态）
   - quest_progress 更新（completed_count +1 或累计值）
   - user_stats 更新（连击/累计时长/余额/等级）
   - counters 频控计数 +1（规则强制增量与上限）
  ↓
⑨ Firestore Security Rules 校验：字段合法值域、增量=1、终态不可改；违反则整批拒绝（客户端回滚本地乐观更新）
```

### 3.2 对象匹配规则

| target | 判定条件 |
|---|---|
| `any` | 任意好友 |
| `close_friend` | 好友带 close_friend 标签 |
| `family` | 好友在 family 分组 |
| `new_friend` | 与该好友首次通话（无历史 call_record） |
| `old_friend` | 与该好友上次通话距今 ≥ quest.min_last_called_days（默认 7） |

### 3.3 防刷与风控（Firestore 计数器 + 规则）

| 规则 | 值 | 强制方式 |
|---|---|---|
| 单次通话计次上限 | 1 次（即使 2h+，仍计 1 次） | call_records 字段上限 + 客户端逻辑 |
| 同一好友对每日计次上限 | 2 | counters/{pairDaily}_{pairId}_{date}，规则增量 +1 且 ≤2 |
| 同一好友对每周计次上限 | 5 | counters/{pairWeekly}_{pairId}_{week}，同上 ≤5 |
| 用户单日计任务上限 | 3 | counters/{userDailyQuests}_{uid}_{date}，同上 ≤3 |
| 用户单周计任务上限 | 10 | counters/{userWeeklyQuests}_{uid}_{week}，同上 ≤10 |
| 复杂风控（24h 通话 ≥ 12h 等） | **不可实现** | 无 Functions，删除该规则（见 tech-architecture-spec §7） |

> 规则实现示例（Security Rules）：`request.resource.data.count == resource.data.count + 1 && request.resource.data.count <= 2`

---

## 4. 奖励计算

```text
最终奖励 = 基础奖励 × 连击加成 × 随机惊喜

连击加成（仅 daily 且 streak_eligible 任务）：
  streak < 7       → ×1.0
  7 ≤ streak < 30  → ×1.5
  streak ≥ 30      → ×2.0

随机惊喜：每周第 1 次完成 weekly 任务时，10% 概率 ×2（幸运奖励），并伴随特殊动效
```

**无 Functions 实现说明**：
- 奖励计算在客户端执行，写入 user_stats 时经 Security Rules 校验"字段只增不减、增量 ≤ 单任务奖励上限"。
- **幸运奖励（10% 随机）为已知降级**：客户端伪随机可被逆向绕过。若上架前不接受，可改为确定性规则（如"每周第 3 次完成周任务必定掉落"），由客户端实现、规则约束频次；此调整不影响数值表结构。

---

## 5. 推送与提醒策略（无 Functions：本地通知）

| 提醒 | 触发时机 | 配额 | 实现 |
|---|---|---|---|
| 今日任务提醒 | 用户本地时区 09:00（若未完成） | 1 条/日 | 本地通知（flutter_local_notifications） |
| 连击预警 | 21:00（若今日未完成且 streak ≥3） | 1 条/日 | 本地通知 |
| 任务到期提醒 | 周任务/月度挑战到期前 24h | 低频 | 本地通知 |
| 奖励到账 | 判定写入完成 → UI 即时更新 | 事件型 | 无需推送 |
| 好友请求/呼叫 | App 打开/前台时 | — | Firestore 实时监听（冷启动不可达，见 product-design-spec 6.3） |

- 用户可关闭任何类别；营销类默认关闭（合规要求）。
- 勿扰时段（默认 23:00-07:00）不提醒。
- **远程推送（FCM/APNs）不可用**：发送需可信服务端，列为未来扩展（补 Cloud Functions 后启用）。
