import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/common.dart';
import '../../l10n/app_localizations.dart';
import '../../core/models/report_entry.dart';
import '../../core/providers/reachly_providers.dart';

/// 举报 / 拉黑（p62 的举报分支）。
///
/// 合规要求：社交类 App 必须提供举报与拉黑路径。
///
/// ## 这一版真正做了什么（文案必须与这里一致）
///
/// - **拉黑（`block` 开关）真正生效**：写进本地屏蔽名单后，对方再打进来会被
///   静默拒接 —— 见 `CallOverlay` 的拦截分支。所以这一页才敢说
///   「they can no longer call you」。
/// - **举报本身只落在本机**：云端 `apps/reachly/reports` 不在安全规则里，
///   规则对未列出的集合是 fail-closed 的，写过去会被静默拒绝。
///   ~~「we will review it within 24 hours」~~ 这类无人兑现的承诺已删除 ——
///   与其给用户一个假的处理时效，不如只说实际发生的事。
///
/// 要改成「举报真的到达服务端」，需要新增该集合并在 Firebase 侧部署规则，
/// 属独立一步（见 `README.md` 的技术交接说明）。
class ReportPage extends ConsumerStatefulWidget {
  const ReportPage({super.key, this.targetId = '', this.targetName = ''});

  /// 对方 uid。来自路由 query，**不能省**：屏蔽拦截按 uid 比对，
  /// 没有它就只能记录不能拦截。
  final String targetId;
  final String targetName;

  @override
  ConsumerState<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends ConsumerState<ReportPage> {
  String? _reason;
  bool _block = true;
  bool _busy = false;
  bool _submitted = false;

  /// 没有 uid 时不给「同时拉黑」这个选项 —— 拦不住的开关比没有开关更糟。
  bool get _canBlock => widget.targetId.isNotEmpty;

  Future<void> _submit() async {
    // 先取到本地变量再判空：`_reason` 是字段，字段不会被类型提升，
    // 后面 `reasonCode: reason` 那里就得再判一次。
    final String? reason = _reason;
    if (reason == null || _busy) return;
    setState(() => _busy = true);
    await ref.read(sessionProvider.notifier).submitReport(
          targetId: widget.targetId,
          targetName: widget.targetName,
          reasonCode: reason,
          block: _canBlock && _block,
        );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _submitted = true;
    });
  }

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
                Spacer(),
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: ReachlyColors.secondarySoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.check_rounded,
                      size: 38, color: ReachlyColors.secondary),
                ),
                SizedBox(height: 20),
                Text(
                  AppL10n.of(context).reportThanks,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: ReachlyColors.ink,
                  ),
                ),
                SizedBox(height: 10),
                Text(
                  _canBlock && _block
                      ? AppL10n.of(context).reportBlockedNote
                      : AppL10n.of(context).reportNoted,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.5,
                    color: ReachlyColors.inkSecondary,
                  ),
                ),
                Spacer(),
                SecondaryButton(
                  label: AppL10n.of(context).rewardBackToToday,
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
                    semanticLabel: AppL10n.of(context).commonBack,
                    onTap: () => context.pop(),
                  ),
                  SizedBox(width: 12),
                  Text(
                    AppL10n.of(context).reportTitle,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: ReachlyColors.ink,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 22),
              Text(
                widget.targetName.isEmpty
                    ? AppL10n.of(context).reportWhatHappened
                    : AppL10n.of(context)
                        .reportWhatHappenedWith(widget.targetName),
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: ReachlyColors.ink,
                ),
              ),
              SizedBox(height: 8),
              Text(
                AppL10n.of(context).reportAnonymousNote,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.45,
                  color: ReachlyColors.inkSecondary,
                ),
              ),
              SizedBox(height: 22),
              for (final ReportReason r in ReportReason.all)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _ReasonTile(
                    label: r.label,
                    icon: r.icon,
                    selected: _reason == r.code,
                    onTap: () => setState(() => _reason = r.code),
                  ),
                ),
              if (_canBlock) ...[
                SizedBox(height: 12),
                ReachlyCard(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppL10n.of(context).reportAlsoBlock,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: ReachlyColors.ink,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              AppL10n.of(context).reportWillNotCall,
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
                        onChanged: _busy
                            ? null
                            : (v) => setState(() => _block = v),
                      ),
                    ],
                  ),
                ),
              ],
              SizedBox(height: 24),
              PrimaryButton(
                label: _busy
                    ? AppL10n.of(context).reportSubmitting
                    : AppL10n.of(context).reportSubmit,
                onPressed: _reason == null || _busy ? null : _submit,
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
        duration: Duration(milliseconds: 180),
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
            SizedBox(width: 12),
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
