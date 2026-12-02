import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:reachly_app/core/utils/app_locale.dart';
import 'package:reachly_app/l10n/app_localizations.dart';

/// 语言标签 → 译文/`Locale` 的解析规则。
///
/// 这些断言守的是三处**曾经出过错**的地方：
///   1. 手动选的语言被回落规则盖掉（选西语仍是英文）；
///   2. 系统通知取译文时走了另一套回落，出现「界面德语、通知英语」；
///   3. 新加语种只建了 ARB、没进 `supportedLocales`（选了没反应）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('localeOrNull', () {
    test('空串 = 跟随系统', () {
      expect(localeOrNull(''), isNull);
    });

    test('单段代码', () {
      expect(localeOrNull('de'), const Locale('de'));
    });

    test('两段代码：4 位字母是 script，数字是地区', () {
      expect(
        localeOrNull('zh_Hant'),
        Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
      );
      expect(localeOrNull('es_419'), const Locale('es', '419'));
    });
  });

  group('resolveAppLocale', () {
    test('手动选的语言不被回落掉', () {
      expect(resolveAppLocale(const Locale('de')), const Locale('de'));
      expect(resolveAppLocale(const Locale('it')), const Locale('it'));
      expect(resolveAppLocale(const Locale('fr')), const Locale('fr'));
      expect(resolveAppLocale(const Locale('es')), const Locale('es'));
    });

    test('中文一律走繁体（script 而不是国家）', () {
      final Locale zhHant =
          Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant');
      expect(resolveAppLocale(const Locale('zh')), zhHant);
      expect(resolveAppLocale(const Locale('zh', 'CN')), zhHant);
      // 反例：把 Hant 塞进 countryCode 的写法，load 出来是简体。
      expect(resolveAppLocale(const Locale('zh', 'Hant')).scriptCode, 'Hant');
    });

    test('地区变体落到同语种', () {
      expect(resolveAppLocale(const Locale('de', 'AT')), const Locale('de'));
      expect(resolveAppLocale(const Locale('pt', 'PT')), const Locale('pt'));
    });

    test('不支持的语种回落到英文', () {
      expect(resolveAppLocale(const Locale('ru')), const Locale('en'));
      expect(resolveAppLocale(null), const Locale('en'));
    });
  });

  group('系统通知取译文', () {
    test('按存储语言生成，而不是英文', () async {
      final AppL10n de = await l10nFor('de');
      expect(de.notifQuestTitle, 'Deine Quest für heute');
      expect(de.notifNudgeBody, isNot(contains('streak')));

      final AppL10n it = await l10nFor('it');
      expect(it.notifChannelName, 'Promemoria giornalieri');

      final AppL10n fr = await l10nFor('fr');
      expect(fr.notifQuestTitle, 'La quête du jour');
    });

    test('繁体标签也能取到繁体文案', () async {
      final AppL10n zhHant = await l10nFor('zh_Hant');
      expect(zhHant.notifQuestTitle, '今天的任務');
    });

    test('未支持的标签回落到英文，不会拿到空串', () async {
      final AppL10n ru = await l10nFor('ru');
      expect(ru.notifQuestTitle, 'Today’s quest');
    });

    test('带任务标题的提醒文案会填入标题', () async {
      final AppL10n de = await l10nFor('de');
      expect(
        de.notifQuestBodyNamed('Tägliches Hallo'),
        'Tägliches Hallo – ein Anruf genügt.',
      );
    });
  });

  test('已接入的语种都在 supportedLocales 里', () {
    final List<String> tags = AppL10n.supportedLocales
        .map((Locale l) => l.toLanguageTag())
        .toList();
    for (final String required in <String>[
      'en',
      'zh-Hant',
      'es',
      'pt',
      'fr',
      'de',
      'it',
    ]) {
      expect(tags, contains(required), reason: '$required 未接入');
    }
  });
}
