import io

p = "lib/features/home/today_page.dart"
s = io.open(p, encoding="utf-8").read()

# 1) 插到「本週進度」上方
old = """            _TalkAboutNext(friends: data.friends),
            SizedBox(height: 24),
            _ProgressCard(data: data),"""
new = """            _TalkAboutNext(friends: data.friends),
            if (data.challenge != null) ...[
              SizedBox(height: 24),
              _WeeklyChallengeCard(data: data),
            ],
            SizedBox(height: 24),
            _ProgressCard(data: data),"""
assert old in s
s = s.replace(old, new, 1)

# 2) 卡片组件
widget = '''
/// 本周挑战卡（§13.5.1）。
///
/// 只在这里「聚拢」既有周任务的完成度，不新增任务；3/3 才出现领取按钮，
/// 领过之后变成「奖励已领取」，不会再出现第二次。
class _WeeklyChallengeCard extends ConsumerWidget {
  const _WeeklyChallengeCard({required this.data});

  final ReachlyData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppL10n l10n = AppL10n.of(context);
    final WeeklyChallenge c = data.challenge!;
    final int done = data.challengeCompletedCount;
    final int total = c.questIds.length;
    final int daysLeft = c.endsAt.difference(DateTime.now()).inDays +
        (c.endsAt.difference(DateTime.now()).inHours % 24 > 0 ? 1 : 0);
    final String theme = switch (c.themeId) {
      'reconnect' => l10n.wcThemeReconnect,
      'deep_talk' => l10n.wcThemeDeepTalk,
      'family' => l10n.wcThemeFamily,
      'new_people' => l10n.wcThemeNewPeople,
      _ => c.themeId,
    };

    return ReachlyCard(
      padding: const EdgeInsets.all(ReachlySpacing.lg),
      onTap: () => context.push('/quests'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.wcTitle,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ReachlyColors.inkTertiary,
                ),
              ),
              Text(
                done >= total ? l10n.wcClaimed : l10n.wcDaysLeft(daysLeft),
                style: const TextStyle(
                  fontSize: 12,
                  color: ReachlyColors.inkTertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            theme,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: ReachlyColors.ink,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(ReachlyRadius.full),
                  child: LinearProgressIndicator(
                    value: total == 0 ? 0 : done / total,
                    minHeight: 6,
                    backgroundColor: ReachlyColors.stroke,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                        ReachlyColors.primary),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '$done/$total',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ReachlyColors.inkSecondary,
                ),
              ),
            ],
          ),
          if (data.challengeReadyToClaim) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: PrimaryButton(
                label: '${l10n.wcClaimCta} · +${c.bonusEmber} Ember',
                height: 40,
                onPressed: () async {
                  final bool ok = await ref
                      .read(dataProvider.notifier)
                      .claimChallengeBonus();
                  if (!ok || !context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                          '+${c.bonusEmber} Ember · +${c.bonusXp} XP'),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}
'''

# 插到文件末尾之前（追加到最后一个类后）
s = s.rstrip() + "\n" + widget
io.open(p, "w", encoding="utf-8", newline="\n").write(s)
print("card ok")
