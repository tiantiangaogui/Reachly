/// 通话记录与判定结果模型。
///
/// 权威来源：`config/data-models.json` → tables.call_records、
/// `docs/task-system-spec.md` §3 判定管道。
enum CallMediaType { video, voice }

enum CallStatus { completed, missed, rejected, failed }

/// 单条判定结果：管道每一步的通过情况。
class JudgementStep {
  const JudgementStep({required this.label, required this.passed, this.detail = ''});

  final String label;
  final bool passed;
  final String detail;
}

/// 通话质量采样（本地统计，用于质量判定）。
class CallQualitySample {
  const CallQualitySample({
    required this.avgRttMs,
    required this.packetLossPercent,
    required this.cameraOnRatioSelf,
    required this.cameraOnRatioPeer,
    required this.muteRatioSelf,
    required this.muteRatioPeer,
  });

  final double avgRttMs;
  final double packetLossPercent;
  final double cameraOnRatioSelf;
  final double cameraOnRatioPeer;
  final double muteRatioSelf;
  final double muteRatioPeer;

  static const CallQualitySample good = CallQualitySample(
    avgRttMs: 86,
    packetLossPercent: 2.1,
    cameraOnRatioSelf: 1,
    cameraOnRatioPeer: 1,
    muteRatioSelf: 0,
    muteRatioPeer: 0,
  );
}

/// 判定报告：通话结束后由客户端生成，决定是否计入任务。
class CallJudgement {
  const CallJudgement({
    required this.passed,
    required this.steps,
    required this.questId,
    required this.friendId,
    required this.friendName,
    required this.durationSec,
    required this.mediaType,
    required this.quality,
    this.failReason = '',
  });

  final bool passed;
  final List<JudgementStep> steps;
  final String questId;
  final String friendId;
  final String friendName;
  final int durationSec;
  final CallMediaType mediaType;
  final CallQualitySample quality;
  final String failReason;

  String get durationLabel {
    final int m = durationSec ~/ 60;
    final int s = durationSec % 60;
    return '$m min ${s.toString().padLeft(2, '0')} sec';
  }

  String get timerLabel {
    final int m = durationSec ~/ 60;
    final int s = durationSec % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  /// 质量标签（对齐原型 "You both stayed" / "Great connection"）。
  bool get bothStayed => quality.muteRatioSelf <= 0.3 && quality.muteRatioPeer <= 0.3;

  bool get connectionGreat =>
      quality.avgRttMs <= 500 && quality.packetLossPercent <= 15;
}

/// 奖励结算结果。
class RewardOutcome {
  const RewardOutcome({
    required this.baseEmber,
    required this.baseXp,
    required this.streakMultiplier,
    required this.luckyBonus,
    required this.questTitle,
    required this.durationSec,
    required this.isDailyStreakEligible,
  });

  final int baseEmber;
  final int baseXp;
  final double streakMultiplier;
  final bool luckyBonus;
  final String questTitle;
  final int durationSec;
  final bool isDailyStreakEligible;

  /// 实发 = 基础 × 连击倍数（× 幸运加成），**先乘后向下取整**，最小 1。
  ///
  /// 为什么不是 round：规范要求「先乘后取整」且向下，避免 15×1.5 被算成 23。
  /// 最小 1 是为了不让 1 Ember 的小额任务被乘成 0。
  int get totalEmber => _applyMultiplier(baseEmber);

  int get totalXp => _applyMultiplier(baseXp);

  int _applyMultiplier(int base) {
    final int scaled = (base * streakMultiplier).floor();
    final int lucky = luckyBonus ? scaled * 2 : scaled;
    return lucky < 1 ? 1 : lucky;
  }

  int get bonusEmber => totalEmber - baseEmber;

  bool get hasStreakBonus => streakMultiplier > 1.0;

  String get streakBonusLabel {
    if (streakMultiplier >= 2.0) return '2.0×';
    if (streakMultiplier >= 1.5) return '1.5×';
    return '1.0×';
  }

  String get durationLabel {
    final int m = durationSec ~/ 60;
    final int s = durationSec % 60;
    return '$m min ${s.toString().padLeft(2, '0')} sec';
  }
}
