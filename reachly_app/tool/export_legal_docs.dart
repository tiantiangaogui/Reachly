// 把应用内的法律文本（`lib/core/legal/legal_documents.dart`）导出成
// Markdown 与独立 HTML。
//
// ## 为什么不手抄一份
//
// 手抄的副本和代码之间立刻多出一条能漂移的缝：改了正文忘了改导出件，
// 于是「应用里是 A、对外公布的是 B」。这个项目已经在版本号与正文之间
// 吃过一次同样的亏（见 `legal_documents.dart` 顶部的注释），
// 所以这里直接**从同一份源码生成**。
//
// 用法（在 reachly_app/ 下）：
//   dart run tool/export_legal_docs.dart
//
// 产物：`docs/legal/` 下
//   terms-of-service.md / terms-of-service.html
//   privacy-policy.md   / privacy-policy.html

import 'dart:io';

import 'package:reachly_app/core/legal/legal_documents.dart';

const String _outDir = '../docs/legal';

void main() {
  final List<LegalDocument> docs = <LegalDocument>[
    kTermsOfService,
    kPrivacyPolicy,
  ];
  final Directory dir = Directory(_outDir)..createSync(recursive: true);

  for (final LegalDocument doc in docs) {
    final String slug = doc.id == 'terms' ? 'terms-of-service' : doc.id;
    final File md = File('${dir.path}/$slug.md')..writeAsStringSync(toMarkdown(doc));
    final File html =
        File('${dir.path}/$slug.html')..writeAsStringSync(toHtml(doc));
    // ignore: avoid_print
    print('  ✓ ${md.path}  (${md.lengthSync()} B)');
    // ignore: avoid_print
    print('  ✓ ${html.path}  (${html.lengthSync()} B)');
  }

  // ignore: avoid_print
  print('\n版本 $kLegalVersion · 生效 $kLegalEffectiveDate · 联系 $kLegalContactEmail');
}

// ─────────────────────────── Markdown ───────────────────────────

String toMarkdown(LegalDocument doc) {
  final StringBuffer b = StringBuffer();
  b.writeln('# ${doc.title}');
  b.writeln();
  b.writeln('**Version $kLegalVersion** · Effective $kLegalEffectiveDate');
  b.writeln();
  b.writeln('> ${doc.summary}');
  b.writeln();

  for (final LegalSection s in doc.sections) {
    b.writeln('## ${s.heading}');
    b.writeln();
    for (final LegalBlock block in s.blocks) {
      if (block.isBullets) {
        for (final String item in block.bullets) {
          b.writeln('- $item');
        }
      } else {
        b.writeln(block.text);
      }
      b.writeln();
    }
  }

  b.writeln('---');
  b.writeln();
  b.writeln('$kLegalEntityName · Version $kLegalVersion · '
      'Effective $kLegalEffectiveDate');
  b.writeln();
  b.writeln('Questions: $kLegalContactEmail');
  return b.toString();
}

// ───────────────────────────── HTML ─────────────────────────────

String toHtml(LegalDocument doc) {
  final StringBuffer b = StringBuffer();
  b.writeln('<!DOCTYPE html>');
  b.writeln('<html lang="en">');
  b.writeln('<head>');
  b.writeln('<meta charset="utf-8">');
  b.writeln(
      '<meta name="viewport" content="width=device-width, initial-scale=1">');
  b.writeln('<title>${_esc(doc.title)} — $kLegalEntityName</title>');
  b.writeln('<meta name="description" content="${_esc(doc.summary)}">');
  // 自带样式：这份 HTML 要能**直接托管**（App Store 要求隐私政策有可访问的 URL），
  // 不该依赖任何外部 CSS —— 少一个会失效的请求。
  b.writeln('<style>');
  b.writeln(_css);
  b.writeln('</style>');
  b.writeln('</head>');
  b.writeln('<body>');
  b.writeln('<main>');
  b.writeln('<header>');
  b.writeln('<p class="eyebrow">$kLegalEntityName</p>');
  b.writeln('<h1>${_esc(doc.title)}</h1>');
  b.writeln('<p class="meta">Version $kLegalVersion &middot; '
      'Effective ${_esc(kLegalEffectiveDate)}</p>');
  b.writeln('</header>');
  b.writeln('<p class="summary">${_esc(doc.summary)}</p>');

  for (final LegalSection s in doc.sections) {
    b.writeln('<section>');
    b.writeln('<h2>${_esc(s.heading)}</h2>');
    for (final LegalBlock block in s.blocks) {
      if (block.isBullets) {
        b.writeln('<ul>');
        for (final String item in block.bullets) {
          b.writeln('<li>${_esc(item)}</li>');
        }
        b.writeln('</ul>');
      } else {
        b.writeln('<p>${_esc(block.text)}</p>');
      }
    }
    b.writeln('</section>');
  }

  b.writeln('<footer>');
  b.writeln('<p>$kLegalEntityName &middot; Version $kLegalVersion &middot; '
      'Effective ${_esc(kLegalEffectiveDate)}</p>');
  b.writeln('<p>Questions: '
      '<a href="mailto:$kLegalContactEmail">$kLegalContactEmail</a></p>');
  b.writeln('</footer>');
  b.writeln('</main>');
  b.writeln('</body>');
  b.writeln('</html>');
  return b.toString();
}

/// HTML 转义。
///
/// 必须做：正文里有 `&`（「Terms & Conditions」这类）和引号，
/// 不转义的后果是页面结构被吃掉 —— 而法律文本里恰好最可能出现这些字符。
String _esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

/// 浅色、可读、无外部依赖。行宽限制在 68ch —— 长行法律文本读起来很痛苦。
const String _css = '''
  :root { color-scheme: light; }
  * { box-sizing: border-box; }
  body {
    margin: 0;
    background: #F7F5F2;
    color: #2B2724;
    font: 16px/1.68 -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto,
          "Helvetica Neue", Arial, sans-serif;
  }
  main { max-width: 68ch; margin: 0 auto; padding: 56px 22px 96px; }
  header { margin-bottom: 28px; }
  .eyebrow {
    margin: 0 0 6px; font-size: 12px; font-weight: 700;
    letter-spacing: .12em; text-transform: uppercase; color: #B4653A;
  }
  h1 { margin: 0 0 8px; font-size: 32px; line-height: 1.2; letter-spacing: -.02em; }
  .meta { margin: 0; font-size: 13px; color: #7A736C; }
  .summary {
    margin: 0 0 40px; padding: 16px 18px; border-left: 3px solid #E0703C;
    background: #FFF6F0; border-radius: 0 10px 10px 0; font-size: 16px;
  }
  section { margin: 0 0 32px; }
  h2 { margin: 0 0 12px; font-size: 19px; line-height: 1.35; letter-spacing: -.01em; }
  p { margin: 0 0 12px; }
  ul { margin: 0 0 12px; padding-left: 22px; }
  li { margin: 0 0 8px; }
  footer {
    margin-top: 56px; padding-top: 20px; border-top: 1px solid #E3DDD6;
    font-size: 13px; color: #7A736C;
  }
  footer a { color: #B4653A; }
  @media (max-width: 480px) {
    main { padding: 36px 18px 72px; }
    h1 { font-size: 26px; }
  }
''';
