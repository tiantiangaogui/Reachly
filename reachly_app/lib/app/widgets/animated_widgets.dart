import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/colors.dart';
import '../theme/motion.dart';

/// 火焰呼吸动效（`breathe`: 2.4s ease-in-out infinite, scale 1→1.08）。
class BreathingWidget extends StatefulWidget {
  const BreathingWidget({super.key, required this.child});

  final Widget child;

  @override
  State<BreathingWidget> createState() => _BreathingWidgetState();
}

class _BreathingWidgetState extends State<BreathingWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: ReachlyMotion.breathe,
  )..repeat(reverse: true);

  late final Animation<double> _scale = Tween<double>(begin: 1, end: 1.08)
      .animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(scale: _scale, child: widget.child);
  }
}

/// 脉冲圆环（`pulse-ring`: 1.6s ease-out infinite, scale 0.85→1.4, opacity 0.7→0）。
class PulseRing extends StatefulWidget {
  const PulseRing({
    super.key,
    required this.size,
    this.color = Colors.white,
    this.delay = Duration.zero,
    this.borderWidth = 2,
  });

  final double size;
  final Color color;
  final Duration delay;
  final double borderWidth;

  @override
  State<PulseRing> createState() => _PulseRingState();
}

class _PulseRingState extends State<PulseRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: ReachlyMotion.pulseRing,
  );

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(widget.delay, () {
      if (mounted) _controller.repeat();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final double t = _controller.value;
        final double scale = 0.85 + 0.55 * Curves.easeOut.transform(t);
        final double opacity = (0.7 * (1 - t)).clamp(0.0, 1.0);
        return Transform.scale(
          scale: scale,
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: widget.color.withValues(alpha: opacity),
                width: widget.borderWidth,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 上浮入场（`float-up`: 0.5s, translateY 28→0, opacity 0→1）。
class FloatUp extends StatefulWidget {
  const FloatUp({super.key, required this.child, this.delay = Duration.zero});

  final Widget child;
  final Duration delay;

  @override
  State<FloatUp> createState() => _FloatUpState();
}

class _FloatUpState extends State<FloatUp> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: ReachlyMotion.floatUp,
  );

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(widget.delay, () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Animation<double> curve = CurvedAnimation(
      parent: _controller,
      curve: const Cubic(0.22, 1, 0.36, 1),
    );
    return AnimatedBuilder(
      animation: curve,
      builder: (context, child) => Opacity(
        opacity: curve.value,
        child: Transform.translate(
          offset: Offset(0, 28 * (1 - curve.value)),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}

/// 缩放弹出（`scale-pop`: 0.5s, scale 0.5→1.08→1）。
class ScalePop extends StatefulWidget {
  const ScalePop({super.key, required this.child});

  final Widget child;

  @override
  State<ScalePop> createState() => _ScalePopState();
}

class _ScalePopState extends State<ScalePop> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: ReachlyMotion.scalePop,
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final double t = _controller.value;
        final double scale = t < 0.6
            ? 0.5 + (0.58 * (t / 0.6))
            : 1.08 - (0.08 * ((t - 0.6) / 0.4));
        return Opacity(
          opacity: (t / 0.6).clamp(0.0, 1.0),
          child: Transform.scale(scale: scale, child: child),
        );
      },
      child: widget.child,
    );
  }
}

/// 粒子迸发（移植 index.css 的 particle-1..6 关键帧族）。
///
/// 每个粒子按预定向量向上扩散并缩小消失，用于 Reward / Unlock 庆祝。
class ParticleBurst extends StatefulWidget {
  const ParticleBurst({
    super.key,
    this.count = 12,
    this.palette = const [
      ReachlyColors.primary,
      ReachlyColors.flameStart,
      ReachlyColors.amber,
      ReachlyColors.coral,
    ],
    this.minSize = 8,
    this.maxSize = 16,
    this.seed = 0,
  });

  final int count;
  final List<Color> palette;
  final double minSize;
  final double maxSize;
  final int seed;

  @override
  State<ParticleBurst> createState() => _ParticleBurstState();
}

class _ParticleBurstState extends State<ParticleBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..forward();

  late final List<_ParticleSpec> _particles = _buildSpecs();

  List<_ParticleSpec> _buildSpecs() {
    final math.Random rng = math.Random(widget.seed);
    return List<_ParticleSpec>.generate(widget.count, (i) {
      // 关键帧实测位移范围：x ∈ [-24, 36]，y ∈ [-40, -64]。
      final double dx = -24 + rng.nextDouble() * 60;
      final double dy = -(40 + rng.nextDouble() * 24);
      return _ParticleSpec(
        start: Offset(0.1 + rng.nextDouble() * 0.8, 0.1 + rng.nextDouble() * 0.7),
        delta: Offset(dx, dy),
        size: widget.minSize + rng.nextDouble() * (widget.maxSize - widget.minSize),
        color: widget.palette[i % widget.palette.length],
        delayMs: rng.nextDouble() * 150,
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => LayoutBuilder(
          builder: (context, constraints) {
            return Stack(
              children: _particles.map((p) {
                final double raw =
                    ((_controller.value * 1400) - p.delayMs) / 1200;
                final double t = raw.clamp(0.0, 1.0);
                final double eased = Curves.easeOut.transform(t);
                final double opacity = t <= 0 || t >= 1 ? 0 : (1 - t);
                final double scale = 1 - eased;
                final double size = p.size * scale;
                if (size <= 0.5) return const SizedBox.shrink();
                return Positioned(
                  left: p.start.dx * constraints.maxWidth + p.delta.dx * eased,
                  top: p.start.dy * constraints.maxHeight + p.delta.dy * eased,
                  child: Opacity(
                    opacity: opacity,
                    child: Container(
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        color: p.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ),
    );
  }
}

class _ParticleSpec {
  const _ParticleSpec({
    required this.start,
    required this.delta,
    required this.size,
    required this.color,
    required this.delayMs,
  });

  final Offset start;
  final Offset delta;
  final double size;
  final Color color;
  final double delayMs;
}

/// 环形进度（用于任务完成度 / 成就进度）。
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.progress,
    this.size = 36,
    this.strokeWidth = 3,
    this.color = ReachlyColors.primary,
    this.backgroundColor = ReachlyColors.stroke,
    this.label,
    this.labelStyle,
  });

  final double progress;
  final double size;
  final double strokeWidth;
  final Color color;
  final Color backgroundColor;
  final String? label;
  final TextStyle? labelStyle;

  @override
  Widget build(BuildContext context) {
    final double clamped = progress.clamp(0.0, 1.0);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: size,
            height: size,
            child: CircularProgressIndicator(
              value: clamped,
              strokeWidth: strokeWidth,
              backgroundColor: backgroundColor,
              valueColor: AlwaysStoppedAnimation<Color>(color),
              strokeCap: StrokeCap.round,
            ),
          ),
          if (label != null)
            Text(
              label!,
              style: labelStyle ??
                  TextStyle(
                    fontSize: size * 0.28,
                    fontWeight: FontWeight.w700,
                    color: ReachlyColors.ink,
                  ),
            ),
        ],
      ),
    );
  }
}

/// 渐变进度条。
class GradientBar extends StatelessWidget {
  const GradientBar({
    super.key,
    required this.progress,
    this.height = 6,
    this.color,
    this.gradient,
    this.background = ReachlyColors.stroke,
  });

  final double progress;
  final double height;
  final Color? color;
  final Gradient? gradient;
  final Color background;

  @override
  Widget build(BuildContext context) {
    final double clamped = progress.clamp(0.0, 1.0);
    return Container(
      width: double.infinity,
      height: height,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(height / 2),
      ),
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: clamped,
        child: Container(
          decoration: BoxDecoration(
            color: gradient == null ? color : null,
            gradient: gradient,
            borderRadius: BorderRadius.circular(height / 2),
          ),
        ),
      ),
    );
  }
}
