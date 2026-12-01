import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/common.dart';
import '../../l10n/app_localizations.dart';
import '../../core/legal/legal_documents.dart';
import '../../core/models/active_slots.dart';
import '../../core/providers/reachly_providers.dart';

/// 设置总入口（p60）。
///
/// 这是**全部设置的唯一归属地**。个人页(Profile) 只保留一个入口指向这里 ——
/// 之前两边各挂了几行同名同路由的项（Notifications / Do Not Disturb /
/// Privacy & Data / Delete my account），用户要改一个开关得先猜
/// 「该去个人页还是设置页」，而且两处状态各自渲染、容易不同步。
///
/// Notifications / Do Not Disturb / Privacy & Data 三条已从本页移除，页面本身保留 ——
/// 见 `Preferences` 卡里那段注释。
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  /// 昵称作为「编辑资料」那一行的摘要，让用户不必点进去就知道当前叫什么。
  static String _nameHint(WidgetRef ref) {
    final String name = ref.watch(sessionProvider).displayName.trim();
    return name.isEmpty ? 'Friend' : name;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final SessionState session = ref.watch(sessionProvider);
    final AppL10n l10n = AppL10n.of(context);
    return Scaffold(
      backgroundColor: ReachlyColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
              ReachlySpacing.page, 12, ReachlySpacing.page, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleIconButton(
                    icon: Icons.arrow_back,
                    semanticLabel: l10n.commonBack,
                    onTap: () => context.pop(),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    AppL10n.of(context).settingsTitle,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: ReachlyColors.ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              SectionLabel(l10n.settingsProfileSection),
              const SizedBox(height: 12),
              ReachlyCard(
                padding: EdgeInsets.zero,
                radius: ReachlyRadius.lg,
                child: Column(
                  children: [
                    _Row(
                      icon: Icons.person_outline_rounded,
                      label: l10n.settingsEditProfile,
                      hint: _nameHint(ref),
                      onTap: () => context.push('/profile/edit'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              SectionLabel(l10n.settingsPreferences),
              const SizedBox(height: 12),
              ReachlyCard(
                padding: EdgeInsets.zero,
                radius: ReachlyRadius.lg,
                child: Column(
                  children: [
                    // 已移除三行：Notifications / Do Not Disturb /
                    // Privacy & Data（用户要求）。
                    //
                    // ⚠️ 只移除了**入口**，三页本身与路由都还在：
                    //   - `/settings/notifications`（含 DND 开关）
                    //   - `/settings/privacy`
                    // 唯一的例外是 `Privacy & Data`：`support_page` 里仍有一处
                    // 跳 <code>/settings/privacy</code>（「隐私说明的权威版本」），
                    // 所以那一页还有活入口；另两页已无任何入口。
                    //
                    // 相关副作用（已核实，不是猜测）：
                    //   - 通知权限申请与 `NotificationService.sync` **只**在
                    //     通知设置页里调用 ⇒ 入口没了之后，日常提醒再也不会被
                    //     排程（新用户等于没有这个功能）；老用户 OS 里已排程的
                    //     提醒不会被撤销 —— 这是这次移除唯一的遗留。
                    //   - `notifyEnabled` / `doNotDisturb` 两个开关**不驱动任何
                    //     代码**（全项目仅存与显示），所以关掉入口不会留下
                    //     「用户关不掉的开关」。
                    //   - **账号删除能力不受影响**：账户区仍有独立的
                    //     「Delete my account → `/settings/delete`」，
                    //     满足 App Store 对「应用内可删除账号」的要求。
                    _Row(
                      icon: Icons.schedule_rounded,
                      label: l10n.settingsAvailability,
                      // 显示自己的档位摘要 —— 这一行是「我声明了什么」，
                      // 好友列表里显示的是**对方的**声明。
                      hint: session.activeSlots.isEmpty
                          ? l10n.settingsNotSet
                          : ActiveSlots.summary(session.activeSlots),
                      onTap: () => context.push('/settings/availability'),
                    ),
                    const Divider(height: 1, color: ReachlyColors.stroke),
                    _Row(
                      icon: Icons.block_rounded,
                      label: l10n.settingsBlocked,
                      onTap: () => context.push('/settings/blocked'),
                    ),
                    const Divider(height: 1, color: ReachlyColors.stroke),
                    // 「可被发现」的 opt-out 必须**可达**：用户找开关就是在设置页找，
                    // 藏在法务页/支持页里等于没有（2026-11-26 有意恢复该入口）。
                    _Row(
                      icon: Icons.visibility_off_rounded,
                      label: l10n.settingsPrivacy,
                      hint: session.discoverable ? l10n.settingsVisibleOnline : l10n.settingsHidden,
                      onTap: () => context.push('/settings/privacy'),
                    ),
                    const Divider(height: 1, color: ReachlyColors.stroke),
                    _Row(
                      icon: Icons.translate_rounded,
                      label: l10n.settingsLanguage,
                      hint: languageLabel(session.localeCode),
                      onTap: () => showLanguageSheet(context, ref, session.localeCode),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              SectionLabel(l10n.settingsCalls),
              const SizedBox(height: 12),
              ReachlyCard(
                padding: EdgeInsets.zero,
                radius: ReachlyRadius.lg,
                child: Column(
                  children: [
                    _SwitchRow(
                      icon: Icons.monitor_heart_outlined,
                      label: l10n.settingsCallDiagnostics,
                      // 说明它是什么、以及默认为什么关：这一栏会盖住画面，
                      // 对普通用户是噪音 —— 只有排查通话问题时才需要。
                      subtitle: l10n.settingsDiagnosticsSub,
                      value: session.showCallDiagnostics,
                      onChanged: (v) => ref
                          .read(sessionProvider.notifier)
                          .setShowCallDiagnostics(v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              SectionLabel(l10n.settingsAccount),
              const SizedBox(height: 12),
              ReachlyCard(
                padding: EdgeInsets.zero,
                radius: ReachlyRadius.lg,
                child: Column(
                  children: [
                    _Row(
                      icon: Icons.help_outline_rounded,
                      label: l10n.settingsHelp,
                      onTap: () => context.push('/settings/support'),
                    ),
                    const Divider(height: 1, color: ReachlyColors.stroke),
                    _Row(
                      icon: Icons.delete_outline_rounded,
                      label: l10n.settingsDeleteAccount,
                      danger: true,
                      onTap: () => context.push('/settings/delete'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              // 法律文本单独成组。
              //
              // 之前它只是隐私页里的一段说明，而登录页上那句「By continuing
              // you agree to our Terms of Service」是**纯文字、点不开** ——
              // 用户被要求同意一份自己看不到的文件。协议和隐私政策同时放进
              // 设置里，加上版本号，才能回答「我同意的是哪一版」。
              SectionLabel(l10n.settingsLegal),
              const SizedBox(height: 12),
              ReachlyCard(
                padding: EdgeInsets.zero,
                radius: ReachlyRadius.lg,
                child: Column(
                  children: [
                    _Row(
                      icon: Icons.description_outlined,
                      label: l10n.settingsTerms,
                      hint: 'v$kLegalVersion',
                      onTap: () => context.push('/settings/terms'),
                    ),
                    const Divider(height: 1, color: ReachlyColors.stroke),
                    _Row(
                      icon: Icons.privacy_tip_outlined,
                      label: l10n.settingsPrivacyPolicy,
                      hint: 'v$kLegalVersion',
                      onTap: () => context.push('/settings/privacy-policy'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Center(
                child: Column(
                  children: [
                    // 退出登录放在设置页（个人页只留一个入口 + Sign Out，
                    // 这里再放一个是给「在设置里找了一圈」的用户的路径）。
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
                              color:
                                  ReachlyColors.danger.withValues(alpha: 0.3)),
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(ReachlyRadius.md),
                          ),
                        ),
                        child: Text(
                          l10n.settingsSignOut,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      l10n.settingsVersion,
                      style: const TextStyle(
                        fontSize: 12,
                        color: ReachlyColors.inkTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.label,
    required this.onTap,
    this.hint = '',
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final String hint;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final Color color =
        danger ? ReachlyColors.danger : ReachlyColors.inkSecondary;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: danger ? ReachlyColors.danger : ReachlyColors.ink,
                ),
              ),
            ),
            if (hint.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(
                  hint,
                  style: const TextStyle(
                    fontSize: 13,
                    color: ReachlyColors.inkTertiary,
                  ),
                ),
              ),
            const Icon(Icons.chevron_right_rounded,
                size: 18, color: ReachlyColors.inkTertiary),
          ],
        ),
      ),
    );
  }
}

/// 活跃时间设置（p62）。
///
/// ## 这一页在决定什么
///
/// 它声明的是**我通常什么时候能接电话**，写进 `friendships` 文档给好友读，
/// 你好友的列表里那一行就会显示：
///   - 我勾的档位覆盖当前时刻 → `Available now`
///   - 没覆盖 → `Usually evenings`（他通常什么时候在）
///   - 一个都没勾 → 退回他本端观测到的「上次通话多久之前」
///
/// ## 为什么是预设档位而不是精确时间
///
/// 精确到「19:00–21:00」看起来更准，但它要求用户为一个模糊的社交信号
/// 做精确决策，而且好友那边显示成「Available 7–9pm」会让人以为
/// **现在拨打一定有人接** —— 实际上这只是一种通常习惯。
/// 档位表达的是「通常」，措辞与语义一致，也不会骗人。
class AvailabilitySettingsPage extends ConsumerWidget {
  const AvailabilitySettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final SessionState session = ref.watch(sessionProvider);
    final List<String> mine = session.activeSlots;

    return Scaffold(
      backgroundColor: ReachlyColors.background,
      appBar: AppBar(
        backgroundColor: ReachlyColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: ReachlyColors.ink),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Availability',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: ReachlyColors.ink,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
            ReachlySpacing.page, 8, ReachlySpacing.page, 32),
        children: [
          const Text(
            'When are you usually free to talk? Your friends see this next to '
            'your name, so they know when a call is likely to land.',
            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: ReachlyColors.inkSecondary,
            ),
          ),
          const SizedBox(height: 16),
          ReachlyCard(
            padding: EdgeInsets.zero,
            radius: ReachlyRadius.lg,
            child: Column(
              children: [
                for (int i = 0; i < ActiveSlots.all.length; i++) ...[
                  if (i > 0)
                    const Divider(height: 1, color: ReachlyColors.stroke),
                  _SwitchRow(
                    // 图标按「一天里的位置」选，帮助快速定位档位。
                    icon: switch (ActiveSlots.all[i]) {
                      'mornings' => Icons.wb_twilight_rounded,
                      'afternoons' => Icons.wb_sunny_rounded,
                      'evenings' => Icons.nights_stay_rounded,
                      'lateNights' => Icons.bedtime_rounded,
                      _ => Icons.weekend_rounded,
                    },
                    label: _slotTitle(ActiveSlots.all[i]),
                    subtitle: ActiveSlots.hints[ActiveSlots.all[i]] ?? '',
                    value: mine.contains(ActiveSlots.all[i]),
                    onChanged: (bool on) => _toggle(ref, mine, ActiveSlots.all[i], on),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          ReachlyCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline_rounded,
                    size: 18, color: ReachlyColors.inkTertiary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    // 说清「不勾会怎样」：不勾不是变得不可拨打，
                    // 只是好友看不到你的习惯时段。
                    mine.isEmpty
                        ? 'Nothing selected. Friends will only see when you '
                            'last spoke — you can still be called at any time.'
                        : 'Friends see "Usually ${ActiveSlots.summary(mine)}" '
                            'next to your name, or "Available now" while it '
                            'is inside one of these times.',
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: ReachlyColors.inkSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _slotTitle(String slot) {
    final String label = ActiveSlots.labels[slot] ?? slot;
    return label[0].toUpperCase() + label.substring(1);
  }

  Future<void> _toggle(
    WidgetRef ref,
    List<String> current,
    String slot,
    bool on,
  ) async {
    final List<String> next = <String>[...current];
    if (on) {
      if (!next.contains(slot)) next.add(slot);
    } else {
      next.remove(slot);
    }
    await ref.read(sessionProvider.notifier).setActiveSlots(next);
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Icon(icon, size: 18, color: ReachlyColors.inkSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: ReachlyColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: ReachlyColors.inkTertiary,
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            activeThumbColor: ReachlyColors.primary,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}


/// 语言代码 → 展示名。空串表示跟随系统。
String languageLabel(String code) {
  switch (code) {
    case 'en':
      return 'English';
    case 'zh_Hant':
    case 'zh':
      return '繁體中文';
    default:
      return 'Follow system';
  }
}

/// 语言选择器。语言名一律用该语言自己的写法（不随界面语言变化），
/// 这样用户在任何语言下都能认出自己的母语。
Future<void> showLanguageSheet(
  BuildContext context,
  WidgetRef ref,
  String current,
) {
  const List<(String, String)> options = <(String, String)>[
    ('', 'Follow system'),
    ('en', 'English'),
    ('zh_Hant', '繁體中文'),
  ];
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: ReachlyColors.surface,
    builder: (BuildContext sheetContext) {
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SizedBox(height: 8),
            for (final (String code, String name) in options)
              ListTile(
                title: Text(name, style: const TextStyle(fontSize: 15)),
                trailing: current == code
                    ? const Icon(Icons.check_rounded,
                        size: 20, color: ReachlyColors.primary)
                    : null,
                onTap: () {
                  ref.read(sessionProvider.notifier).setLocaleCode(code);
                  Navigator.of(sheetContext).pop();
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      );
    },
  );
}
