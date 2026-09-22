import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/common.dart';

/// 举报 / 拉黑（p62 的举报分支）。
///
/// 合规要求：社交类 App 必须提供举报与拉黑路径，且提交后立即生效。
class ReportPage extends StatefulWidget {
  const ReportPage({super.key, this.targetName = ''});

  final String targetName;

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  String? _reason;
  bool _block = true;
  bool _submitted = false;

  static const List<(String, String, IconData)> _reasons = [
    (
      'harassment',
      'Harassment or bullying',
      Icons.sentiment_very_dissatisfied_rounded
    ),
    ('inappropriate', 'Inappropriate content', Icons.visibility_off_rounded),
    ('spam', 'Spam or scam', Icons.report_gmailerrorred_rounded),
    ('underage', 'Appears to be under 13', Icons.child_care_rounded),
    ('other', 'Something else', Icons.more_horiz_rounded),
  ];

  void _submit() => setState(() => _submitted = true);

  @override
  Widget build(BuildContext context) {
    if (_submitted) {
      return Scaffold(
        backgroundColor: ReachlyColors.background,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(ReachlySpacing.page),
            child: Column(
              children: [
                const Spacer(),
                Container(
                  width: 80,
                  height: 80,
                  decoration: const BoxDecoration(
                    color: ReachlyColors.secondarySoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check_rounded,
                      size: 38, color: ReachlyColors.secondary),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Thanks for telling us',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: ReachlyColors.ink,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _block
                      ? 'They have been blocked and will not be able to call you again.'
                      : 'We have received your report and will review it within 24 hours.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.5,
                    color: ReachlyColors.inkSecondary,
                  ),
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
                    'Report',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: ReachlyColors.ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Text(
                widget.targetName.isEmpty
                    ? 'What happened?'
                    : 'What happened with ${widget.targetName}?',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: ReachlyColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Reports are anonymous. We never tell the other person '
                'who reported them.',
                style: TextStyle(
                  fontSize: 15,
                  height: 1.45,
                  color: ReachlyColors.inkSecondary,
                ),
              ),
              const SizedBox(height: 22),
              for (final (code, label, icon) in _reasons)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _ReasonTile(
                    label: label,
                    icon: icon,
                    selected: _reason == code,
                    onTap: () => setState(() => _reason = code),
                  ),
                ),
              const SizedBox(height: 12),
              ReachlyCard(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Also block this person',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: ReachlyColors.ink,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'They cannot call you or see your profile',
                            style: TextStyle(
                              fontSize: 12,
                              color: ReachlyColors.inkTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: _block,
                      activeThumbColor: ReachlyColors.primary,
                      onChanged: (v) => setState(() => _block = v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              PrimaryButton(
                label: 'Submit report',
                onPressed: _reason == null ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReasonTile extends StatelessWidget {
  const _ReasonTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? ReachlyColors.primarySoft : ReachlyColors.surface,
          borderRadius: BorderRadius.circular(ReachlyRadius.md),
          border: Border.all(
            color: selected ? ReachlyColors.primary : ReachlyColors.stroke,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 20,
              color:
                  selected ? ReachlyColors.primary : ReachlyColors.inkTertiary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? ReachlyColors.primary : ReachlyColors.ink,
                ),
              ),
            ),
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 20,
              color:
                  selected ? ReachlyColors.primary : ReachlyColors.inkTertiary,
            ),
          ],
        ),
      ),
    );
  }
}
