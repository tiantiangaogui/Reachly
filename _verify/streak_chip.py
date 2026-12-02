import io

p = "lib/features/home/today_page.dart"
s = io.open(p, encoding="utf-8").read()

old = """            if (streak > 0) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [ReachlyColors.flameStart, ReachlyColors.primary],
                  ),
                  borderRadius: BorderRadius.circular(ReachlyRadius.full),
                ),
                child: Row(
                  children: [
                    Icon(Icons.local_fire_department,
                        color: Colors.white, size: 14),
                    SizedBox(width: 2),
                    Text(
                      '$streak',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    // 第 7 天起才有加成，把倍数直接写在连击条上（§13.5.2）
                    if (QuestRules.multiplierForStreak(streak) > 1.0)
                      Text(
                        ' · ${QuestRules.multiplierForStreak(streak).toStringAsFixed(1)}×',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(width: 8),
            ],"""

new = """            // 连击条**常驻**：0 天也显示（灰态）。
            //
            // 之前是 `if (streak > 0)` —— 新用户永远看不到这个控件的存在，
            // 也就不知道「连击」是这套产品的主线。缺省可见比缺省隐藏好：
            // 灰 0 是一个"还没开始"的入口，空白则什么都不是。
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                gradient: streak > 0
                    ? LinearGradient(
                        colors: [
                          ReachlyColors.flameStart,
                          ReachlyColors.primary,
                        ],
                      )
                    : null,
                color: streak > 0 ? null : ReachlyColors.surface,
                border: streak > 0
                    ? null
                    : Border.all(color: ReachlyColors.stroke),
                borderRadius: BorderRadius.circular(ReachlyRadius.full),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.local_fire_department,
                    color: streak > 0 ? Colors.white : ReachlyColors.inkTertiary,
                    size: 14,
                  ),
                  SizedBox(width: 2),
                  Text(
                    '$streak',
                    style: TextStyle(
                      color: streak > 0 ? Colors.white : ReachlyColors.inkTertiary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  // 第 7 天起才有加成，把倍数直接写在连击条上（§13.5.2）
                  if (QuestRules.multiplierForStreak(streak) > 1.0)
                    Text(
                      ' · ${QuestRules.multiplierForStreak(streak).toStringAsFixed(1)}×',
                      style: TextStyle(
                        color: streak > 0
                            ? Colors.white
                            : ReachlyColors.inkTertiary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(width: 8),"""

assert old in s
s = s.replace(old, new, 1)
io.open(p, "w", encoding="utf-8", newline="\n").write(s)
print("streak chip always visible")
