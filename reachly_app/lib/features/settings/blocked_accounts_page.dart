import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/common.dart';
import '../../core/models/report_entry.dart';
import '../../core/providers/reachly_providers.dart';

/// 已屏蔽账号（p64）。
///
/// ## 这里的分量在于**名单必须是真的**
///
/// 上一版这一页是硬编码的 `Emma / Reported on Aug 14`：名单是假的，
/// 而举报页却告诉用户「已经拉黑了，对方不能再打给你」。两页合起来
/// 构成了一个完整的谎 —— 用户以为屏蔽生效了，实际什么都没发生。
///
/// 现在名单来自本地存储（`ReachlyStore.reports` 里 `blocked == true` 的那些），
/// 且**拦截真的挂在通话链路上**（`CallOverlay` 收到来电时按 uid 拒接）。
/// 因此这一页的文案只承诺实际做到的事：不能再打进来。
/// 「移出好友列表」「停止双方任务」这两条从未实现，已从说明里删除。
class BlockedAccountsPage extends ConsumerWidget {
  const BlockedAccountsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<ReportEntry> blocked = ref.watch(sessionProvider).blockedAccounts;

    return Scaffold(
      backgroundColor: ReachlyColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
              ReachlySpacing.page, 12, ReachlySpacing.page, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  CircleIconButton(
                    icon: Icons.arrow_back,
                    semanticLabel: 'Back',
                    onTap: () => context.pop(),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'Blocked accounts',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: ReachlyColors.ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              if (blocked.isEmpty)
                const EmptyState(
                  icon: Icons.shield_outlined,
                  title: 'No blocked accounts',
                  subtitle: 'Anyone you block will show up here. '
                      'They will not be able to call you.',
                )
              else ...<Widget>[
                ReachlyCard(
                  padding: EdgeInsets.zero,
                  radius: ReachlyRadius.lg,
                  child: Column(
                    children: <Widget>[
                      for (int i = 0; i < blocked.length; i++) ...<Widget>[
                        _BlockedRow(
                          entry: blocked[i],
                          onUnblock: () => _unblock(context, ref, blocked[i]),
                        ),
                        if (i < blocked.length - 1)
                          const Divider(
                              height: 1, color: ReachlyColors.stroke),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const ReachlyCard(
                  padding: EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(Icons.info_outline_rounded,
                          size: 18, color: ReachlyColors.inkTertiary),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Calls from blocked people are turned away before '
                          'your phone rings, and they are not told that you '
                          'blocked them. Unblocking lets them reach you again.',
                          style: TextStyle(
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
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _unblock(
    BuildContext context,
    WidgetRef ref,
    ReportEntry entry,
  ) async {
    await ref.read(sessionProvider.notifier).unblockAccount(entry.targetId);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${entry.targetName} is unblocked'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: ReachlyColors.ink,
      ),
    );
  }
}

class _BlockedRow extends StatelessWidget {
  const _BlockedRow({required this.entry, required this.onUnblock});

  final ReportEntry entry;
  final VoidCallback onUnblock;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              color: ReachlyColors.stroke,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.person_off_outlined,
                size: 18, color: ReachlyColors.inkTertiary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  entry.targetName,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: ReachlyColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  entry.subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: ReachlyColors.inkTertiary,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onUnblock,
            style: TextButton.styleFrom(
              foregroundColor: ReachlyColors.primary,
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            child: const Text(
              'Unblock',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
