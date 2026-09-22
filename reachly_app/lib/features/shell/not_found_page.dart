import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/common.dart';

/// 路由未命中兜底页。
class NotFoundPage extends StatelessWidget {
  const NotFoundPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ReachlyColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              const EmptyState(
                icon: Icons.explore_off_outlined,
                title: 'This page took a walk',
                subtitle: 'The link you followed is not part of Reachly.',
              ),
              const SizedBox(height: 24),
              PrimaryButton(
                label: 'Back to Today',
                onPressed: () => context.go('/today'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
