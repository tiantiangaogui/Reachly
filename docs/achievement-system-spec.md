# Reachly 成就系统规格（Achievement System Spec）

> 版本：v1.0 ｜ 关联文件：`config/achievements.json`（机器可读配置，开发时以此文件数据为准）
> 本文件是成就系统的权威规格。任何成就数值调整，必须同步更新 `config/achievements.json` 与本文件表格。

---

## 1. 成就定义模型

| 字段 | 类型 | 说明 | 示例 |
|---|---|---|---|
| `code` | string | 唯一标识（snake_case） | `streak_7` |
| `category` | enum | `first_light`/`streak`/`deep_talker`/`bond_milestone`/`connector`/`moments`/`hidden` | `streak` |
| `title_en` | string | 英文标题 | `7-Day Flame` |
| `description_en` | string | 英文描述 | `Complete daily quests 7 days in a row` |
| `condition_type` | enum | 见 1.1 | `streak` |
| `condition_value` | int \| object | 达成阈值 | `7` |
| `hidden` | bool | 是否隐藏（解锁前不展示） | `false` |
| `reward_ember` | int | Ember 奖励 | `100` |
| `reward_xp` | int | XP 奖励 | `150` |
| `badge_asset` | string | 徽章资源 key | `badge_streak_7` |

### 1.1 条件类型（condition_type）

| condition_type | 判定对象 | condition_value 示例 | 说明 |
|---|---|---|---|
| `first_call` | call_record | `true` | 完成首次有效通话 |
| `streak` | user_stats.streak_days | `7` | 连击天数 ≥ 阈值 |
| `total_duration_sec` | user_stats.total_duration_sec | `36000`（10h） | 累计有效通话时长 |
| `call_count` | user_stats.total_calls | `50` | 累计有效通话次数 |
| `bond_calls` | friendships（与同一好友） | `100` | 与同一好友累计通话次数 ≥ 阈值 |
| `connector` | 去重好友数 | `10` | 与 ≥N 位不同好友通话过 |
| `time_based` | call_record 时段 | `{"type":"early_bird"}` | 指定时段/星期完成通话 |
| `calendar` | 日历模式 | `{"pattern":"saturday_7weeks","friend":"same"}` | 与同一好友连续 7 个周六通话 |

---

## 2. 完整成就清单（MVP 种子数据，共 22 个，含 2 隐藏）

| code | category | title_en | condition_type | condition_value | hidden | ember | xp |
|---|---|---|---|---|---|---|---|
| `first_call` | first_light | First Light | first_call | true | false | 50 | 80 |
| `streak_3` | streak | Warm-Up | streak | 3 | false | 40 | 60 |
| `streak_7` | streak | 7-Day Flame | streak | 7 | false | 100 | 150 |
| `streak_14` | streak | Fortnight Fire | streak | 14 | false | 250 | 350 |
| `streak_30` | streak | Monthly Ember | streak | 30 | false | 500 | 700 |
| `streak_60` | streak | Two-Month Torch | streak | 60 | false | 1000 | 1400 |
| `streak_100` | streak | Century Bond | streak | 100 | false | 2000 | 2500 |
| `deep_1h` | deep_talker | Getting Real | total_duration_sec | 3600 | false | 60 | 90 |
| `deep_10h` | deep_talker | Deep Talker | total_duration_sec | 36000 | false | 300 | 450 |
| `deep_50h` | deep_talker | Marathon Speaker | total_duration_sec | 180000 | false | 800 | 1100 |
| `deep_100h` | deep_talker | 100-Hour Club | total_duration_sec | 360000 | false | 1500 | 2000 |
| `deep_500h` | deep_talker | Lifetime Voice | total_duration_sec | 1800000 | false | 5000 | 6000 |
| `bond_10` | bond_milestone | Getting Closer | bond_calls | 10 | false | 80 | 120 |
| `bond_50` | bond_milestone | Ride or Die | bond_calls | 50 | false | 400 | 550 |
| `bond_100` | bond_milestone | Soul Bond | bond_calls | 100 | false | 800 | 1000 |
| `connector_5` | connector | Social Starter | connector | 5 | false | 100 | 150 |
| `connector_10` | connector | People Person | connector | 10 | false | 200 | 280 |
| `connector_25` | connector | Social Butterfly | connector | 25 | false | 500 | 700 |
| `connector_50` | connector | Connector | connector | 50 | false | 1000 | 1300 |
| `early_bird` | moments | Early Bird | time_based | {"type":"early_bird","before_hour":7} | false | 100 | 150 |
| `night_owl` | moments | Night Owl | time_based | {"type":"night_owl","after_hour":23} | false | 100 | 150 |
| `lucky_7` | hidden | Lucky Saturdays | calendar | {"pattern":"saturday_7weeks","friend":"same"} | **true** | 250 | 350 |

**合计（MVP）**：22 个成就；隐藏 2 个（`lucky_7` + 预留 `cross_timezone` 二期）。

---

## 3. 解锁逻辑

### 3.1 判定引擎（客户端触发 + 规则强制）

> 架构基线：无 Cloud Functions。成就判定在客户端执行，写入经 Firestore Security Rules 校验。

- 客户端在两类时机触发成就判定：
  1. **通话结束写入 call_records 后**：计算增量指标（时长、次数、对象、时段），对可能受影响的成就做增量判定（按 category 索引候选成就）。
  2. **quest_progress / user_stats 更新后**：streak、累计值变化触发 Streak / Deep Talker 类成就判定。
- 达成即写入 `user_achievements`（文档 ID = `{uid}_{code}`），奖励并入 user_stats 的批量更新，UI 即时展示庆祝弹窗。
- Security Rules 强制：`user_achievements` 仅本人可写；`unlocked_at` 为终态（已解锁文档不可再改，保证只发一次奖）。

### 3.2 时间类判定细节

| 类型 | 规则 |
|---|---|
| `early_bird` | 通话开始时间（用户本地时区）< 07:00 |
| `night_owl` | 通话开始时间 ≥ 23:00 |
| `calendar`（lucky_7） | 与**同一好友**、连续 7 个周六（自然周）各有 ≥1 次有效通话；跨周断裂则计数清零 |

### 3.3 去重与幂等

- 成就文档 ID = `user_achievements/{uid}_{code}`（Firestore 文档 ID 天然唯一），重复达成写入同一文档会被规则拒绝或覆盖为终态，保证只发一次奖。
- 同一通话事件可能同时满足多个成就（如 `first_call` + `connector_5`），客户端在一次 Firestore batch 中完成全部写入（batch ≤ 500 次写）。

---

## 4. 等级与段位

| 段位 | Level 区间 | 升级所需累计 XP（估算） |
|---|---|---|
| Bronze 青铜 | 1-10 | 0-1200 |
| Silver 白银 | 11-20 | 1201-3600 |
| Gold 黄金 | 21-35 | 3601-8500 |
| Platinum 铂金 | 36-50 | 8501-16000 |
| Diamond 钻石 | 51+ | 16001+ |

- 升级公式（建议）：`levelUpXP(n) = 80 × n^1.35`（具体数值由数值策划校准）。
- 等级只升不降；升级解锁：头像框、任务位扩容、装扮商店商品。

---

## 5. 徽章呈现规则

- 每个成就对应 1 枚徽章（`badge_asset`）。
- 三档状态：**灰**（未解锁，含进度）、**彩**（已解锁）、**流光**（达成 2 倍阈值，如 streak_100 达到 200 天时流光化）。
- 徽章墙：个人主页展示，用户自定义展示顺序（默认按解锁时间）。
- 隐藏成就解锁前在墙上的占位显示为"？？？"。
