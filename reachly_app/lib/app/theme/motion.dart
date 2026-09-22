import 'package:flutter/animation.dart';

/// 动效参数（移植自 `design-prototype/src/index.css` 关键帧）。
class ReachlyMotion {
  const ReachlyMotion._();

  static const Duration standard = Duration(milliseconds: 300);
  static const Duration pageTransition = Duration(milliseconds: 400);
  static const Duration rewardCelebration = Duration(milliseconds: 1200);

  static const Curve easeOut = Curves.easeOutCubic;
  static const Curve pop = Curves.easeOutBack;

  /// 火焰呼吸（breathe: 2.4s ease-in-out infinite, scale 1→1.08）。
  static const Duration breathe = Duration(milliseconds: 2400);

  /// 来电脉冲环（pulse-ring: 1.6s ease-out infinite, scale 0.85→1.4）。
  static const Duration pulseRing = Duration(milliseconds: 1600);

  /// 上浮入场（float-up: 0.5s）。
  static const Duration floatUp = Duration(milliseconds: 500);

  /// 缩放弹出（scale-pop: 0.5s）。
  static const Duration scalePop = Duration(milliseconds: 500);
}
