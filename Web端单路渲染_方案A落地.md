# Web 端单路渲染 —— 方案 A 落地说明

> 日期：2026-09-21
> 背景：历经多轮真机测试，视频画面表现反复（有时只出自己、有时只出对方、有时两路全黑）。
> 本文是**最终根因定位**与**方案 A（Web 端只渲染一路）的落地记录**。

---

## 一、最终根因：上游平台限制，非本项目缺陷

### 1.1 官方文档原文

`agora_rtc_engine`（当前 6.6.4）在 pub.dev 上对 Web 支持的描述：

> **Web (alpha)**
> *The `agora_rtc_engine` for web is currently in **alpha** stage, and the
> documentation is incomplete and it has **only been tested on desktop web**
> at this time.*
>
> *...only a **subset** of the Native SDK APIs can be implemented on the web.
> If the APIs return `AgoraRtcException` with a **`-4`** error code, this means
> these APIs are **not supported** at this time.*

两条关键信息：

| 信息 | 含义 |
|---|---|
| 只测过 **desktop** web | 我们在**手机浏览器**上测，本就在官方保证范围之外 |
| `-4` = 不支持 | 解释了屏幕上一直挂着的 `-4` 角标 |

### 1.2 桥接源码实证

`reachly_app/web/vendor/iris-web-rtc.js` 中，渲染相关入口的实现状态：

| 方法 | Web 实现 | 源码证据 |
|---|---|---|
| `setupRemoteVideo_acc9c38` | ❌ **不支持** | `warn("...not supported in this platform!")` + `returnResult(false, ERR_NOT_SUPPORTED)` |
| `setupLocalVideo_acc9c38` | ✅ **有实现** | `return this._impl.setupLocalVideo_acc9c38(canvas)` |
| `setupRemoteVideoEx_522a409` | ✅ 有实现（带 `RtcConnection` 版本） | 转发到 `_impl` |
| `startPreview_4fd718e` | ✅ 有实现 | 转发到 `_impl` |
| `setView_cb1a81f` | ❌ 不支持 | 但它是 `MediaPlayer_setView`，**与视频渲染无关**，已排除 |

**关键不对称：本地渲染有实现，远端渲染（单参数版）没有。**
两路 canvas 并存时非确定性地互抢资源 —— 这精确解释了"时好时坏、每次都不同"。

### 1.3 为什么之前多轮修改都没修好

```
改 Dart 代码  →  只能改变「我们调什么」
              →  改变不了「Web 端实现了什么」
```

`setupRemoteVideo` 在 Web 上**根本没实现**，这不是客户端代码能绕开的。
前几轮把注意力放在 `startPreview`（第 4 轮）上，虽然那一轮的重试确实有意义
（`preview: ready` 从失败变成功，发布链路更稳），但**没有触及真正的病因**。

**教训：当症状表现为「非确定性」时，优先怀疑平台/并发资源争抢，
而不是自己的逻辑分支。**

---

## 二、方案 A：Web 端主动只渲染一路

### 2.1 决策

用户确认：**"两边只是看见对方的画面，不显示自己的画面吧，这样其实影响并不大"**

保留：远端画面 + 双向语音（主链路）
让出：自视图（Web 端降级为摄像头状态图标）

### 2.2 改动清单

| 文件 | 改动 |
|---|---|
| `lib/core/services/rtc_service.dart` | 接口新增能力位 `bool get supportsSelfPreview`；`AgoraRtcService` 实现为 `!kIsWeb` |
| `lib/features/call/active_call_page.dart` | `_SelfPreview` 重写：Web 分支在取控制器**之前**返回图标；原生分支走 `_buildLivePreview` |
| `test/self_preview_probe_test.dart` | 探针改写：把"三条件门控"换成"能力位 + 单调用点"约束，净增 5 条 |

### 2.3 能力位的设计理由

用**能力位**而不是在 UI 里判断平台：

```dart
// 接口层
bool get supportsSelfPreview;

// 实现层
@override
bool get supportsSelfPreview => !kIsWeb;
```

好处：
1. **原生打包后自动变 `true`**，不需要回头改渲染代码；
2. `kIsWeb` 是编译期常量，Web 构建里该分支被整段裁掉，无运行时代价；
3. UI 依赖的是抽象能力，而非平台细节 —— 测试替身可以自由指定。

### 2.4 自视图降级后的三种形态

```
摄像头关 / 不可用  →  videocam_off_rounded  （灰）
平台不出画面（Web） →  videocam_rounded      （正向提示：摄像头是开着的）
原生端            →  真实画面
```

**降级不等于留白**：给一个明确的"摄像头开着"图标，用户才能区分
"这是平台限制"与"我摄像头坏了"。

---

## 三、当前结论与后续

### 3.1 主链路状态

| 环节 | 状态 |
|---|---|
| Token 签发 | ✅ |
| 双端 joinChannel | ✅ |
| uid 正确分配 | ✅ |
| **远端画面** | ✅ 唯一保留的视频路，应稳定 |
| 双向语音 | ✅ |
| 自视图 | ⚪ Web 端有意不提供 |

### 3.2 仍未修（刻意延后）

**D3/D4 —— 挂断后双方都不退出通话页**

- D3：`caller_waiting_page.dart:103` 的 `context.pushReplacement('/call/active')`
  **不带 callId**，而 `router.dart` 从 `queryParameters['callId']` 读 → 空串
  （被叫路径 `call_overlay.dart:215` 是正确的 `'/call/active?callId=$callId'`）
- D4：`call_setup_page.dart` 先 `start()` 再 `bindCallId(callId)`，
  中间存在"会话已建、callId 还空"的窗口

后果：`_watchCallDoc` 在 `callId.isEmpty` 时直接 return → 永不订阅信令 →
`_finishFromPeer` 不触发。

**延后理由**：一次只改一组，避免与画面链路混变量。画面确认稳定后立即处理。

### 3.3 若将来要恢复 Web 端双路

方案 B：**绕开插件，直接用 Agora 官方 Web SDK 4.x**
（`AgoraRTC.createCameraVideoTrack` + 自己管 canvas），
代价是 Web / 原生双实现维护。等 A 方案给出稳定基线后再评估。

---

## 四、可复用的排查方法

1. **"非确定性症状"优先怀疑平台/资源层**，不要先改自己的分支逻辑。
2. **查上游支持矩阵**：pub.dev 的 Platform 徽章 + Readme 的 alpha/beta 声明。
3. **读桥接源码找"不支持"标记**：压缩过的 UMD 里搜
   `not supported in this platform` 能一次列出所有未实现入口。
4. **错误码直查文档**：`-4` 在 Agora Web 体系里就是"API 不支持"。
5. **能力位优于平台判断**：让"平台是否支持"成为接口上的一个值，
   UI 与测试都依赖抽象，而非 `kIsWeb`。
