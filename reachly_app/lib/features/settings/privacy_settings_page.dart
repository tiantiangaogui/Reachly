import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/common.dart';
import '../../core/legal/legal_documents.dart';
import '../../core/providers/reachly_providers.dart';
import 'legal_document_page.dart';

/// 隐私与数据（p62）。
///
/// App Store 合规要求：账号删除入口必须在应用内可达，
/// 且隐私政策、数据用途说明必须清晰可查。
class PrivacySettingsPage extends ConsumerWidget {
  const PrivacySettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                    semanticLabel: 'Back',
                    onTap: () => context.pop(),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'Privacy & Data',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: ReachlyColors.ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              const _DiscoverableCard(),
              const SizedBox(height: 14),
              const _SectionCard(
                title: 'What we collect',
                items: [
                  (
                    'Account',
                    'A user id from Apple, plus the display name and email '
                        'you choose to share when signing in.'
                  ),
                  (
                    'Profile',
                    'Your display name, your photo if you add one, and your '
                        'invite code.'
                  ),
                  (
                    'Calls',
                    'Who you called, when, how long, and whether it was voice '
                        'or video \u2014 recorded as call details, never as '
                        'content.'
                  ),
                  (
                    'Progress',
                    'Streaks, call totals, minutes, badges, Ember and XP.'
                  ),
                  (
                    'On your device',
                    'Your age confirmation, notification settings, and the '
                        'photo you picked are stored locally.'
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const _SectionCard(
                title: 'What we never do',
                items: [
                  (
                    'No recording',
                    'Reachly cannot record your calls, and call audio or video '
                        'is never stored.'
                  ),
                  (
                    'No contact upload',
                    'Your address book stays on your device. Reachly never '
                        'asks for it.'
                  ),
                  ('No location', 'We do not collect where you are.'),
                  (
                    'No tracking',
                    'We do not follow you across other apps or websites, and '
                        'we do not use your data for advertising.'
                  ),
                  (
                    'No selling data',
                    'Your personal information is never sold, and never shared '
                        'for anyone else\u2019s marketing.'
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const _SectionCard(
                title: 'Who helps us run Reachly',
                items: [
                  (
                    'Apple',
                    'Signs you in with your Apple ID.'
                  ),
                  (
                    'Google Firebase',
                    'Stores your account, call details and progress '
                        '(servers in the United States).'
                  ),
                  (
                    'Agora',
                    'Carries the live audio and video of your calls, so it '
                        'handles your IP address and the call identifiers.'
                  ),
                  (
                    'Cloudinary',
                    'Stores the profile photo you upload.'
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const _SectionCard(
                title: 'Your controls',
                items: [
                  (
                    'Export',
                    'Ask us for a copy of your call history and stats at any '
                        'time.'
                  ),
                  (
                    'Delete',
                    'Deleting your account removes your profile, history, '
                        'connections and rewards.'
                  ),
                ],
              ),
              const SizedBox(height: 20),
              // 指向**完整**的隐私政策。
              //
              // 上面那几段是摘要，摘要的天职是好读，代价是必然不完备 ——
              // 而「哪些数据被谁看到」这类问题用户有权看到完整答案。
              // 两份全文都放在这里可达，而不是只留一个 support 邮箱。
              ReachlyCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'The full documents',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: ReachlyColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _consentLine(ref.watch(sessionProvider)),
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.5,
                        color: ReachlyColors.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    LegalTextLink(
                      label: 'Read the Privacy Policy',
                      onTap: () => context.push('/settings/privacy-policy'),
                    ),
                    const SizedBox(height: 8),
                    LegalTextLink(
                      label: 'Read the Terms of Service',
                      onTap: () => context.push('/settings/terms'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              ReachlyCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Age requirement',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: ReachlyColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Reachly is intended for people 13 and older. '
                      'We do not knowingly collect data from children under 13.',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.5,
                        color: ReachlyColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              // 账号删除入口在这里保留一个**链接式**的，而不是又一个大按钮。
              //
              // 原因：这个入口是 App Store 合规硬要求（5.1.1(v)），
              // 必须在隐私说明里可达；但「删除账号」的正式入口在设置首页。
              // 之前这里是个 PrimaryButton，视觉权重和设置首页那行一样 ——
              // 用户会以为这是两个不同的功能，点进去发现是同一个页面。
              // 改成一行说明 + 文字链，既满足合规又不制造重复感。
              ReachlyCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Deleting your account',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: ReachlyColors.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'You can delete your account and everything Reachly '
                      'knows about you at any time. This cannot be undone.',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.5,
                        color: ReachlyColors.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: () => context.push('/settings/delete'),
                      child: const Text(
                        'Delete my account →',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: ReachlyColors.danger,
                        ),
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

/// 「你同意的是哪一版、什么时候」。
///
/// 这是同意记录唯一的用户可见出口。没有它，本地与云端那两份记录就只是
/// 我们单方面留下的数据，而用户有权知道我们记了什么。
///
/// 三种情形分开写，而不是笼统写一句：
///   - 已接受且与现行版本一致 → 给出具体版本与日期
///   - 接受过、但现行版本已升 → 明说已更新，并说明下次登录会重新询问
///   - 从未接受               → 绝不说「你已同意」，只报当前版本
String _consentLine(SessionState session) {
  if (session.termsVersion.isEmpty) {
    return 'This page is the summary. The current version is '
        'v$kLegalVersion, effective $kLegalEffectiveDate.';
  }
  if (!session.termsAccepted) {
    return 'You agreed to v${session.termsVersion}. The current version is '
        'v$kLegalVersion \u2014 we will ask you to accept it next time you '
        'sign in.';
  }
  final int ms = session.termsAcceptedAtMs;
  final String when = ms <= 0 ? '' : ' on ${_formatLegalDate(ms)}';
  return 'You agreed to v${session.termsVersion}$when. This page is the '
      'summary \u2014 the links below are the full text.';
}

const List<String> _monthNames = <String>[
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// 格式化同意日期。
///
/// 手写而不引入 `intl`：全工程只需要这一种日期格式，为它拉一个带语言数据的
/// 依赖（数百 KB）不划算，而且 `intl` 还要额外处理 `initializeDateFormatting`
/// 的初始化时机。
String _formatLegalDate(int ms) {
  final DateTime d = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${_monthNames[d.month - 1]} ${d.day}, ${d.year}';
}

/// 「可被发现」开关 —— 控制自己是否出现在 Friends ▸ Online 列表里。
///
/// 在线目录只放昵称 / 头像 / 心跳这些公开字段，但"默认对所有人可见"对 13+
/// 产品仍然需要 opt-out：关掉后既不再被写进目录，也会立刻把已有文档的
/// `discoverable` 置为 false（见 `SessionNotifier.setDiscoverable`）。
class _DiscoverableCard extends ConsumerWidget {
  const _DiscoverableCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool on = ref.watch(
      sessionProvider.select((SessionState s) => s.discoverable),
    );

    return ReachlyCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Show me to others',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: ReachlyColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  on
                      ? 'Your name and photo appear in the online list, so other '
                          'Reachly users can see you are around.'
                      : 'You are hidden from the online list. Nobody can see '
                          'you there.',
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: ReachlyColors.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: on,
            activeThumbColor: ReachlyColors.primary,
            onChanged: (bool value) =>
                ref.read(sessionProvider.notifier).setDiscoverable(value),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {  const _SectionCard({required this.title, required this.items});

  final String title;
  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    return ReachlyCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: ReachlyColors.ink,
            ),
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < items.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 5),
                  child: SizedBox(
                    width: 6,
                    height: 6,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: ReachlyColors.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.5,
                        color: ReachlyColors.inkSecondary,
                      ),
                      children: [
                        TextSpan(
                          text: '${items[i].$1} — ',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: ReachlyColors.ink,
                          ),
                        ),
                        TextSpan(text: items[i].$2),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (i < items.length - 1) const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

/// 账号删除（p63）。
///
/// 二次确认 + 明确后果说明；删除后清空本地全部数据并回到登录页。
class DeleteAccountPage extends ConsumerStatefulWidget {
  const DeleteAccountPage({super.key});

  @override
  ConsumerState<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends ConsumerState<DeleteAccountPage> {
  bool _acknowledged = false;
  bool _busy = false;

  Future<void> _delete() async {
    setState(() => _busy = true);
    await ref.read(sessionProvider.notifier).deleteAccount();
    if (!mounted) return;
    context.go('/signin');
  }

  @override
  Widget build(BuildContext context) {
    final ReachlyData? data = ref.watch(dataProvider).value;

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
                    semanticLabel: 'Back',
                    onTap: () => context.pop(),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'Delete account',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: ReachlyColors.ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: ReachlyColors.danger.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.warning_amber_rounded,
                    size: 30, color: ReachlyColors.danger),
              ),
              const SizedBox(height: 20),
              const Text(
                'This cannot be undone',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: ReachlyColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Deleting your account permanently removes everything Reachly '
                'knows about you. Your friends will no longer see you in their '
                'list.',
                style: TextStyle(
                  fontSize: 15,
                  height: 1.5,
                  color: ReachlyColors.inkSecondary,
                ),
              ),
              const SizedBox(height: 24),
              ReachlyCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionLabel('What gets deleted'),
                    const SizedBox(height: 12),
                    _DeleteItem(
                      label: 'Your profile',
                      value: data == null ? '—' : 'local account',
                    ),
                    _DeleteItem(
                      label: 'Call history',
                      value: '${data?.stats.totalCalls ?? 0} calls',
                    ),
                    _DeleteItem(
                      label: 'Friends & bonds',
                      value: '${data?.friends.length ?? 0} friends',
                    ),
                    _DeleteItem(
                      label: 'Badges & Ember',
                      value:
                          '${data?.unlocked.length ?? 0} badges · ${data?.stats.emberBalance ?? 0} Ember',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              GestureDetector(
                onTap: () => setState(() => _acknowledged = !_acknowledged),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      _acknowledged
                          ? Icons.check_box_rounded
                          : Icons.check_box_outline_blank_rounded,
                      size: 22,
                      color: _acknowledged
                          ? ReachlyColors.danger
                          : ReachlyColors.inkTertiary,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'I understand my account, history and rewards '
                        'will be permanently deleted.',
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.45,
                          color: ReachlyColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: _acknowledged && !_busy
                        ? ReachlyColors.danger
                        : ReachlyColors.stroke,
                    foregroundColor: _acknowledged && !_busy
                        ? Colors.white
                        : ReachlyColors.inkTertiary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(ReachlyRadius.full),
                    ),
                  ),
                  onPressed: _acknowledged && !_busy ? _delete : null,
                  child: Text(
                    _busy ? 'Deleting…' : 'Delete my account',
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SecondaryButton(
                label: 'Keep my account',
                onPressed: () => context.pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeleteItem extends StatelessWidget {
  const _DeleteItem({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              color: ReachlyColors.inkSecondary,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: ReachlyColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
