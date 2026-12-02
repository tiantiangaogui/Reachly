import io
import re

# ---------- 1) 取整规则：先乘后向下取整，最小 1 ----------
p = "lib/core/models/call_record.dart"
s = io.open(p, encoding="utf-8").read()
old = """  int get totalEmber => (baseEmber * streakMultiplier).round() * (luckyBonus ? 2 : 1);

  int get totalXp => (baseXp * streakMultiplier).round() * (luckyBonus ? 2 : 1);"""
new = """  /// 实发 = 基础 × 连击倍数（× 幸运加成），**先乘后向下取整**，最小 1。
  ///
  /// 为什么不是 round：规范要求「先乘后取整」且向下，避免 15×1.5 被算成 23。
  /// 最小 1 是为了不让 1 Ember 的小额任务被乘成 0。
  int get totalEmber => _applyMultiplier(baseEmber);

  int get totalXp => _applyMultiplier(baseXp);

  int _applyMultiplier(int base) {
    final int scaled = (base * streakMultiplier).floor();
    final int lucky = luckyBonus ? scaled * 2 : scaled;
    return lucky < 1 ? 1 : lucky;
  }"""
assert old in s
s = s.replace(old, new, 1)
io.open(p, "w", encoding="utf-8", newline="\n").write(s)

# ---------- 2) 预览辅助：任务卡/通话准备页用它显示「加成后」 ----------
p = "lib/core/utils/quest_judge.dart"
s = io.open(p, encoding="utf-8").read()
if "previewReward" not in s:
    s = s.replace(
        "  /// 计算奖励：基础奖励 × 连击加成（× 幸运加成）。",
        """  /// 展示用的奖励预览（不参与结算，只算数字）。
  static RewardOutcome previewReward(Quest quest, int streakDays) =>
      computeReward(quest: quest, durationSec: 0, streakDays: streakDays);

  /// 计算奖励：基础奖励 × 连击加成（× 幸运加成）。""",
        1,
    )
io.open(p, "w", encoding="utf-8", newline="\n").write(s)

# ---------- 3) 首页任务卡：显示加成后 + 连击条 ----------
p = "lib/features/home/today_page.dart"
s = io.open(p, encoding="utf-8").read()
if "previewReward" not in s:
    s = s.replace(
        "'+${quest.rewardEmber} Ember',",
        """'${_rewardLabel(context, quest, stats.streakDays)}',""",
        1,
    )
    # 插入两个辅助方法（放在 _greetingOf 后）
    s = s.replace(
        "  String _greetingOf(BuildContext context) {",
        """  /// 任务卡上的奖励：有加成时显示「+15 Ember · 1.5×」，否则「+10 Ember」。
  String _rewardLabel(BuildContext context, Quest quest, int streakDays) {
    final RewardOutcome r = QuestJudge.previewReward(quest, streakDays);
    final String ember = '+${r.totalEmber} Ember';
    return r.hasStreakBonus ? '$ember · ${r.streakBonusLabel}' : ember;
  }

  String _greetingOf(BuildContext context) {""",
        1,
    )
    if "core/utils/quest_judge.dart" not in s:
        s = s.replace(
            "import '../../core/models/quest.dart';",
            "import '../../core/models/call_record.dart';\nimport '../../core/models/quest.dart';\nimport '../../core/utils/quest_judge.dart';",
            1,
        )
io.open(p, "w", encoding="utf-8", newline="\n").write(s)
print("done")
