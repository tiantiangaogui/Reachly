import io

p = "lib/features/friends/friend_detail_page.dart"
s = io.open(p, encoding="utf-8").read()

old = """          SizedBox(height: 24),
          PrimaryButton("""
new = """          SizedBox(height: 24),
          _BondMilestoneSection(
            friend: friend,
            unlocked: ref.watch(dataProvider).valueOrNull
                    ?.bondMilestones[friend.id] ??
                const <String>[],
          ),
          SizedBox(height: 24),
          PrimaryButton("""
assert old in s
s = s.replace(old, new, 1)

widget = '''
/// 关系里程碑（§13.5.5）：每对好友各一套，解锁即永久保留。
///
/// 这里刻意不做成"成就墙"——那是账号级的。这一栏回答的是
/// 「我们俩一起走过多远」，所以未解锁的卡也显示名字与进度，而不是问号。
class _BondMilestoneSection extends StatelessWidget {
  const _BondMilestoneSection({required this.friend, required this.unlocked});

  final Friend friend;
  final List<String> unlocked;

  String _name(AppL10n l10n, BondMilestoneId id) => switch (id) {
        BondMilestoneId.firstCall => l10n.mFirstCall,
        BondMilestoneId.calls10 => l10n.mCalls10,
        BondMilestoneId.calls50 => l10n.mCalls50,
        BondMilestoneId.calls100 => l10n.mCalls100,
        BondMilestoneId.hours10 => l10n.mHours10,
        BondMilestoneId.hours50 => l10n.mHours50,
        BondMilestoneId.weeks4 => l10n.mWeeks4,
        BondMilestoneId.weeks12 => l10n.mWeeks12,
        BondMilestoneId.anniversary => l10n.mAnniversary,
        BondMilestoneId.soulBond => l10n.mSoulBond,
      };

  @override
  Widget build(BuildContext context) {
    final AppL10n l10n = AppL10n.of(context);
    final DateTime now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(
              l10n.bondMilestones,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: ReachlyColors.inkTertiary,
              ),
            ),
            Text(
              l10n.bondMilestonesCount(unlocked.length),
              style: const TextStyle(
                fontSize: 12,
                color: ReachlyColors.inkTertiary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: BondMilestones.all.map((BondMilestone m) {
            final bool done = unlocked.contains(m.id.name);
            final double progress =
                BondMilestones.progressOf(friend, m, now);
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: done
                    ? ReachlyColors.primarySoft
                    : ReachlyColors.surface,
                borderRadius: BorderRadius.circular(ReachlyRadius.full),
                border: Border.all(
                  color: done ? ReachlyColors.primary : ReachlyColors.stroke,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    done ? Icons.check_circle_rounded : Icons.lock_outline_rounded,
                    size: 13,
                    color: done
                        ? ReachlyColors.primary
                        : ReachlyColors.inkTertiary,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    _name(l10n, m.id),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: done ? FontWeight.w600 : FontWeight.w400,
                      color: done
                          ? ReachlyColors.ink
                          : ReachlyColors.inkTertiary,
                    ),
                  ),
                  if (done) ...[
                    const SizedBox(width: 5),
                    Text(
                      '+${m.ember}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: ReachlyColors.amber,
                      ),
                    ),
                  ] else ...[
                    const SizedBox(width: 5),
                    Text(
                      '${(progress * 100).round()}%',
                      style: const TextStyle(
                        fontSize: 11,
                        color: ReachlyColors.inkTertiary,
                      ),
                    ),
                  ],
                ],
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
'''
s = s.rstrip() + "\n" + widget

if "models/bond_milestone.dart" not in s:
    s = s.replace("import '../../core/models/appointment.dart';",
                  "import '../../core/models/appointment.dart';\nimport '../../core/models/bond_milestone.dart';", 1)
io.open(p, "w", encoding="utf-8", newline="\n").write(s)
print("bond UI ok")
