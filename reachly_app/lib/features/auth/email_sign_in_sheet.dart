import 'package:flutter/material.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/common.dart';
import '../../core/services/apple_auth.dart';
import '../../core/services/email_auth.dart';
import '../../l10n/app_localizations.dart';

/// 邮箱登录 / 注册弹层（**测试专用**，随 [kEnableEmailLogin] 一起下线）。
///
/// 关闭时返回 null；成功时返回 `AppleAuth` 那边的 [AuthOutcome]，
/// 让调用方与 Apple 通道共用同一段收尾逻辑。
///
/// 只做最必要的事：一个邮箱框、一个密码框、一个「注册并登录」开关。
/// 不做找回密码、不做邮箱验证 —— 它只活到上线前。
Future<AuthOutcome?> showEmailSignInSheet(BuildContext context) {
  if (!kEnableEmailLogin) return Future<AuthOutcome?>.value();
  return showModalBottomSheet<AuthOutcome>(
    context: context,
    isScrollControlled: true,
    backgroundColor: ReachlyColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(ReachlyRadius.xl),
      ),
    ),
    builder: (_) => const _EmailSignInSheet(),
  );
}

class _EmailSignInSheet extends StatefulWidget {
  const _EmailSignInSheet();

  @override
  State<_EmailSignInSheet> createState() => _EmailSignInSheetState();
}

class _EmailSignInSheetState extends State<_EmailSignInSheet> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _name = TextEditingController();

  bool _register = true;
  bool _busy = false;
  bool _obscure = true;
  String _error = '';

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;

    final String email = _email.text.trim();
    final String password = _password.text;
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = AppL10n.of(context).emailEnterAddress);
      return;
    }
    if (password.length < 6) {
      setState(() => _error = AppL10n.of(context).emailWeakPassword);
      return;
    }

    setState(() {
      _busy = true;
      _error = '';
    });

    final AuthOutcome outcome = _register
        ? await EmailAuth.register(
            email: email,
            password: password,
            displayName: _name.text,
          )
        : await EmailAuth.signIn(email: email, password: password);

    if (!mounted) return;
    setState(() => _busy = false);

    if (outcome.ok) {
      Navigator.of(context).pop(outcome);
      return;
    }

    // 「邮箱已被占用」是可以自解的 —— 直接把用户切到登录模式，
    // 省掉「看到提示 → 自己找切换按钮 → 再输一遍密码」这三步。
    // 文案里的 "I already have an account" 就是下面那个按钮，
    // 不自动切的话用户不一定意识到该点它。
    final bool alreadyExists =
        outcome.message.contains('already registered');
    setState(() {
      _error = _authMessage(AppL10n.of(context), outcome.message);
      if (alreadyExists && _register) _register = false;
    });
  }

  /// 用户填的是公共邮箱域名时给一句提示。
  ///
  /// 共享 Auth 池下，gmail/qq/163 这类域名极易与其它 App 的账号撞车，
  /// 撞上就是「邮箱已存在、注册不了」。不强制改写（用户可能就是想用
  /// 已有账号登录），只提醒一句，把问题拦在提交之前。
  bool get _looksLikePublicDomain {
    final String email = _email.text.trim().toLowerCase();
    final int at = email.indexOf('@');
    if (at < 0 || at == email.length - 1) return false;
    final String domain = email.substring(at + 1);
    if (domain.isEmpty) return false;
    return domain != kTestEmailDomain && !domain.endsWith('.$kTestEmailDomain');
  }

  @override
  Widget build(BuildContext context) {
    // 键盘弹起时把内容顶上去，否则输入框会被键盘盖住。
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: ReachlyColors.stroke,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            _register ? AppL10n.of(context).emailCreateTestAccount : AppL10n.of(context).signInEmail,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: ReachlyColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            AppL10n.of(context).emailTwoDeviceNote,
            style: const TextStyle(
              fontSize: 13,
              height: 1.4,
              color: ReachlyColors.inkTertiary,
            ),
          ),
          const SizedBox(height: 20),
          if (_register) ...[
            _Field(
              controller: _name,
              label: AppL10n.of(context).emailDisplayName,
              hint: AppL10n.of(context).emailNameHint,
              onChanged: _clearError,
            ),
            const SizedBox(height: 12),
          ],
          _Field(
            controller: _email,
            label: AppL10n.of(context).emailLabel,
            hint: 'you@$kTestEmailDomain',
            keyboardType: TextInputType.emailAddress,
            onChanged: _clearError,
          ),
          // 共享 Auth 池的预警。只在确实可能撞车时出现，别一直挂着当噪音。
          if (_looksLikePublicDomain) ...[
            const SizedBox(height: 6),
            Text(
              'Tip: use a @$kTestEmailDomain address. This app shares its '
              'account pool with others, so a common mailbox may already be taken.',
              style: const TextStyle(
                fontSize: 12,
                height: 1.35,
                color: ReachlyColors.inkTertiary,
              ),
            ),
          ],
          const SizedBox(height: 12),
          _Field(
            controller: _password,
            label: AppL10n.of(context).emailPassword,
            hint: AppL10n.of(context).emailPasswordHint,
            obscure: _obscure,
            onChanged: _clearError,
            trailing: IconButton(
              icon: Icon(
                _obscure
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 20,
                color: ReachlyColors.inkTertiary,
              ),
              onPressed: () => setState(() => _obscure = !_obscure),
              tooltip: _obscure ? AppL10n.of(context).emailShowPassword : AppL10n.of(context).emailHidePassword,
            ),
          ),
          if (_error.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.error_outline_rounded,
                    size: 16, color: ReachlyColors.danger),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _error,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      color: ReachlyColors.danger,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          PrimaryButton(
            label: _busy
                ? AppL10n.of(context).emailWaiting
                : (_register ? AppL10n.of(context).emailCreateAccount : AppL10n.of(context).emailSignIn),
            onPressed: _busy ? null : _submit,
          ),
          const SizedBox(height: 6),
          Center(
            child: TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                        _register = !_register;
                        _error = '';
                      }),
              style: TextButton.styleFrom(
                foregroundColor: ReachlyColors.inkSecondary,
              ),
              child: Text(
                _register
                    ? AppL10n.of(context).emailHaveAccount
                    : AppL10n.of(context).emailSwitchToCreate,
                style: const TextStyle(fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _clearError(String _) {
    // 邮箱框的每次输入都要重建：域名提示的显隐依赖 _email.text。
    // 之前这里只在「有错误可清」时 setState，导致提示永远不出现。
    setState(() {
      if (_error.isNotEmpty) _error = '';
    });
  }
}

/// 弹层内的输入框，样式与 `add_friend_page` 的输入框保持一致。
class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.label,
    required this.hint,
    required this.onChanged,
    this.keyboardType,
    this.obscure = false,
    this.trailing,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final ValueChanged<String> onChanged;
  final TextInputType? keyboardType;
  final bool obscure;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel(label),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          obscureText: obscure,
          autocorrect: false,
          enableSuggestions: !obscure,
          onChanged: onChanged,
          style: const TextStyle(fontSize: 16, color: ReachlyColors.ink),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: ReachlyColors.inkTertiary),
            suffixIcon: trailing,
            filled: true,
            fillColor: ReachlyColors.surface,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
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
              borderSide:
                  const BorderSide(color: ReachlyColors.primary, width: 2),
            ),
          ),
        ),
      ],
    );
  }
}


/// 服务层只返回英文文案（`email_auth._messageFor`），展示前按文案映射。
/// 不改成错误码是有意的：服务层的文案已经写明「该怎么办」，改动面最小。
String _authMessage(AppL10n l10n, String raw) => switch (raw) {
      'That email already has an account. Try signing in instead.' =>
        l10n.authAlreadyHasAccount,
      'Use at least 6 characters for your password.' => l10n.authWeakPassword,
      "That doesn't look like an email address." => l10n.authInvalidEmail,
      'Email or password is incorrect.' => l10n.authBadCredential,
      'This account has been disabled.' => l10n.authDisabled,
      'Too many attempts. Wait a moment and try again.' => l10n.authTooMany,
      'No connection. Check your network and try again.' => l10n.authNetwork,
      'Email sign-in is not enabled for this project.' => l10n.authNotEnabled,
      'We could not sign you in just now. Please try again.' => l10n.authGeneric,
      _ => raw,
    };
