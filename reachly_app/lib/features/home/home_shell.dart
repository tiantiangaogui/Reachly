import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../l10n/app_localizations.dart';

/// 5 Tab 主框架（StatefulShellRoute 外壳）。
///
/// 底部导航还原 `design-prototype/src/components/TabBar.tsx`：
/// Today / Friends / 中键 Call / Badges / Profile。
class HomeShell extends StatelessWidget {
  const HomeShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: _ReachlyTabBar(
        currentIndex: navigationShell.currentIndex,
        onTap: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
      ),
    );
  }
}

class _ReachlyTabBar extends StatelessWidget {
  const _ReachlyTabBar({required this.currentIndex, required this.onTap});

  final int currentIndex;
  final ValueChanged<int> onTap;

  /// 只有图标，没有可见文字。
  ///
  /// 去掉标签后图标必须**自己撑起整个高度**并居中 —— 早先的实现把图标和
  /// 文字一起用 `MainAxisAlignment.end` 顶到底部，文字一去掉，图标就
  /// 贴在栏底、上方留一大片空白，看着像没对齐。
  ///
  /// [label] 仍然保留，但**只喂给 `semanticLabel`**：屏幕上不显示，
  /// 但读屏软件仍然念得出「今天 / 好友 / 通话 / 徽章 / 个人」，
  /// 无障碍树里也仍然能按名字定位到这几个 tab —— 所以它必须跟着界面语言走，
  /// 不能写死英文（读屏用户听到的语言和界面不一致，等于没有本地化）。
  List<_TabItem> _itemsFor(AppL10n l10n) => <_TabItem>[
    _TabItem(
        label: l10n.navToday,
        icon: Icons.home_rounded,
        outline: Icons.home_outlined),
    _TabItem(
        label: l10n.navFriends,
        icon: Icons.people_rounded,
        outline: Icons.people_outline),
    _TabItem(
        label: l10n.navCalls, icon: null, outline: null, isCenter: true),
    _TabItem(
        label: l10n.navBadges,
        icon: Icons.emoji_events_rounded,
        outline: Icons.emoji_events_outlined),
    _TabItem(
        label: l10n.navProfile,
        icon: Icons.person_rounded,
        outline: Icons.person_outline),
  ];

  /// 图标行高度。中键圆形按钮直径 54，留 6 上下余量刚好居中不贴边。
  static const double _rowHeight = 66;

  @override
  Widget build(BuildContext context) {
    final List<_TabItem> items = _itemsFor(AppL10n.of(context));
    return Container(
      decoration: BoxDecoration(
        color: ReachlyColors.surface,
        border: Border(top: BorderSide(color: ReachlyColors.stroke)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: _rowHeight,
            child: Row(
              children: List.generate(items.length, (i) {
                final _TabItem item = items[i];
                if (item.isCenter) {
                  return _buildCenter(context, i, item);
                }
                return _buildTab(context, i, item);
              }),
            ),
          ),
          // Home indicator
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 6),
            child: Container(
              width: 120,
              height: 4,
              decoration: BoxDecoration(
                color: ReachlyColors.ink.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCenter(BuildContext context, int index, _TabItem item) {
    final bool active = currentIndex == index;
    return Expanded(
      child: Center(
        child: Semantics(
          button: true,
          label: item.label,
          child: GestureDetector(
            onTap: () => onTap(index),
            child: Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color:
                    active ? ReachlyColors.callActive : ReachlyColors.primary,
                boxShadow: ReachlyShadows.elevated,
              ),
              child: const Icon(Icons.videocam_rounded,
                  color: Colors.white, size: 26),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTab(BuildContext context, int index, _TabItem item) {
    final bool active = currentIndex == index;
    final Color color = active ? ReachlyColors.primary : ReachlyColors.inkTertiary;
    return Expanded(
      child: InkWell(
        onTap: () => onTap(index),
        // 整格可点，图标在格子里居中。
        child: Center(
          child: Semantics(
            button: true,
            selected: active,
            label: item.label,
            child: Icon(active ? item.icon : item.outline,
                color: color, size: 26),
          ),
        ),
      ),
    );
  }
}

class _TabItem {
  const _TabItem({
    required this.label,
    required this.icon,
    required this.outline,
    this.isCenter = false,
  });

  /// 仅用于无障碍语义，不渲染成可见文字。
  final String label;
  final IconData? icon;
  final IconData? outline;
  final bool isCenter;
}
