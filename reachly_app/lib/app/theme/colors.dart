import 'package:flutter/material.dart';

/// Reachly 色板。
///
/// 权威来源：`design-prototype/src/index.css` 的 @theme 块，
/// 与 `assets/config/design-tokens.json` 逐值一致。
class ReachlyColors {
  const ReachlyColors._();

  // 浅色模式
  static const Color primary = Color(0xFFFF7A45);
  static const Color primarySoft = Color(0xFFFFE3D4);
  static const Color secondary = Color(0xFF7BA05B);
  static const Color secondarySoft = Color(0xFFE4F0D9);
  static const Color background = Color(0xFFF5F2EE);
  static const Color surface = Color(0xFFFFFFFF);

  /// 卡片内的次级底：标签胶囊、行内次级按钮。
  static const Color surfaceAlt = Color(0xFFEFEBE4);
  static const Color ink = Color(0xFF2B2622);
  static const Color inkSecondary = Color(0xFF6B645E);
  static const Color inkTertiary = Color(0xFF9A928A);
  static const Color stroke = Color(0xFFE6E0D8);
  static const Color danger = Color(0xFFD64545);
  static const Color amber = Color(0xFFF5A623);
  static const Color coral = Color(0xFFFF6B6B);

  // 连击火焰渐变（streak_gradient）
  static const Color flameStart = Color(0xFFFFB35C);
  static const Color flameEnd = Color(0xFFF0453B);

  // 中键激活态深橙（TabBar 中间 Call 按钮）
  static const Color callActive = Color(0xFFE85A1F);

  // Bond 等级色
  static const Color bondAcquaintance = Color(0xFF8A827A);
  static const Color bondFriend = Color(0xFF7BA05B);
  static const Color bondClose = Color(0xFFF5A623);
  static const Color bondBest = Color(0xFFFF6B6B);

  // 暗色模式
  static const Color darkPrimary = Color(0xFFFF8A5C);
  static const Color darkPrimarySoft = Color(0xFF4A2E20);
  static const Color darkSecondary = Color(0xFF8FB573);
  static const Color darkSecondarySoft = Color(0xFF2A3422);
  static const Color darkBackground = Color(0xFF1C1A18);
  static const Color darkSurface = Color(0xFF262321);
  static const Color darkSurfaceAlt = Color(0xFF2E2A27);
  static const Color darkInk = Color(0xFFF2EDE8);
  static const Color darkInkSecondary = Color(0xFFA89F96);
  static const Color darkInkTertiary = Color(0xFF7A726A);
  static const Color darkStroke = Color(0xFF3A3531);
  static const Color darkDanger = Color(0xFFE2685F);
  static const Color darkAmber = Color(0xFFF5B64A);
  static const Color darkCoral = Color(0xFFFF7A7A);
}

/// 间距（4pt 网格）。
class ReachlySpacing {
  const ReachlySpacing._();
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
  static const double page = 20;
}

/// 圆角。
class ReachlyRadius {
  const ReachlyRadius._();
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 28;
  static const double full = 999;
}

/// 阴影。
class ReachlyShadows {
  const ReachlyShadows._();
  static const List<BoxShadow> card = [
    BoxShadow(
      color: Color(0x1A2B2622), // rgba(43,38,34,0.10)
      offset: Offset(0, 8),
      blurRadius: 24,
    ),
  ];
  static const List<BoxShadow> elevated = [
    BoxShadow(
      color: Color(0x242B2622), // rgba(43,38,34,0.14)
      offset: Offset(0, 16),
      blurRadius: 32,
    ),
  ];
}
