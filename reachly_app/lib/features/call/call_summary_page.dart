import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/animated_widgets.dart';
import '../../app/widgets/common.dart';
import '../../core/models/call_record.dart';
import '../../core/providers/reachly_providers.dart';

/// 通话结束（p33）。
///
/// 视觉还原 `design-prototype/src/pages/CallSummary.tsx`：
/// 时长大字 + 质量 chip + 判定结果卡（通过绿卡 / 未通过琥珀卡）+ 明细 + 操作。
class CallSummaryPage extends ConsumerWidget {
  const CallSummaryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CallResult? result = ref.watch(callResultProvider);
    final CallEndPhase phase = ref.watch(callEndPhaseProvider);

    // 结算还在跑 → 转圈，而不是「没有可回顾的通话」。
    //
    // 挂断现在立刻退到这一页（不再等结算写完），所以「结果为空」在最初
    // 一两秒内是**正常状态**。少了这个分支，用户挂完电话第一眼看到的是
    // 「No call to review」—— 会被理解成通话记录丢了。
    if (result == null && phase == CallEndPhase.settling) {
      return Scaffold(
        backgroundColor: ReachlyColors.background,
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: const [
                SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: ReachlyColors.primary,
                  ),
                ),
                SizedBox(height: 16),
                Text(
                  'Working out your results…',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: ReachlyColors.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // 结算没能进行（本地数据未就绪、或这通电话根本没接通）时的诚实兜底。
    //
    // ⚠️ 文案曾写作「Their call keeps the result
    // for both of you」—— 那是旧模型（只有一端结算、另一端读它的结果）。
    // 现在是**两端各自结算自己的进度**，所以这个分支不再表示
    // 「对端替你算好了」，只表示「这次没算出结果」。写错会让人以为
    // 去对方那里能看到结果，而对方那里同样没有。
    if (result == null && phase == CallEndPhase.peerEnded) {
      return Scaffold(
        backgroundColor: ReachlyColors.background,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(ReachlySpacing.page),
            child: Column(
              children: [
                const Spacer(),
                const EmptyState(
                  icon: Icons.call_end_rounded,
                  title: 'Call ended',
                  subtitle: "We couldn't work out the results for this call.",
                ),
                const Spacer(),
                SecondaryButton(
                  label: 'Back to Today',
                  onPressed: () {
                    ref.read(callEndPhaseProvider.notifier).reset();
                    context.go('/today');
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (result == null) {
      return Scaffold(
        backgroundColor: ReachlyColors.background,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(ReachlySpacing.page),
            child: Column(
              children: [
                const Spacer(),
                const EmptyState(
                  icon: Icons.history_toggle_off_rounded,
                  title: 'No call to review',
                  subtitle: 'Your last call summary is no longer available.',
                ),
                const Spacer(),
                SecondaryButton(
                  label: 'Back to Today',
                  onPressed: () => context.go('/today'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final CallJudgement j = result.judgement;
    final bool success = j.passed;

    return Scaffold(
      backgroundColor: ReachlyColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
              ReachlySpacing.page, 24, ReachlySpacing.page, 24),
          child: Column(
            children: [
              const Text(
                'Call ended',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: ReachlyColors.inkSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                j.timerLabel,
                style: const TextStyle(
                  fontSize: 60,
                  fontWeight: FontWeight.w700,
                  color: ReachlyColors.ink,
                  height: 1,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  if (j.bothStayed) const _QualityChip.good('You both stayed'),
                  if (j.connectionGreat) const _QualityChip.neutral('Great connection'),
                  if (!j.connectionGreat) const _QualityChip.warn('Shaky connection'),
                ],
              ),
              const SizedBox(height: 28),
              if (success)
                FloatUp(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFE4F0D9), Color(0xFFF0FAE8)],
                      ),
                      borderRadius: BorderRadius.circular(ReachlyRadius.lg),
                      border: Border.all(color: const Color(0xFFC8E6C0), width: 1.5),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: const BoxDecoration(
                            color: ReachlyColors.secondary,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.check_rounded,
                              size: 28, color: Colors.white),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Quest completed!',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF3E7A3E),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${result.reward.questTitle} with ${j.friendName} — ${j.durationLabel}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            color: ReachlyColors.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                FloatUp(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF7EE),
                      borderRadius: BorderRadius.circular(ReachlyRadius.lg),
                      border: Border.all(color: ReachlyColors.primarySoft, width: 1.5),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: const BoxDecoration(
                            color: ReachlyColors.amber,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.timer_outlined,
                              size: 28, color: Colors.white),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Almost there!',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: ReachlyColors.amber,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          j.failReason,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            color: ReachlyColors.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              ReachlyCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _DetailRow(label: 'With', value: j.friendName),
                    const Divider(height: 17, color: ReachlyColors.stroke),
                    _DetailRow(label: 'Duration', value: j.durationLabel),
                    const Divider(height: 17, color: ReachlyColors.stroke),
                    _DetailRow(
                      label: 'Type',
                      value: j.mediaType == CallMediaType.video
                          ? 'Video call'
                          : 'Voice call',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _JudgementBreakdown(judgement: j),
              const SizedBox(height: 28),
              if (success) ...[
                PrimaryButton(
                  label: 'View reward 🎉',
                  onPressed: () => context.pushReplacement('/reward'),
                ),
                const SizedBox(height: 12),
              ],
              SecondaryButton(
                label: 'Done',
                onPressed: () => context.go('/today'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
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
    );
  }
}

/// 判定管道明细（把八步结果摊开展示，让用户知道为什么通过/未通过）。
class _JudgementBreakdown extends StatelessWidget {
  const _JudgementBreakdown({required this.judgement});

  final CallJudgement judgement;

  @override
  Widget build(BuildContext context) {
    return ReachlyCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionLabel('Quest check'),
          const SizedBox(height: 12),
          for (final JudgementStep step in judgement.steps)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    step.passed
                        ? Icons.check_circle_rounded
                        : Icons.cancel_rounded,
                    size: 18,
                    color: step.passed
                        ? ReachlyColors.secondary
                        : ReachlyColors.inkTertiary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          step.label,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: step.passed
                                ? ReachlyColors.ink
                                : ReachlyColors.inkSecondary,
                          ),
                        ),
                        if (step.detail.isNotEmpty)
                          Text(
                            step.detail,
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
        ],
      ),
    );
  }
}

class _QualityChip extends StatelessWidget {
  const _QualityChip.good(this.text)
      : background = ReachlyColors.secondarySoft,
        foreground = ReachlyColors.secondary,
        icon = Icons.check_rounded;

  const _QualityChip.neutral(this.text)
      : background = const Color(0x1AE6E0D8),
        foreground = ReachlyColors.inkSecondary,
        icon = null;

  const _QualityChip.warn(this.text)
      : background = ReachlyColors.primarySoft,
        foreground = ReachlyColors.amber,
        icon = Icons.warning_amber_rounded;

  final String text;
  final Color background;
  final Color foreground;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(ReachlyRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: foreground),
            const SizedBox(width: 6),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}
