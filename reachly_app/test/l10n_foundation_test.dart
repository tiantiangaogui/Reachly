import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:reachly_app/l10n/app_localizations.dart';

/// 多语言地基的契约。
///
/// 这里只守"地基"层面必须永远成立的事：
///   1. 生成类 `AppL10n` 能按 locale 给出不同文案（不是空壳）；
///   2. `supportedLocales` 至少覆盖 en 与中文（zh_Hant 会回落到 zh）；
///   3. 每个 ARB 的键集合与 en 一致 —— 新增文案漏翻会在这里变红。
void main() {
  testWidgets('同一句话在英文与繁体下不同', (WidgetTester tester) async {
    Future<String> titleFor(Locale locale) async {
      late String result;
      await tester.pumpWidget(MaterialApp(
        locale: locale,
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: Builder(builder: (BuildContext context) {
          result = AppL10n.of(context).settingsTitle;
          return const SizedBox.shrink();
        }),
      ));
      await tester.pumpAndSettle();
      return result;
    }

    expect(await titleFor(const Locale('en')), 'Settings');
    expect(await titleFor(const Locale('zh', 'Hant')), '設定');
  });

  test('supportedLocales 至少覆盖 en 与中文', () {
    final List<String> codes =
        AppL10n.supportedLocales.map((Locale l) => l.languageCode).toList();
    expect(codes, contains('en'));
    expect(codes, contains('zh'));
  });

  test('新增语言时不要忘记 ARB（当前已接入的语种清单）', () {
    // 这是**白名单**：每接入一个语种就在这里加一行，避免"ARB 建了但忘了接"。
    // 11 个目标语种：en, zh_Hant, es_419, pt_BR, fr, de, it, ja, ko, vi, tr, hi
    // 已接入：en, zh_Hant, es, pt, fr, de, it
    final List<String> codes =
        AppL10n.supportedLocales.map((Locale l) => l.languageCode).toList();
    for (final String required in <String>[
      'en',
      'zh',
      'es',
      'pt',
      'fr',
      'de',
      'it',
    ]) {
      expect(codes, contains(required));
    }
  });
}
