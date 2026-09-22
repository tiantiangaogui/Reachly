import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/common.dart';
import '../../core/providers/reachly_providers.dart';
import '../../core/services/account_service.dart';

/// 添加好友（p21）。
///
/// 邀请链接 + 邀请码两条路径，对应 `docs/product-design-spec.md` 的
/// "邀请链接 / 邀请码" 双通道设计。
///
/// 与早期实现的区别：邀请码是**云端分配的真实码**（存在
/// `apps/reachly/invite_codes/{code}` 索引里），不是本地随机生成的假码。
/// 这样对方的「按码添加」才能真的查到 uid 并建立双向关系。
class AddFriendPage extends ConsumerStatefulWidget {
  const AddFriendPage({super.key});

  @override
  ConsumerState<AddFriendPage> createState() => _AddFriendPageState();
}

class _AddFriendPageState extends ConsumerState<AddFriendPage> {
  bool _copied = false;

  @override
  void initState() {
    super.initState();
    // 进页面时补一次云端档案：冷启动后直接进这里的场景下，
    // 邀请码可能还没落地（`ensureProfileReady` 是异步的）。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(sessionProvider.notifier).ensureProfileReady();
    });
  }

  Future<void> _copy(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() => _copied = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(label),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final String code = ref.watch(sessionProvider).inviteCode;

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
                    'Add a friend',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: ReachlyColors.ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              const Text(
                'Invite someone you miss',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: ReachlyColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Share your code with them. Once they add you back, '
                'you both show up in each other\u2019s friends list.',
                style: TextStyle(
                  fontSize: 15,
                  height: 1.45,
                  color: ReachlyColors.inkSecondary,
                ),
              ),
              const SizedBox(height: 24),
              ReachlyCard(
                radius: ReachlyRadius.lg,
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const SectionLabel('Your invite code'),
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      decoration: BoxDecoration(
                        color: ReachlyColors.primarySoft,
                        borderRadius: BorderRadius.circular(ReachlyRadius.md),
                      ),
                      child: Center(
                        child: code.isEmpty
                            ? const _CodePlaceholder()
                            : Text(
                                code,
                                style: const TextStyle(
                                  fontSize: 32,
                                  fontWeight: FontWeight.w800,
                                  color: ReachlyColors.primary,
                                  letterSpacing: 6,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    PrimaryButton(
                      label: _copied ? 'Copied' : 'Copy code',
                      icon: _copied ? Icons.check_rounded : Icons.copy_rounded,
                      onPressed:
                          code.isEmpty ? null : () => _copy(code, 'Code copied'),
                    ),
                    const SizedBox(height: 10),
                    SecondaryButton(
                      label: 'Copy invite link',
                      onPressed: code.isEmpty
                          ? () {}
                          : () => _copy(
                                inviteLinkFor(code),
                                'Link copied',
                              ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const SectionLabel('Or add by code'),
              const SizedBox(height: 12),
              const _AddByCodeField(),
              const SizedBox(height: 24),
              ReachlyCard(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.lock_outline_rounded,
                        size: 18, color: ReachlyColors.inkTertiary),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Your code only reveals the name you chose. '
                        'It never exposes your email or phone number.',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: ReachlyColors.inkSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 邀请链接。
///
/// 深链落地页尚未实现（需要 Universal Links / App Links 配置），
/// 所以现阶段这个链接只是**给人看的文本**，收到的人仍需手动输入码。
/// 页面上也据此把主 CTA 定为「复制码」，链接是次要选项。
String inviteLinkFor(String code) => 'https://reachly.app/i/$code';

/// 邀请码尚未从云端取回时的占位。
class _CodePlaceholder extends StatelessWidget {
  const _CodePlaceholder();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 38,
      width: 38,
      child: CircularProgressIndicator(
        strokeWidth: 2.5,
        color: ReachlyColors.primary,
      ),
    );
  }
}

class _AddByCodeField extends ConsumerStatefulWidget {
  const _AddByCodeField();

  @override
  ConsumerState<_AddByCodeField> createState() => _AddByCodeFieldState();
}

class _AddByCodeFieldState extends ConsumerState<_AddByCodeField> {
  final TextEditingController _controller = TextEditingController();
  String _error = '';
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final String value = _controller.text.trim().toUpperCase();
    if (value.length != AccountService.inviteLength) {
      setState(() => _error =
          'Invite codes are ${AccountService.inviteLength} characters');
      return;
    }
    setState(() {
      _error = '';
      _busy = true;
    });

    final AddFriendResult result =
        await ref.read(dataProvider.notifier).addFriendByCode(value);

    if (!mounted) return;
    setState(() => _busy = false);

    switch (result) {
      case AddFriendResult.added:
      case AddFriendResult.alreadyFriends:
        // 已经是好友时也算成功：用户重复点「Add」是常见行为，
        // 报错只会让人以为没生效。
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Added \u2014 they\u2019re in your friends list'),
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 2),
          ),
        );
        // 回到好友列表：用户下一步就是拨给他。
        if (context.canPop()) context.pop();
      case AddFriendResult.selfCode:
        setState(() => _error = 'That\u2019s your own code');
      case AddFriendResult.codeNotFound:
        setState(() => _error = 'No one has that code');
      case AddFriendResult.badCode:
        setState(() => _error = 'That code doesn\u2019t look right');
      case AddFriendResult.notSignedIn:
        setState(() => _error = 'Sign in again to add friends');
      case AddFriendResult.failed:
        setState(() => _error = 'Couldn\u2019t add them. Try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                textCapitalization: TextCapitalization.characters,
                maxLength: AccountService.inviteLength,
                enabled: !_busy,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 3,
                  color: ReachlyColors.ink,
                ),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: 'ABC234',
                  hintStyle: const TextStyle(
                    letterSpacing: 3,
                    color: ReachlyColors.inkTertiary,
                  ),
                  filled: true,
                  fillColor: ReachlyColors.surface,
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(ReachlyRadius.md),
                    borderSide: const BorderSide(color: ReachlyColors.stroke),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(ReachlyRadius.md),
                    borderSide: const BorderSide(color: ReachlyColors.stroke),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(ReachlyRadius.md),
                    borderSide: const BorderSide(
                        color: ReachlyColors.primary, width: 2),
                  ),
                ),
                onChanged: (_) {
                  if (_error.isNotEmpty) setState(() => _error = '');
                },
                onSubmitted: (_) => _submit(),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 96,
              child: PrimaryButton(
                label: _busy ? '…' : 'Add',
                onPressed: _busy ? null : _submit,
              ),
            ),
          ],
        ),
        if (_error.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            _error,
            style: const TextStyle(
              fontSize: 12,
              color: ReachlyColors.danger,
            ),
          ),
        ],
      ],
    );
  }
}
