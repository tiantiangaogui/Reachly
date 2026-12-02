import '../../l10n/app_localizations.dart';

/// 徽章文案：配置里只有英文（`title_en` / `description_en`），
/// 用稳定的 `code` 做映射 —— 改文案不用动配置，缺映射时回落英文。
String badgeTitleOf(AppL10n l10n, String code, String fallback) => switch (code) {
      'first_call' => l10n.badge_first_call_title,
      'streak_3' => l10n.badge_streak_3_title,
      'streak_7' => l10n.badge_streak_7_title,
      'streak_14' => l10n.badge_streak_14_title,
      'streak_30' => l10n.badge_streak_30_title,
      'streak_60' => l10n.badge_streak_60_title,
      'streak_100' => l10n.badge_streak_100_title,
      'deep_1h' => l10n.badge_deep_1h_title,
      'deep_10h' => l10n.badge_deep_10h_title,
      'deep_50h' => l10n.badge_deep_50h_title,
      'deep_100h' => l10n.badge_deep_100h_title,
      'deep_500h' => l10n.badge_deep_500h_title,
      'bond_10' => l10n.badge_bond_10_title,
      'bond_50' => l10n.badge_bond_50_title,
      'bond_100' => l10n.badge_bond_100_title,
      'connector_5' => l10n.badge_connector_5_title,
      'connector_10' => l10n.badge_connector_10_title,
      'connector_25' => l10n.badge_connector_25_title,
      'connector_50' => l10n.badge_connector_50_title,
      'early_bird' => l10n.badge_early_bird_title,
      'night_owl' => l10n.badge_night_owl_title,
      'lucky_7' => l10n.badge_lucky_7_title,
      _ => fallback,
    };

String badgeDescriptionOf(AppL10n l10n, String code, String fallback) =>
    switch (code) {
      'first_call' => l10n.badge_first_call_desc,
      'streak_3' => l10n.badge_streak_3_desc,
      'streak_7' => l10n.badge_streak_7_desc,
      'streak_14' => l10n.badge_streak_14_desc,
      'streak_30' => l10n.badge_streak_30_desc,
      'streak_60' => l10n.badge_streak_60_desc,
      'streak_100' => l10n.badge_streak_100_desc,
      'deep_1h' => l10n.badge_deep_1h_desc,
      'deep_10h' => l10n.badge_deep_10h_desc,
      'deep_50h' => l10n.badge_deep_50h_desc,
      'deep_100h' => l10n.badge_deep_100h_desc,
      'deep_500h' => l10n.badge_deep_500h_desc,
      'bond_10' => l10n.badge_bond_10_desc,
      'bond_50' => l10n.badge_bond_50_desc,
      'bond_100' => l10n.badge_bond_100_desc,
      'connector_5' => l10n.badge_connector_5_desc,
      'connector_10' => l10n.badge_connector_10_desc,
      'connector_25' => l10n.badge_connector_25_desc,
      'connector_50' => l10n.badge_connector_50_desc,
      'early_bird' => l10n.badge_early_bird_desc,
      'night_owl' => l10n.badge_night_owl_desc,
      'lucky_7' => l10n.badge_lucky_7_desc,
      _ => fallback,
    };

/// 成就页的分段标签（配置里是 `All` / `Streak` / `Deep` / `Bond` / `Social`）。
String achievementCategoryOf(AppL10n l10n, String raw) => switch (raw) {
      'All' => l10n.catAll,
      'Streak' => l10n.catStreak,
      'Deep' => l10n.catDeep,
      'Bond' => l10n.catBond,
      'Social' => l10n.catSocial,
      'Moments' => l10n.catMoments,
      _ => raw,
    };
