import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/common.dart';
import '../../core/legal/legal_documents.dart';
import '../../l10n/app_localizations.dart';

/// 法律文本页：渲染 [LegalDocument]。
///
/// 用户协议与隐私政策共用这一个页面 —— 两者的结构完全一样（标题 + 摘要 +
/// 分章），差异只在数据上。分成两个页面会让「排版改了但只改了其中一个」
/// 这种事迟早发生。
///
/// 页脚会显示 [kLegalVersion] 与生效日期。这不是装饰：用户同意的是
/// **某一版**条款，页面上必须能看出自己同意的是哪一版。
class LegalDocumentPage extends StatelessWidget {
  const LegalDocumentPage({super.key, required this.document});

  final LegalDocument document;

  /// 这份文档对应的「另一份」，用于页脚互链。
  LegalDocument get _counterpart =>
      document.id == kTermsOfService.id ? kPrivacyPolicy : kTermsOfService;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ReachlyColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
              ReachlySpacing.page, 12, ReachlySpacing.page, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  CircleIconButton(
                    icon: Icons.arrow_back,
                    semanticLabel: AppL10n.of(context).commonBack,
                    onTap: () {
                      // 从设置页和登录页都是 push 进来的，因此正常路径是 pop。
                      // 直接打开链接（Web 上刷新）时栈里没有上一页，
                      // 此时退到登录页而不是卡在原地。
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go('/signin');
                      }
                    },
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      document.title,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: ReachlyColors.ink,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                'Version $kLegalVersion  ·  Effective $kLegalEffectiveDate',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ReachlyColors.inkTertiary,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 16),
              // 摘要用主色卡片单独承载：它是唯一会被真正读完的部分，
              // 不能和后面那些术语段落长成一样。
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: ReachlyColors.primarySoft,
                  borderRadius: BorderRadius.circular(ReachlyRadius.md),
                ),
                child: Text(
                  document.summary,
                  style: const TextStyle(
                    fontSize: 14.5,
                    height: 1.55,
                    color: ReachlyColors.ink,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 26),
              for (final LegalSection section in document.sections) ...<Widget>[
                _Section(section: section),
                const SizedBox(height: 24),
              ],
              const Divider(height: 1, color: ReachlyColors.stroke),
              const SizedBox(height: 18),
              LegalTextLink(
                label: 'Read the ${_counterpart.title}',
                onTap: () => context.push(
                  _counterpart.id == kTermsOfService.id
                      ? '/settings/terms'
                      : '/settings/privacy-policy',
                ),
              ),              const SizedBox(height: 14),
              Text(
                'Questions? Write to $kLegalContactEmail',
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: ReachlyColors.inkSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.section});

  final LegalSection section;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          section.heading,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: ReachlyColors.ink,
          ),
        ),
        const SizedBox(height: 10),
        for (final LegalBlock block in section.blocks) ...<Widget>[
          if (block.isBullets)
            _Bullets(items: block.bullets)
          else
            Text(
              block.text,
              style: const TextStyle(
                fontSize: 14,
                height: 1.6,
                color: ReachlyColors.inkSecondary,
              ),
            ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _Bullets extends StatelessWidget {
  const _Bullets({required this.items});

  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (int i = 0; i < items.length; i++) ...<Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.only(top: 7),
                child: SizedBox(
                  width: 5,
                  height: 5,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: ReachlyColors.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  items[i],
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.6,
                    color: ReachlyColors.inkSecondary,
                  ),
                ),
              ),
            ],
          ),
          if (i < items.length - 1) const SizedBox(height: 8),
        ],
      ],
    );
  }
}

/// 一行「读全文」文字链。
///
/// 公开而不是私有：摘要页（Privacy & Data）和全文页的页脚都要用它，
/// 两处各自复制一份的话，改配色时会漏掉一个。
class LegalTextLink extends StatelessWidget {
  const LegalTextLink({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: <Widget>[
            Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: ReachlyColors.primary,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.arrow_forward_rounded,
                size: 15, color: ReachlyColors.primary),
          ],
        ),
      ),
    );
  }
}
