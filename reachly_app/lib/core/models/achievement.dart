/// 成就（Achievement）模型。
///
/// 权威来源：`config/achievements.json` + `config/data-models.json`（achievements 表）。
enum AchievementCategory {
  firstLight,
  streak,
  deepTalker,
  bondMilestone,
  connector,
  moments,
  hidden,
}

enum AchievementCondition {
  firstCall,
  streak,
  totalDurationSec,
  callCount,
  bondCalls,
  connector,
  timeBased,
  calendar,
}

class Achievement {
  const Achievement({
    required this.code,
    required this.category,
    required this.title,
    required this.description,
    required this.conditionType,
    required this.conditionValue,
    required this.hidden,
    required this.rewardEmber,
    required this.rewardXp,
    required this.badgeAsset,
  });

  final String code;
  final AchievementCategory category;
  final String title;
  final String description;
  final AchievementCondition conditionType;
  final Object conditionValue;
  final bool hidden;
  final int rewardEmber;
  final int rewardXp;

  /// config 里的 `badge_asset` 名称（`badge_first_light` 之类），保留供溯源。
  ///
  /// **不参与渲染** —— 实际用的资源路径见 [badgeIconAsset]。保留这个字段是因为
  /// 它来自权威数据文件；把它删掉会让模型和 config 的字段对应关系断掉。
  final String badgeAsset;

  /// 徽章图标资源路径。
  ///
  /// ## 为什么按 `code` 命名，而不是按 config 里的 `badge_asset`
  ///
  /// `code` 是全项目唯一的身份：`badgeColor`、成就进度、任务结算、
  /// 测试断言全都用它。再引入第二套命名（`badge_first_light`）等于多一张
  /// 可能漂移的映射表 —— 而这张表一旦漂移，表现是「某个徽章悄悄变成兜底图标」，
  /// 不会报错。
  ///
  /// ## 为什么不是 emoji
  ///
  /// 早期用一张 `code → emoji` 的表，并按「族」复用同一个 emoji
  /// （🔥×6 给连击、🌊×5 给深度、🦋×4 给社交、💎×2 给羁绊），
  /// 结果 22 枚里有 **17 枚只用了 4 个图形**，徽章墙看起来「很多都一样」。
  /// 现在每枚成就一张独立生成的资源，并配了断言防止再退回去。
  String get badgeIconAsset => 'assets/badges/$code.png';

  /// 隐藏且未解锁时占位用的问号 —— 不能显示真图标（会剧透隐藏成就）。
  static const String hiddenGlyph = '❓';

  /// 该成就的数值门槛（用于进度条 / 展示）。非数值条件返回 null。
  int? get numericGoal {
    final Object v = conditionValue;
    if (v is num) return v.toInt();
    if (v is Map) {
      final Object? type = v['type'];
      if (type == 'early_bird' || type == 'night_owl') return null;
    }
    return null;
  }

  /// 进度条展示单位（分钟/次/天）。
  String get progressUnit => switch (conditionType) {
        AchievementCondition.streak => 'days',
        AchievementCondition.totalDurationSec => 'hours',
        _ => '',
      };

  /// 展示用进度值（把秒换算成小时，让徽章墙可读）。
  int? get displayGoal {
    final int? goal = numericGoal;
    if (goal == null) return null;
    if (conditionType == AchievementCondition.totalDurationSec) {
      return goal ~/ 3600;
    }
    return goal;
  }

  int displayProgressFor(int rawProgress) {
    if (conditionType == AchievementCondition.totalDurationSec) {
      return rawProgress ~/ 3600;
    }
    return rawProgress;
  }

  /// 发光态（luminescent）门槛：condition_value × 2。
  int? get luminescentGoal {
    final int? goal = numericGoal;
    if (goal == null) return null;
    return goal * 2;
  }

  static Achievement fromJson(Map<String, dynamic> json) {
    final String code = json['code'] as String;
    return Achievement(
      code: code,
      category: _categoryFrom(json['category'] as String?),
      title: (json['title_en'] as String?) ?? '',
      description: (json['description_en'] as String?) ?? '',
      conditionType: _conditionFrom(json['condition_type'] as String?),
      conditionValue: json['condition_value'] ?? 0,
      hidden: (json['hidden'] as bool?) ?? false,
      rewardEmber: (json['reward_ember'] as num?)?.toInt() ?? 0,
      rewardXp: (json['reward_xp'] as num?)?.toInt() ?? 0,
      badgeAsset: (json['badge_asset'] as String?) ?? '',
    );
  }

  static AchievementCategory _categoryFrom(String? v) => switch (v) {
        'first_light' => AchievementCategory.firstLight,
        'streak' => AchievementCategory.streak,
        'deep_talker' => AchievementCategory.deepTalker,
        'bond_milestone' => AchievementCategory.bondMilestone,
        'connector' => AchievementCategory.connector,
        'hidden' => AchievementCategory.hidden,
        _ => AchievementCategory.moments,
      };

  static AchievementCondition _conditionFrom(String? v) => switch (v) {
        'first_call' => AchievementCondition.firstCall,
        'streak' => AchievementCondition.streak,
        'total_duration_sec' => AchievementCondition.totalDurationSec,
        'call_count' => AchievementCondition.callCount,
        'bond_calls' => AchievementCondition.bondCalls,
        'connector' => AchievementCondition.connector,
        'time_based' => AchievementCondition.timeBased,
        'calendar' => AchievementCondition.calendar,
        _ => AchievementCondition.callCount,
      };

  /// 徽章主色（按成就 code 绑定，与原型 22 枚配色对齐）。
  static const Map<String, int> badgeColor = {
    'first_call': 0xFF7BA05B,
    'streak_3': 0xFFFF7A45,
    'streak_7': 0xFFFF7A45,
    'streak_14': 0xFFE85A1F,
    'streak_30': 0xFFE85A1F,
    'streak_60': 0xFFD64545,
    'streak_100': 0xFFD64545,
    'deep_1h': 0xFF4DA6E0,
    'deep_10h': 0xFF4DA6E0,
    'deep_50h': 0xFF3E8E5A,
    'deep_100h': 0xFF3E8E5A,
    'deep_500h': 0xFF2B7A78,
    'bond_10': 0xFFFF6B6B,
    'bond_50': 0xFFA56BFF,
    'bond_100': 0xFFA56BFF,
    'connector_5': 0xFFFF7A45,
    'connector_10': 0xFFFF7A45,
    'connector_25': 0xFFF5A623,
    'connector_50': 0xFFF5A623,
    'early_bird': 0xFFF5A623,
    'night_owl': 0xFFA56BFF,
    'lucky_7': 0xFF9A928A,
  };
}

/// 成就分类的展示名（与原型筛选条一致：All / Streak / Deep / Bond / Social / Moments）。
class AchievementCategoryLabel {
  const AchievementCategoryLabel._();

  static const Map<AchievementCategory, String> names = {
    AchievementCategory.firstLight: 'Social',
    AchievementCategory.streak: 'Streak',
    AchievementCategory.deepTalker: 'Deep',
    AchievementCategory.bondMilestone: 'Bond',
    AchievementCategory.connector: 'Social',
    AchievementCategory.moments: 'Moments',
    AchievementCategory.hidden: 'Moments',
  };

  /// 筛选条顺序（与原型 `Achievements.tsx` 的 filters 一致）。
  static const List<String> filterOrder = [
    'All',
    'Streak',
    'Deep',
    'Bond',
    'Social',
    'Moments',
  ];
}

/// 等级体系（`config/achievements.json` → levels）。
class LevelSystem {
  const LevelSystem._();

  /// levelUpXP(n) = 80 * n^1.35 —— 从 n 级升到 n+1 级所需 XP。
  static int xpForLevel(int level) {
    if (level < 1) return 0;
    return (80 * _pow(level.toDouble(), 1.35)).round();
  }

  /// 累计到某等级所需总 XP。
  static int totalXpAtLevel(int level) {
    int sum = 0;
    for (int i = 1; i < level; i++) {
      sum += xpForLevel(i);
    }
    return sum;
  }

  /// 由累计 XP 反推等级。
  static int levelForXp(int xp) {
    int level = 1;
    int consumed = 0;
    while (true) {
      final int need = xpForLevel(level);
      if (consumed + need > xp) break;
      consumed += need;
      level++;
      if (level > 200) break;
    }
    return level;
  }

  /// 当前等级内已获得的 XP。
  static int xpWithinLevel(int xp) {
    return xp - totalXpAtLevel(levelForXp(xp));
  }

  /// 当前等级升级所需 XP。
  static int xpNeededForNext(int xp) {
    return xpForLevel(levelForXp(xp));
  }

  /// 段位（tier）映射。
  static String tierForLevel(int level) {
    if (level >= 51) return 'diamond';
    if (level >= 36) return 'platinum';
    if (level >= 21) return 'gold';
    if (level >= 11) return 'silver';
    return 'bronze';
  }

  static const Map<String, String> tierLabels = {
    'bronze': 'Bronze',
    'silver': 'Silver',
    'gold': 'Gold',
    'platinum': 'Platinum',
    'diamond': 'Diamond',
  };

  static const Map<String, int> tierColors = {
    'bronze': 0xFFB07A4A,
    'silver': 0xFFC0C0C0,
    'gold': 0xFFF5A623,
    'platinum': 0xFF9FB4C7,
    'diamond': 0xFF7ED6F0,
  };

  /// 简易幂运算（避免依赖 dart:math 导入扩散）。
  static double _pow(double base, double exp) {
    // x^1.35 = x * x^0.35，用 exp/ln 近似即可满足等级曲线需求。
    return _expApprox(exp * _lnApprox(base));
  }

  static double _lnApprox(double x) {
    if (x <= 0) return 0;
    // 归一到 [0.5, 1.5) 区间后展开，收敛快且足够精确。
    int k = 0;
    double y = x;
    while (y >= 1.5) {
      y /= 2;
      k++;
    }
    while (y < 0.5) {
      y *= 2;
      k--;
    }
    final double z = (y - 1) / (y + 1);
    double sum = 0;
    double term = z;
    for (int n = 1; n < 20; n += 2) {
      sum += term / n;
      term *= z * z;
    }
    return 2 * sum + k * 0.6931471805599453;
  }

  static double _expApprox(double x) {
    double sum = 1;
    double term = 1;
    for (int n = 1; n < 30; n++) {
      term *= x / n;
      sum += term;
    }
    return sum;
  }
}
