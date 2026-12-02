import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/common.dart';
import '../../app/widgets/flame_logo.dart';
import '../../app/widgets/language_picker.dart';
import '../../l10n/app_localizations.dart';
import '../../core/providers/reachly_providers.dart';
import '../../core/services/apple_auth.dart';
import '../../core/services/email_auth.dart';
import 'email_sign_in_sheet.dart';

/// 登录页（p05）。
///
/// 视觉还原 `design-prototype/src/pages/SignIn.tsx`。
/// 合规说明：产品仅面向 13+，因此不提供其它注册路径。
/// 登录走 `AppleAuth`：iOS / macOS 用原生 Apple Sign-In，
/// Web / Android 走 Apple 的 JS 授权弹窗（需 Service ID + Return URL，见 `Env`）。
///
/// **正式登录入口只有 Apple 一个按钮**。`kEnableEmailLogin` 为 true 时页面
/// 底部额外挂一条极不显眼的邮箱入口，仅用于两设备互拨测试；
/// 上线前把该常量改成 false，入口与弹层完全不渲染，页面回到纯 Apple 形态。
class SignInPage extends ConsumerStatefulWidget {
  const SignInPage({super.key});

  @override
  ConsumerState<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends ConsumerState<SignInPage> {
  bool _busy = false;

  /// 是否已勾选同意。
  ///
  /// ⚠️ **每次进入页面都从未勾选开始，不读历史记录。**
  ///
  /// 看着像是「记住用户已经同意过」更贴心，但那正是 GDPR 意义上的
  /// pre-ticked box —— 沉默与预勾选都不构成有效同意。这里刻意不做：
  /// 用户必须主动勾一次，这一次勾选才是同意本身。
  ///
  /// 历史同意记录（`kLegalVersion` + 时间）仍然会写入本地与云端，
  /// 它的用途是**留证**与将来条款升版时的判据，不是用来预填这个框。
  bool _agreed = false;

  /// 未勾选就点了登录时才置位。只负责「把注意力引到勾选框」，
  /// 不与 `_agreed` 合并 —— 否则用户一勾上错误提示就消失，
  /// 反而看不到自己刚才漏了什么。
  bool _consentError = false;

  Future<void> _signIn() async {
    if (_busy) return;
    if (!_guardConsent()) return;
    setState(() => _busy = true);

    // 先落同意记录，再建账号。顺序刻意如此：
    // 这样「账号存在」这件事永远伴随一份**已记录**的同意，
    // 不会出现账号已建好但同意还没写下来的窗口。
    await ref.read(sessionProvider.notifier).acceptTerms();

    final AuthOutcome outcome = await AppleAuth.signIn();

    if (!mounted) return;
    setState(() => _busy = false);

    if (outcome.cancelled) return;

    if (!outcome.ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(outcome.message)),
      );
      return;
    }

    await ref.read(sessionProvider.notifier).completeSignIn(
          outcome.displayName,
          uid: outcome.uid,
          email: outcome.email,
        );
    if (!mounted) return;
    context.go(ref.read(sessionProvider).initialLocation);
  }

  /// 邮箱测试通道：弹层自己完成注册/登录，这里只负责把结果落到会话里。
  Future<void> _signInWithEmail() async {
    if (_busy) return;
    if (!_guardConsent()) return;

    await ref.read(sessionProvider.notifier).acceptTerms();
    // 弹层用 context 打开，而上面刚 await 过 —— 必须确认还挂在树上。
    // 这不只是消 lint：用户在落记录的那一瞬间可能已经离开了这一页。
    if (!mounted) return;

    final AuthOutcome? outcome = await showEmailSignInSheet(context);
    if (outcome == null || !outcome.ok) return;
    if (!mounted) return;

    await ref.read(sessionProvider.notifier).completeSignIn(
          outcome.displayName,
          uid: outcome.uid,
          email: outcome.email,
        );
    if (!mounted) return;
    context.go(ref.read(sessionProvider).initialLocation);
  }

  /// 未勾选时给出明确反馈并拦住登录。
  ///
  /// 刻意**不把按钮置灰**。灰按钮看起来像「按钮坏了」，用户不知道缺什么；
  /// 这里让按钮保持可点，点下去明确告诉他要先做什么 ——
  /// 两类反馈一起给：勾选框下方的红字（视线就在那儿）+ 底部提示条
  /// （勾选框在最底部，提示条正好也在最底部）。
  bool _guardConsent() {
    if (_agreed) return true;
    setState(() => _consentError = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppL10n.of(context).signInAgreeError),
      ),
    );
    return false;
  }

  void _setAgreed(bool value) {
    setState(() {
      _agreed = value;
      // 勾上了就把错误提示收掉。上面那条「不与 _agreed 合并」讲的是
      // 不要**自动**清除，用户主动勾选时清除正是我们想要的。
      if (value) _consentError = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ReachlyColors.background,
      // 加勾选行之后，原来那套「Spacer 撑开 + 绝对不滚」的布局在小屏上
      // （如 iPhone SE，667pt）会溢出。这里改成「至少铺满一屏，装不下才滚」：
      // 内容够短时视觉与之前完全一致（Spacer 仍然把底部那组顶到底），
      // 够长时变成可滚动，不会截断 —— 截断的勾选框会让登录彻底没法进行。
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: ReachlySpacing.page),
                    child: Column(
                      children: [
                        const SizedBox(height: 28),
                        const FlameLogo(size: 40),
                        const SizedBox(height: 12),
                        Text(
                          AppL10n.of(context).appName,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            color: ReachlyColors.ink,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          AppL10n.of(context).welcomeHeadline,
                          style: const TextStyle(
                            fontSize: 15,
                            color: ReachlyColors.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 28),
                        const _ConnectionIllustration(),
                        const SizedBox(height: 28),
                        Text(
                          AppL10n.of(context).signInWelcome,
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            color: ReachlyColors.ink,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          AppL10n.of(context).signInTagline,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15,
                            height: 1.4,
                            color: ReachlyColors.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 28),
                        _SignInButton(
                          icon: const Icon(Icons.apple,
                              color: Colors.white, size: 20),
                          label: AppL10n.of(context).signInApple,
                          backgroundColor: ReachlyColors.ink,
                          foregroundColor: Colors.white,
                          onTap: _busy ? null : _signIn,
                        ),
                        const Spacer(),
                        _ConsentRow(
                          checked: _agreed,
                          showError: _consentError,
                          onToggle: _busy ? null : _setAgreed,
                          onOpenTerms: () => context.push('/settings/terms'),
                          onOpenPrivacy: () =>
                              context.push('/settings/privacy-policy'),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          AppL10n.of(context).signInAgeNote,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.5,
                            color: ReachlyColors.inkTertiary,
                          ),
                        ),
                        if (kEnableEmailLogin) ...[
                          const SizedBox(height: 10),
                          _EmailTestEntry(
                              onTap: _busy ? null : _signInWithEmail),
                        ],
                        const SizedBox(height: 6),
                        // 登录前就得能切语言：进不去设置的人，也不能被卡在这里。
                        TextButton.icon(
                          onPressed: () => showLanguageSheet(
                              context,
                              ref,
                              ref.read(sessionProvider).localeCode),
                          icon: const Icon(Icons.translate_rounded, size: 16),
                          label: Text(
                            languageLabel(AppL10n.of(context),
                                ref.watch(sessionProvider).localeCode),
                            style: const TextStyle(fontSize: 12),
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: ReachlyColors.inkTertiary,
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 邮箱入口（**仅测试**）。刻意做得很轻：灰色 12px 小字，不抢版面。
///
/// 单独抽成一个组件是为了让「上线前隐藏」这件事只发生在调用点上 ——
/// 删掉这 5 行，登录页就回到纯 Apple 形态，其余代码不动。
class _EmailTestEntry extends StatelessWidget {
  const _EmailTestEntry({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 32),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        foregroundColor: ReachlyColors.inkTertiary,
      ),
      child: Text(
        AppL10n.of(context).signInEmail,
        style: const TextStyle(
          fontSize: 12,
          color: ReachlyColors.inkTertiary,
          decoration: TextDecoration.underline,
          decorationColor: ReachlyColors.inkTertiary,
        ),
      ),
    );
  }
}

/// 双头像连接插画（还原 SignIn.tsx 的 illustration area）。
///
/// ⚠️ **这两张头像是外链到 `images.unsplash.com` 的**，因此登录页在用户
/// 还没登录、还没同意任何条款之前，就会向 Unsplash 发出一次请求，
/// 把设备的 IP 暴露给对方。
///
/// 这件事已经如实写进隐私政策第 6 节（「谁在帮我们运行 Reachly」）。
/// 换句话说：**改这里的图源时，那句披露也要一起改。**
/// 如果把两张图换成随包资源，就能把那条披露整段删掉 —— 这也更干净，
/// 因为它同时去掉了一处「开屏就依赖第三方可用性」的风险。
class _ConnectionIllustration extends StatelessWidget {
  const _ConnectionIllustration();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 220,
      height: 160,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(ReachlyRadius.lg),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [ReachlyColors.primarySoft, Color(0xFFFFF5EE)],
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const _AvatarColumn(
            imageUrl:
                'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=64&h=64&fit=crop&auto=format',
            barColor: ReachlyColors.primarySoft,
          ),
          const SizedBox(width: 16),
          Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(
              color: ReachlyColors.surface,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.local_fire_department,
                color: ReachlyColors.primary, size: 20),
          ),
          const SizedBox(width: 16),
          const _AvatarColumn(
            imageUrl:
                'https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=64&h=64&fit=crop&auto=format',
            barColor: ReachlyColors.secondarySoft,
          ),
        ],
      ),
    );
  }
}

class _AvatarColumn extends StatelessWidget {
  const _AvatarColumn({required this.imageUrl, required this.barColor});

  final String imageUrl;
  final Color barColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ReachlyAvatar(url: imageUrl, size: 56, borderColor: Colors.white),
        const SizedBox(height: 8),
        Container(
          width: 40,
          height: 6,
          decoration: BoxDecoration(
            color: barColor,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ],
    );
  }
}

/// 登录前的同意勾选。
///
/// ## 为什么不是一句静态说明
///
/// 原来这里是 `By continuing you agree to our Terms of Service and Privacy
/// Policy.` —— 纯文字、**点不开**。也就是说用户被要求同意两份自己看不到的
/// 文件，而这两份文件在工程里当时根本不存在。现在两份全文都有了，
/// 这个位置就该是入口 + 明确的同意动作，而不是一句谁也不会读的脚注。
///
/// ## 为什么用分段的 Text 而不是一段 RichText + 手势识别器
///
/// 两个原因：
///   1. `TextSpan.recognizer` 需要 `TapGestureRecognizer`，而它必须被 dispose。
///      装在无状态组件里就是一处泄漏，装成有状态组件只为了持有两个识别器
///      并不可读。
///   2. **无障碍树**：分段的 `Text` 各自成为一个语义节点，读屏会把
///      「Terms of Service」「Privacy Policy」当作两个独立可点项读出来；
///      一整段 `RichText` 只会是一个节点，用户听到的是连成一片的长句。
class _ConsentRow extends StatelessWidget {
  const _ConsentRow({
    required this.checked,
    required this.showError,
    required this.onToggle,
    required this.onOpenTerms,
    required this.onOpenPrivacy,
  });

  final bool checked;
  final bool showError;
  final ValueChanged<bool>? onToggle;
  final VoidCallback onOpenTerms;
  final VoidCallback onOpenPrivacy;

  static const TextStyle _body = TextStyle(
    fontSize: 12.5,
    height: 1.5,
    color: ReachlyColors.inkSecondary,
  );

  static const TextStyle _link = TextStyle(
    fontSize: 12.5,
    height: 1.5,
    fontWeight: FontWeight.w600,
    color: ReachlyColors.primary,
    decoration: TextDecoration.underline,
    decorationColor: ReachlyColors.primary,
  );

  void _toggle() {
    final ValueChanged<bool>? cb = onToggle;
    if (cb == null) return;
    cb(!checked);
  }

  @override
  Widget build(BuildContext context) {
    // 出错时勾选框本身变红 —— 提示条会消失，勾选框的颜色不会。
    final Color boxColor = showError
        ? ReachlyColors.danger
        : (checked ? ReachlyColors.primary : ReachlyColors.inkTertiary);

    return Column(
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Semantics(
              checked: checked,
              label: AppL10n.of(context).signInAgreeA11y,
              child: GestureDetector(
                onTap: onToggle == null ? null : _toggle,
                behavior: HitTestBehavior.opaque,
                // 触达区撑到 44pt 高（Apple HIG 的最小推荐值）。
                //
                // 实测过：只包住 20px 的图标时，无障碍树里这个 checkbox 节点
                // 的尺寸就是 29×20 —— 一个 20px 高的勾选框，手指很容易点偏，
                // 而点偏的结果是「什么都没发生」，用户会以为界面坏了。
                // 视觉上什么都没变：图标仍是 20px，只是它外面多了一圈透明的
                // 可点区域，并用 topLeft 对齐让它仍贴着文字首行。
                child: Container(
                  constraints: const BoxConstraints(minWidth: 34, minHeight: 44),
                  alignment: Alignment.topLeft,
                  padding: const EdgeInsets.only(right: 9),
                  child: Icon(
                    checked
                        ? Icons.check_box_rounded
                        : Icons.check_box_outline_blank_rounded,
                    size: 20,
                    color: boxColor,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  // 「I agree to the」也做成可点的：用户的直觉是点整句话，
                  // 而只有一个小方块可点会让人以为自己没点中。
                  GestureDetector(
                    onTap: onToggle == null ? null : _toggle,
                    behavior: HitTestBehavior.opaque,
                    child: Text(AppL10n.of(context).consentAgreePrefix, style: _body),
                  ),
                  GestureDetector(
                    onTap: onOpenTerms,
                    behavior: HitTestBehavior.opaque,
                    child: Text(AppL10n.of(context).consentTerms, style: _link),
                  ),
                  Text(AppL10n.of(context).consentAnd, style: _body),
                  GestureDetector(
                    onTap: onOpenPrivacy,
                    behavior: HitTestBehavior.opaque,
                    child: Text(AppL10n.of(context).consentPrivacy, style: _link),
                  ),
                  Text(AppL10n.of(context).consentPeriod, style: _body),
                ],
              ),
            ),
          ],
        ),
        if (showError) ...<Widget>[
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Icon(Icons.error_outline_rounded,
                  size: 14, color: ReachlyColors.danger),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  AppL10n.of(context).signInAgreeInline,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: ReachlyColors.danger,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// 通用登录按钮。
class _SignInButton extends StatelessWidget {
  const _SignInButton({
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onTap,
  });

  final Widget icon;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: Material(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(ReachlyRadius.full),
        child: InkWell(
          borderRadius: BorderRadius.circular(ReachlyRadius.full),
          onTap: onTap,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              icon,
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: foregroundColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
