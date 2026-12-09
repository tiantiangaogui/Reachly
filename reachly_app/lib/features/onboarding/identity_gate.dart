import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/colors.dart';
import '../../core/utils/public_id.dart';
import '../../l10n/app_localizations.dart';
import '../../core/providers/reachly_providers.dart';

/// 一次性资料补齐：选性别 → 生成对外 ID。
///
/// ## 为什么必须在进首页之前挡一下
///
/// 产品规则是「注册时生成、之后不可修改」。如果做成设置里的一项，
/// 大部分用户永远不会去点，等于**这个 ID 根本不存在** —— 而它是用户
/// 互相报号码的唯一凭据（uid 念不出来）。
///
/// 所以放在首次进首页时弹一次，选完立刻生成；之后 `publicId` 非空，
/// 这个门就永久不再出现。
class IdentityGate extends ConsumerStatefulWidget {
  const IdentityGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<IdentityGate> createState() => _IdentityGateState();
}

class _IdentityGateState extends ConsumerState<IdentityGate> {
  bool _opened = false;

  @override
  Widget build(BuildContext context) {
    final SessionState session = ref.watch(sessionProvider);
    final bool need = session.signedIn &&
        session.publicId.isEmpty &&
        !PublicId.isValid(session.publicId);

    if (need && !_opened) {
      _opened = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showGenderSetupSheet(context);
      });
    }

    return widget.child;
  }
}

/// 弹出性别选择。选完即生成 ID，并提示号码。
Future<void> showGenderSetupSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    // 不可点外部关闭：这一步没有「跳过」—— 跳过等于永远没有 ID。
    isDismissible: false,
    enableDrag: false,
    backgroundColor: ReachlyColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius:
          BorderRadius.vertical(top: Radius.circular(ReachlyRadius.xl)),
    ),
    builder: (_) => const _GenderSheet(),
  );
}

class _GenderSheet extends ConsumerStatefulWidget {
  const _GenderSheet();

  @override
  ConsumerState<_GenderSheet> createState() => _GenderSheetState();
}

class _GenderSheetState extends ConsumerState<_GenderSheet> {
  bool _busy = false;

  Future<void> _pick(String gender) async {
    if (_busy) return;
    setState(() => _busy = true);
    final String id = await ref
        .read(sessionProvider.notifier)
        .setGenderAndIssuePublicId(gender);
    if (!mounted) return;
    final AppL10n l10n = AppL10n.of(context);
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.identityCreated(id))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppL10n l10n = AppL10n.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.identitySetupTitle,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: ReachlyColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.identitySetupBody,
              style: const TextStyle(
                fontSize: 14,
                height: 1.45,
                color: ReachlyColors.inkSecondary,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _GenderOption(
                    label: l10n.identityFemale,
                    prefix: PublicId.prefixFemale,
                    enabled: !_busy,
                    onTap: () => _pick(PublicId.genderFemale),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _GenderOption(
                    label: l10n.identityMale,
                    prefix: PublicId.prefixMale,
                    enabled: !_busy,
                    onTap: () => _pick(PublicId.genderMale),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GenderOption extends StatelessWidget {
  const _GenderOption({
    required this.label,
    required this.prefix,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final String prefix;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: Material(
        color: ReachlyColors.background,
        borderRadius: BorderRadius.circular(ReachlyRadius.lg),
        child: InkWell(
          borderRadius: BorderRadius.circular(ReachlyRadius.lg),
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 22),
            child: Column(
              children: [
                Text(
                  prefix,
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                    color: ReachlyColors.primary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: ReachlyColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
