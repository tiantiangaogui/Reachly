import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/common.dart';

/// 已屏蔽账号（p64）。
///
/// MVP 阶段屏蔽关系只存在本地，不写服务端；解除屏蔽立即生效。
class BlockedAccountsPage extends StatefulWidget {
  const BlockedAccountsPage({super.key});

  @override
  State<BlockedAccountsPage> createState() => _BlockedAccountsPageState();
}

class _BlockedAccountsPageState extends State<BlockedAccountsPage> {
  /// 本地屏蔽列表（id → 名字）。阶段 2 换 Firestore 后从远端读取。
  final List<_Blocked> _blocked = <_Blocked>[
    _Blocked(id: 'f_emma', name: 'Emma', reason: 'Reported on Aug 14'),
  ];

  void _unblock(_Blocked entry) {
    setState(() => _blocked.removeWhere((e) => e.id == entry.id));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${entry.name} is unblocked'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: ReachlyColors.ink,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
              if (_blocked.isEmpty)
                const EmptyState(
                  icon: Icons.shield_outlined,
                  title: 'No blocked accounts',
                  subtitle:
                      'Anyone you block will show up here. They will not be '
                      'able to call you or see your quests.',
                )
              else ...<Widget>[
                ReachlyCard(
                  padding: EdgeInsets.zero,
                  radius: ReachlyRadius.lg,
                  child: Column(
                    children: <Widget>[
                      for (int i = 0; i < _blocked.length; i++) ...<Widget>[
                        _BlockedRow(
                          entry: _blocked[i],
                          onUnblock: () => _unblock(_blocked[i]),
                        ),
                        if (i < _blocked.length - 1)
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
                          'Blocking removes the person from your friend list '
                          'and stops all calls and quests between you. '
                          'They are not told that you blocked them.',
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
}

class _Blocked {
  const _Blocked({required this.id, required this.name, required this.reason});

  final String id;
  final String name;
  final String reason;
}

class _BlockedRow extends StatelessWidget {
  const _BlockedRow({required this.entry, required this.onUnblock});

  final _Blocked entry;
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
                  entry.name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: ReachlyColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  entry.reason,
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
