# agora_rtc_engine 6.6.4+memfix1 — 补丁说明

基于官方 `agora_rtc_engine` **6.6.4**（pub 官方 tar.gz）本地 vendor，仅改动 2 个文件，
其余与官方逐字节一致。目的：修复 Flutter Web 端通话白屏（内存耗尽崩溃）的 SDK 侧泄漏。

## 改动清单

### 1. `lib/src/impl/platform/web/global_video_view_controller_platform_web.dart`（整文件替换）

修复 **`_viewMap` 泄漏**（上游源码 47-48 行自带 `// TODO(littlegnal): Need handle remove view logic on web`）：

| 行为 | 上游 | memfix1 |
|---|---|---|
| `AgoraVideoView` 的 div + IntersectionObserver | 只进不出，`_viewMap` 永不移除 | `refCount` 归零后 `destroy()` 并移出 map |
| `dePlatformRenderRef`（web） | 空实现 | 引用计数递减 + 延迟销毁 |
| `detachVideoFrameBufferManager`（release 时） | 仅清 map 不解绑 observer | 逐个 `destroy()`（断开 observer + 移除 DOM）再清 map |
| `_View.refCount` 初值 | （无） | **1** —— 与原生 `SimpleRef`（VideoViewController.java）同语义：创建即持有 |

关键设计：refCount 归零后**零延迟延迟销毁**（`Future.delayed(Duration.zero)`）。
`didUpdateWidget` 换 controller（uid 变化、视图复用）时「旧 disposeRender（de）→ 新 setupView（add）」
背靠背执行，add 发生在微任务阶段、先于定时器触发，被复用的视图 refCount 已回升则跳过销毁。
（注意：初值若写 0，setup 完成的 finally de 会把 div 立即销毁导致黑屏——这是 v1 的 bug，勿回退。）

### 2. `lib/src/impl/platform/web/js_iris_api_engine_binding_delegate.dart`（局部修改）

`destroyIrisEventHandler` 上游是空实现 → JS 事件回调闭包在引擎反复 create/release 时累积。
现改为**防御性销毁**：加载的 iris JS 若暴露 `IrisCore.disposeIrisEventHandler` 则真正销毁；
旧版 iris JS 无此出口时保持原空实现行为（探测不到就不调用，无任何副作用）。

## 与官方版本的差异范围

- 仅 Dart 层、仅 web 平台文件；Android/iOS 原生胶水层 0 改动。
- 不改任何公开 API 签名，宿主工程代码无需改动。
- 版本号 `6.6.4+memfix1`（build metadata），pub 解析时不影响 `^6.6.4` 约束语义。

## 升级/回退

- 升级官方新版：diff 本目录与官方包，重新应用以上 2 处改动即可（改动集中在 web 目录）。
- 回退官方版：把 `reachly_app/pubspec.yaml` 依赖换回 `agora_rtc_engine: ^6.6.4` 即可。
- 已知同源问题（本补丁未覆盖，需应用层配合，见
  `声网RTC_Web端白屏内存问题分析与修复.md`）：① 不要在 web 注册
  `registerVideoFrameObserver`/`registerAudioFrameObserver`（每帧整块拷贝进 Dart 堆）；
  ② 多人通话开双流 + 可见性订阅；③ 音量回调间隔放宽到 800ms。
