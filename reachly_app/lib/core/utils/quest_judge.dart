import '../../l10n/app_localizations.dart';
import '../models/call_record.dart';
import '../models/friend.dart';
import '../models/quest.dart';
import '../models/user.dart';

/// 任务完成判定引擎。
///
/// 权威实现依据：`docs/task-system-spec.md` §3.1 判定管道（八步）。
/// 全部通过才写入结算数据；任一步失败返回 `passed = false` 及失败原因。
class QuestJudge {
  const QuestJudge._();

  static CallJudgement evaluate({
    required Quest quest,
    required Friend friend,
    required int durationSec,
    required CallMediaType mediaType,
    required CallQualitySample quality,
    required RateLimitCounters counters,
    required QuestProgress? previousProgress,
    required DateTime now,
  }) {
    final List<JudgementStep> steps = [];
    final String pairKey = friend.id;

    // ① 基础有效性
    final bool basicValid = durationSec > 0;
    steps.add(JudgementStep(
      label: 'Call connected',
      passed: basicValid,
      detail: basicValid ? _mmss(durationSec) : 'No audio or video session',
    ));
    if (!basicValid) {
      return _fail(quest, friend, durationSec, mediaType, quality, steps,
          'The call never connected.');
    }

    // ② 时长判定（累计型走累计值）
    final bool accumulating = quest.isAccumulating;
    final int accumulated =
        (previousProgress?.accumulatedValue ?? 0) + durationSec;
    final bool durationOk = accumulating
        ? accumulated >= quest.accumulate!.target
        : durationSec >= quest.effectiveDurationSec;
    steps.add(JudgementStep(
      label: accumulating ? 'Time accumulated' : 'Long enough',
      passed: durationOk,
      detail: accumulating
          ? '${accumulated ~/ 60} / ${quest.accumulate!.displayTarget} min'
          : '${durationSec ~/ 60} min of ${quest.requiredMinutes} min needed',
    ));
    if (!durationOk) {
      final int shortfall = quest.requiredMinutes - (durationSec ~/ 60);
      return _fail(
        quest,
        friend,
        durationSec,
        mediaType,
        quality,
        steps,
        shortfall > 0
            ? '$shortfall more min would have done it.'
            : 'Not quite long enough this time.',
      );
    }

    // ③ 双向判定
    final bool bothActive =
        quality.muteRatioSelf <= QuestRules.muteRatioMax &&
            quality.muteRatioPeer <= QuestRules.muteRatioMax;
    steps.add(JudgementStep(
      label: 'Both stayed',
      passed: bothActive,
      detail: bothActive ? 'You both stayed on the call' : 'One side dropped early',
    ));
    if (!bothActive) {
      return _fail(quest, friend, durationSec, mediaType, quality, steps,
          'One of you dropped off for too long.');
    }

    // ④ 质量判定
    final bool qualityOk = quality.avgRttMs <= QuestRules.qualityRttMsMax &&
        quality.packetLossPercent <= QuestRules.qualityPacketLossMax;
    steps.add(JudgementStep(
      label: 'Connection quality',
      passed: qualityOk,
      detail: qualityOk
          ? '${quality.avgRttMs.round()} ms · ${quality.packetLossPercent.toStringAsFixed(1)}% loss'
          : 'Connection too unstable to count',
    ));
    if (!qualityOk) {
      return _fail(quest, friend, durationSec, mediaType, quality, steps,
          'The connection was too unstable to count.');
    }

    // ⑤ 媒体判定（视频任务要求双方摄像头累计 ≥50% 时长）
    final bool mediaOk = mediaType == CallMediaType.voice ||
        (quality.cameraOnRatioSelf >= QuestRules.cameraOnRatioMin &&
            quality.cameraOnRatioPeer >= QuestRules.cameraOnRatioMin);
    steps.add(JudgementStep(
      label: 'Camera on',
      passed: mediaOk,
      detail: mediaType == CallMediaType.voice
          ? 'Voice call — camera not required'
          : '${(quality.cameraOnRatioSelf * 100).round()}% on camera',
    ));
    if (!mediaOk) {
      return _fail(quest, friend, durationSec, mediaType, quality, steps,
          'Turn your camera on next time to count this quest.');
    }

    // ⑥ 对象判定
    final bool targetOk = _matchesTarget(quest, friend, now);
    steps.add(JudgementStep(
      label: 'Right person',
      passed: targetOk,
      detail: targetOk ? '${friend.name} fits this quest' : 'Wrong person for this quest',
    ));
    if (!targetOk) {
      return _fail(quest, friend, durationSec, mediaType, quality, steps,
          'This quest needs a different friend.');
    }

    // ⑦ 频控预检
    final int pairDaily = counters.pairDaily[pairKey] ?? 0;
    final int pairWeekly = counters.pairWeekly[pairKey] ?? 0;
    final bool rateOk = pairDaily < QuestRules.samePairDailyLimit &&
        pairWeekly < QuestRules.samePairWeeklyLimit &&
        counters.userDailyQuests < QuestRules.userDailyTaskLimit &&
        counters.userWeeklyQuests < QuestRules.userWeeklyTaskLimit;
    steps.add(JudgementStep(
      label: 'Daily limit',
      passed: rateOk,
      detail: rateOk
          ? '${counters.userDailyQuests} / ${QuestRules.userDailyTaskLimit} quests today'
          : 'You hit the quest limit for today',
    ));
    if (!rateOk) {
      return _fail(quest, friend, durationSec, mediaType, quality, steps,
          'You have reached your quest limit — try again tomorrow.');
    }

    return CallJudgement(
      passed: true,
      steps: steps,
      questId: quest.questId,
      friendId: friend.id,
      friendName: friend.name,
      durationSec: durationSec,
      mediaType: mediaType,
      quality: quality,
    );
  }

  /// 这次通话是否**也**满足另一条任务的条件。
  ///
  /// ## 为什么需要它
  ///
  /// 结算时只有「这次通话是为哪条任务打的」那一条会被推进（`session.quest`）。
  /// 于是周任务、月任务**永远停在 0** —— 能推进的只有发起通话时选中的那一条。
  /// 用户看到的现象就是「首页 Weekly Progress 打完电话也不动」。
  ///
  /// 而设计上这些任务本来就是「本月累计通话 8 次」「和久未联系的好友通话」
  /// 这一类**由任意通话累积而成**的条件。所以结算时必须回头把所有
  /// 生效中的任务都比一遍。
  ///
  /// ## 与 [evaluate] 的分工
  ///
  /// 这里**不判频控**。频控（同一对好友一天最多算几次）已经由主任务那一步
  /// 消费掉了，再判一遍会让一次通话消耗多份配额 —— 那会让
  /// 「今天已经打过 2 次」把**周任务**也一起挡掉，而配额本来只是
  /// 为了限制每日任务的收益。
  ///
  /// 也**不看媒体质量**的失败原因：这里只回答条件成不成立，
  /// 不产出给用户看的判定步骤。
  static bool alsoSatisfies({
    required Quest quest,
    required Friend friend,
    required int durationSec,
    required CallMediaType mediaType,
    required CallQualitySample quality,
    required QuestProgress? previousProgress,
    required DateTime now,
  }) {
    if (durationSec <= 0) return false;

    // ① 时长：累计型看累计值，单次型看这一次够不够。
    final int accumulated =
        (previousProgress?.accumulatedValue ?? 0) + accumulateStep(quest, durationSec);
    final bool longEnough = quest.isAccumulating
        ? accumulated >= quest.accumulate!.target
        : durationSec >= quest.effectiveDurationSec;
    if (!longEnough) return false;

    // ② 视频任务要求双方摄像头累计在线过半（与 [evaluate] 第 ⑤ 步一致）。
    final bool mediaOk = mediaType == CallMediaType.voice ||
        (quality.cameraOnRatioSelf >= QuestRules.cameraOnRatioMin &&
            quality.cameraOnRatioPeer >= QuestRules.cameraOnRatioMin);
    if (!mediaOk) return false;

    // ③ 指定星期（`weekly_weekend` 的「本周末」就是这个字段）。
    //
    // ⚠️ 原 [evaluate] 解析了 `weekday` 却**从来没校验过** ——
    // 于是「周末和朋友深聊 20 分钟」在周二也判达成。
    // 这里补上；周任务只会经由本方法推进，所以补齐在这一层就够了。
    final List<int>? weekday = quest.weekday;
    if (weekday != null && weekday.isNotEmpty && !weekday.contains(now.weekday)) {
      return false;
    }

    // ④ 指定对象（含 `min_last_called_days`，复用判定引擎那一份实现，
    //    免得两处对「久未联系」的定义漂移）。
    return _matchesTarget(quest, friend, now);
  }

  /// 累计型任务这一次应当累加多少。
  ///
  /// ## 为什么必须按类型分（原实现是个真缺陷）
  ///
  /// `monthly_network` 的 `accumulate.type` 是 `call_count`、
  /// target 是 8，语义是「本月完成 8 次通话」。但原实现对**所有**
  /// 累计型一律加 `durationSec` —— 于是第一次通话（哪怕只有 10 秒）
  /// 就把累计值顶到 10 ≥ 8，任务当场判成达成。
  /// 一次通话完成任务，而不是八次。
  static int accumulateStep(Quest quest, int durationSec) {
    final AccumulateRule? rule = quest.accumulate;
    if (rule == null) return durationSec;
    return rule.isDuration ? durationSec : 1;
  }

  /// 展示用的奖励预览（不参与结算，只算数字）。
  static RewardOutcome previewReward(Quest quest, int streakDays) =>
      computeReward(quest: quest, durationSec: 0, streakDays: streakDays);

  /// 计算奖励：基础奖励 × 连击加成（× 幸运加成）。
  static RewardOutcome computeReward({
    required Quest quest,
    required int durationSec,
    required int streakDays,
  }) {
    final bool streakEligible =
        quest.period == QuestPeriod.daily && quest.streakEligible;
    final double multiplier =
        streakEligible ? QuestRules.multiplierForStreak(streakDays) : 1.0;
    return RewardOutcome(
      baseEmber: quest.rewardEmber,
      baseXp: quest.rewardXp,
      streakMultiplier: multiplier,
      luckyBonus: false,
      questTitle: quest.title,
      durationSec: durationSec,
      isDailyStreakEligible: streakEligible,
    );
  }

  static bool _matchesTarget(Quest quest, Friend friend, DateTime now) {
    switch (quest.target) {
      case QuestTarget.any:
        return true;
      case QuestTarget.closeFriend:
        return friend.bondLevel == BondLevel.closeFriend ||
            friend.bondLevel == BondLevel.bestFriend ||
            friend.bondLevel == BondLevel.soulBond ||
            friend.tags.contains('close_friend');
      case QuestTarget.family:
        return friend.isFamily || friend.tags.contains('family');
      case QuestTarget.newFriend:
        return !friend.hasCalledBefore || friend.tags.contains('new_friend');
      case QuestTarget.oldFriend:
        final int? days = friend.daysSinceLastCall(now);
        if (days == null) return true; // 从未通话视为久未联系
        final int threshold = quest.minLastCalledDays ?? 7;
        return days >= threshold;
    }
  }

  static CallJudgement _fail(
    Quest quest,
    Friend friend,
    int durationSec,
    CallMediaType mediaType,
    CallQualitySample quality,
    List<JudgementStep> steps,
    String reason,
  ) {
    return CallJudgement(
      passed: false,
      steps: steps,
      questId: quest.questId,
      friendId: friend.id,
      friendName: friend.name,
      durationSec: durationSec,
      mediaType: mediaType,
      quality: quality,
      failReason: reason,
    );
  }

  static String _mmss(int sec) {
    final int m = sec ~/ 60;
    final int s = sec % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}


/// 判定步骤的展示名：模型里存英文原文（判据用），展示时再翻。
/// 不做字符串匹配之外的耦合 —— 改判据文案时记得同步这里。
String judgeLabelOf(AppL10n l10n, String raw) => switch (raw) {
      'Both stayed' => l10n.judgeBothStayed,
      'Call connected' => l10n.judgeCallConnected,
      'Camera on' => l10n.judgeCameraOn,
      'Connection quality' => l10n.judgeConnectionQuality,
      'Daily limit' => l10n.judgeDailyLimit,
      'Right person' => l10n.judgeRightPerson,
      'Time accumulated' => l10n.judgeTimeAccumulated,
      'Long enough' => l10n.judgeLongEnough,
      'Connection too unstable to count' => l10n.judgeUnstable,
      _ => raw,
    };
