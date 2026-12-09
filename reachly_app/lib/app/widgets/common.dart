import 'package:flutter/material.dart';

import '../../core/models/achievement.dart';
import '../theme/colors.dart';

/// 品牌头部按钮（返回 / 关闭，对齐原型 36×36 圆形白底按钮）。
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 36,
    this.background = ReachlyColors.surface,
    this.iconColor = ReachlyColors.ink,
    this.iconSize = 20,
    this.semanticLabel,
  });

  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final Color background;
  final Color iconColor;
  final double iconSize;

  /// 读屏软件播报用。图标按钮必须提供，否则无障碍用户无法知道按钮作用。
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Material(
        color: background,
        shape: const CircleBorder(),
        elevation: 0,
        shadowColor: const Color(0x1A2B2622),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Icon(icon, size: iconSize, color: iconColor),
        ),
      ),
    );
  }
}

/// 页面标题（28px 粗体，与原型 h1 一致）。
class PageTitle extends StatelessWidget {
  const PageTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          text,
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: ReachlyColors.ink,
            height: 1.15,
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// 卡片容器（原型 bg-surface rounded-[16/20] shadow-card）。
class ReachlyCard extends StatelessWidget {
  const ReachlyCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = ReachlyRadius.md,
    this.color = ReachlyColors.surface,
    this.border,
    this.gradient,
    this.onTap,
    this.elevated = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color color;
  final BoxBorder? border;
  final Gradient? gradient;
  final VoidCallback? onTap;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final Widget content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? color : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(radius),
        border: border,
        boxShadow: elevated ? ReachlyShadows.elevated : ReachlyShadows.card,
      ),
      child: child,
    );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: onTap,
        child: content,
      ),
    );
  }
}

/// 主行动按钮（52px 高，渐变背景，原型 CTA 样式）。
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.gradient = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFFF8A5C), ReachlyColors.primary],
    ),
    this.height = 52,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final Gradient gradient;
  final double height;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: enabled ? gradient : null,
            color: enabled ? null : ReachlyColors.stroke,
            borderRadius: BorderRadius.circular(ReachlyRadius.full),
            boxShadow: enabled ? ReachlyShadows.elevated : null,
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(ReachlyRadius.full),
            child: InkWell(
              borderRadius: BorderRadius.circular(ReachlyRadius.full),
              onTap: onPressed,
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon,
                          size: 20,
                          color:
                              enabled ? Colors.white : ReachlyColors.inkTertiary),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color:
                            enabled ? Colors.white : ReachlyColors.inkTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 次级描边按钮（原型 Done 按钮样式）。
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.height = 48,
  });

  final String label;
  final VoidCallback onPressed;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: ReachlyColors.surface,
          foregroundColor: ReachlyColors.inkSecondary,
          side: const BorderSide(color: ReachlyColors.stroke),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ReachlyRadius.full),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

/// 分段区块标题（原型 uppercase tracking-wider 的 h2）。
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: ReachlyColors.inkSecondary,
        letterSpacing: 0.8,
      ),
    );
  }
}

/// 自定义头像（带网络图失败回退）。
class ReachlyAvatar extends StatelessWidget {
  const ReachlyAvatar({
    super.key,
    required this.url,
    required this.size,
    this.statusColor,
    this.borderColor,
    this.borderWidth = 2,
  });

  final String url;
  final double size;
  final Color? statusColor;
  final Color? borderColor;
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    final Widget avatar = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: borderColor == null
            ? null
            : Border.all(color: borderColor!, width: borderWidth),
      ),
      child: ClipOval(
        child: Image.network(
          url,
          fit: BoxFit.cover,
          // 加载中必须有占位：网络图在冷启动时要几百毫秒才回来，
          // 没有占位时头像位置是**一片空白**，卡片看起来像少了东西。
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return ColoredBox(
              color: ReachlyColors.surfaceAlt,
              child: Icon(Icons.person,
                  size: size * 0.5, color: ReachlyColors.inkTertiary),
            );
          },
          errorBuilder: (_, _, _) => ColoredBox(
            color: ReachlyColors.stroke,
            child: Icon(Icons.person,
                size: size * 0.5, color: ReachlyColors.inkTertiary),
          ),
        ),
      ),
    );

    if (statusColor == null) return avatar;

    final double dot = size * 0.25;
    return Stack(
      children: [
        avatar,
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            width: dot,
            height: dot,
            decoration: BoxDecoration(
              color: statusColor,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
          ),
        ),
      ],
    );
  }
}

/// 成就徽章图标。
///
/// ## 为什么要有这个组件（而不是各处直接 `Image.asset`）
///
/// 徽章在 5 个地方出现：成就墙（已解锁 / 未解锁两种画法）、徽章详情页、
/// 解锁庆祝页、个人页「最近徽章」。它们对「隐藏成就不能剧透」这条规则的
/// 处理必须一致 —— 散落五处写就会有人漏掉。
///
/// ## 历史：为什么不用 emoji
///
/// 早期用一张 `code → emoji` 表，并按「族」复用同一个 emoji
/// （🔥×6 给连击族、🌊×5 给深度族、🦋×4 给社交族、💎×2 给羁绊族），
/// 于是 22 枚里有 **17 枚只用了 4 个图形**，徽章墙看起来「很多都一样」。
/// 现在每枚成就一张独立生成的资源（`assets/badges/<code>.png`）。
class BadgeGlyph extends StatelessWidget {
  const BadgeGlyph({
    super.key,
    required this.assetPath,
    required this.size,
    this.hidden = false,
    this.opacity = 1,
  });

  /// 资源路径，通常来自 `Achievement.badgeIconAsset`。
  final String assetPath;

  /// 图标的**边长**（不是字号）。资源四周自带约 6% 留白，所以实际
  /// 图形比这个值略小 —— 传值时按「希望图形多大」来估即可。
  final double size;

  /// 隐藏且未解锁：显示问号，不泄露真图标。
  final bool hidden;

  /// 未解锁时整体压暗。
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final Widget glyph = hidden
        ? Text(
            Achievement.hiddenGlyph,
            // emoji 的可见部分约占字号的 0.85，用它换算才能和图片观感一致。
            style: TextStyle(fontSize: size * 0.85),
          )
        : Image.asset(
            assetPath,
            width: size,
            height: size,
            fit: BoxFit.contain,
            // 资源缺失时给一个中性奖杯，而不是留白。
            // **刻意不退回 emoji** —— 那会让「按族共用图标」的老问题
            // 在无人察觉的情况下复活，正好是这一轮要消灭的东西。
            errorBuilder: (_, _, _) => Icon(
              Icons.emoji_events_rounded,
              size: size * 0.8,
              color: ReachlyColors.inkTertiary,
            ),
          );

    if (opacity >= 1) return glyph;
    return Opacity(opacity: opacity, child: glyph);
  }
}

/// Bond 等级徽标。
///
/// 两种画法：
///   - 默认：实色底 + 白字（卡片上有颜色块，辨识度最高）
///   - [soft]：浅色底 + 同色字（放在姓名旁边时不抢视线，1.2.0 列表卡用这个）
class BondBadge extends StatelessWidget {
  const BondBadge({
    super.key,
    required this.label,
    required this.color,
    this.soft = false,
  });

  final String label;
  final Color color;
  final bool soft;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: soft ? color.withValues(alpha: 0.16) : color,
        borderRadius: BorderRadius.circular(ReachlyRadius.full),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: soft ? color : Colors.white,
        ),
      ),
    );
  }
}

/// 空态占位（原型 Friends 的无好友 / 无通话状态）。
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.action,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: ReachlyColors.primarySoft,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 30, color: ReachlyColors.primary),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: ReachlyColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: ReachlyColors.inkSecondary,
              ),
            ),
            if (action != null) ...[
              const SizedBox(height: 20),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
