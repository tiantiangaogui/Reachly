import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/common.dart';
import '../../l10n/app_localizations.dart';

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
              EmptyState(
                icon: Icons.explore_off_outlined,
                title: AppL10n.of(context).notFoundTitle,
                subtitle: AppL10n.of(context).notFoundBody,
              ),
              const SizedBox(height: 24),
              PrimaryButton(
                label: AppL10n.of(context).rewardBackToToday,
                onPressed: () => context.go('/today'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
