import 'package:flutter/material.dart';

import '../theme/colors.dart';

/// 阶段 0 占位组件（后续阶段替换为真实页面）。
class UnderConstruction extends StatelessWidget {
  const UnderConstruction({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ReachlyColors.background,
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.construction_rounded,
                size: 48, color: ReachlyColors.inkTertiary),
            const SizedBox(height: 12),
            Text(title, style: TextStyle(
              fontSize: 17, fontWeight: FontWeight.w700, color: ReachlyColors.ink,
            )),
            const SizedBox(height: 4),
            Text('Coming in a later phase', style: TextStyle(
              fontSize: 13, color: ReachlyColors.inkSecondary,
            )),
          ],
        ),
      ),
    );
  }
}
