# Reachly 核心数据模型规格（Data Model Spec）

> 版本：v1.1（无 Cloud Functions 基线）｜ 关联文件：`config/data-models.json`（机器可读定义）
> **物理实现**：Firestore 集合（无自建后端、无 Cloud Functions）；下表为逻辑数据模型，字段与 `config/data-models.json` 一一对应。
> **类型映射**：`uuid` → 文档 ID 或 string 字段；`timestamptz` → Firestore Timestamp；`int/bigint/numeric` → number；`jsonb` → map；`enum` → string（Security Rules 校验取值）；`int[]` → array。
> **唯一约束**：Firestore 无数据库级唯一约束 → 用**文档 ID**（如 friendships 的 pairId、user_achievements 的 `{uid}_{code}`）或规则强制。

---

## 1. 表清单与关系总览

```mermaid
erDiagram
    USERS ||--o{ FRIENDSHIPS : "作为 user_a"
    USERS ||--o{ FRIENDSHIPS : "作为 user_b"
    USERS ||--o{ CALL_RECORDS : "主叫/被叫"
    USERS ||--o{ QUEST_PROGRESS : "持有"
    USERS ||--o{ USER_ACHIEVEMENTS : "解锁"
    USERS ||--o{ USER_STATS : "拥有"
    USERS ||--o{ INVENTORIES : "拥有"
    FRIENDSHIPS ||--o{ CALL_RECORDS : "产生"
    QUESTS ||--o{ QUEST_PROGRESS : "实例"
    ACHIEVEMENTS ||--o{ USER_ACHIEVEMENTS : "实例"
```

---

## 2. 表定义（字段 / 类型 / 约束）

### 2.1 `users` 用户

| 字段 | 类型 | 约束 | 说明 |
|---|---|---|---|
| id | uuid | PK | |
| username | varchar(32) | unique, not null | 显示名 |
| email | varchar(255) | null | 登录邮箱（Firestore 无 DB 唯一约束，注册时客户端预检，存在竞态，已知限制） |
| provider | varchar(16) | not null | `apple` / `google` / `email` |
| timezone | varchar(64) | not null default 'America/New_York' | IANA 时区 |
| age_group | enum | not null | `adult`(18+) / `teen`(13-17)；13 以下禁止注册 |
| push_token | varchar(255) | null | 保留：远程推送 token（当前不可用，预留 FCM 扩展，见 tech-architecture-spec §7） |
| status | enum | not null default 'active' | `active` / `suspended` / `deleted` |
| created_at | timestamptz | not null | |

### 2.2 `friendships` 好友关系

| 字段 | 类型 | 约束 | 说明 |
|---|---|---|---|
| id | uuid | PK | |
| user_a_id | uuid | FK → users | 约定 user_a_id < user_b_id（规范排序） |
| user_b_id | uuid | FK → users | |
| status | enum | not null default 'pending' | `pending` / `accepted` / `blocked` |
| bond_score | int | not null default 0 | 0-1000 |
| bond_level | enum | not null default 'acquaintance' | `acquaintance`/`friend`/`close_friend`/`best_friend`/`soul_bond` |
| tags | jsonb | null | 标签数组：`["close_friend"]` / `["family"]` |
| first_call_at | timestamptz | null | 首次通话时间 |
| last_call_at | timestamptz | null | 最近通话时间 |
| created_at | timestamptz | not null | |
| 文档 ID | `friendships/{pairId}`（pairId = 排序后的 user_a_user_b） | 天然唯一 |

### 2.3 `call_records` 通话记录

| 字段 | 类型 | 约束 | 说明 |
|---|---|---|---|
| id | uuid | PK | |
| caller_id | uuid | FK → users | 主叫 |
| callee_id | uuid | FK → users | 被叫 |
| friendship_id | uuid | FK → friendships | 冗余关联 |
| started_at | timestamptz | not null | 接通时刻 |
| ended_at | timestamptz | not null | 结束时刻 |
| duration_sec | int | not null | 有效通话秒数 |
| media_type | enum | not null | `video` / `audio` |
| avg_rtt_ms | int | not null | 平均往返时延 |
| packet_loss | numeric(5,2) | not null | 丢包率 % |
| camera_on_a | int | not null | 主叫摄像头开启累计秒数 |
| camera_on_b | int | not null | 被叫摄像头开启累计秒数 |
| valid_for_quest | bool | not null default false | 判定管道是否通过（计入任务） |
| status | enum | not null | `completed` / `missed` / `rejected` / `failed` |
| created_at | timestamptz | not null default now() | |
| 索引 | Firestore 复合索引（caller_id, started_at）/（friendship_id, started_at） | | |

### 2.4 `quests` 任务模板（配置表，与 tasks.json 同步）

| 字段 | 类型 | 约束 | 说明 |
|---|---|---|---|
| id | uuid | PK | |
| quest_id | varchar(64) | unique, not null | 与 `config/tasks.json` 的 quest_id 一致 |
| period | enum | not null | `daily` / `weekly` / `monthly` |
| scenario | enum | not null | 见任务规格 |
| target | enum | not null default 'any' | |
| duration_sec | int | not null default 0 | 0=无时长门槛 |
| accumulate_json | jsonb | null | 累计型任务配置 |
| time_window_json | jsonb | null | 时段限制 |
| weekday | int[] | null | 限星期几 |
| reward_ember | int | not null | |
| reward_xp | int | not null | |
| streak_eligible | bool | not null default false | |
| enabled | bool | not null default true | |
| version | int | not null default 1 | 配置版本（热更新） |

### 2.5 `quest_progress` 任务进度

| 字段 | 类型 | 约束 | 说明 |
|---|---|---|---|
| id | uuid | PK | |
| user_id | uuid | FK → users | |
| quest_id | uuid | FK → quests | |
| period_start | date | not null | 窗口起始（用户时区） |
| period_end | date | not null | 窗口结束 |
| completed_count | int | not null default 0 | 完成次数（累计型为进度值） |
| status | enum | not null default 'active' | `active` / `completed` / `expired` |
| completed_at | timestamptz | null | |
| 唯一约束 | (user_id, quest_id, period_start) | unique | |

### 2.6 `achievements` 成就模板（与 achievements.json 同步）

| 字段 | 类型 | 约束 | 说明 |
|---|---|---|---|
| id | uuid | PK | |
| code | varchar(64) | unique, not null | |
| category | enum | not null | 见成就规格 |
| condition_type | enum | not null | |
| condition_value_json | jsonb | not null | |
| hidden | bool | not null default false | |
| reward_ember | int | not null | |
| reward_xp | int | not null | |
| badge_asset | varchar(255) | not null | 徽章资源 key |

### 2.7 `user_achievements` 用户成就

| 字段 | 类型 | 约束 | 说明 |
|---|---|---|---|
| id | uuid | PK | |
| user_id | uuid | FK → users | |
| achievement_id | uuid | FK → achievements | |
| progress | numeric | not null default 0 | 当前进度（如 63/100） |
| unlocked_at | timestamptz | null | 解锁时间（null=未解锁） |
| 文档 ID | `user_achievements/{uid}_{code}` | 天然唯一 + 终态（只发一次奖） |

### 2.8 `user_stats` 用户统计（高频更新，Firestore 实时文档）

| 字段 | 类型 | 约束 | 说明 |
|---|---|---|---|
| id | uuid | PK | |
| user_id | uuid | FK → users, unique | |
| streak_days | int | not null default 0 | 当前连击 |
| max_streak_days | int | not null default 0 | 历史最高 |
| total_calls | int | not null default 0 | 累计有效通话次数 |
| total_duration_sec | bigint | not null default 0 | 累计有效通话秒数 |
| distinct_friends_called | int | not null default 0 | 去重通话好友数 |
| total_ember | int | not null default 0 | 当前 Ember 余额 |
| total_ember_earned | bigint | not null default 0 | 累计获得 |
| total_xp | int | not null default 0 | 累计 XP |
| level | int | not null default 1 | 当前等级 |
| tier | enum | not null default 'bronze' | 段位 |
| updated_at | timestamptz | not null | |

### 2.9 `inventories` 装扮/道具

| 字段 | 类型 | 约束 | 说明 |
|---|---|---|---|
| id | uuid | PK | |
| user_id | uuid | FK → users | |
| item_id | varchar(64) | not null | 道具 key |
| item_type | enum | not null | `avatar_frame` / `room_theme` / `sticker_pack` / `badge_slot` |
| acquired_at | timestamptz | not null | |
| used | bool | not null default false | 是否已装备 |
| 文档 ID | `inventories/{uid}_{itemId}` | 天然唯一 | |

---

## 3. Firestore 计数器设计（替代原 Redis 键）

无 Functions 基线下，原 Redis 频控/连击缓存迁移为 `counters` 集合文档；Security Rules 以"增量 = 1 且 ≤ 上限"强制：

| 文档路径 | 字段 | 上限 | 说明 |
|---|---|---|---|
| `counters/pairDaily_{pairId}_{yyyyMMdd}` | count | 2 | 同一好友对每日计次 |
| `counters/pairWeekly_{pairId}_{yyyyww}` | count | 5 | 同一好友对每周计次 |
| `counters/userDailyQuests_{uid}_{yyyyMMdd}` | count | 3 | 用户单日计任务数 |
| `counters/userWeeklyQuests_{uid}_{yyyyww}` | count | 10 | 用户单周计任务数 |
| `user_stats/{uid}` | streak_days 等 | — | 连击随用户统计文档更新（规则：只增不减） |

规则示例（Security Rules）：`request.resource.data.count == resource.data.count + 1 && request.resource.data.count <= LIMIT`

**已知限制**：单文档 1 写/秒（同对好友高频并发通话会争用，概率极低可接受）；复杂聚合风控（如 24h ≥ 12h）不可实现，已删除（见 tech-architecture-spec §7）。

---

## 4. 关键写入说明（客户端 batch + 规则约束）

- **通话完成结算（客户端 Firestore batch，≤500 次写）**：
  1. 创建 `call_records/{callId}`（**终态**，valid_for_quest=true）。
  2. 更新 `quest_progress`（completed_count +1 或累计值；规则校验增量 = 1）。
  3. 更新 `user_stats`（total_calls、total_duration_sec、total_ember、total_xp、level、tier、streak_days；规则校验只增不减、增量 ≤ 单任务奖励上限）。
  4. 写入 `user_achievements`（若达成，文档 ID = `{uid}_{code}`，终态不可改）。
  5. 更新 `friendships`（bond_score、last_call_at）。
  6. `counters` 频控计数 +1。
- **一致性**：batch 原子性由 Firestore 保证；跨集合无强事务 → 接受最终一致性；写入失败时客户端回滚本地乐观更新并提示重试。
- **规则为准**：所有字段合法值域、增量、终态由 Security Rules 强制；客户端参数一律不可信。
- **数据保留**：call_records 客户端不主动删除；用户注销删除走 Firebase 控制台/合规流程（无 Functions 时需人工或客户端全量删除）。
