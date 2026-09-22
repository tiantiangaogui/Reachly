# Reachly 基本功能开发计划（MVP 最小闭环）

> 状态：**阶段 0–3 已落地；阶段 3.5 代码与数据模型已完成并通过验证，双设备互拨待用户实机验收**
> 依据：`docs/*.md` + `config/*.json` 全套规格
> 决策记录（2026-09-20 第二次修订，对齐实际实现）：
> 1. 开发边界 = **最小闭环**（非 27 页全量）
> 2. Agora RTC = App ID + Certificate **已接入**（**有证书模式**：App ID 已开证书，
>    `token: ''` 会被网关拒；token 由**自建同域 token server** 签发，证书不进客户端）
> 3. Firebase = **复用 emouse-b2ee7 共享项目**，数据放 `apps/reachly/` 下（多租户模式）
> 4. Apple 登录 = **唯一正式登录入口**（iOS 真实 Apple Sign-In；Web 降级为匿名登录）。
>    **邮箱密码登录仅为测试入口**（见 §10），正式上线前隐藏。
> 5. iOS Bundle ID = **com.reachly.app**（已定）
> 6. UI 基准 = **design-prototype/**（Figma Make 生成的原型源码，figma.site 预览的同源代码），Flutter 实现尽量还原
> 7. 好友关系 = **云端邀请码 + 双向 `friendships/{pairId}`**（不再是本地假码/假好友）
> 8. 数据层 = **本地优先 + Firestore 镜像**（SharedPreferences 唯一读源，云端做跨设备延续与备份）

---

## 0. 本次修订说明（2026-09-20 第二次）

上一版计划撰写于 Agora 接入之前，多处状态已过时。本次按实测结果对齐：

| 项 | 上一版计划写的 | 实际情况（本次修订） |
|---|---|---|
| Agora RTC | 「未接入」，`ActiveCallPage` 用模拟质量采样 | **已接入**：真实引擎 + 真实 token + 真实质量采样，无任何伪造指标 |
| 通话凭证模式 | 「MVP 无证书模式，只用 App ID」 | **有证书模式**：必须由服务端签发 AccessToken2；token server 已自建并线上验证通过 |
| Apple 登录 | 「MVP 先 mock，点击直进」 | **真实 Apple Sign-In 已实现**（iOS）；Web 降级为真实 Firebase 匿名登录 |
| 数据层 | 「SharedPreferences（MVP）；Firestore 留阶段 3」 | **Firestore 同步已上线**（`apps/reachly/...` 多租户 + 收严规则已部署） |
| 好友系统 | 「本地生成 6 位码」 | 本地假码 → **本次改为云端邀请码 + 双向关系**（阶段 3.5） |
| 判定引擎 | — | 8 步判定全实现，正向/反向路径均已实测留痕 |
| `flutter test` | 37/37 | **52/52**（新增 14 条 token 来源边界用例） |
| Firestore Rules | 「⏳ 待收严」 | **已收严并部署**（含 fail-closed 兜底、docId 前缀校验、friendships 只读） |
| 风险 #2 | 「无证书模式 App ID 泄露 → channel 用随机 UUID」 | **已作废**：改为有证书模式 + 自建 token server；channel 命名见 `buildChannelId` |

---

## 1. 最小闭环定义

一条完整可走通的用户旅程，覆盖从冷启动到关系沉淀的全部核心能力：

```text
欢迎/年龄门 → Apple 登录 → 权限请求
   → 添加好友（云端邀请码 / 邀请链接，双向关系）
   → 今日任务卡（每日主任务）
   → 一键发起 1 对 1 视频通话（Agora 真实音视频）
   → 通话结束 → 客户端判定结算
   → 奖励（Ember + XP + 连击）
   → 成就解锁（22 徽章墙）
   → 关系档案沉淀（Bond）
   → 设置（隐私/账号删除/举报）
```

## 2. 基本功能清单（P0）

| 模块 | 功能 | 对应页面 | 依赖凭证 |
|---|---|---|---|
| 账号 | Apple Sign-In + 年龄门 + 权限 | p01/p04/p05/p06 | Firebase Auth |
| 好友 | 云端邀请码 + 邀请链接 + 好友列表 | p11/p21 | Firestore |
| 通话 | 1对1 视频/语音 + 计时 + 挂断 | p30/p31/p32/p33 | Agora App ID + **服务端 Token** |
| 任务 | 每日主任务 + 判定结算 | p10/p40 | tasks.json |
| 奖励 | Ember + XP + 连击火焰 | p34/p35 | — |
| 成就 | 22 徽章墙 + 基础解锁 | p13/p50/p51 | achievements.json |
| 设置 | 隐私政策 + 账号删除 + 举报 | p60/p62/p63 | 合规文案 |
| 系统 | 空态 / 断网 / 启动加载 | p70/p71/p74 | — |

**延后（v1.1+）**：装扮商店、预约任务、周任务挑战赛、订阅（Plus IAP）、贴纸、分享、多人房间、Android。

## 3. 开发阶段与里程碑

### 阶段 0 · 工程初始化 ✅ 已完成（2026-09-20）
- [x] Flutter 项目脚手架（`reachly_app/`，Clean Architecture 目录）
- [x] 设计令牌 → ThemeData（`lib/app/theme/colors.dart` 逐值对齐 index.css @theme；Light/Dark 双版）
- [x] 动效参数移植（`lib/app/widgets/animated_widgets.dart`：breathe/pulse-ring/float-up/scale-pop/particle-burst）
- [x] Riverpod DI + go_router（`StatefulShellRoute.indexedStack` 5 分支）
- [x] Firebase SDK 已接入 + Agora SDK 已接入
- [x] `config/*.json` → `assets/config/`（运行时由 `ReachlyStore` 加载，数值单一权威源）

### 阶段 1 · 账号 + 数据层 ✅ 已完成
- [x] 年龄门（13+ 硬拦，无绕过路径）+ 权限请求页（camera/mic 必需，通知可选）
- [x] Apple 登录：**iOS 真实 `sign_in_with_apple`**（nonce → SHA-256 → OAuthProvider('apple.com') → `signInWithCredential`）；
      Web/无 Apple 能力时降级为 **Firebase 匿名登录**（仍是真实 uid，数据归属正常）
- [x] 数据层：**本地优先 + 云端镜像** —— SharedPreferences 为唯一读源（离线可用、冷启动不白屏），
      每次写入异步推 Firestore；云端不可用整条链路静默降级
- [x] 5 个 Model + 序列化（quest/achievement/friend/call_record/user）
- [x] Firebase 种子数据已写入 `apps/reachly/`（quests×10 + achievements×22）

### 阶段 2 · 核心闭环 ✅ 已完成
- [x] **通话：Agora RTC 真实接入**
      - 有证书模式：token 由自建 token server 签发（同域相对路径 `/api/agora/token`）
      - token 续期已接 `onTokenPrivilegeWillExpire` / `onRequestToken`（否则超 1 小时会被静默踢断）
      - 质量指标全部来自引擎回调（`onRtcStats` / `onRemoteVideoStats`），无本地估算
      - 无摄像头/无权限时逐项降级为纯语音，不阻断入会
- [x] 任务面板（每日 1+1~2 / 每周 3 / 每月 2，确定性生成）
- [x] 客户端判定管道（8 步全实现 + 逐条留痕 + 失败原因人性化）
- [x] UI 还原：28 个页面全部落地，逐页对照 `design-prototype/src/pages/*.tsx`

### 阶段 3 · 激励 + 合规 ✅ 已完成
- [x] 奖励发放（Ember + XP + 连击系数 + 等级曲线）
- [x] 成就墙（22 徽章 + 三态 locked/unlocked/luminescent + 隐藏成就）
- [x] 举报/拉黑 + 隐私设置 + 账号删除（App Store 合规三件套）
- [x] Firestore 收严规则已部署（含 fail-closed 兜底；`apps/reachly/{unlisted}` 一律拒绝）
- [ ] 本地通知未调度（偏好已存，`notifyEnabled` / `doNotDisturb` 仅落盘）

### 阶段 3.5 · 真实账号体系 + 好友关系 + 双设备互拨 🔄 进行中
本阶段解决「两个真实设备能否互相拨通」这件事 —— 这是产品的核心卖点，之前
一直缺三块地基：**每个用户是同一个稳定账号**、**好友关系是云端真实的**、
**两端能推出同一个频道名**。

- [x] `users/{uid}` 云端档案：昵称 + 邀请码 + email（登录后写入）
- [x] `invite_codes/{code}` 索引集合：邀请码 → uid 反查
      （`users/{uid}` 是**只有本人可读**的，没有索引就无法「用别人的码找到别人」）
- [x] 邀请码加好友：**双向** `friendships/{pairId}`（`pairId = uidA_uidB` 排序后拼接，
      两端算出的 pairId 必须一致；客户端可写，规则相应放开）
- [x] 好友列表接真实数据：昵称来自关系文档冗余 `names` 映射，替换本地硬编码假好友
      （`ReachlyStore.purgeFakeFriends()` 负责清理老安装里的 `f_mia` 种子）
- [ ] 双设备互拨：channel / uid 由**真实 uid 对**派生（见 §4 频道名铁律），
      代码与单测已就位 —— **端到端由用户在两台设备上实测**

### 验证基线（2026-09-20 第三次修订）
| 项目 | 结果 |
|---|---|
| `flutter analyze lib/ test/` | No issues found |
| `flutter test` | **80/80 通过**（新增 12 条邀请码/pairId + 13 条频道名/uid 派生 + 7 条邮箱池约定） |
| `flutter build web --release` | √ Built build\web |
| Firestore 规则用例（本地） | **26/26 PASS**（新增 14 条：邀请码 6 + 好友关系 8），随后已部署 |
| 好友关系数据模型（真实 Firestore） | **10/10 PASS**（`_tools/verify_friend_flow.py`，REST 扮演双客户端） |
| 浏览器闭环（注册→首页） | **7/7 通过**，零运行时错误 |
| 正向路径（4:49 通话） | **4/4 通过**：8 步判定全绿 → 奖励页 `+10 Ember / +20 XP` → 徽章解锁页 `First Light +50 Ember · +80 XP` |
| 反向路径（0:08 通话） | 正确拒绝：`Almost there! 5 more min would have done it.` |
| 第⑤步专项 | 语音通话 292 秒被正确拦截：`Turn your camera on next time to count this quest.` |
| 线上 token server | `GET /api/agora/token` → 200 / `007` 前缀 / 195 B；Agora 侧 `P2PConnection.onConnectionStateChange(connected)` |
| 线上健康检查 | `{"ok":true,"appIdSet":true,"certSet":true}` |

**好友链路 10/10 明细**（`verify_friend_flow.py`）
```
1) 邀请码反查 uid              2/2  码→uid 可查；不存在的码为空
2) 两端算出同一 pairId         2/2  顺序无关；并给出「不排序即分裂」的反例
3) 双向关系两端都读得到        2/2  A 写入后，A 与 B 各自都能查到同一条
4) 昵称冗余在关系文档          2/2  users/{uid} 只有本人可读，名字必须冗余
5) 幂等                        1/1  重复加不产生第二条（文档 id 固定）
6) 清理                        1/1  测试数据零残留
```


**8 步判定实测留痕（达标通话）**
```
QUEST CHECK
  ✓ Call connected      4:49
  ✓ Long enough         4 min of 5 min needed
  ✓ Both stayed         You both stayed on the call
  ✓ Connection quality  86 ms · 2.1% loss
  ✓ Camera on           100% on camera
  ✓ Right person        Tom fits this quest
  ✓ Daily limit         0 / 3 quests today
```

### 阶段 4 · 提审 + 上架（后置）
- [ ] **上线前隐藏邮箱密码测试入口**（见 §10，改一个常量即可）
- [ ] TestFlight 内测
- [ ] 隐私政策 + App Store 审核材料

> **当前线上状态**：`https://reachly-live.app.workbuddy.host/` 已部署本次构建
> （入口 `main.49f0cb521db2346f.js`，含邀请码加好友 + 测试用邮箱入口）。
> 真实浏览器验证 **6/6 通过**：零错误 / 已渲染 / **Apple 仍是主入口** /
> 邮箱测试入口已渲染 / 实际加载的是内容哈希新名 / 未加载旧的无哈希入口。
> token 服务同域正常（`{"ok":true,"appIdSet":true,"certSet":true}`，
> token 200 / `007` 前缀）。
>
> ⚠️ 旧地址 `reachly-app.app.workbuddy.host` 指向另一个 app
> （`wbapp_tr5PHTJhERNVbP1txV25JU`，缺声道 Web 桥接），**不要访问它**。
> 正式地址是 `reachly-live`（`wbapp_jIiVHDKA9331hv3nKhErGm`）。


## 4. 关键技术决策（已定）

| 决策 | 结论 | 备注 |
|---|---|---|
| 状态管理 | Riverpod | 规格指定 |
| 本地存储 | SharedPreferences（实现） | 规格原写 Drift + Hive；MVP 实际用 SharedPreferences 已够，关系型查询未成为瓶颈 |
| 通话凭证 | **Agora 有证书模式**：App ID 客户端内置，AccessToken2 由服务端签发 | 证书**绝不进客户端**；token server 已自建并线上验证 |
| token 端点 | **同域相对路径** `/api/agora/token`，运行时按 `Uri.base` 解析 | 天然同源、不用 CORS、一个构建产物适用于所有环境 |
| 频道名 | `reachly_<friendId>_<YYYYMMDD>` | **只由双方共享的信息推导**，见下方铁律 |
| 频道内 uid | FNV-1a(`"$selfId|$peerId"`) mod 2^31 | 我算出的 `peerUid` 恰等于对端算出的 `localUid` |
| Firebase | 复用 emouse-b2ee7，数据 `apps/reachly/` 下 | 多租户隔离，沿用 storyforge/bibliomancy 模式 |
| 好友关系 | 云端邀请码 + 双向 `friendships/{pairId}` | 见阶段 3.5 |
| 防作弊等级 | 中（客户端判定 + 规则约束） | 已知降级，见 tech-architecture §7 |

### 4.1 频道名铁律（踩过两次，都无报错）

`buildChannelId` **只能**用「这段关系」的标识（好友 uid）+ 日期。曾经踩过两个坑，
现象完全一样：**两端都 join 成功、都在推流，但互相看不见，且零报错**。

1. 带过 `Random.secure()` 随机后缀 → 两端后缀必然不同。
2. 修掉随机后缀后，把**自己的 userId** 拼了进去 → 两端 userId 本来就不同。

> 把「自己的 id」写进共享频道名是**概念性错误**：唯一能保证两端一致的是
> 「这段关系」本身，或服务端下发的频道名。uid 才需要区分两端（`buildRtcUid`），
> 频道名不需要。

### 4.2 Firestore 规则铁律（踩过，表现为「语法合法但全部 403」）

`apps/reachly/` 下的规则必须全部用**完整路径** `match`，例如
`match /apps/reachly/quests/{questId}`。

**不要**先写父段 `match /apps/reachly/{collection}/{docId}` 再在里面嵌子段 ——
父段路径里的 `{collection}/{docId}` 会把 `quests/daily_hello` 整条吃掉，
子段的 `allow` 根本不参与求值。表现是「语法合法、编译通过、但任何读都 403」。

同类坑：末尾那条 fail-closed 兜底 `match /apps/reachly/{unlisted}/{docId}`
（`allow: if false`）会把 `users/{uid}/friends/{friendId}` 整条吃掉，
所以**子集合必须单独成块**。否则客户端是 fire-and-forget，失败只打到
`debugPrint`，现象是「界面有好友、云端一行都没有」。

### 4.2.1 查询规则铁律：读规则不能判文档 id（踩过，表现为「加了好友但列表为空」）

**症状**：两个账号互加邀请码，双方都提示添加成功，但好友列表永远是空的。

**根因**：`friendships` 的 `read` 规则原来判的是**文档 id**：

```
allow read: if pairId.split('_')[0] == request.auth.uid || ...
```

这在 `doc(pairId).get()`（按 id 精确取）下没问题。但客户端读好友走的是
**查询**：`.where('members', arrayContains: uid)`。

Firestore 对查询的判定标准是「**仅凭查询条件本身**就能证明规则恒成立」，
**不允许**「先返回候选、再逐条过滤」—— 这就是 “rules are not filters”。
查询条件里只有 `members`，推不出 `pairId` 的任何一段，于是 Firestore
拒绝**整条查询**，返回 `403 PERMISSION_DENIED`（**不是返回空集**）。

**实测证据**（`_tools/repro_friend_query.py`，真实账号 token）：

| 操作 | 结果 |
|------|------|
| A 写 `friendships/{pairId}` | HTTP 200 ✅ |
| 同一个 A 跑 array-contains 查询 | HTTP 403 ❌ |

**修法**：

| 操作 | 判什么 | 为什么 |
|------|--------|--------|
| `read` | `request.auth.uid in resource.data.members` | 查询条件里有 `members`，可证明 |
| `create` | `pairId.split('_')` 含自己 + `members` 含自己 + `members.size()==2` | 按精确 id 写，`pairId` 可证明 |
| `update` | `request.auth.uid in resource.data.members`（**用 resource 不是 request**） | 否则外人能把自己插进别人的关系 |
| `delete` | `request.auth.uid in resource.data.members` | 只允许成员解除 |

**两个连带教训**：

1. **`create` 与 `update` 必须分开写，不能合并成 `create, update`**。
   实测：合并写法下，外人 C 带 `members: [A, C]` 去写 A↔B 那段的 `pairId`，
   因为 `C ∈ 新 members`、`pairId` 也对得上，**规则直接放行（HTTP 200）** ——
   这是一个真实的越权漏洞。分开后 `update` 要求「**已经在** `resource.data.members` 里」，
   C 既建不了也改不了。

2. **`rulesets:test` 端点不填充 `resource.data`**（实测报 `Null value error`）。
   任何引用 `resource.data` 的规则在那里都只会得到 FAILURE，无法判定 ——
   这个盲区正是本 bug 藏身之处（原规则判 `pairId`，恰好在该端点里可测，
   于是「测试全绿」却线上必坏）。
   现在 `_tools/deploy_reachly_rules.py` 对这类用例显式打 `SKIP` 并提示，
   **真正的验收必须跑 `_tools/verify_friend_read_live.py`**
   （真实 Auth token + 真实后端，12 条用例覆盖读写双向与越权）。

**规则**：**凡是客户端会用 `where()` 查询的集合，读规则只能判「查询条件里出现过的字段」。**
反过来，判文档 id 的规则只能用于 `doc(id).get()` 这种精确取。

### 4.2.1b 「存在性探测」读：读**不存在**的文档不能被拒（踩过，表现为「填了对方的码但加不上」）

**症状**：注册两个全新账号，互相填对方邀请码，界面直接报
`Couldn't add them. Try again.`，好友列表始终为空。

**这是与 4.2.1 并列的**第二条**独立根因** —— 4.2.1 修好之后症状依旧，
因为加好友流程在**读**这一步就已经死了，根本走不到写。

**根因**：`addFriendByCode` 写之前要先判断「是不是已经是好友」：

```dart
final DocumentSnapshot snap = await ref.get();   // account_service.dart:239
if (snap.exists) return AddFriendResult.alreadyFriends;
await ref.set({...});
```

对**全新的一对用户**，这份文档**不存在**。此时规则里的
`request.auth.uid in resource.data.members` 因为 `resource` 为 null 而求值出错，
规则判**拒** → `get()` 抛 `permission-denied` → `set()` 那行永远执行不到。

**实测证据**（`_verify/live/diag_sdk_rw_truth.js`，浏览器里真 SDK + 真登录态）：

| 步骤 | 修复前 | 修复后 |
|------|--------|--------|
| `get()` 不存在的文档 | **★ permission-denied** | 成功 `exists=false` ✅ |
| `set()` 写入 | 成功 | 成功 ✅ |
| `get()` 已存在的文档 | 成功 `exists=true` | 成功 `exists=true` ✅ |
| `array-contains` 列表查询 | 成功 `size=1` | 成功 `size=1` ✅ |
| `delete()` | 成功 | 成功 ✅ |

**关键**：除「读不存在的文档」之外，**其余全部本来就正常**。所以修复只需两处。

**修法**（两层，缺一不可）：

1. **规则层** —— 让 `read` 显式放行「文档不存在」这一路：
   ```
   allow read: if request.auth != null
              && (resource == null
                  || request.auth.uid in resource.data.members);
   ```
   放行它不泄露任何数据：不存在就是不存在，拿不到任何别人的内容。

2. **客户端层** —— 存在性探测失败**不阻断写入**。反正后面都要写一次，
   只有 `set()` 的结果才决定成败；把 `ref.get()` 单独包一层 try/catch，
   失败只 `debugPrint` 并继续。这样即使规则/索引/网络再出问题，
   也不会让「加好友」在探测这一步被静默掐死。

**⚠️ 仪器可信度铁律（这一条差点误判整个排查）**：

| 通道 | 在本环境的实测行为 | 能否作规则判据 |
|------|------------------|--------------|
| `rulesets:test` | 不填充 `resource.data`，报 `Null value error` | ❌ |
| REST `.../databases/(default):commit` | 恒返回 **404** HTML | ❌ |
| REST `:runQuery` | 即便 `allow read: if true` 也 **403** | ❌ |
| REST `documents/{path}` GET / PATCH / DELETE | 正常 | ✅（仅限精确 id 读写） |
| **浏览器里的 firebase-js SDK** | 真实 WebChannel 行为 | ✅✅ **唯一可信的查询判据** |

排查过程中，`:runQuery` 恒 403 曾把人引向「规则被父段吃掉」的错方向，
花了大量轮次做无谓的规则对照实验。**结论：凡涉及 `where()` 查询的正确性，
必须用 `_verify/live/diag_sdk_rw_truth.js` 这种「真 SDK + 真登录」的探针，
不能拿 REST 的 `:runQuery` 当证据。**

**规则**：**凡是客户端可能 `get()` 一个「可能不存在」的文档做存在性判断，
读规则必须写成 `resource == null || <成员条件>`。**

### 4.2.1c 字段掩码更新：`merge: true` 会**抹掉**未提及的字段（踩过，第二重同症状根因）

「填了对方的 code 却加不上好友」有两个**互相独立**的根因，4.2.1b 是第一个，
这里是第二个。它更隐蔽，因为**现场完全没有任何报错**。

`invite_codes/{code}` 一份文档同时承担两件事：

1. `code → uid` 的映射 —— 别人靠它反查「这个码是谁的」
2. `code → nickname` 的展示位 —— `users/{uid}` 仅本人可读，
   所以别人想知道我的名字只能从这里读

昵称回填只该动第 2 件事。但早期写的是：

```dart
_invites.doc(code).set({'nickname': nickname}, SetOptions(merge: true));   // ❌
```

`merge: true` 在 Web 端会退化成**整文档替换**。实测（REST 等价形态）：

| 写入形态 | 结果 | 回填后文档字段 |
|---|---|---|
| `PATCH /invite_codes/{c}` body=`{fields:{nickname}}` | 200 | **`['nickname']` ← uid/code 被抹掉** |
| `PATCH /invite_codes/{c}?updateMask.fieldPaths=nickname` | 200 | `['uid','code','nickname']` ✅ |

后果：码还在，但「码 → uid」的映射断了。别人拿这个码来加好友，
反查返回空 → 界面提示查不到这个人 → **加好友永久失败**，且零报错。

**修法**：用真正的字段掩码，未点名的字段原样保留。

```dart
_invites.doc(code).set({'nickname': nickname},
    SetOptions(mergeFields: AccountService.inviteBackfillMask));   // ✅ 掩码 = ['nickname']
```

规则侧再加一道兜底：`invite_codes` 的 `update` 断言

```
resource.data.uid  == request.auth.uid
&& resource.data.uid  == request.resource.data.uid
&& resource.data.code == request.resource.data.code
```

即「改完之后 uid / code 必须和改之前一模一样」。字段一旦被抹掉，规则直接拒写
—— 把一次静默的数据损坏变成一次显式的失败。

**规则**：**凡是「只改某几个字段」的写入，一律用 `SetOptions(mergeFields: [...])`，
不要用 `merge: true`；并在规则里用「新旧值相等」断言未提及字段没被改动。**

### 4.2.1d 字段掩码通道下 `request.resource.data` 的语义（决定了规则能写什么）

这条是 4.2.1c 的必然推论，但它把「规则该怎么写」限死得很窄，单独记。

本环境 REST 的字段掩码更新与 SDK 的 `update()` 走**同一条求值路径**，
在这条路径上 `request.resource.data` **只携带「本次改动的字段名」**：
字段的**值读不到**，`in` 判存在同样是假。逐项实测（每次只改一个变量）：

| 规则表达式 | 结果 |
|---|---|
| `request.resource.data.nickname == 'AliceNew'` | 403（值读不到） |
| `request.resource.data.uid == auth.uid` | 403（值读不到） |
| `request.resource.data.size() > 0` | 200（只反映变更集） |
| `'nickname' in request.resource.data` | 403 |
| `'nickname' in request.resource.data.keys()` | 200 |
| `keys().hasOnly(['nickname'])` | 200 —— **但对「nickname + uid 一起改」也 200，白名单形同虚设** |
| `diff(resource.data).affectedKeys().hasOnly([...])` | 403 —— **恒假** |
| `resource.data.uid == auth.uid`（旧值） | 200 ✅ |
| `get(...).data.nickname == request.resource.data.nickname` | 403 |

结论：

- **`diff().hasOnly(...)` 当字段白名单 = 永远拒绝**，会让回填静默失效。
  它是 Firestore 文档里最推荐的写法，在本环境**不可用**。
- `keys()` 是**同时假**的：`hasOnly` 太松（放行多字段），`hasAny == false` 太紧
  （带 mask 时 keys() 会含全部被掩码列出的字段）。**两边都不能当白名单。**
- 唯一稳的写法是**用新旧值相等表达「这个字段没被改动」**，完全绕开 `keys()`/`diff()`。
- 但「新值」在本通道读不到，所以**值级校验（如"昵称必须等于档案里的昵称"）
  在这条路径上做不到**。冒充防护改由**归属**承担：`resource.data.uid` 钉死
  「码属于谁」，改别人的码一律 403；昵称取值的正确性由客户端保证。

**规则**：**字段掩码通道上，规则只信 `resource.data`（旧值）；不要用
`request.resource.data.<field>` 的值、`in`、`keys()` 或 `diff()` 做字段级白名单。**

### 4.2.2 空列表必须能区分「成功为空」与「失败」

`fetchFriends()` 早期返回裸 `List<Friend>`，把「查询成功、确实没有好友」和
「查询失败（403/网络）」压缩成同一个空列表。调用方看到空列表就认为是
「真的没好友」，于是：

- 一次权限错误 → 好友列表永远空白，且**零报错**（异常只打在 `debugPrint`）；
- `syncFriendsFromCloud(deleteOnEmpty: true)` 会把本地好友**全清掉**。

现在返回 `FriendsFetchResult{friends, succeeded, failure}`，
只有 `succeeded == true` 且列表为空时才允许清空本地。
回归测试见 `reachly_app/test/friends_sync_semantics_test.dart`。

**规则**：**任何「读失败」与「读到空」都表现为空结果的接口，返回值必须带成功标志。**

### 4.3 Firestore REST 查询铁律（本机环境专用，用于脚本验证）

本机 gRPC 到 `firestore.googleapis.com:443` 握手会被中断
（`503 ... tcp handshaker shutdown`），所以 `_tools/verify_friend_flow.py`
这类验证脚本改走 **REST**。REST 有三个**静默失败**的坑：

1. **PATCH body 必须是 `{"fields": {name: Value}}`**，不能把整个 dict 包成
   一个 `mapValue`（否则 `400 Unknown name "fields" at 'document.fields[0].value'`）。
2. **GET 返回的是 `{"name":..., "fields": {<name>: <Value>}}`** —— 外面套了一层
   `fields`，里层每个值还是 `{"stringValue": ...}` 包装。直接 `.get('uid')`
   永远是 `None`，看起来像「写入没生效」，其实只是读法错了。
3. **`:runQuery` 在嵌套集合层级上不可用**（实测）：
   - `collectionId` **不能含 `/`** → `"reachly/friendships"` 报 400；
   - 但 `parent=.../documents/apps/reachly` + `collectionId=friendships`，
     对一个 `list` 明确能列出、`get` 明确能读到的文档 **依然返回空集**，
     且 `parent` 取根 / 取 `apps` / 取 `apps/reachly` 三种写法结果都是空。
     不报错、只给空 —— 极易误判成「功能没生效」。

   因此脚本里定位集合一律用**`list` 拿全量再本地过滤**。
   注意这只影响 REST 脚本：Flutter SDK 用真实路径解析，不受此限。


## 5. 配置落地状态（2026-09-20 第二次修订）

| 项 | 状态 | 说明 |
|---|---|---|
| Firebase 数据命名空间 | ✅ 已初始化 | `apps/reachly` 文档 + 10 任务 + 22 成就种子数据已写入 |
| Agora App ID | ✅ 已接入 | `c83e644f0ca8412ca4299f6fed96222e`（客户端内置） |
| Agora App Certificate | ✅ 已接入 | `<AGORA_APP_CERTIFICATE — 见 _deploy/.env，不入文档>`（⚠️ **仅服务端 token server 持有，严禁进客户端/进 git**） |
| Token server | ✅ 已自建并线上验证 | 与静态站点**同端口同域**部署（平台只暴露一个公网端口） |
| Apple 登录 | ✅ 已实现 | iOS 真实 Apple Sign-In；Web 降级匿名登录（真实 uid） |
| iOS Bundle ID | ✅ 已定 | `com.reachly.app`（Firebase iOS app 已注册） |
| Firestore Security Rules | ✅ 已收严并部署 | 含 fail-closed 兜底；本次阶段 3.5 需再增改（见下） |
| 邮箱密码登录 | ⚠️ **测试专用** | 默认开启，上线前改为常量关闭（见 §10） |

### 5.1 数据隔离模式（关键）

Reachly 沿用项目既有的**多租户**模式，数据全部挂在 `apps/reachly` 文档的子集合下：

```text
apps/reachly                          # 元数据文档（appId/name/schemaVersion）
apps/reachly/quests/{quest_id}        # 任务模板 ×10（已种子化）
apps/reachly/achievements/{code}      # 成就模板 ×22（已种子化）
apps/reachly/users/{uid}              # 用户档案（昵称/邀请码/email）—— 仅本人可读
apps/reachly/users/{uid}/friends/{friendId}   # 好友镜像（本地列表的云端备份）
apps/reachly/invite_codes/{code}      # 邀请码索引：code → uid【阶段 3.5 新增】
apps/reachly/friendships/{pairId}     # 双向关系，pairId = 排序后 uidA_uidB【阶段 3.5 放开写】
apps/reachly/call_records/{callId}
apps/reachly/quest_progress/{uid}_{questId}_{periodStart}
apps/reachly/user_achievements/{uid}_{code}
apps/reachly/user_stats/{uid}
apps/reachly/inventories/{uid}_{itemId}
apps/reachly/counters/{counterId}
apps/reachly/calls/{callId}           # 信令（通话状态机）
apps/reachly/reports/{reportId}       # 举报
```

> ⚠️ `users/{uid}` 是**仅本人可读**的（规则如此设计）。这正是必须有
> `invite_codes/{code}` 索引集合的原因 —— 否则「拿别人的邀请码找到别人的 uid」
> 这件事在客户端根本做不到。

### 5.2 邀请码设计

- 字符集 `ABCDEFGHJKLMNPQRSTUVWXYZ23456789`（**排除易混的 0/O/1/I**），长度 6
- 生成方：首次登录后写入 `users/{uid}.inviteCode` + `invite_codes/{code}` 索引
- 兑换方：读 `invite_codes/{code}` → 拿到对端 uid → 两端各写一次
  `friendships/{pairId}`（`pairId` 由两个 uid 排序后拼接，保证两端一致）
- 隐私：邀请码**不含**姓名/邮箱/手机号；兑换后仅暴露对端自己设置的昵称

## 6. 待用户确认项

| 项 | 用途 | 状态 |
|---|---|---|
| iOS Bundle ID | 已定 `com.reachly.app`；Firebase iOS app 已注册 | ✅ 已闭环 |
| 是否开始建 Flutter 工程 | 阶段 0 起点 | ✅ 已开工并完成阶段 0–3 |
| 隐私政策 URL | 上架合规 | ⏳ 阶段 4 需要 |
| 邮箱测试入口何时隐藏 | 上线前 | ⏳ 用户指定「正式上线时隐藏」，届时改 `kEnableEmailLogin = false` |

## 7. UI 设计原型（权威视觉参考）

> 来源：用户提供的 Figma Make 文件（`产品页面设计.make`）解包出的完整源码仓库，已归档至 `design-prototype/`。
> 在线预览：https://folder-oval-20789332.figma.site/
> 技术栈：React + TypeScript + Tailwind CSS v4 + Vite（Figma Make 自动生成）。
> 生成依据：Figma Make 参考了本仓库的 `docs/ui-design-spec.md`，令牌与 `config/design-tokens.json` **逐值一致**。

### 7.1 原型覆盖的 13 个页面（正好是最小闭环主体）

| 原型文件 | 对应规格页面 | 说明 |
|---|---|---|
| `pages/SignIn.tsx` | p05 | 火焰 logo + 双头像插画 + 三登录按钮 |
| `pages/Today.tsx` | p10 | 问候行 + 主任务卡 + 副任务进度环 + 好友推荐 + 周进度 |
| `pages/Friends.tsx` | p11 | 好友列表（Bond 排序） |
| `pages/CallCenter.tsx` | p12 | 快速发起 + 最近通话 |
| `pages/Achievements.tsx` | p13 | 徽章墙 |
| `pages/Profile.tsx` | p14 | 等级/Ember/徽章预览 |
| `pages/QuestBoard.tsx` | p40 | 任务面板（今日/本周/月度） |
| `pages/CallSetup.tsx` | p30 | 发起呼叫（媒体类型选择） |
| `pages/IncomingCall.tsx` | p31 | 来电/呼出（脉冲环动效） |
| `pages/ActiveCall.tsx` | p32 | 通话中（计时器 + 控制条 + 弱网提示） |
| `pages/CallSummary.tsx` | p33 | 通话结束（判定结果） |
| `pages/Reward.tsx` | p34 | 奖励庆祝（粒子动效 ×6） |
| `pages/Unlock.tsx` | p51 | 成就解锁庆祝 |

组件：`components/StatusBar.tsx`（状态栏）、`components/TabBar.tsx`（5 Tab 中键凸起）。

**原型未覆盖**（按 ui-design-spec.md 补充实现）：p01 Welcome、p04 年龄门、p06 权限、p20/p21 好友详情/添加、p35 任务完成态、p50 徽章详情、p60-p63 设置类、p70 空态、p71 断网、p74 Splash。

### 7.2 从原型提取的设计事实（与规格的差异点）

| 项 | 原型实际值 | 规格文档值 | 采信 |
|---|---|---|---|
| 字体 | **Plus Jakarta Sans**（Google Fonts） | SF Pro / Roboto | **原型**（用户要求尽量还原；Flutter 用 google_fonts 加载） |
| 画布 | 393×852（iPhone 15 Pro） | 同 | 一致 |
| 全部色板/阴影 | 与 design-tokens.json 逐值一致 | — | 一致 |
| 状态点色 | online=绿 / available=琥珀 / offline=灰 tertiary | 同 | 一致 |
| Bond 徽标色 | Close=#F5A623 / Friend=#7BA05B / Acquaintance=#8A827A | 同 | 一致 |
| 动效 | breathe / pulse-ring / float-up / scale-pop / shimmer / particle×6（关键帧已在 index.css） | 概述性 | **原型**（关键帧参数可直接移植 Flutter 动画） |

### 7.3 UI 还原工作流（开发时执行）

1. 实现某页面前，先读 `design-prototype/src/pages/{Page}.tsx` 拿布局结构、间距、颜色、文案。
2. 视觉细节（颜色/圆角/阴影/动效参数）以原型代码为准；机制数值（Ember/XP/时长门槛）仍以 `config/*.json` 为准。
3. 原型中的假数据（Sam/Mia/Jake/Alex、Unsplash 头像、"Lv 12"、"6" 连击）仅作布局参考，实现时接真实数据。
4. 原型未覆盖的页面按 `docs/ui-design-spec.md` 对应页面的 LAYOUT_PROMPT 实现，风格向原型对齐。

## 8. 数值权威源（开发时只认这些）

- 任务模板：`config/tasks.json`（10 个）
- 成就模板：`config/achievements.json`（22 个）
- 数据模型：`config/data-models.json`
- 设计令牌：`config/design-tokens.json`
- 任何数值调整须**双写** md 表格 + json，且 `version` 递增。

## 9. 已知风险（开发时需注意）

1. **被叫冷启动不可达**（无远程推送）→ 产品依赖预约式通话；MVP 先接受前台监听。
   `calls/{callId}` 信令规则已就位，前台监听可实现，但 App 未前台时无法叫醒。
2. ~~无证书模式 App ID 泄露风险~~ → **已作废**。现为有证书模式，token 由自建
   token server 签发，证书不进客户端。频道名固定规则见 §4.1。
3. **频控单文档 1 写/秒** → 同对好友高频通话概率争用，可接受。
4. **幸运奖励 10% 随机** → 客户端伪随机可逆向，属已知降级。
5. **邀请码可枚举**（6 位、字符集 32）→ 空间约 10.7 亿，实际注册用户数远小于此，
   枚举成本高于收益。兑换时加「不能加自己 / 已是好友则复用」校验，并受频控约束。
6. **`friendships` 客户端可写** → 双向关系需两端各写一次，客户端做不到原子性。
   已知降级：可能出现「A 的好友列表有 B，B 的没有」的单边状态。缓解方式是
   两端各自**写入自己的那一份**（`friendships/{pairId}` 两端都写，读时任一端读到即可），
   并在 UI 上允许重试。彻底修需要 Cloud Functions。

## 10. 邮箱密码登录（测试专用，上线前隐藏）

> 需求原文：「登陆哪里继续保持原来的 只有 Apple 登录（Web 降级为匿名登录）；
> 增加的邮箱登陆只是用于测试 正式上线的时候会隐藏的」

**正式登录入口保持 Apple 单按钮不变**，邮箱密码登录是**附加的测试入口**：

| 项 | 约定 |
|---|---|
| 位置 | 登录页底部，一条**不显眼**的文字链（灰色小字），不占版面 |
| 开关 | `lib/core/services/email_auth.dart` 里的 `kEnableEmailLogin` 常量 |
| 关闭方式 | 改为 `false` → 入口与弹层**完全不渲染**（不留占位、不留空白） |
| 用途 | 两个真实设备各注册一个邮箱账号 → 互加好友 → 验证双设备互拨 |
| 实现 | `FirebaseAuth.createUserWithEmailAndPassword` / `signInWithEmailAndPassword` |
| 错误文案 | 映射 `email-already-in-use` / `weak-password` / `invalid-email` / `invalid-credential` / `too-many-requests` 为自然英文提示，不暴露原始异常 |

**为什么走邮箱密码而不是匿名**：匿名账号在 Web 上清理 localStorage 就丢了，
无法在两台设备上稳定复现「同一个账号」，做双设备互拨验证时不可用。
邮箱密码给出的是**同一 Firebase 项目下的两个稳定 uid**，与 Apple 登录的
数据归属规则完全一致（都写 `apps/reachly/users/{uid}`）。

### 10.1 ⚠️ 共享 Auth 用户池（实测踩坑，2026-09-20）

**现象**：用户报「邮箱登陆的时候 总是显示邮箱已存在 无法创建登陆账号登陆」。

**根因（已用真实后端复现）**：本项目复用 `emouse-b2ee7`，它同时承载
FuelTrack / BuckLog / ThingLog / Bibliomancy / Reachly 等多个 App，
**它们共用一个 Firebase Auth 用户池**（`authDomain` 都是
`emouse-b2ee7.firebaseapp.com`）。

后果：用户随手输入的公共邮箱（`abc@gmail.com` / `123456@qq.com` /
`ttt@163.com` 等）**很可能早已被同池的另一个 App 占用**，
注册时报 `EMAIL_EXISTS`，而用户对此毫不知情 —— 表现就是「总是说邮箱已存在」。

实测证据（`_tools/repro_email_exists.py`，直接打 `accounts:signUp`）：

| 邮箱 | 结果 |
|---|---|
| `abc@gmail.com` / `aa@gmail.com` / `123456@qq.com` / `ttt@163.com` | `EMAIL_EXISTS` |
| 随机 `reachly.probe.*@example.com` | **创建成功** |

即**服务端行为正确，是池子被共用**。用户池现状：184 个账号，
其中 37 个带邮箱、147 个匿名。

**修复（两层）**：

1. **补偿路径** —— `register` 遇到 `email-already-in-use` 时，
   先用**同一组凭据**试 `signIn`。成立即说明这本就是同一个人的账号，
   直接放行；不成立才如实报「已注册」并指向登录那条路。
   安全性由 `_tools/verify_email_fix.py` 验证 **4/4**：
   已存在 + 密码对 → 能登进（uid 与首次一致）；已存在 + 密码错 →
   `INVALID_LOGIN_CREDENTIALS` 失败，**不会登进别人的账号**。

2. **弹层内提示** —— 用户填了非 `example.com` 的域名时，邮箱框下方给一句
   `Tip: use a @example.com address. This app shares its account pool with others...`。
   不强制改写（用户可能确实想用已有账号登录），只把问题拦在提交之前。
   填了公共域名 + 报错后**自动切到登录模式**（标题/按钮同步变），
   省掉「看到提示 → 自己找切换按钮 → 再输一遍」三步。

**给测试者的约定**：测试账号请用 `@example.com`（保留域名，
几乎不可能与同池其它 App 的真实用户撞车），**不要用 gmail / qq / 163**。

**验证**：线上真实浏览器 **7/7 通过**（`_verify/live/verify_email_fix_live.js`）：
已占用邮箱+正确密码不再被堵死 / 零运行时错误 / 提示可自解 /
自动切登录模式 / 主按钮变 `Sign in` / 切换按钮变 `Create a new account instead` /
新邮箱正常创建。单测 **80/80**（新增 `test/email_login_pool_test.dart` 7 条）。

> 长期方案（若测试通道要保留）：给本 App 单独建 Firebase 项目，
> 或改用自定义 `tenantId`（Identity Platform）做租户隔离。
> 当前判断不值得 —— 该通道上线即隐藏。

