import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/common.dart';
import '../../core/utils/quest_judge.dart';
import '../../l10n/app_localizations.dart';
import '../../core/models/call_record.dart';
import '../../core/models/friend.dart';
import '../../core/models/quest.dart';
import '../../core/providers/reachly_providers.dart';
import '../../core/services/call_signaling_service.dart';

/// 发起呼叫（p30）。
///
/// 视觉还原 `design-prototype/src/pages/CallSetup.tsx`：
/// 任务 chip + 头像 + 视频/语音选择卡 + 奖励提示 + Call now。
///
/// 路由参数 `extra` 支持两种形式：
/// - `quest:{questId}` —— 从任务卡进入，指定任务与推荐好友
/// - `friend:{friendId}` —— 从好友列表进入，任务自动匹配主任务
class CallSetupPage extends ConsumerStatefulWidget {
  const CallSetupPage({
    super.key,
    required this.args,
    this.knownName = '',
    this.knownAvatar = '',
  });

  final String args;

  /// 目标不是好友时，路由带上来的显示名与头像（见 `Friend.guest`）。
  final String knownName;
  final String knownAvatar;

  @override
  ConsumerState<CallSetupPage> createState() => _CallSetupPageState();
}

class _CallSetupPageState extends ConsumerState<CallSetupPage> {
  /// 写一次信令最多等多久。
  ///
  /// 网络到不了 Firestore 时，`set()` 既不会成功也不会报错 —— 它一直在
  /// 重连。没有上限的话按钮会永久停在「正在連線…」，用户只能退出重进，
  /// 看起来就是「点了拨不出去」。12 秒足够一次正常往返，也短到能让人
  /// 意识到是网络问题。
  static const Duration _placeCallTimeout = Duration(seconds: 12);

  CallMediaType _mediaType = CallMediaType.video;
  bool _started = false;

  /// 发起失败时要给用户一句人话。空串表示没有错误。
  String _error = '';

  @override
  Widget build(BuildContext context) {
    final AsyncValue<ReachlyData> async = ref.watch(dataProvider);

    return Scaffold(
      backgroundColor: ReachlyColors.background,
      body: SafeArea(
        child: async.when(
          loading: () => Center(
            child: CircularProgressIndicator(color: ReachlyColors.primary),
          ),
          error: (_, _) => EmptyState(
            icon: Icons.cloud_off_rounded,
            title: AppL10n.of(context).setupLoadErrorTitle,
            subtitle: AppL10n.of(context).commonTryAgain,
          ),
          data: (data) {
            final _Resolved? resolved = _resolve(data, widget.args);
            if (resolved == null) {
              return EmptyState(
                icon: Icons.person_off_outlined,
                title: AppL10n.of(context).setupNoOneTitle,
                subtitle: AppL10n.of(context).setupNoOneBody,
              );
            }
            return _Body(
              data: data,
              quest: resolved.quest,
              friend: resolved.friend,
              mediaType: _mediaType,
              busy: _started,
              error: _error,
              onMediaTypeChanged: (t) => setState(() => _mediaType = t),
              onStart: () => _start(resolved.quest, resolved.friend),
            );
          },
        ),
      ),
    );
  }

  /// 发起一次通话。
  ///
  /// ## 顺序为什么是「先写云端、再跳页面」
  ///
  /// 反过来（先跳页面再写云端）会有一个很坑的中间态：页面已经显示
  /// 「Calling…」，但云端那份 `ringing` 文档还没落上。此时被叫的来电流
  /// 里什么都没有 —— 用户看到自己"在打"，对面毫无反应，而且没有任何
  /// 报错。先写后跳，失败时还能留在当前页给出提示。
  ///
  /// ## 频道与 uid 全部由主叫算一次
  ///
  /// `channelId` / `callerRtcUid` / `calleeRtcUid` 都在这里算好写进文档，
  /// 被叫直接读。历史上「两端各算一次」是「都入会成功但互相看不见」
  /// 的根源（见 `buildChannelId` 注释），所以信令一旦存在就只认信令。
  Future<void> _start(Quest quest, Friend friend) async {
    if (_started) return;
    final String selfId = ref.read(sessionProvider).userId;

    // 本地假好友（`f_mia` 之类）或未登录：没有真实 uid 就没有信令可言。
    // 不自造 uid 硬发一通注定没人接的电话 —— 那才是真正的「假功能」。
    if (selfId.isEmpty || friend.id.isEmpty) {
      setState(() => _error = "You'll need to sign in and add a friend first.");
      return;
    }

    setState(() {
      _started = true;
      _error = '';
    });

    // **callId 在构造会话之前就生成好，一次性交给 `start()`。**
    //
    // 它本来就是「这次调用的输入」而不是输出 —— 我们不需要等任何网络往返
    // 才能知道它。曾经的做法是先 `start()` 建会话、等 `placeCall` 的往返
    // 回来、再 `bindCallId(callId)` 补上，中间留下一个
    // **「会话已存在但 callId 为空」的窗口，且窗口长度是一次网络往返**。
    // 那个窗口里页面一旦重建（刷新/热重载/被回收），会话就永久缺 callId，
    // `_watchCallDoc` 于是永远不订阅 `calls/{callId}` ——
    // 表现正是「对端挂断、本端不退出」。
    final String callId = CallSignalingService.newCallId();

    // 先在本地构造会话：它提供 channelId / uid 这两个要写进信令的值。
    ref
        .read(callSessionProvider.notifier)
        .start(
          quest: quest,
          friend: friend,
          mediaType: _mediaType,
          callId: callId,
        );
    final CallSession? session = ref.read(callSessionProvider);
    if (session == null) {
      setState(() {
        _started = false;
        _error = "Couldn't start the call.";
      });
      return;
    }

    final PlaceCallResult result;
    try {
      result = await CallSignalingService.placeCall(
        callId: callId,
        calleeId: friend.id,
        calleeName: friend.name,
        callerName: ref.read(sessionProvider).displayName,
        video: _mediaType == CallMediaType.video,
        channelId: session.channelId,
        // 两格都传 0（「尚未入会」），由双方各自在入会成功后回填自己的真实值
        // （见 `CallSignalingService.reportJoined`）。
        //
        // 曾经在这里把两个 uid 都算好写进文档，那是错的：uid 是引擎侧概念，
        // 我在自己的 JS 上下文里算出的「对方 uid」对另一台设备的另一枚引擎
        // 毫无约束力。对端可能被网关另行分配，于是文档值与实际入会值不一致 ——
        // 而这类偏差不报任何错，只表现为「只看得见自己」。
        callerRtcUid: 0,
        calleeRtcUid: 0,
      ).timeout(_placeCallTimeout);
    } on TimeoutException {
      // 先把可能已经落地的那份 ringing 文档撤掉（best-effort）：不撤的话，
      // 网络恢复后对方会收到一通「我这边早就放弃了」的幽灵来电。
      unawaited(CallSignalingService.cancel(callId, uid: selfId));
      if (!mounted) return;
      ref.read(callSessionProvider.notifier).clear();
      setState(() {
        _started = false;
        _error = AppL10n.of(context).setupStartFailed;
      });
      return;
    }

    if (!mounted) return;
    final AppL10n l10n = AppL10n.of(context);

    if (result != PlaceCallResult.ok) {
      ref.read(callSessionProvider.notifier).clear();
      setState(() {
        _started = false;
        _error = switch (result) {
          PlaceCallResult.notSignedIn => l10n.setupSignInAgain,
          PlaceCallResult.noPeer => l10n.setupNoPeer,
          PlaceCallResult.busy => l10n.setupBusy(friend.name),
          _ => l10n.setupStartFailed,
        };
      });
      return;
    }

    // callId 已在 `start()` 时给全，这里不再需要 bindCallId 补救。
    // 进入主叫等待页（页面标题「Starting video call」）。
    // 路径曾由 `/call/incoming` 改名 —— 详见 `router.dart` 的注释。
    await context.push('/call/waiting');
    if (!mounted) return;
    // 从等待页返回（用户取消了拨号 / 对方挂断 / 通话结束）后，本页必须
    // 回到「可以再拨一次」的状态。不清 `_started` 的话按钮会永久停在
    // 「正在連線…」且不可点，用户只能退出重进 —— 看起来像拨号功能坏了。
    setState(() {
      _started = false;
      _error = '';
    });
  }

  _Resolved? _resolve(ReachlyData data, String args) {
    Quest? quest;
    Friend? friend;

    if (args.startsWith('quest:')) {
      final String id = args.substring('quest:'.length);
      for (final Quest q in data.quests) {
        if (q.questId == id) quest = q;
      }
      friend = _pickFriendFor(data, quest);
    } else if (args.startsWith('friend:')) {
      final String id = args.substring('friend:'.length);
      // 呼叫不要求好友关系：在线目录里的人只要点了通话，就该拨得出去。
      //
      // 查不到就按路由带上的名字造一份临时资料 —— 真去拦「先加好友」，
      // 等于把唯一能联系陌生人的入口锁死（而产品里没有别的好友申请流程）。
      friend =
          data.friendById(id) ??
          (id.isEmpty
              ? null
              : Friend.guest(
                  id: id,
                  name: widget.knownName.isEmpty ? id : widget.knownName,
                  avatarUrl: widget.knownAvatar,
                ));
    } else if (data.friends.isNotEmpty) {
      friend = data.friendsByBond.first;
    }

    if (friend == null) return null;
    quest ??= _pickQuestFor(data, friend);
    // 无可匹配任务时用主任务兜底，保证通话可走通（不结算任务亦可留历史）。
    quest ??= data.mainQuest;
    if (quest == null) return null;
    return _Resolved(quest: quest, friend: friend);
  }

  /// 按任务对象要求挑选合适好友。
  Friend? _pickFriendFor(ReachlyData data, Quest? quest) {
    if (quest == null) {
      return data.friends.isEmpty ? null : data.friendsByBond.first;
    }
    final DateTime now = DateTime.now();
    for (final Friend f in data.friendsByBond) {
      switch (quest.target) {
        case QuestTarget.any:
          return f;
        case QuestTarget.closeFriend:
          if (f.bondLevel == BondLevel.closeFriend ||
              f.bondLevel == BondLevel.bestFriend ||
              f.bondLevel == BondLevel.soulBond) {
            return f;
          }
        case QuestTarget.newFriend:
          if (!f.hasCalledBefore) return f;
        case QuestTarget.oldFriend:
          final int? days = f.daysSinceLastCall(now);
          if (days == null || days >= (quest.minLastCalledDays ?? 7)) return f;
        case QuestTarget.family:
          if (f.isFamily) return f;
      }
    }
    return data.friends.isEmpty ? null : data.friendsByBond.first;
  }

  /// 按好友挑选可完成的任务，优先主任务。
  Quest? _pickQuestFor(ReachlyData data, Friend friend) {
    final DateTime now = DateTime.now();
    final List<Quest> candidates = [
      if (data.mainQuest != null) data.mainQuest!,
      ...data.weeklyQuests,
    ];
    for (final Quest q in candidates) {
      if (data.completedCount(q) > 0) continue;
      final bool targetOk = switch (q.target) {
        QuestTarget.any => true,
        QuestTarget.closeFriend =>
          friend.bondLevel == BondLevel.closeFriend ||
              friend.bondLevel == BondLevel.bestFriend ||
              friend.bondLevel == BondLevel.soulBond,
        QuestTarget.newFriend => !friend.hasCalledBefore,
        QuestTarget.oldFriend =>
          (friend.daysSinceLastCall(now) ?? 999) >= (q.minLastCalledDays ?? 7),
        QuestTarget.family => friend.isFamily,
      };
      if (targetOk) return q;
    }
    return data.mainQuest;
  }
}

class _Resolved {
  _Resolved({required this.quest, required this.friend});

  final Quest quest;
  final Friend friend;
}

class _Body extends StatelessWidget {
  const _Body({
    required this.data,
    required this.quest,
    required this.friend,
    required this.mediaType,
    required this.busy,
    required this.error,
    required this.onMediaTypeChanged,
    required this.onStart,
  });

  final ReachlyData data;
  final Quest quest;
  final Friend friend;
  final CallMediaType mediaType;
  final bool busy;
  final String error;
  final ValueChanged<CallMediaType> onMediaTypeChanged;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            ReachlySpacing.page,
            12,
            ReachlySpacing.page,
            0,
          ),
          child: Row(
            children: [
              CircleIconButton(
                icon: Icons.arrow_back,
                semanticLabel: AppL10n.of(context).commonBack,
                onTap: () => context.pop(),
              ),
              SizedBox(width: 12),
              Text(
                AppL10n.of(context).setupNewCall,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: ReachlyColors.ink,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              ReachlySpacing.page,
              20,
              ReachlySpacing.page,
              8,
            ),
            child: Column(
              children: [
                // 任务 chip
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: ReachlyColors.primarySoft,
                    borderRadius: BorderRadius.circular(ReachlyRadius.full),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.chat_bubble_rounded,
                        size: 14,
                        color: ReachlyColors.primary,
                      ),
                      SizedBox(width: 6),
                      Text(
                        '${questTitleOf(AppL10n.of(context), quest.questId, quest.title)} · ${quest.requiredMinutes} ${AppL10n.of(context).questMinUnit} · +${QuestJudge.previewReward(quest, data.stats.streakDays).totalEmber} Ember',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: ReachlyColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 24),
                ReachlyAvatar(
                  url: friend.avatarUrl,
                  size: 88,
                  borderColor: Colors.white,
                  borderWidth: 3,
                ),
                SizedBox(height: 14),
                Text(
                  AppL10n.of(context).setupCallFriend(friend.name),
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: ReachlyColors.ink,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  AppL10n.of(context).setupChooseHow,
                  style: TextStyle(
                    fontSize: 14,
                    color: ReachlyColors.inkSecondary,
                  ),
                ),
                SizedBox(height: 28),
                Row(
                  children: [
                    Expanded(
                      child: _MediaCard(
                        icon: Icons.videocam_rounded,
                        label: AppL10n.of(context).setupVideo,
                        hint: AppL10n.of(context).setupFaceToFace,
                        selected: mediaType == CallMediaType.video,
                        onTap: () => onMediaTypeChanged(CallMediaType.video),
                      ),
                    ),
                    SizedBox(width: 16),
                    Expanded(
                      child: _MediaCard(
                        icon: Icons.call_rounded,
                        label: AppL10n.of(context).setupVoice,
                        hint: AppL10n.of(context).setupAudioOnly,
                        selected: mediaType == CallMediaType.voice,
                        onTap: () => onMediaTypeChanged(CallMediaType.voice),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 24),
                Text.rich(
                  TextSpan(
                    style: TextStyle(
                      fontSize: 13,
                      color: ReachlyColors.inkTertiary,
                    ),
                    children: [
                      TextSpan(
                        text: AppL10n.of(
                          context,
                        ).setupCompleteQuest(quest.requiredMinutes),
                      ),
                      TextSpan(
                        text:
                            '+${QuestJudge.previewReward(quest, data.stats.streakDays).totalEmber} Ember',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: ReachlyColors.amber,
                        ),
                      ),
                      TextSpan(text: ' & '),
                      TextSpan(
                        text: '+${quest.rewardXp} XP',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: ReachlyColors.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            ReachlySpacing.page,
            8,
            ReachlySpacing.page,
            16,
          ),
          child: Column(
            children: [
              if (error.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    error,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: ReachlyColors.danger,
                    ),
                  ),
                ),
              if (!friend.isCallable)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    AppL10n.of(context).setupOffline(friend.name),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: ReachlyColors.inkTertiary,
                    ),
                  ),
                ),
              PrimaryButton(
                label: busy
                    ? AppL10n.of(context).callConnecting
                    : AppL10n.of(context).callNow,
                onPressed: busy ? null : onStart,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MediaCard extends StatelessWidget {
  const _MediaCard({
    required this.icon,
    required this.label,
    required this.hint,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String hint;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 20),
        decoration: BoxDecoration(
          color: selected ? ReachlyColors.primarySoft : ReachlyColors.surface,
          borderRadius: BorderRadius.circular(ReachlyRadius.lg),
          border: Border.all(
            color: selected ? ReachlyColors.primary : ReachlyColors.stroke,
            width: 2,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: ReachlyColors.primary.withValues(alpha: 0.2),
                    offset: Offset(0, 8),
                    blurRadius: 24,
                  ),
                ]
              : ReachlyShadows.card,
        ),
        child: Column(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: selected
                    ? ReachlyColors.primary
                    : ReachlyColors.background,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 24,
                color: selected ? Colors.white : ReachlyColors.inkTertiary,
              ),
            ),
            SizedBox(height: 12),
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: selected ? ReachlyColors.primary : ReachlyColors.ink,
              ),
            ),
            SizedBox(height: 2),
            Text(
              hint,
              style: TextStyle(fontSize: 12, color: ReachlyColors.inkTertiary),
            ),
          ],
        ),
      ),
    );
  }
}
