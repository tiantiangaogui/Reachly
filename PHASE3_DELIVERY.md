# Reachly — 阶段 3 交付说明（服务端 + iOS 配置）

> 日期：2026-09-20
> 适用对象：接手 iOS 构建 / App Store 提审的技术人员
> 前置文档：`MVP_COMPLETION_REPORT.md`（最小闭环实现）、`DEVELOPMENT_PLAN.md`（开发计划）

本文只讲**非代码配置**部分：Firestore 规则、Firebase 账号体系、iOS 工程配置、签名与提审前的待办。代码实现在 `reachly_app/`。

---

## 0. 阶段 3 待办完成情况

| # | 待办 | 状态 | 说明 |
|---|---|---|---|
| 1 | Firestore 替换 SharedPreferences | ✅ 已完成并验证 | 采用**本地优先 + 云端镜像**（§5），非「云端替换本地」。6 个集合全部实测落库（§6.1） |
| 2 | 本地通知调度 | ✅ 已完成 | `zonedSchedule` 每日 19:00 / 20:30，免打扰窗口 23:00–07:00。Web 走 no-op 并如实告知用户 |
| 3 | Apple Sign-In 真实接入 | ✅ 已完成（iOS 侧） | nonce SHA-256 + `OAuthProvider('apple.com')`；Web/Android 降级为匿名登录（仍拿真实 uid） |
| 4 | iOS 打包配置 | ✅ 已完成 | Bundle ID `com.reachly.app`、`GoogleService-Info.plist` 注册、Info.plist 权限与后台模式（§3） |
| 5 | **Agora RTC 接入** | ⏸ **未做（有意推迟）** | 需两台真机双向通话才能验证，当前环境无法闭环。质量采样仍是本地合成值，见 §4 |

> 第 5 项推迟的理由：Agora 的接入正确性只能在**双设备实时通话**下验证
> （音视频流是否真正互通、Token 是否被接受、网络切换是否恢复）。
> 在没有第二台设备的情况下写完代码也只是「看起来接好了」，
> 反而会给接手人一个虚假的完成信号。相关的前置信息（App ID、
> Certificate 处置、Token 升级路径）已整理在 §4，接手人可直接施工。

### 已知未覆盖项

- **Android 的 Apple 登录**：需要额外的 Apple Service ID + `apple_web_redirect_uri`，本 MVP 不覆盖。
- **iOS 提审阻塞项**：应用图标、`PrivacyInfo.xcprivacy`、Xcode 侧 Sign In with Apple capability、
  隐私政策 URL、Agora Token 服务。清单见 §3.3。

---

## 1. Firestore 安全规则（已部署）

### 1.1 现状

Reachly 的数据挂在共享 Firebase 项目 `emouse-b2ee7` 的 `apps/reachly/...` 下（多租户模式，与 BabyBloom / StoryForge / BuckLog 共用同一项目）。

**该项目的通用规则原本对 Reachly 是宽松的**：

```
match /apps/{appId}/{collection}/{docId} {
  allow read: if request.auth != null && appId != 'babybloom';
  ...
}
```

这条规则是为了不误伤 StoryForge 等旧应用而保留的。对 Reachly 来说它意味着：**任何登录用户能读写所有人的数据** —— 包括别人的通话记录、成就进度、账号统计。阶段 3 已把它收回。

### 1.2 已部署的收严策略

| 集合 | 读 | 写 | 说明 |
|---|---|---|---|
| `quests` | 登录即可 | **禁止** | 任务模板。允许写就能改 `duration_sec=0` 或 `reward_ember=99999` |
| `achievements` | 登录即可 | **禁止** | 同上 |
| `user_stats/{uid}` | 仅本人 | 仅本人 | docId 必须等于自己的 uid |
| `users/{uid}` | 仅本人 | 仅本人 | 同上 |
| `users/{uid}/friends/{friendId}` | 仅本人 | 仅本人 | **好友子集合必须单独成块**，见 §1.6 |
| `user_achievements/{uid}_{code}` | 仅本人 | 仅本人 | docId 前缀必须是自己的 uid |
| `quest_progress/{uid}_...` | 仅本人 | 仅本人 | 同上 |
| `call_records/{uid}_...` | 仅本人 | **仅创建** | 不可更新/删除 —— 否则可把 10 秒通话改成 300 秒 |
| `counters/{uid}_...` | 仅本人 | 仅自增 | 数值只能单调不减，防倒拨频控 |
| `reports/{id}` | 仅提交者 | 仅创建 | 只增不改，防篡改举报记录 |
| `friendships/{pairId}` | 仅双方 | **禁止** | 双向文档，写留给未来服务端 |
| `calls/{callId}` | 仅双方 | 参与者 | 信令状态机 |
| 其它未点名集合 | **全禁** | **全禁** | fail-closed，将来加集合忘了配规则会直接报错而非悄悄放行 |

### 1.3 部署方式

首次部署（把 reachly 段合并进共享规则集）：

```bash
cd C:\project\Reachly
export HTTPS_PROXY=http://127.0.0.1:7897
"C:/Users/谈谈谭宝宝/.workbuddy/binaries/python/envs/default/Scripts/python" \
    _tools/deploy_reachly_rules.py --deploy
```

后续增量补丁（改 reachly 段内的内容，**推荐用这个**）：

```bash
"C:/Users/谈谈谭宝宝/.workbuddy/binaries/python/envs/default/Scripts/python" \
    _tools/patch_friends_rule.py --deploy
```

⚠️ 两者区别很重要：`deploy_reachly_rules.py` 以 `_tools/current_rules.txt`
（**首次部署前**的快照）为基准做文本替换，线上已有 reachly 段时再跑会插入
**第二份重复段**导致编译失败。`patch_friends_rule.py` 先拉线上生效规则做幂等
补丁，可以反复执行。要再改 reachly 段内容，请以 `patch_friends_rule.py` 为模板。

不带 `--deploy` 时两个脚本都只做 dry-run（校验用例但不写线上）。

### 1.4 越权验证

```bash
# 真实 REST 交叉攻击（两个匿名账号，20 项）
"C:/Users/谈谈谭宝宝/.workbuddy/binaries/python/envs/default/Scripts/python" \
    _tools/attack_reachly.py

# 规则层回归套件（21 项，直接从线上拉规则来测）
"C:/Users/谈谈谭宝宝/.workbuddy/binaries/python/envs/default/Scripts/python" \
    _tools/test_reachly_rules.py
```

- `attack_reachly.py`：**20/20** 全部按预期拒绝/放行。覆盖读别人统计、写别人成就进度、
  改自己通话记录时长、伪造 `reporterId`、写未授权集合等。
- `test_reachly_rules.py`：当前 **21/21**。

### 1.5 ⚠️ 规则写法铁律（踩过的坑）

**必须用完整路径 match，不要嵌套。** 反例：

```
match /apps/reachly/{collection}/{docId} {
  match /quests/{questId} {          // ← 这个子段永远不生效
    allow read: if request.auth != null;
  }
}
```

父段路径里的 `{collection}/{docId}` 会把 `quests/daily_hello` 整个吃掉，子段的 allow 根本不参与求值。表现是**语法合法、编译通过、但任何读都 403**，极易误判为权限配置问题。正确写法：

```
match /apps/reachly/quests/{questId} {
  allow read: if request.auth != null;
  allow write: if false;
}
```

最小对照复现脚本：`_tools/diag_rules3.py`（父段+子段 → FAILURE，完整路径 → SUCCESS）。

### 1.6 ⚠️ 兜底块会「遮蔽」子集合（第二个坑，2026-09-20 修复）

规则集末尾有一条 fail-closed 兜底：

```
match /apps/reachly/{unlisted}/{docId} {
  allow read, write: if false;
}
```

它的两个通配段会把 **`users/{uid}/friends/{friendId}` 整条路径吃掉**，于是：

```
match /apps/reachly/users/{userId} { allow read, write: ... }   // ← 对子集合无效
match /apps/reachly/users/{userId}/friends/{friendId} { ... }   // ← 必须补这一条
```

**症状很有欺骗性**：客户端 `pushFriends` 是 fire-and-forget，被拒只打 `debugPrint`，
所以界面一切正常（本地 SharedPreferences 有好友），但云端 `users/{uid}/friends`
一行都没有。只有做「服务端回读」才能发现。

已通过 `_tools/patch_friends_rule.py` 补齐并部署（幂等脚本，可重复执行）。

### 1.7 ⚠️ `firebaserules:test` 的 state 语义（第三个坑）

`testResults[].state` **不是**「规则放行/拒绝」，而是「这条用例是否达到 expectation」：

| expectation | 规则实际放行 | state |
| --- | --- | --- |
| `ALLOW` | 放行 | `SUCCESS` |
| `ALLOW` | 拒绝 | `FAILURE` |
| `DENY` | 拒绝 | **`FAILURE`** |
| `DENY` | 放行 | **`SUCCESS`** |

即：**DENY 用例「通过」的表现是 `FAILURE`**。把 `state` 当原始判定读，会得出
「所有拒绝用例都放行了」这种荒谬结论。判定一条用例是否通过，一律看 `state == 'SUCCESS'`。

另外两个测试用例本身的陷阱：
- 跨用户用例必须用**两个不同 uid**，共用一个 uid 时写的是自己的路径，会被正常放行。
- 规则的 `rulesetName` 是**相对资源名**（`projects/p/rulesets/id`），直接喂 `urlopen` 会报
  `unknown url type`，需补 `https://firebaserules.googleapis.com/v1/` 前缀。

回归套件：`_tools/test_reachly_rules.py`（21 条用例，覆盖 CRUD、跨用户、模板只读、
未知集合兜底、未登录）。当前 **21/21**。

---

## 2. Firebase 账号体系

### 2.1 已注册的应用

| 平台 | Bundle ID / 包名 | Firebase appId |
|---|---|---|
| Web | — | `1:50856080505:web:7fe0f5c422d3cd8055d0a8` |
| iOS | `com.reachly.app` | `1:50856080505:ios:f3fa9d6e1470654c55d0a8` |

`GoogleService-Info.plist` 已下载并注册进 Xcode 工程（`Runner/` 目录 + Resources 构建阶段）。

> **注意**：Flutter 脚手架生成的 `project.pbxproj` 不会自动包含手动添加的文件。`GoogleService-Info.plist` 必须显式注册到 4 个地方（`PBXBuildFile` / `PBXFileReference` / `PBXGroup` / `PBXResourcesBuildPhase`），否则编译能过但运行时 Firebase 报 `could not find default app`。注册脚本：`_tools/register_ios_plist.py`。

### 2.2 登录方式

| 平台 | 实现 | 说明 |
|---|---|---|
| iOS / macOS | **真实 Apple Sign-In** | `sign_in_with_apple` → `OAuthProvider('apple.com')` 凭据 → `signInWithCredential` |
| Web / Android | **匿名登录** | 拿到**真实 Firebase uid**，数据归属正常 |

Web 的匿名登录不是「假登录」：uid 是真实的，数据跨设备延续也成立，只是没有 Apple 身份。这样 Web 预览与 iOS 共用同一套数据层，便于开发期验证。

> ⚠️ **Android 需要额外配置**（未做）：`sign_in_with_apple` 在 Android 上需要走 Web 流程，要配 `apple_web_redirect_uri` 与 Apple Developer 后台的 Service ID。本 MVP 不覆盖 Android。

### 2.3 Apple 开发者后台需要配置的项

接手的人需要确认以下配置（我无法访问 Apple 后台）：

1. **App ID**：`com.reachly.app`，勾选 **Sign In with Apple** capability
2. **Xcode 工程**：Target → Signing & Capabilities → 添加 **Sign In with Apple**
3. **Firebase 控制台**：Authentication → Sign-in method → 启用 **Apple** 与 **Anonymous**
4. **Apple Service ID**（仅 Android 需要，见 2.2）

---

## 3. iOS 工程配置

### 3.1 已完成的改动

| 项 | 值 | 位置 |
|---|---|---|
| Bundle ID | `com.reachly.app` | `ios/Runner.xcodeproj/project.pbxproj` |
| 显示名 | `Reachly` | `ios/Runner/Info.plist` → `CFBundleDisplayName` |
| 相机权限描述 | 说明用途为视频通话，仅通话双方可见 | `NSCameraUsageDescription` |
| 麦克风权限描述 | 说明用于通话，不录音不存储 | `NSMicrophoneUsageDescription` |
| 相册权限描述 | 用于选择头像 | `NSPhotoLibraryUsageDescription` |
| 后台模式 | `audio` / `voip` / `remote-notification` | `UIBackgroundModes` |
| ATS | 允许任意加载（Agora WebRTC 需要） | `NSAppTransportSecurity` |

> 权限描述文案会**原样出现在系统弹窗里**，App Store 审核会对照描述与实际调用是否一致。改权限用途时务必同步改这里。

### 3.2 iOS 构建步骤（在 macOS 上执行）

```bash
cd reachly_app
flutter pub get
cd ios && pod install && cd ..
flutter build ios --release
```

然后在 Xcode 中：

1. 打开 `ios/Runner.xcworkspace`（**不是** `.xcodeproj`）
2. Signing & Capabilities → 选择 Team，确认 Bundle ID 为 `com.reachly.app`
3. 添加 **Sign In with Apple** capability
4. 确认 `Runner` target → Build Phases → Copy Bundle Resources 里有 `GoogleService-Info.plist`
5. Product → Archive → Distribute App

### 3.3 上线前必须补的（当前缺失）

| 项 | 说明 | 阻塞提审 |
|---|---|---|
| **App 图标** | `Assets.xcassets/AppIcon.appiconset` 仍是 Flutter 默认占位图 | **是** |
| **启动图** | `LaunchScreen.storyboard` 是默认白底 | 否（但建议换） |
| **隐私清单** | `PrivacyInfo.xcprivacy` 需要声明收集的数据类型 | **是**（2024-05 起强制） |
| **Sign In with Apple** | 需在 Xcode 加 capability（见 3.2） | **是** |
| **隐私政策 URL** | 提审时需填写 | **是** |
| **Agora App Certificate** | 见下方第 4 节 | **是** |

---

## 4. ⚠️ 安全：Agora App Certificate 处置

`c83e644f0ca8412ca4299f6fed96222e` 是 App ID（可进客户端）。
App Certificate `<AGORA_APP_CERTIFICATE — 见 _deploy/.env，不入文档>` **仅用于服务端签发 Token，严禁进客户端或 git 仓库**。

当前采用**无证书模式**（客户端仅带 App ID 入频道）。这在 MVP 阶段可接受，但上架前必须评估升级为 Token 模式：

- **风险**：无证书模式下，任何人反编译 App 拿到 App ID 后都能加入任意频道
- **缓解**：频道名使用随机 UUID（已实现）
- **升级路径**：需要服务端签发 Token → 当前无 Cloud Functions，需要新增一个轻量服务

**建议**：若上架前无法部署 Token 服务，至少在 App Store 审核备注中说明频道名随机化策略。

---

## 5. 数据层设计（供接手人理解）

### 5.1 本地优先 + 云端镜像

```
用户操作 → SharedPreferences（同步写，唯一读源）
                ↓ fire-and-forget
         Firestore apps/reachly/...（异步镜像）
```

- **读路径永远走本地**：离线可用、冷启动不白屏
- **写路径先落本地再推云端**：推送失败只记日志、不回滚本地，避免网络抖动丢掉用户刚赚到的进度
- **云端不可用时整条链路静默降级**为纯本地模式，用户无感

⚠️ **这个设计的代价要记住**：写入失败是完全静默的（只打 `debugPrint`），
所以「界面正常」**不等于**「云端写成功」。任何涉及云端的改动，都必须用
`_verify/assert_pass_path.py` 做一次**服务端回读**才算验证过 ——
本阶段的「好友子集合被兜底块遮蔽」（§1.6）就是这样漏了一整个阶段才发现的。

各集合的归属路径：

| 集合 | 文档 id 约定 | 归属校验方式 |
|---|---|---|
| `user_stats` | `{uid}` | `userId == request.auth.uid` |
| `users/{uid}/friends` | `{friendId}` | 父段 `userId == request.auth.uid` |
| `quest_progress` | `{uid}_{questId}_{periodStart}` | `progressId.matches(uid + '_.*')` |
| `call_records` | `{uid}_{startedAt毫秒}` | `callId.matches(uid + '_.*')` |
| `counters` | `{uid}_daily_{date}` | 前缀 + 数值单调递增 |
| `user_achievements` | `{uid}_{code}` | `achId.matches(uid + '_.*')` |

### 5.2 为什么不做「云端权威」

MVP 无 Cloud Functions，判定在客户端。若做成云端权威，客户端照样能伪造数据 —— 那只是把假数据从本地搬到了云端。当前定位是**跨设备延续 + 备份**，防作弊等级为「中」，见 `tech-architecture` 文档 §7。

### 5.3 email 与 uid

- `uid` 来自 Firebase Auth，是云端数据归属的**唯一依据**，所有 docId 都内嵌它
- 网络完全不可用时回退到 `local-{时间戳}`，此时云端同步不生效（用户无感，但换设备接不上）

---

## 6. 快速自检清单

```bash
cd C:\project\Reachly

# 1. 规则层回归（应输出 pass=21/21）—— 直接从线上拉规则来测，最权威
export HTTPS_PROXY=http://127.0.0.1:7897
"C:/Users/谈谈谭宝宝/.workbuddy/binaries/python/envs/default/Scripts/python" \
    _tools/test_reachly_rules.py

# 2. 真实 REST 越权攻击（应输出 pass=20/20）
"C:/Users/谈谈谭宝宝/.workbuddy/binaries/python/envs/default/Scripts/python" \
    _tools/attack_reachly.py

# 3. 云端数据回读（把 <uid> 换成实际 uid；6 项集合应全 PASS）
"C:/Users/谈谈谭宝宝/.workbuddy/binaries/python/envs/default/Scripts/python" \
    _verify/assert_pass_path.py <uid> --lists

# 4. 代码质量
cd reachly_app
export PATH="/c/flutter/bin:$PATH"
flutter analyze          # 应输出 No issues found
flutter test             # 应输出 All tests passed

# 5. Web 预览
flutter build web --release
cd build/web && python -m http.server 8099
# 浏览器打开 http://127.0.0.1:8099
```

### 端到端验证脚本（浏览器侧）

```bash
cd C:\project\Reachly\_verify
NODE="C:/Users/谈谈谭宝宝/.workbuddy/binaries/node/versions/22.22.2-3/node.exe"

# 不达标通话（20 秒）：只验 call_records 的写路径
$NODE verify_cloud_write2.js

# 达标通话（320 秒，跑满 Daily Hello 的 300 秒门槛）：
# 走 settleCall()，会写 stats / quest_progress / call_records /
# counters / user_achievements，并触发 pushFriends
$NODE verify_pass_path.js
```

注意：`verify_pass_path.js` 需要 **320 秒** 才能跑完，这是任务门槛决定的，不是卡死。

Web SDK 走 gRPC-Web，所有写复用一条 `POST /Write/channel`，
**网络面板里看不到具体文档路径** —— 判断「哪些集合落库了」必须靠
`assert_pass_path.py` 在服务端回读，不能靠浏览器网络面板。

### 6.1 最近一次完整验证结果（2026-09-20）

| 验证项 | 命令 | 结果 |
|---|---|---|
| 规则层回归 | `_tools/test_reachly_rules.py` | **21/21** |
| 好友补丁前后对比 | `_tools/patch_friends_rule.py` | **19/19**（补丁前 17/19） |
| 真实 REST 越权攻击 | `_tools/attack_reachly.py` | **20/20** |
| 达标通话浏览器闭环 | `_verify/verify_pass_path.js` | **7/7**，8 次云端写全 200 |
| 云端数据回读 | `_verify/assert_pass_path.py <uid>` | **7/7** |
| 静态分析 | `flutter analyze` | No issues found |
| 单元测试 | `flutter test` | +38 All tests passed |

云端回读实测落库内容（达标通话后）：

| 集合 | 行数 | 关键字段 |
|---|---|---|
| `user_stats/{uid}` | 1 | `totalCalls=1` `totalDurationSec=323` `emberBalance=10` `streakDays=1` |
| `quest_progress/{uid}_daily_hello_2026-09-20` | 1 | `completedCount=1` `accumulatedValue=323` |
| `call_records/{uid}_{ts}` | 1 | `passed=true` `questId=daily_hello` `durationSec=323` |
| `counters/{uid}_daily_{date}` | 1 | `userDailyQuests=1` `pairDaily={f_tom:1}` |
| `user_achievements/{uid}_{code}` | 22 | 进度 + 解锁标记 |
| `users/{uid}/friends/{friendId}` | 5 | Alex/Emma/Jake/Mia/Tom，含 bondLevel/status/tags |

> 验证结束后测试数据已清理（56 个文档 + 1 个攻击探针），
> 模板集合 `quests`(10) / `achievements`(22) 保留完好。


---

## 7. 代理说明（本机网络环境）

Firebase / Firestore 域名在本机需经代理访问：

```bash
export HTTPS_PROXY=http://127.0.0.1:7897
export HTTP_PROXY=http://127.0.0.1:7897
```

Puppeteer 验证脚本需要 `--proxy-server` + `--proxy-bypass-list=127.0.0.1;localhost`（代理只用于外网，本地预览必须直连）。详见 `_verify/verify_cloud_write2.js`。
