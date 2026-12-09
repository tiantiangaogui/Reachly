import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/animated_widgets.dart';
import '../../app/widgets/common.dart';
import '../../l10n/app_localizations.dart';
import '../../core/models/achievement.dart';
import '../../core/providers/reachly_providers.dart';

/// 个人页（p14）。
///
/// 视觉还原 `design-prototype/src/pages/Profile.tsx`：
/// 等级环 + Ember 余额 + 最近徽章 + 统计三格 + 设置入口 + 退出登录。
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<ReachlyData> async = ref.watch(dataProvider);
    final SessionState session = ref.watch(sessionProvider);

    return Scaffold(
      backgroundColor: ReachlyColors.background,
      body: SafeArea(
        bottom: false,
        child: async.when(
          loading: () => Center(
            child: CircularProgressIndicator(color: ReachlyColors.primary),
          ),
          error: (_, _) => EmptyState(
            icon: Icons.cloud_off_rounded,
            title: "Couldn't load your profile",
            subtitle: AppL10n.of(context).profileConnError,
          ),
          data: (data) => _Body(
            data: data,
            displayName:
                session.displayName.isEmpty ? AppL10n.of(context).profileFriend : session.displayName,
            avatarUrl: session.avatarUrl,
          ),
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({
    required this.data,
    required this.displayName,
    required this.avatarUrl,
  });

  final ReachlyData data;
  final String displayName;
  final String avatarUrl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final int level = data.level;
    final String tierKey = data.tier;
    final Color tierColor =
        Color(LevelSystem.tierColors[tierKey] ?? 0xFFC0C0C0);
    final int unlocked = data.unlocked.length;
    final int total = data.achievements.length;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
          ReachlySpacing.page, 16, ReachlySpacing.page, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageTitle(AppL10n.of(context).profileTitle),
          SizedBox(height: 18),
          // 档案卡
          ReachlyCard(
            radius: ReachlyRadius.lg,
            padding: const EdgeInsets.all(ReachlySpacing.xl),
            child: Row(
              children: [
                // 头像整体可点，进入编辑资料页。这里套 GestureDetector 而不是
                // 加一个「编辑」小按钮：头像是这页视觉上最像「我的」的东西，
                // 用户的直觉就是点它。之前这里是硬编码网图 + 无 onTap，
                // 表现完全像一张装饰图。
                GestureDetector(
                  onTap: () => context.push('/profile/edit'),
                  child: SizedBox(
                    width: 88,
                    height: 88,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 88,
                          height: 88,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: ReachlyColors.background,
                          ),
                        ),
                        ProgressRing(
                          progress: data.levelProgress,
                          size: 88,
                          strokeWidth: 3,
                          color: tierColor,
                        ),
                        ReachlyAvatar(url: avatarUrl, size: 72),
                        // 相机角标：给出「可点」的视觉暗示。
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: ReachlyColors.primary,
                              shape: BoxShape.circle,
                              border: Border.all(
                                  color: ReachlyColors.surface, width: 2.5),
                            ),
                            child: Icon(Icons.camera_alt_rounded,
                                size: 13, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: ReachlyColors.ink,
                        ),
                      ),
                      // 对外 ID：给用户互相报的号码，生成后不可修改，
                      // 所以只展示、不给编辑入口。
                      if (ref.watch(sessionProvider).publicId.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          ref.watch(sessionProvider).publicId,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: ReachlyColors.inkTertiary,
                            letterSpacing: 0.6,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                      SizedBox(height: 6),
                      Row(
                        children: [
                          Text(
                            '${AppL10n.of(context).profileLevel} $level',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: ReachlyColors.inkSecondary,
                            ),
                          ),
                          SizedBox(width: 8),
                          BondBadge(
                            label: LevelSystem.tierLabels[tierKey] ?? AppL10n.of(context).profileBronze,
                            color: tierColor,
                          ),
                        ],
                      ),
                      SizedBox(height: 8),
                      GradientBar(
                        progress: data.levelProgress,
                        color: tierColor,
                        height: 6,
                      ),
                      SizedBox(height: 6),
                      Text(
                        AppL10n.of(context).profileXpToLevel(
                            data.xpWithinLevel,
                            data.xpForNextLevel,
                            level + 1),
                        style: TextStyle(
                          fontSize: 11,
                          color: ReachlyColors.inkTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 12),
          // Ember 余额
          ReachlyCard(
            radius: ReachlyRadius.lg,
            padding: const EdgeInsets.all(ReachlySpacing.xl),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [ReachlyColors.flameStart, ReachlyColors.primary],
                    ),
                  ),
                  child: Icon(Icons.local_fire_department_rounded,
                      size: 20, color: Colors.white),
                ),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppL10n.of(context).profileEmberBalance,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: ReachlyColors.inkSecondary,
                        ),
                      ),
                      Text(
                        '${data.stats.emberBalance}',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: ReachlyColors.ink,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  'Ember',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: ReachlyColors.primary,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 12),
          // 最近徽章
          ReachlyCard(
            radius: ReachlyRadius.lg,
            padding: const EdgeInsets.all(ReachlySpacing.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      AppL10n.of(context).profileRecentBadges,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: ReachlyColors.ink,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => context.go('/achievements'),
                      child: Text(
                        '$unlocked/$total',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: ReachlyColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 14),
                if (data.recentBadges.isEmpty)
                  Text(
                    AppL10n.of(context).profileBadgesEmpty,
                    style: TextStyle(
                      fontSize: 13,
                      color: ReachlyColors.inkSecondary,
                    ),
                  )
                else
                  SizedBox(
                    height: 48,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: data.recentBadges.length,
                      separatorBuilder: (_, _) => SizedBox(width: 12),
                      itemBuilder: (context, i) {
                        final Achievement a = data.recentBadges[i];
                        final Color c = Color(
                            Achievement.badgeColor[a.code] ?? 0xFF9A928A);
                        return Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: c.withValues(alpha: 0.13),
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: c.withValues(alpha: 0.27), width: 1.5),
                          ),
                          child: Center(
                            child: BadgeGlyph(
                              assetPath: a.badgeIconAsset,
                              size: 27,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(height: 12),
          // 统计三格
          Row(
            children: [
              Expanded(
                child: _StatCell(
                  value: '${data.stats.totalCalls}',
                  label: AppL10n.of(context).profileTotalCalls,
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: _StatCell(
                  value: AppL10n.of(context).profileStreakDays(data.stats.streakDays),
                  label: AppL10n.of(context).profileStreak,
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: _StatCell(
                  value: '${data.friends.length}',
                  label: AppL10n.of(context).profileFriends,
                ),
              ),
            ],
          ),
          SizedBox(height: 20),
          // 设置入口。
          //
          // 这里曾经有 4 行（Notifications / Do Not Disturb / Privacy & Data /
          // Settings），其中 3 行和设置页里的**完全重复**，指向的也是同一个
          // 路由 —— 等于把同一份设置分散在两个页面，改一处状态另一处不刷新。
          // 现在只留一个入口，所有设置项统一归到 `/settings` 下。
          ReachlyCard(
            padding: EdgeInsets.zero,
            radius: ReachlyRadius.lg,
            child: Column(
              children: [
                _SettingRow(
                  icon: Icons.person_outline_rounded,
                  label: AppL10n.of(context).profileEditProfile,
                  hint: AppL10n.of(context).profilePhotoName,
                  onTap: () => context.push('/profile/edit'),
                ),
                Divider(height: 1, color: ReachlyColors.stroke),
                _SettingRow(
                  icon: Icons.storefront_rounded,
                  label: AppL10n.of(context).shopTitle,
                  onTap: () => context.push('/shop'),
                ),
                Divider(height: 1, color: ReachlyColors.stroke),
                _SettingRow(
                  icon: Icons.settings_rounded,
                  label: AppL10n.of(context).profileSettings,
                  onTap: () => context.push('/settings'),
                ),
              ],
            ),
          ),
          SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton(
              onPressed: () async {
                await ref.read(sessionProvider.notifier).signOut();
                if (context.mounted) context.go('/signin');
              },
              style: OutlinedButton.styleFrom(
                backgroundColor: ReachlyColors.surface,
                foregroundColor: ReachlyColors.danger,
                side: BorderSide(
                    color: ReachlyColors.danger.withValues(alpha: 0.3)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ReachlyRadius.md),
                ),
              ),
              child: Text(
                AppL10n.of(context).profileSignOut,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return ReachlyCard(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: ReachlyColors.ink,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: ReachlyColors.inkTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.hint = '',
  });

  final IconData icon;
  final String label;
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 18, color: ReachlyColors.inkSecondary),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: ReachlyColors.ink,
                ),
              ),
            ),
            if (hint.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(
                  hint,
                  style: TextStyle(
                    fontSize: 13,
                    color: ReachlyColors.inkTertiary,
                  ),
                ),
              ),
            Icon(Icons.chevron_right_rounded,
                size: 18, color: ReachlyColors.inkTertiary),
          ],
        ),
      ),
    );
  }
}
