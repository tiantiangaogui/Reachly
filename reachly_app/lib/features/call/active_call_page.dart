import 'dart:async';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/common.dart';
import '../../core/models/achievement.dart';
import '../../core/models/call_record.dart';
import '../../core/models/friend.dart';
import '../../core/models/quest.dart';
import '../../core/providers/reachly_providers.dart';
import '../../core/services/call_signaling_service.dart';
import '../../core/services/rtc_factory.dart';
import '../../core/services/rtc_service.dart';
import '../../core/services/rtc_token_source.dart';
import '../../core/services/rtc_video_surface.dart';
import '../../core/utils/quest_judge.dart';
import '../../l10n/app_localizations.dart';

/// 通话中（p32）。
///
/// 视觉还原 `design-prototype/src/pages/ActiveCall.tsx`：
/// 远端视频 + 计时 + 任务进度 + 自视图 + 控制条（静音/摄像头/挂断/扬声器）。
///
/// 音视频链路是**真实的**：进入页面即用 `CallSession` 里的频道名 / uid 加入
/// Agora 频道，画面来自 `AgoraVideoView` 绑定引擎控制器，质量数字来自
/// `onRtcStats` 与 `onRemoteVideoStats` 回调。页面上不存在任何本地伪造的
/// 画面或指标 —— 拿不到数据时显示占位文案，而不是编一个数字。
class ActiveCallPage extends ConsumerStatefulWidget {
  const ActiveCallPage({super.key, this.callId = ''});

  /// 被叫路径：会话此时还没构造，靠这个 id 从 `calls/{callId}` 读回来。
  /// 主叫路径为空 —— 它的会话在发起通话时就建好了，不应重建。
  final String callId;

  @override
  ConsumerState<ActiveCallPage> createState() => _ActiveCallPageState();
}

/// 任务模板读不出来时的兜底占位。
///
/// 仅用于 UI 展示（顶部标题 / 进度条），**不会写进任何文档**。
/// 存在的意义是：接听链路绝不能因为「读不到任务模板」而断掉 ——
/// 任务只是这通电话的装饰，接通才是目的。
///
/// 说明：本地 JSON 模板正常情况下一定读得到（`loadQuestTemplates`
/// 走的是打包资源，不依赖网络）。这个兜底是防「将来有人改了数据源、
/// 或者资源加载失败」那类极端情况，让接通仍然成立。
const Quest _placeholderQuest = Quest(
  questId: '_placeholder',
  title: 'Quick call',
  description: '',
  period: QuestPeriod.daily,
  scenario: QuestScenario.quick,
  target: QuestTarget.any,
  durationSec: 0,
  rewardEmber: 0,
  rewardXp: 0,
  streakEligible: false,
);

class _ActiveCallPageState extends ConsumerState<ActiveCallPage> {
  Timer? _ticker;
  int _seconds = 0;
  bool _muted = false;

  /// 外放 / 听筒。视频通话默认外放（与主流通话 App 一致）。
  ///
  /// 只在原生端提供这个开关：Web 没有听筒/外放之分，当初正是因为"点了没有
  /// 可观测效果"才把这个按钮删掉。现在验收只走 Android，手机上是真实需求。
  bool _speakerOn = true;
  int _mutedSeconds = 0;
  // 原本还有 `_camOff` / `_camOffSeconds`：摄像头可以关闭。
  // 需求删掉了关闭摄像头的功能（视频通话全程开启），状态也就没有意义了 ——
  // 留着一个永远为 false 的字段，只会让下一个读代码的人以为摄像头还能关。

  /// 是否已发出 join。避免 build 重入导致重复加入频道。
  bool _joined = false;

  /// 本页面是否**拥有**当前 RTC 引擎。
  ///
  /// `RtcServiceRegistry` 是进程级单例，但通话页是**每个标签页一份**。
  /// 两者一混就会出现：A 标签页入会建好引擎 → 用户又开了 B 标签页 →
  /// B 的页面读到同一个服务实例、看到 `_engine != null`，如果不加区分，
  /// `dispose` 就会把 A 的引擎关掉。
  ///
  /// 所以「谁建的谁关」：只有真正执行过 `join` 的页面才在销毁时 `leave`。
  bool _ownsEngine = false;

  /// 被叫路径是否已经把信令读回来建好会话。
  ///
  /// 三态而不是 bool：`null` = 还在读，`false` = 读失败（文档不存在/被拒），
  /// `true` = 就绪。用 bool 的话「还在读」和「读失败」都表现为 false，
  /// UI 会一直转圈而不给任何解释。
  bool? _rehydrated;

  /// 本端是否真的见过对端在频道里（引擎的 `onUserJoined` 报过 uid）。
  ///
  /// 只有「见过之后又消失」才可能是对方离开。没见过就说「用户不在频道」
  /// 会把「对方还在入会途中」误判成「对方走了」。
  bool _peerSeenInChannel = false;

  /// 「对端可能已离开」还需要向文档确认的剩余次数。
  ///
  /// 引擎报 `onUserOffline` 时文档里的终态**可能还没写到**（写入是本端
  /// 之外的动作）。所以确认要允许重试，不能一次不成就算了；
  /// 但必须有上界 —— 无界重试会在一次弱网抖动后变成永远在后台读文档。
  int _peerLeftProbes = 0;

  /// 引擎可用性（Web 缺桥接脚本时为 false）。
  bool get _engineAvailable => ref.read(rtcServiceProvider).available;

  /// 待订阅的 callId：由 `_bootstrap` 写，由 `build` 消费后注册监听。
  ///
  /// 之所以要转一道手：`ref.listen` **只允许在 build 期间调用**，
  /// 而 callId 是异步（被叫）或经 `_bootstrap`（主叫）才确定的。
  /// 见 [_ensureCallDocListener]。
  String _pendingWatchCallId = '';

  /// 是否正在离开通话页。
  ///
  /// 收尾流程（落库 → 离会 → 判定 → 跳摘要）是可重入的触发点很多的：
  /// 用户点挂断、对端挂断、引擎失败兜底、页面销毁。不加锁的话两条路径
  /// 会并行跑，把同一通电话结算两次。
  bool _finishing = false;

  /// 是否已挂断。
  ///
  /// 与 [_finishing] 分开：`_finishing` 在**跳转完成前**一直为 true，
  /// 而 `_hungUp` 表示「用户意图已经表达」—— 对端挂断的回调靠它区分
  /// 「我主动挂的」和「对方挂的」，从而决定要不要提示。
  bool _hungUp = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _seconds++;
        if (_muted) _mutedSeconds++;
      });
      // 独立于 Firestore 订阅的第二条退出触发。挂在这里而不是自己起一个
      // Timer：这一秒一次的心跳本来就在跑，复用它不增加任何调度开销。
      _probePeerLeftIfNeeded();
    });
    // 首帧之后再 join：此时 Provider 已就绪，且避免在 build 期间改状态。
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  /// 订阅信令文档：同步**对端回报的 uid**，并且**发现对端挂断时收尾**。
  ///
  /// 时序上是「我先入会 → 对方后入会 → 对方写文档」，所以会话建好那一刻
  /// `peerUid` 必然是 0。不订阅的话面板就永远显示 `peer: 0`，
  /// 而 0 在这里会被读成「对端没进来」—— 一个把排查引向错误方向的假象
  /// （实测截图里就出现过 `peer: 0` 与可用的远端画面并存）。
  ///
  /// **第二个职责是这一轮补的**：以前对端挂断后，本端只会收到
  /// `onUserOffline`，而那个回调**只切画面、不结束通话页** ——
  /// 于是「对方已经走了，我这边还挂着计时器」能一直停下去，
  /// 表现就是「一端挂断、另一端没退出」。现在信令文档的状态是唯一权威：
  /// 读到终态就本端也收尾。
  /// 订阅信令文档的唯一入口 —— **必须在 build 期间调用**。
  ///
  /// ## ⚠️ 这一轮踩到的大坑：`ref.listen` 只能在 build 里注册
  ///
  /// 上一版把这段写在 `initState` 的 `addPostFrameCallback` 里，逻辑上很自然
  /// （「等首帧之后再订阅」），但 Riverpod 会在**非 build 期间**调用 `ref.listen`
  /// 时直接抛断言：
  ///
  /// ```
  /// ref.listen can only be used within the build method of a ConsumerWidget
  /// Failed assertion: 'debugDoingBuild'
  /// ```
  ///
  /// 后果的恶劣之处在于**它不报错到用户面前**：断言在 postFrame 回调里抛出，
  /// 页面已经渲染完成，异常被 framework 吞进 console —— 表现就是
  /// **订阅从来没建立过**。于是：
  ///   - `peer: not reported`（对端回报的 uid 永远同步不过来）✅ 与实测吻合
  ///   - 「A 挂断 → B 不退出」（B 从未收到终态）✅ 正是用户报的现象
  ///
  /// 而 `caller_waiting_page` 恰好把同样的 `ref.listen` 写在 `build` 里，
  /// 所以主叫侧的等待页是好的 —— 这解释了为什么只有「通话中页」不同步。
  ///
  /// ## ⚠️ 第二个更大的坑：**订阅必须在每次 build 都重新注册**
  ///
  /// 曾经修好了「注册时机」（必须在 build 里），却在同一处埋了一个更隐蔽的
  /// 错误：为了「避免重复订阅」而记住 `_watchedCallId`，同一个 callId 第二次
  /// build 就直接 `return`。看起来是省了一次订阅，实际是**取消了订阅**。
  ///
  /// 依据在 riverpod 2.6.1 的 `ConsumerStatefulElement.build`：
  ///
  /// ```dart
  /// Widget build() {
  ///   try {
  ///     _oldDependencies = _dependencies;
  ///     for (var i = 0; i < _listeners.length; i++) {
  ///       _listeners[i].close();     // ← 关掉上一次 build 注册的全部监听
  ///     }
  ///     _listeners.clear();
  ///     _dependencies = {};
  ///     return super.build();        // ← 本次 build 里重新注册的才算数
  ///   }
  /// }
  /// ```
  ///
  /// 也就是说 `ref.listen` 写在 build 里是「**每次 build 都要重新注册**」
  /// 的语义。**带守卫的注册 = 只能活一次 build。**
  ///
  /// 而本页的计时器 `Timer.periodic(1s)` 每秒 `setState` 一次，于是：
  ///   第 1 次 build 注册订阅 ✅ → 1 秒后 setState → 第 2 次 build
  ///   → Riverpod 关掉订阅，守卫又拦住重新注册 ⇒ **通话 1 秒后订阅就没了**。
  ///
  /// 表现：对端挂断 → 终态**确实写进了文档**（服务端实测 63 份文档、
  /// `endedBy` 全部有值、`accepted` 残留 0 份）→ 但本端没人在听 →
  /// 页面永远停在通话中。**「A 挂断 B 不退出」的真根因。**
  ///
  /// 为什么只有本页坏了：`caller_waiting_page` 与 `call_overlay` 都没有
  /// 「已注册过」的记忆字段，每次 build 都重新注册 —— 它们的订阅一直有效。
  /// 本页是全项目唯一有那个守卫的地方，也是唯一不同步的地方。
  ///
  /// 机制证据在 `test/call_doc_subscription_probe_test.dart`：同一个探针
  /// 两种写法各 mount 一次，rebuild 后推新值 —— 带守卫的收不到，
  /// 不带守卫的收得到。**重复注册是正确行为，不是需要防的浪费。**
  void _ensureCallDocListener(String callId, String selfId) {
    if (callId.isEmpty) return;
    ref.listen<AsyncValue<CallSignal?>>(
      outgoingCallProvider(callId),
      (_, AsyncValue<CallSignal?> next) {
        final CallSignal? s = next.value;
        if (s == null || !mounted) return;

        // ① 对端回报的 uid → 诊断面板。
        final int peerRtcUid =
            s.callerId == selfId ? s.calleeRtcUid : s.callerRtcUid;
        if (peerRtcUid > 0) {
          ref.read(callSessionProvider.notifier).setPeerUid(peerRtcUid);
        }

        // ② 通话已进入终态 → 本端跟着收尾。
        //
        // 只处理**别人**写的终态：本端挂断时 `_hangUp` 已经在走收尾流程，
        // 这里再触发一次会把判定跑两遍（而且 `_seconds` 已被重置）。
        // 用 `endedBy` 判「是不是我」—— 它由挂断方写入，是文档里唯一
        // 能回答这个问题的字段。
        if (s.status.isTerminal && s.endedBy != selfId) {
          _finishFromPeer(s);
          return;
        }
        // 兜底：状态到终态但 `endedBy` 恰好是我（理论上不该发生，
        // 因为 `_hangUp` 已置 `_finishing`），同样不要再进收尾。
        if (s.status.isTerminal) {
          debugPrint('[Call] 文档已终态（${s.status.name}），本端状态：'
              'finishing=$_finishing hungUp=$_hungUp');
        }
      },
    );
  }

  /// 对端挂断 / 拒接 / 超时 → 本端收尾。
  ///
  /// 与 [_hangUp] 的区别：
  ///   - **不去写信令文档**（对端已经写了，且终态不可再转出）；
  ///   - **不重复写终态**，但**要结算本端自己的那份进度** —— 见下面那段。
  ///
  /// ## ★ 为什么本端也要结算
  ///
  /// 原来的注释写的是「成败应由**主叫**那次结算决定，本端只负责退出页面」，
  /// 但实现落地成了「**谁挂断谁结算**」。于是**对方挂断的通话，本端零记录、
  /// 零统计、零等级进度** —— 实测：一个用户跟同一好友打了 10 通，
  /// 其中 5 通是对方挂断的，这 5 通对他等于没发生过，等级一直不动。
  ///
  /// 现在的口径是**两端各自结算自己的那一份**。这不是「重复计数」：
  ///   - `totalCallCount` / 任务进度 / 统计 / 成就**全部是本端本地的**，
  ///     每台设备记的是自己用户的那一份，天然不会互相污染；
  ///   - 云端 `call_records` 的 docId 是 `{uid}_{时刻}`，两端各写各的；
  ///   - 唯一需要「只能写一次」的是信令文档的终态，那件事由挂断方做，
  ///     这里不碰。
  ///
  /// 顺带把「摘要页只有一句占位文案」也解决了 —— 本端有了自己的判定结果，
  /// `callResultProvider` 就有值，摘要页渲染的是**真实时长与任务情况**。
  void _finishFromPeer(CallSignal signal) {
    if (_finishing || !mounted) return;
    _finishing = true;
    debugPrint('[Call] 对端已结束通话（${signal.status.name}），本端退出通话页');

    _ticker?.cancel();
    // 采样必须在离会之前 —— 离会后引擎的 quality 归零，判定失去依据。
    final CallQualitySample quality = _buildSample();
    // 会话要先取出来：下面会 clear()，clear 之后就没了。
    final CallSession? session = ref.read(callSessionProvider);
    // 离开频道：摄像头指示灯必须灭，否则用户以为还在通话。
    ref.read(rtcServiceProvider).leave().catchError((Object e) {
      debugPrint('[RTC] 对端挂断后离会失败：$e');
    });

    // 「真的通过话」才结算：`ended` 是通话结束后对端挂的；
    // 而 `declined` / `cancelled` / `timeout` 根本没接通，不该留下记录，
    // 也不该产生一次「失败通话」。
    final bool reallyTalked = signal.status == CallSignalStatus.ended;

    if (reallyTalked && session != null) {
      // 先置「结算中」，否则摘要页会在结果到达前的一两秒显示
      // 「没有可回顾的通话」——那看起来像记录丢了。
      ref.read(callEndPhaseProvider.notifier).beginSettling();
    } else {
      // 没接通：给一句诚实的说明，而不是「没有可回顾的通话」。
      ref.read(callEndPhaseProvider.notifier).markPeerEnded();
    }
    ref.read(callSessionProvider.notifier).clear();
    // 结算依赖必须在导航前抓好（页面 dispose 后 ref.read 会抛，见 P0-5）。
    final _SettleDeps deps = _captureSettleDeps();
    // 用 pushReplacement 而不是 go：通话页不该留在返回栈里 ——
    // 用户按返回键不该回到一个已经结束的通话。
    context.pushReplacement('/call/summary');

    // 结算放到跳转之后（与 `_hangUp` 的 ⑤ 同样的理由：结算慢不该拖住退出）。
    if (reallyTalked && session != null) {
      unawaited(_settleCall(session, quality, deps));
    }
  }

  /// 第二条退出触发：引擎报「对端离开频道」时，去文档确认一次。
  ///
  /// ## 为什么需要第二条路
  ///
  /// 主路径是 Firestore 的文档订阅（[_ensureCallDocListener]）。它是对的，
  /// 但它是一个**单点** —— 这已经是它第三次让「对端挂断、本端不退」复现：
  /// 先是注册时机（写在 postFrame 里 → 断言被吞 → 订阅从未建立），
  /// 再是注册幂等（守卫让订阅只活一次 build）。
  /// 两次的代码形状都在变，**唯一不变的是「退出只靠这一条路」**。
  ///
  /// 引擎的 `onUserOffline`（反映为 [RtcService.remoteUidListenable] 变回
  /// `null`）是完全不同的一条传输通道：不经过 Firestore，不吃订阅生命周期。
  /// 拿它当触发器，两条路并联 —— 任一条通，用户就能退出。
  ///
  /// ## 为什么是「确认」而不是「直接退出」
  ///
  /// `onUserOffline` 在弱网抖动、对端切后台时也会触发。直接退出等于把一次
  /// 瞬时断流升级成「通话结束」，那比不退出更糟。所以这里只做一件事：
  /// **读一次文档，只有文档明确写着终态、且不是本端写的，才走收尾**。
  /// 这个判据绕不开真实事实，也就不会误杀一通还在继续的电话。
  void _probePeerLeftIfNeeded() {
    if (_finishing || !mounted) return;

    // `remoteUidListenable` 在 `RtcVideoRenderable` 上（不是 `RtcService`）：
    // 只有接得上视频渲染层的实现才有远端 uid 的概念。Web 缺桥接脚本时
    // 这里是 null —— 那种情况下根本没有真实通话，兜底自然也无事可做。
    final RtcVideoRenderable? renderable = ref.read(rtcVideoProvider);
    final int? remoteUid = renderable?.remoteUidListenable.value;
    if (remoteUid != null && remoteUid > 0) {
      // 对端确实在频道里 —— 记下来，往后「消失」才有意义。
      _peerSeenInChannel = true;
      return;
    }
    // 从未见过对端：可能只是还没入会，不能据此认定对方离开。
    if (!_peerSeenInChannel) return;

    if (_peerLeftProbes == 0) {
      // 首次发现「见过又没了」——开 6 次确认窗口（约 6 秒）。
      _peerLeftProbes = 6;
    }
    _peerLeftProbes--;
    unawaited(_confirmPeerLeft());
  }

  Future<void> _confirmPeerLeft() async {
    final CallSession? session = ref.read(callSessionProvider);
    final String callId = session?.callId.isNotEmpty ?? false
        ? session!.callId
        : _pendingWatchCallId;
    if (callId.isEmpty) return;

    final CallSignal? s = await CallSignalingService.read(callId);
    if (!mounted || s == null) return;
    final String selfId = ref.read(sessionProvider).userId;
    if (s.status.isTerminal && s.endedBy != selfId) {
      _finishFromPeer(s);
    }
  }

  /// 先补齐会话，再入会。
  ///
  /// 被叫是从覆盖层跳过来的：那一刻会话还是空的（覆盖层只传了 callId），
  /// 所以必须先把信令读回来。**读不回来就不能入会** —— 没有 channelId
  /// 和 uid 的入会请求只会得到一个随机频道，表现为「接通了但互相看不见」。
  Future<void> _bootstrap() async {
    if (widget.callId.isEmpty) {
      // 主叫路径：会话已在 CallSetupPage 建好。
      //
      // 这里**只负责把 callId 记进字段**（`_pendingWatchCallId`），真正的
      // `ref.listen` 注册交给 `build` —— `ref.listen` 不允许在 build 之外
      // 调用，写在 postFrame 回调里会直接抛断言且只落进 console，
      // 表现为「订阅从未建立」。详见 [_ensureCallDocListener] 的注释。
      final CallSession? existing = ref.read(callSessionProvider);
      if (existing != null && existing.callId.isNotEmpty) {
        _pendingWatchCallId = existing.callId;
      }
      if (mounted) setState(() => _rehydrated = true);
      await _join();
      return;
    }

    final CallSignal? s = await CallSignalingService.read(widget.callId);
    if (!mounted) return;
    if (s == null) {
      setState(() => _rehydrated = false);
      return;
    }
    // 与被叫的会话构造并行建立订阅：对方的号稍后才写进文档。
    // 同样只记字段，注册交给 build。
    _pendingWatchCallId = widget.callId;
    if (mounted) setState(() {});

    // `dataProvider` 是 AsyncNotifierProvider，可能还在加载。
    // `requireValue` 在加载中会抛 —— 而被叫可能刚登录就被拨打，
    // 数据未必已就绪。抛在这里会打断 `_bootstrap`，导致 `_join()`
    // 永不执行、页面永远转圈（表现又是「接了但没进通话页」）。
    //
    // 这里 `future` 而不是 `requireValue`：数据来自本地 JSON，
    // 加载很快，等它一下远比让整条接听链路失败划算。
    final ReachlyData? data = await ref.read(dataProvider.future);
    if (!mounted) return;

    final Quest? quest = data?.mainQuest ?? data?.quests.firstOrNull;

    ref.read(callSessionProvider.notifier).fromSignal(
          signal: s,
          // quest 只影响通话页顶部显示的任务标题与进度。
          // 若连本地模板都没读出来，说明是极端异常，此时仍需能接通，
          // 用一个占位 Quest 兜底（不写库，仅用于 UI 展示）。
          quest: quest,
          fallbackQuest: quest ?? _placeholderQuest,
        );
    // 必须 setState：`_rehydrated` 的初值是 null（读信中），
    // 而 build 里 `_rehydrated == null` 会走转圈分支。
    // 这里直接赋值而不刷新的话，即便会话已构造好、`_join()` 也已开始，
    // 界面仍会**一直停在转圈**上 —— 看起来就是「接了但没进通话页」。
    setState(() => _rehydrated = true);
    await _join();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    // 页面被销毁（含系统返回）时也要离开频道，否则摄像头指示灯不会灭。
    //
    // **但只有「本页面建的引擎」才关。** 服务实例是进程级单例，
    // 而浏览器允许同一账号开多个标签页：如果 B 标签页的页面在销毁时
    // 关掉了 A 标签页正在用的引擎，A 端的画面会毫无征兆地黑掉，
    // 且 A 端日志里什么都看不到（关引擎的动作发生在 B 端）。
    // 这类「别人的页面拆了我的台」是最难查的一类问题，必须从源头排除。
    if (_ownsEngine) {
      final RtcService rtc = ref.read(rtcServiceProvider);
      // 用 catchError 而不是 await：dispose 不能异步，且此时错误也无处上报。
      rtc.leave().catchError((Object e) {
        debugPrint('[RTC] dispose 时离开频道失败：$e');
      });
    }
    super.dispose();
  }

  Future<void> _join() async {
    if (_joined || !mounted) return;
    final CallSession? session = ref.read(callSessionProvider);
    if (session == null) return;
    final RtcService rtc = ref.read(rtcServiceProvider);
    if (!rtc.available) return;
    _joined = true;
    _ownsEngine = true;
    try {
      // 有证书模式下必须先换 token；拿不到就传空串，由引擎层
      // 把网关的鉴权拒绝翻译成可读提示（不会静默假成功）。
      final RtcTokenSource tokenSource = RtcTokenRegistry.instance;
      // 引擎层在 token 临期/失效时会回调这里重新取一枚。
      // 不接这个口子的话，超过 1 小时的通话会被网关静默踢断。
      if (rtc is RtcTokenRefreshable) {
        final RtcTokenRefreshable refreshable = rtc as RtcTokenRefreshable;
        refreshable.tokenRefresher = (String channelId, int uid) =>
            tokenSource.fetch(channelId: channelId, uid: uid);
      }

      // **uid 必须在这里现取，不能用会话里预存的值。**
      //
      // 预算 uid 发生在另一个页面的另一份内存里，而 `RtcServiceRegistry`
      // 是进程级单例。多标签页下「预算页」与「入会页」可能不是同一个
      // JS 上下文：预算出来的 uid 对这里的引擎毫无约束力，只会让
      // 本端把「我以为的自己」当成自己、把「实际的自己」当成对方 ——
      // 表现就是只看得见自己（画面其实是本端回环）。
      //
      // 唯一可靠的做法是「谁入会谁生成」，生成后立刻写回会话，
      // 让后续 UI（自视图绑定、诊断面板）都读同一个来源。
      final String selfId = ref.read(sessionProvider).userId;
      final int uid = rtc.allocateLocalUid(
        selfId: selfId,
        peerId: session.friend.id,
      );
      ref.read(callSessionProvider.notifier).setLocalUid(uid);

      final String? token = await tokenSource.fetch(
        channelId: session.channelId,
        uid: uid,
      );
      if (!mounted) return;
      if (!tokenSource.configured) {
        // 没配端点 = 可能刻意的无证书模式，按原行为试一次空 token 入会。
        debugPrint('[RTC] 未配置 AGORA_TOKEN_ENDPOINT，将尝试无 token 入会');
      } else if (token == null || token.isEmpty) {
        // **配了端点却拿不到 token ⇒ 不要发这个注定被拒的入会。**
        //
        // 本项目 App ID 是证书模式，空 token 会被网关拒绝
        // （`CAN_NOT_GET_GATEWAY_SERVER: dynamic use static key`）。发出去的
        // 话用户看到的是一通打不通的电话 / 全黑画面，而原因只躺在 debugPrint
        // 里 —— Android 首次出包正是踩了这个坑：包内 token 端点是相对路径，
        // Web 能靠页面 origin 补全、原生不能。这里把原因摆到界面上。
        rtc.reportLocalFailure(AppL10n.of(context).callServerUnreachable);
        return;
      }
      await rtc.join(
        channelId: session.channelId,
        profile: session.mediaProfile,
        uid: uid,
        token: token ?? '',
      );

      // 把**引擎实际分配的 uid**回报给信令文档，并同步回会话。
      // 两者不一致时（网关在频道内已存在同 uid 时会另分配），
      // 界面和诊断面板都必须跟着改口 —— 否则自视图会拿请求值去绑
      // 一个不存在的 uid，表现为自己的那块是黑的。
      if (!mounted) return;
      final RtcVideoRenderable? renderable = ref.read(rtcVideoProvider);
      final int? actual = renderable?.localUidListenable.value;
      if (actual != null && actual > 0) {
        ref.read(callSessionProvider.notifier).setLocalUid(actual);
        if (session.callId.isNotEmpty) {
          await CallSignalingService.reportJoined(
            session.callId,
            uid: selfId,
            rtcUid: actual,
          );
        }
      }
    } on Object catch (e) {
      // join 内部已把已知失败转成 failed 状态；这里兜住意外异常，
      // 避免从 post-frame 回调里逃逸成 unhandled error 打断整个渲染。
      debugPrint('[RTC] 加入频道时抛出未预期异常：$e');
    }
  }

  String get _timerLabel {
    final int m = _seconds ~/ 60;
    final int s = _seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  /// 用真实采样构造通话质量记录。
  ///
  /// RTT 取 Agora 的 `lastmileDelay`。它衡量的是「本端 ↔ 边缘节点」而不是
  /// 「本端 ↔ 对端」的端到端时延 —— 有中转节点时后者更高，但这是 Agora 唯一
  /// 直接给出的时延指标，且量级上足以支撑弱网判定。
  CallQualitySample _buildSample() {
    final double mutedRatio = _seconds == 0 ? 0 : _mutedSeconds / _seconds;
    final RtcQualitySnapshot q = ref.read(rtcServiceProvider).quality;
    return CallQualitySample(
      avgRttMs: (q.lastmileDelayMs ?? 0).toDouble(),
      packetLossPercent: q.packetLossPercent ?? 0,
      // 摄像头不可再关闭 ⇒ 本端比例恒为 1。这与对端那项一样是「已知的
      // 未实现」（对端比例需要 SDK 的 remote video stats，一直没接）。
      cameraOnRatioSelf: 1,
      cameraOnRatioPeer: 1,
      muteRatioSelf: mutedRatio,
      muteRatioPeer: 0,
    );
  }

  Future<void> _toggleMute() async {
    final bool next = !_muted;
    setState(() => _muted = next);
    final bool ok = await ref.read(rtcServiceProvider).setMuted(next);
    // 引擎拒绝了就回滚，避免按钮状态与实际音频流不一致。
    if (!ok && mounted) setState(() => _muted = !next);
  }

  /// 外放 ↔ 听筒。只在原生端渲染按钮（见控制栏）。
  Future<void> _toggleSpeaker() async {
    final bool next = !_speakerOn;
    setState(() => _speakerOn = next);
    await ref.read(rtcServiceProvider).setSpeakerphone(next);
  }

  /// 前后摄像头切换。**不是**那个被删掉的"关闭摄像头"开关：
  /// 这里不改变是否推流，只改变用哪颗镜头。
  Future<void> _flipCamera() async {
    await ref.read(rtcServiceProvider).switchCamera();
  }

  Future<void> _hangUp() async {
    // 用户意图先落地：它决定对端挂断回调要不要提示「对方已离开」。
    _hungUp = true;
    if (_finishing) return;
    _finishing = true;
    _ticker?.cancel();

    final CallSession? session = ref.read(callSessionProvider);
    if (session == null) {
      // 会话已经没了（对端先挂断、或页面被重建过）—— 直接回主页面，
      // 不要卡在通话页上。
      if (mounted) context.pushReplacement('/today');
      return;
    }

    final String self = ref.read(sessionProvider).userId;

    // ── ① 写终态，但**不等它回来** ─────────────────────────────
    //
    // 对端就是靠这份文档才会退出通话页。原来这里是 `await`：本端要等一次
    // 完整网络往返（弱网下几百毫秒到几秒）才继续往下走，而对端还要再等
    // 一次推送才收到 —— **两端退出时间差 = 一次写入往返 + 一次推送延迟**。
    // 用户看到的正是「挂了但两边没同时退出」。
    //
    // 发出去就不管，让两端都尽快从各自的本地状态退出去。
    // 写失败只记日志：通话记录丢了是小事，卡在通话页是大事。
    if (session.callId.isNotEmpty && self.isNotEmpty) {
      unawaited(
        CallSignalingService.end(session.callId, uid: self).catchError(
          (Object e) {
            debugPrint('[Call] 写结束状态失败（不阻断退出）：$e');
            return false;
          },
        ),
      );
    } else {
      debugPrint('[Call] 缺 callId 或 uid，无法写结束状态：'
          'callId=${session.callId} uid=$self');
    }

    // ── ② 采样必须在离会之前 ────────────────────────────────────
    // 离会后引擎的 quality 会归零，判定就失去了依据。
    final CallQualitySample quality = _buildSample();

    // ── ③ 离会：纯本地操作，很快，可以等 ────────────────────────
    await ref.read(rtcServiceProvider).leave();

    // ── ④ 立刻退出通话页 ────────────────────────────────────────
    // 用户按下挂断之后，不该再等任何网络往返才能离开这一屏。
    // 结算（下面 ⑤）是「通话之外」的记账，它慢不该拖住用户。
    ref.read(callSessionProvider.notifier).clear();
    if (!mounted) return;
    // 结算依赖必须在导航前抓好（页面 dispose 后 ref.read 会抛，见 P0-5）。
    final _SettleDeps deps = _captureSettleDeps();
    context.pushReplacement('/call/summary');

    // ── ⑤ 结算放到跳转之后 ──────────────────────────────────────
    // 摘要页 watch `callResultProvider`，算完会自己刷新；结算期间
    // 由 `callSettlingProvider` 让摘要页显示「结算中」，
    // 而不是把「还在算」误显示成「没有可回顾的通话」。
    unawaited(_settleCall(session, quality, deps));
  }

  /// 挂断后的结算（判定 → 奖励 → 成就 / 失败记录）。
  ///
  /// 从 [_hangUp] 里拆出来是为了让它**在退出通话页之后**才跑 ——
  /// 顺序改变的理由见 `_hangUp` 的 ⑤。
  ///
  /// 内部**不允许抛出**：这里已经在页面之外，异常只会落进 console，
  /// 而摘要页会永远停在「结算中」。所以整段包 try，且无论成败都要
  /// 把 `callSettlingProvider` 复位。
  Future<void> _settleCall(
    CallSession session,
    CallQualitySample quality,
    _SettleDeps deps,
  ) async {
    deps.endPhase.beginSettling();
    try {
      final ReachlyData? data = deps.data;
      if (data == null) {
        // 本地数据还没就绪：跳过结算而不是卡住。通话记录本身已经在云端，
        // 这里丢掉的只是本次的奖励结算。
        debugPrint('[Call] 本地数据未就绪，跳过本次判定结算');
        return;
      }

      final CallJudgement judgement = QuestJudge.evaluate(
        quest: session.quest,
        friend: session.friend,
        durationSec: _seconds,
        mediaType: session.mediaType,
        quality: quality,
        counters: data.counters,
        previousProgress: data.progressFor(session.quest.questId),
        now: DateTime.now(),
      );

      final CallResultNotifier result = deps.result;
      if (judgement.passed) {
        final RewardOutcome reward = QuestJudge.computeReward(
          quest: session.quest,
          durationSec: _seconds,
          streakDays: data.stats.streakDays,
        );
        final List<Achievement> newly = await deps.dataNotifier.settleCall(
          quest: session.quest,
          friend: session.friend,
          judgement: judgement,
          reward: reward,
        );
        result.set(CallResult(
          judgement: judgement,
          reward: reward,
          newAchievements: newly,
        ));
      } else {
        await deps.dataNotifier.logFailedCall(
          friend: session.friend,
          judgement: judgement,
        );
        result.set(CallResult(
          judgement: judgement,
          reward: QuestJudge.computeReward(
            quest: session.quest,
            durationSec: _seconds,
            streakDays: data.stats.streakDays,
          ),
          newAchievements: const [],
        ));
      }
    } on Object catch (e) {
      debugPrint('[Call] 结束通话时结算失败（不影响退出）：$e');
    } finally {
      // 无论算成功、跳过还是失败，都要收掉「结算中」——
      // 否则摘要页会永远转圈。
      deps.endPhase.reset();
    }
  }

  /// 在**导航之前**抓住结算所需的依赖。
  ///
  /// 为什么必须提前抓：`_settleCall` 是在 `pushReplacement` 之后跑的，此时页面
  /// 已经 dispose。Riverpod 2.6.1 的 `ref.read` 在 dispose 后**抛 StateError**
  /// （consumer.dart:548-550，release 同样抛），旧实现把它留在 `_settleCall`
  /// 里，于是慢网/低端机上结算直接中断、`callEndPhaseProvider` 永远停在
  /// settling —— 摘要页卡在「Working out your results…」（P0-5）。
  /// 把依赖当参数传进去之后，`_settleCall` 完全不碰 `ref`。
  _SettleDeps _captureSettleDeps() => _SettleDeps(
        endPhase: ref.read(callEndPhaseProvider.notifier),
        dataNotifier: ref.read(dataProvider.notifier),
        data: ref.read(dataProvider).valueOrNull,
        result: ref.read(callResultProvider.notifier),
      );

  @override
  Widget build(BuildContext context) {
    // ★ 信令订阅必须在 **build 期间**注册，而且**每次 build 都要注册**。
    //
    // 两条约束缺一不可（第二条是后补上的，见 [_ensureCallDocListener]）：
    //   ① 只能在 build 里调 —— 别处调会抛 `debugDoingBuild`，异常只进 console，
    //      订阅静默失效；
    //   ② 必须每次 build 都调 —— Riverpod 会在下一次 build 开始时关掉上一次
    //      注册的订阅，所以「只在首次注册」等于「只活一次 build」。
    //      本页计时器每秒 setState，因此漏掉②就是「通话 1 秒后订阅消失」。
    //
    // callId 可能来自两条路径、且都不早于首帧：
    //   - 主叫：`widget.callId` 为空，靠会话里的 callId（`_bootstrap` 写入）
    //   - 被叫：靠 `widget.callId`（`_bootstrap` 读回信令后写入）
    // 早于 callId 就绪的 build 会直接 return，此时不注册，靠后续 setState 重试。
    final String watchId = widget.callId.isNotEmpty
        ? widget.callId
        : _pendingWatchCallId;
    if (watchId.isNotEmpty) {
      _ensureCallDocListener(watchId, ref.read(sessionProvider).userId);
    }

    // 被叫路径：信令还没读回来（或读失败）时不能进入通话 UI ——
    // 界面会显示一个「已接通」的假象，而实际什么都没连上。
    if (_rehydrated == false) {
      final AppL10n l10n = AppL10n.of(context);
      return Scaffold(
        backgroundColor: ReachlyColors.ink,
        body: EmptyState(
          icon: Icons.phone_disabled_rounded,
          title: l10n.callEndedTitle,
          subtitle: l10n.callEndedUnavailable,
        ),
      );
    }

    final CallSession? session = ref.watch(callSessionProvider);
    if (session == null) {
      // null 有两种来源：还没读到（转圈）或确实没有会话（已结束）。
      // 用 [_rehydrated] 区分，避免刚进页面就闪一下「Call ended」。
      if (widget.callId.isNotEmpty && _rehydrated == null) {
        return const Scaffold(
          backgroundColor: ReachlyColors.ink,
          body: Center(
            child: CircularProgressIndicator(color: ReachlyColors.primary),
          ),
        );
      }
      final AppL10n l10n = AppL10n.of(context);
      return Scaffold(
        backgroundColor: ReachlyColors.ink,
        body: EmptyState(
          icon: Icons.phone_disabled_rounded,
          title: l10n.callEndedTitle,
          subtitle: l10n.callEndedReturning,
        ),
      );
    }

    final Friend friend = session.friend;
    final Quest quest = session.quest;
    final bool isVoice = session.mediaType == CallMediaType.voice;
    final int required = quest.requiredMinutes * 60;
    final int remaining = required - _seconds;
    final double questProgress =
        required == 0 ? 1 : (_seconds / required).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: ReachlyColors.ink,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 远端画面：真实视频经 AgoraVideoView 渲染；语音或无引擎时退到头像卡。
          if (!isVoice)
            _RemoteVideo(
              renderable: ref.watch(rtcVideoProvider),
              friend: friend,
            )
          else
            const ColoredBox(color: ReachlyColors.ink),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  ReachlyColors.ink.withValues(alpha: 0.45),
                  Colors.transparent,
                  ReachlyColors.ink.withValues(alpha: 0.65),
                ],
                stops: const [0, 0.45, 1],
              ),
            ),
          ),
          if (isVoice)
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ReachlyAvatar(
                    url: friend.avatarUrl,
                    size: 120,
                    borderColor: Colors.white24,
                    borderWidth: 3,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    friend.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          SafeArea(
            child: Column(
              children: [
                _ConnectionBanner(
                  renderable: ref.watch(rtcVideoProvider),
                  engineAvailable: _engineAvailable,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _OverlayPanel(
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: ReachlyColors.secondary,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // 姓名要一直在：通话中用户最常确认的就是
                                // 「对面是不是我以为的那个人」。
                                Text(
                                  friend.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.85),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  _timerLabel,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      // 右上角原来有一个网络质量 chip（`_QualityChip`）。
                      // 已按需求删除 —— 通话中用户能做的事只有两件（静音 / 挂断），
                      // 实时码率与丢包率对用户没有可操作性，只增加视觉噪音。
                      // 连接状态仍在顶部的 `_ConnectionBanner` 里以「人话」呈现。
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: ReachlyColors.primary.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        remaining > 0
                            ? AppL10n.of(context).callMinToGo(
                                (remaining / 60).ceil(),
                              )
                            : AppL10n.of(context).callQuestReached,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: SizedBox(
                      width: 160,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            questTitleOf(
                              AppL10n.of(context),
                              quest.questId,
                              quest.title,
                            ),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              value: questProgress,
                              minHeight: 4,
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.25),
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                  ReachlyColors.primary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                // 右下角原来有一块「自己画面」的小窗。已按需求删除 ——
                // Web 端本来就渲染不了本端画面（方案 A：只渲染远端一路），
                // 那里一直是一个空框，占位置又没有信息量。
                // 本端摄像头是否工作，用通话开始时的采集状态提示表达即可。
                //
                // 诊断面板：**只在设置里打开时显示**（默认关）。
                //
                // 存在的意义是把「看不见对方」这类问题从「猜」变成「读」——
                // 它会显示本端 uid / 远端 uid / 频道名 / 连接状态 / 错误。
                // 但它是排障工具，不是功能：一块半透明黑底 + 多行等宽小字
                // 盖在视频左下角，对普通用户既是噪音又挡画面。
                // 所以改成设置项（设置 → Calls → Call diagnostics），
                // 需要排查时打开、值会持久化。
                //
                // 语音通话仍然不显示：那里没有画面可看，
                // 面板也就失去了「对着画面排查」的用途（历史行为，保持不变）。
                if (!isVoice && ref.watch(sessionProvider).showCallDiagnostics)
                  Padding(
                    padding: const EdgeInsets.only(left: 16, bottom: 12),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _RtcDiagnostics(
                        renderable: ref.watch(rtcVideoProvider),
                        channelId: session.channelId,
                        // 会话里的 uid 在入会成功后会被 `setLocalUid` 覆盖成
                        // 引擎实际值；上面那行再从 `localUidListenable`
                        // 取一次实际值，用来暴露「请求值 ≠ 实际值」。
                        requestedUid: session.localUid,
                        peerUid: session.peerUid,
                      ),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                  // 透明底：这块原来是一条半透明黑带（alpha 0.55），
                  // 横贯整个屏幕底部，把视频最下面一截压暗了 ——
                  // 而通话画面本来就是这一屏唯一要看的东西。
                  //
                  // 现在改成**只包住按钮的胶囊**（见下面那层 DecoratedBox）：
                  // 亮画面上白图标依旧可读，但不再压暗整条底边。
                  color: Colors.transparent,
                  child: Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.34),
                        borderRadius:
                            BorderRadius.circular(ReachlyRadius.full),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        child: Row(
                          // 控件说明：
                          //   - 静音 / 挂断：两端都有。
                          //   - 外放·听筒、翻转镜头：**仅原生端**。Web 没有听筒之分，
                          //     也没有"哪颗镜头"的控制（当初删掉扬声器按钮正是因为
                          //     "点了没有可观测效果"）；现在验收只走 Android，
                          //     手机上前者是真实需求、后者是可用的拍摄能力。
                          //   - "关闭摄像头"仍然**没有**：需求明确要求摄像头全程开启，
                          //     留着开关会让人以为关掉后对方还看得见。
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _CallControl(
                              icon: _muted
                                  ? Icons.mic_off_rounded
                                  : Icons.mic_rounded,
                              label: _muted
                                  ? AppL10n.of(context).callUnmute
                                  : AppL10n.of(context).callMute,
                              active: _muted,
                              size: 56,
                              onTap: _toggleMute,
                            ),
                            if (!kIsWeb) ...<Widget>[
                              const SizedBox(width: 6),
                              _CallControl(
                                icon: _speakerOn
                                    ? Icons.volume_up_rounded
                                    : Icons.phone_in_talk_rounded,
                                label: _speakerOn
                                    ? AppL10n.of(context).callSpeaker
                                    : AppL10n.of(context).callEarpiece,
                                active: _speakerOn,
                                size: 56,
                                onTap: _toggleSpeaker,
                              ),
                              const SizedBox(width: 6),
                              _CallControl(
                                icon: Icons.cameraswitch_rounded,
                                label: AppL10n.of(context).callFlip,
                                size: 56,
                                onTap: _flipCamera,
                              ),
                            ],
                            const SizedBox(width: 6),
                            _CallControl(
                              icon: Icons.call_end_rounded,
                              label: AppL10n.of(context).callEnd,
                              danger: true,
                              size: 64,
                              onTap: _hangUp,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 远端视频画面。
///
/// 三种状态的区分很重要，否则用户无法判断「黑屏」是因为对方关了摄像头、
/// 还是因为链路没通：
///   - 已收到远端首帧 → 真实画面
///   - 已入会但还没收到帧 → 对方头像 + 「Waiting for video」
///   - 引擎不可用 → 对方头像 + 能力不可用提示
class _RemoteVideo extends StatelessWidget {
  const _RemoteVideo({required this.renderable, required this.friend});

  final RtcVideoRenderable? renderable;
  final Friend friend;

  @override
  Widget build(BuildContext context) {
    final RtcVideoRenderable? r = renderable;
    if (r == null) {
      return _RemotePlaceholder(friend: friend);
    }

    // **三层都要监听，缺一层就会卡在错误的那一层上。**
    //
    //   1. `channelListenable` —— 远端画面的绑定依赖频道名（原生要构造
    //      `RtcConnection`，Web 的视频面 key 也以入会为前提）。这两者在 join
    //      里是**先后赋值**的，若 UI 在频道名
    //      落位之前取了一次控制器（拿到 null）就不再重试，远端画面会永久
    //      停在占位头像上。这是「两端都在通话页却互相看不见」的成因之一。
    //   2. `remoteUidListenable` —— 对端进频道后才有值。
    //   3. `videoEpochListenable` —— 引擎重建后旧控制器失效，必须重建。
    return ValueListenableBuilder<String?>(
      valueListenable: r.channelListenable,
      builder: (_, String? channel, _) {
        if (channel == null || channel.isEmpty) {
          return _RemotePlaceholder(friend: friend);
        }
        return ValueListenableBuilder<int?>(
          valueListenable: r.remoteUidListenable,
          builder: (_, int? remoteUid, _) {
            if (remoteUid == null) {
              return _RemotePlaceholder(friend: friend);
            }
            return ValueListenableBuilder<int>(
              valueListenable: r.videoEpochListenable,
              builder: (_, _, _) {
                // 平台差异（原生 AgoraVideoView / Web div+<video>）由
                // RtcVideoSurfaceView 吸收；取不到画面时退回占位头像卡。
                return RtcVideoSurfaceView(
                  renderable: r,
                  remoteUid: remoteUid,
                  placeholder: _RemotePlaceholder(friend: friend),
                );
              },
            );
          },
        );
      },
    );
  }
}

class _RemotePlaceholder extends StatelessWidget {
  const _RemotePlaceholder({required this.friend});

  final Friend friend;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: ReachlyColors.ink,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ReachlyAvatar(url: friend.avatarUrl, size: 96),
            const SizedBox(height: 14),
            Text(
              AppL10n.of(context).callWaitingVideo,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 连接状态条。
///
/// 只在异常时出现：引擎不可用、加入失败。正常通话时完全不占位。
class _ConnectionBanner extends StatelessWidget {
  const _ConnectionBanner({
    required this.renderable,
    required this.engineAvailable,
  });

  final RtcVideoRenderable? renderable;
  final bool engineAvailable;

  @override
  Widget build(BuildContext context) {
    if (!engineAvailable) {
      return _Banner(
        icon: Icons.videocam_off_rounded,
        text: AppL10n.of(context).callVideoUnavailable,
      );
    }
    final RtcVideoRenderable? r = renderable;
    if (r == null) return const SizedBox.shrink();

    return ValueListenableBuilder<RtcConnectionState>(
      valueListenable: r.stateListenable,
      builder: (_, RtcConnectionState state, _) {
        switch (state) {
          case RtcConnectionState.idle:
          case RtcConnectionState.joining:
            // 「接通中」只应该在**真的还没接通**时出现。
            //
            // 之前的判据是「质量采样还没来」—— 那不可靠：语音通话可能
            // 始终收不到 onRtcStats，于是横幅永远停在 Connecting…，
            // 而双方其实早就在通话了。改成看「有没有对端」：
            // 只要远端已经进来，就是在通话中，不该再提示连接中。
            return ValueListenableBuilder<int?>(
              valueListenable: r.remoteUidListenable,
              builder: (_, int? remoteUid, _) {
                if (remoteUid != null) return const SizedBox.shrink();
                return ValueListenableBuilder<RtcQualitySnapshot>(
                  valueListenable: r.qualityListenable,
                  builder: (_, RtcQualitySnapshot q, _) => q.hasData
                      ? const SizedBox.shrink()
                      : _Banner(
                          icon: Icons.autorenew_rounded,
                          text: AppL10n.of(context).callConnecting,
                        ),
                );
              },
            );
          case RtcConnectionState.failed:
            return _Banner(
              icon: Icons.error_outline_rounded,
              text: r.errorListenable.value ??
                  AppL10n.of(context).callConnectionFailed,
            );
          case RtcConnectionState.joined:
          case RtcConnectionState.ended:
            return const SizedBox.shrink();
        }
      },
    );
  }
}

/// 通话诊断面板。
///
/// ## 为什么要有这个
///
/// 「双方都进了通话页、但只看得到自己」这一种现象，背后至少有四种互不
/// 相同的成因，且**界面表现完全一样**：
///
///   1. 两端其实进了**不同频道**（频道名不一致）→ 各自只看到自己
///   2. 在同一频道，但**没订阅到远端视频**（autoSubscribeVideo 为 false）
///   3. 订阅到了但**对端没有推视频流**（publishCameraTrack 为 false）
///   4. 推了也订阅了，但**渲染绑定失败**（控制器为空 / 引擎代次变更）
///
/// 没有这层面板时只能靠猜，或者让用户读控制台。它把决定性的几个事实
/// 直接摆到屏幕上：本端 uid、远端 uid、频道名、连接状态、错误。
///
/// 判读方式：
///   - **两端频道名不同** → 成因 1，回去查 channelId 是否读自同一份信令
///   - **频道名相同、远端 uid 为 null** → 成因 2 或 3（对端没进来 / 没推流）
///   - **远端 uid 有值但画面空** → 成因 4（渲染层）
class _RtcDiagnostics extends StatefulWidget {
  const _RtcDiagnostics({
    required this.renderable,
    required this.channelId,
    required this.requestedUid,
    required this.peerUid,
  });

  final RtcVideoRenderable? renderable;
  final String channelId;

  /// 会话里记着的本端 uid（入会成功后即引擎实际值）。
  final int requestedUid;

  /// 对端**声明过**的 uid。注意这只是对方写进信令文档的自述，
  /// 本端引擎并不需要它 —— 渲染远端靠的是 `onUserJoined` 回调给的号。
  final int peerUid;

  @override
  State<_RtcDiagnostics> createState() => _RtcDiagnosticsState();
}

class _RtcDiagnosticsState extends State<_RtcDiagnostics> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final RtcVideoRenderable? r = widget.renderable;

    // 折叠态：一个小红点，点开看详情。
    if (!_expanded) {
      return GestureDetector(
        onTap: () => setState(() => _expanded = true),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Text(
            'RTC info',
            style: TextStyle(color: Colors.white70, fontSize: 11),
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: () => setState(() => _expanded = false),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 230),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.62),
          borderRadius: BorderRadius.circular(8),
        ),
        child: r == null
            ? const Text(
                'RTC engine unavailable',
                style: TextStyle(color: Colors.orangeAccent, fontSize: 10),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 「我想用的号」与「引擎真给我的号」并排显示。
                  // 两者不一致时自视图会绑错画布（黑屏），所以这一行是
                  // 排查「自己那块是黑的」的第一现场证据。
                  ValueListenableBuilder<int?>(
                    valueListenable: r.localUidListenable,
                    builder: (_, int? actual, _) => _diagLine(
                      'me',
                      actual == null
                          ? '${widget.requestedUid} (pending)'
                          : (actual == widget.requestedUid
                              ? '$actual'
                              : '$actual ≠${widget.requestedUid}'),
                      highlight: actual == null,
                    ),
                  ),
                  // 对端声明过的 uid。0 表示「对方还没入会/还没回报」——
                  // 而不是「对方没进来」。真正判断对方在不在，看下面 remote。
                  _diagLine(
                    'peer',
                    widget.peerUid > 0 ? '${widget.peerUid}' : 'not reported',
                  ),
                  _diagLine('channel', widget.channelId),
                  // **引擎侧**实际绑定的频道名。与上面那行（会话里的值）
                  // 对照看：两者不一致说明控制器会用错频道去绑远端视图。
                  ValueListenableBuilder<String?>(
                    valueListenable: r.channelListenable,
                    builder: (_, String? ch, _) => _diagLine(
                      'rtcCh',
                      ch == null || ch.isEmpty ? 'none' : ch,
                      highlight: ch == null || ch.isEmpty,
                    ),
                  ),
                  ValueListenableBuilder<RtcConnectionState>(
                    valueListenable: r.stateListenable,
                    builder: (_, RtcConnectionState s, _) =>
                        _diagLine('state', s.name),
                  ),
                  // 本端是否在推视频。「看不到对方」时看这一行能立刻区分
                  // 「对端没开摄像头」和「链路没建起来」。
                  ValueListenableBuilder<bool>(
                    valueListenable: r.publishingVideoListenable,
                    builder: (_, bool pub, _) =>
                        _diagLine('pubVideo', pub ? 'yes' : 'no'),
                  ),
                  // 本地预览状态。**自视图是黑的时候，第一位要看的就是它。**
                  //
                  // Web SDK 里「打开视频能力」与「把采集绑到本地画布」是两件
                  // 独立的事：前者由 enableVideo 保证（pubVideo 会显示 yes），
                  // 后者由 startPreview 保证。所以完全可能出现
                  // 「pubVideo: yes 但自视图黑」—— 有那一行才能一眼归因。
                  ValueListenableBuilder<bool>(
                    valueListenable: r.previewReadyListenable,
                    builder: (_, bool ok, _) => _diagLine(
                      'preview',
                      ok ? 'ready' : 'failed',
                      highlight: !ok,
                    ),
                  ),
                  ValueListenableBuilder<int?>(
                    valueListenable: r.remoteUidListenable,
                    builder: (_, int? uid, _) => _diagLine(
                      'remote',
                      uid == null ? 'none' : '$uid',
                      highlight: uid == null,
                    ),
                  ),
                  // **对端视频流状态 —— 「只有一端能看到画面」时的判决依据。**
                  //
                  // 上面那一行 `pubVideo` 说的是**我自己**在不在推视频，
                  // 它对「对端推没推」完全无话可说。缺了这一行，面板上就
                  // 只有本端信息，「对端没推」与「对端推了我收不到」无法区分。
                  //
                  // 读法：
                  //   - `decoding` ⇒ 对端的视频**已经到本端并正常解码**。
                  //       若此时大画面仍是黑的 ⇒ 问题在**渲染层**（本地）
                  //   - `stopped/Muted` ⇒ 对端关了摄像头（不是故障）
                  //   - `stopped/Offline` ⇒ 对端掉线
                  //   - `failed` ⇒ 对端推流失败
                  //   - `none` ⇒ 还没收到任何对端视频状态
                  ValueListenableBuilder<RemoteVideoState?>(
                    valueListenable: r.remoteVideoStateListenable,
                    builder: (_, RemoteVideoState? vs, _) => _diagLine(
                      'rvState',
                      switch (vs) {
                        null => 'none',
                        RemoteVideoState.remoteVideoStateStopped => 'stopped',
                        RemoteVideoState.remoteVideoStateStarting => 'starting',
                        RemoteVideoState.remoteVideoStateDecoding => 'decoding',
                        RemoteVideoState.remoteVideoStateFrozen => 'frozen',
                        RemoteVideoState.remoteVideoStateFailed => 'failed',
                      },
                      highlight: vs == RemoteVideoState.remoteVideoStateFailed ||
                          vs == RemoteVideoState.remoteVideoStateFrozen,
                    ),
                  ),
                  // **本端摄像头采集状态 —— 「是不是权限问题」的硬证据。**
                  //
                  // 上面那些行都回答不了这个问题的原因：`camera:` 只在**抛异常**
                  // 时才有内容，而浏览器拒绝权限 / 摄像头被别的标签页占用
                  // 很可能**根本不抛异常**，只是在采集层静默不工作。
                  // 于是面板看起来一切正常（`pubVideo: yes`），对方却是黑屏。
                  //
                  // 这一行绕开那个盲区，直接读 SDK 采集层的上报：
                  //   - `capturing` ⇒ 摄像头**确实在出帧，权限没问题**。
                  //        此时若对端黑屏 ⇒ 病灶在传输/订阅侧，与权限无关。
                  //   - `failed(NoPermission)` ⇒ 权限被拒
                  //   - `failed(DeviceBusy)`   ⇒ 摄像头被占用
                  //   - `failed(CaptureFail/8)`⇒ 无设备或硬件异常
                  ValueListenableBuilder<LocalVideoStreamState?>(
                    valueListenable: r.localVideoStateListenable,
                    builder: (_, LocalVideoStreamState? ls, _) {
                      // reason 与 state 是两个独立的 notifier，必须各自订阅，
                      // 否则「state 变了但 reason 还是旧值」会让标签短暂撒谎。
                      return ValueListenableBuilder<LocalVideoStreamReason?>(
                        valueListenable: r.localVideoReasonListenable,
                        builder: (_, LocalVideoStreamReason? reason, _) {
                          final String label = switch (ls) {
                            null =>
                              'none',
                            LocalVideoStreamState
                                  .localVideoStreamStateStopped =>
                              'stopped',
                            LocalVideoStreamState
                                  .localVideoStreamStateCapturing =>
                              'capturing',
                            LocalVideoStreamState
                                  .localVideoStreamStateEncoding =>
                              'encoding',
                            LocalVideoStreamState.localVideoStreamStateFailed =>
                              'failed(${_localVideoReasonLabel(reason)})',
                          };
                          return _diagLine(
                            'camState',
                            label,
                            highlight: ls ==
                                LocalVideoStreamState
                                    .localVideoStreamStateFailed,
                          );
                        },
                      );
                    },
                  ),
                  ValueListenableBuilder<String?>(
                    valueListenable: r.errorListenable,
                    builder: (_, String? err, _) => err == null
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              err,
                              style: const TextStyle(
                                color: Colors.redAccent,
                                fontSize: 10,
                              ),
                            ),
                          ),
                  ),
                  // 摄像头链路失败原因。与上面的 RTC 错误分开显示：
                  // 「摄像头没起来」不等于「通话失败」，两者的处置完全不同
                  // （前者只影响自视图，后者会中断通话）。
                  ValueListenableBuilder<String?>(
                    valueListenable: r.cameraErrorListenable,
                    builder: (_, String? err, _) => err == null
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              'camera: $err',
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.orangeAccent,
                                fontSize: 10,
                              ),
                            ),
                          ),
                  ),
                  // 预览失败原因，与 camera 那条分开显示：
                  // 「摄像头设备没起来」和「设备好但预览通道没建起来」
                  // 的处置完全不同，混在一行会看不出是哪一种。
                  ValueListenableBuilder<String?>(
                    valueListenable: r.previewErrorListenable,
                    builder: (_, String? err, _) => err == null
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              'preview: $err',
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.orangeAccent,
                                fontSize: 10,
                              ),
                            ),
                          ),
                  ),
                ],
              ),
      ),
    );
  }

  /// 把采集失败的原因翻译成一眼可操作的短标签。
  ///
  /// 这四个取值分别对应完全不同的处置，混在一起就失去了诊断价值：
  /// 权限要去浏览器设置里开、占用要去关别的程序、无设备只能换机器。
  static String _localVideoReasonLabel(LocalVideoStreamReason? reason) {
    return switch (reason) {
      null => '?',
      LocalVideoStreamReason.localVideoStreamReasonOk => 'ok',
      LocalVideoStreamReason.localVideoStreamReasonFailure => 'unknown',
      LocalVideoStreamReason.localVideoStreamReasonDeviceNoPermission =>
        'NoPermission',
      LocalVideoStreamReason.localVideoStreamReasonDeviceBusy => 'DeviceBusy',
      LocalVideoStreamReason.localVideoStreamReasonCaptureFailure =>
        'CaptureFail',
      LocalVideoStreamReason.localVideoStreamReasonCodecNotSupport =>
        'CodecUnsupported',
      LocalVideoStreamReason.localVideoStreamReasonCaptureInbackground =>
        'InBackground',
      LocalVideoStreamReason
            .localVideoStreamReasonCaptureMultipleForegroundApps =>
        'SplitView',
      LocalVideoStreamReason.localVideoStreamReasonDeviceNotFound =>
        'NoDevice',
      // 9: 桌面端（macOS/Windows）摄像头被拔掉。
      LocalVideoStreamReason.localVideoStreamReasonDeviceDisconnected =>
        'Disconnected',
      // 10: 桌面端按 deviceId 找不到设备。
      LocalVideoStreamReason.localVideoStreamReasonDeviceInvalidId =>
        'BadDeviceId',
      // 14/15: Android 采集被打断 / 采集设备致命错误。
      LocalVideoStreamReason.localVideoStreamReasonDeviceInterrupt =>
        'Interrupted',
      LocalVideoStreamReason.localVideoStreamReasonDeviceFatalError =>
        'FatalError',
      // 101: 系统压力过大导致采集不可用（这是「浏览器标签页太多 / CPU 打满」
      // 在采集层的对应表现，与权限无关）。
      LocalVideoStreamReason.localVideoStreamReasonDeviceSystemPressure =>
        'SystemPressure',
      // 其余为屏幕共享专用取值（Web 通话不会走到），归并为一个兜底标签。
      _ => 'other',
    };
  }

  Widget _diagLine(String label, String value, {bool highlight = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 1),
      child: Text(
        '$label: $value',
        style: TextStyle(
          color: highlight ? Colors.orangeAccent : Colors.white70,
          fontSize: 10,
          height: 1.3,
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: ReachlyColors.amber.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: Colors.white),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 通话页左上角的浮层容器（计时器用）。
///
/// 原来还有一个可覆盖的内边距参数 —— 右上角那个网络质量 chip 用它配了更紧的
/// 边距。chip 删除后就没有第二个调用方了，参数也一起去掉：留一个永远取默认值
/// 的参数，下一个人会以为它还有别的用法。
class _OverlayPanel extends StatelessWidget {
  const _OverlayPanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(10),
      ),
      child: child,
    );
  }
}

class _CallControl extends StatelessWidget {
  const _CallControl({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.danger = false,
    this.size = 52,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final bool danger;
  final double size;

  @override
  Widget build(BuildContext context) {
    final Color background = danger
        ? ReachlyColors.danger
        : active
            ? Colors.white
            : Colors.white.withValues(alpha: 0.2);
    final Color iconColor = danger
        ? Colors.white
        : active
            ? ReachlyColors.danger
            : Colors.white;

    return GestureDetector(
      // 挂断是异步收尾（落库 → 离会 → 判定 → 跳页），期间页面还活着。
      // 明确 fire-and-forget：`onTap` 的签名是 `void Function()`，
      // 这里用块体包住，既保证不把 Future 泄漏成未处理异常，
      // 也避免 `onTap` 若被换成返回非 void 的闭包时出现类型错误。
      onTap: danger
          ? () {
              onTap();
            }
          : onTap,
      child: Column(
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: background,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: size * 0.42, color: iconColor),
          ),
          const SizedBox(height: 6),
          // 固定两行高度：文案长度随语言变化（德语 Lautsprecher 要折两行，
          // 英语 Mute 只有一行）。不固定的话，折行那一个控件的整列变高，
          // Row 居中之后它的圆形按钮会比邻居高出一截。
          SizedBox(
            height: 28,
            child: Center(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 11,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 结算所需的依赖快照。
///
/// 由 [_captureSettleDeps] 在**导航之前**抓取，再作为参数传给 `_settleCall`。
/// 这样结算过程完全不碰 `ref` —— 页面已经 dispose 之后 `ref.read` 会抛
/// `StateError`（Riverpod 2.6.1，release 同样抛），那正是 P0-5 的成因。
class _SettleDeps {
  const _SettleDeps({
    required this.endPhase,
    required this.dataNotifier,
    required this.data,
    required this.result,
  });

  final CallEndPhaseNotifier endPhase;
  final ReachlyDataNotifier dataNotifier;
  final ReachlyData? data;
  final CallResultNotifier result;
}
