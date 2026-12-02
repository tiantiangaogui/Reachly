import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/reachly_providers.dart';
import '../../l10n/app_localizations.dart';
import '../theme/colors.dart';

/// 语言选择器（设置页与登录页共用）。
///
/// ## 为什么登录页也要有入口
///
/// 语言原来只挂在设置里 —— 但设置要登录才进得去。一个看不懂英文的人
/// 在登录页就被卡死了，永远走不到切语言那一步。这是最容易劝退人的位置。
///
/// ## 为什么语言名用各自的写法
///
/// 「Español」在任何界面语言下都写成 Español，不用翻成「西班牙语」——
/// 用户认的是自己母语的样子，不是当前界面语言的译名。
class LanguageOption {
  const LanguageOption(this.code, this.label);

  final String code;
  final String label;
}

const List<LanguageOption> kLanguageOptions = <LanguageOption>[
  LanguageOption('', 'Follow system'),
  LanguageOption('en', 'English'),
  LanguageOption('zh_Hant', '繁體中文'),
  LanguageOption('es', 'Español (LatAm)'),
  LanguageOption('pt', 'Português (Brasil)'),
  LanguageOption('fr', 'Français'),
  LanguageOption('de', 'Deutsch'),
  LanguageOption('it', 'Italiano'),
];

/// 语言代码 → 展示名。空串表示跟随系统（这一项要本地化，其余用各自母语写法）。
String languageLabel(AppL10n l10n, String code) {
  if (code.isEmpty) return l10n.settingsLanguageSystem;
  for (final LanguageOption option in kLanguageOptions) {
    if (option.code == code) return option.label;
  }
  return l10n.settingsLanguageSystem;
}

Future<void> showLanguageSheet(
  BuildContext context,
  WidgetRef ref,
  String current,
) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: ReachlyColors.surface,
    builder: (BuildContext sheetContext) {
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SizedBox(height: 8),
            for (final LanguageOption option in kLanguageOptions)
              ListTile(
                title: Text(
                  option.code.isEmpty
                      ? AppL10n.of(sheetContext).settingsLanguageSystem
                      : option.label,
                  style: const TextStyle(fontSize: 15),
                ),
                trailing: current == option.code
                    ? const Icon(Icons.check_rounded,
                        size: 20, color: ReachlyColors.primary)
                    : null,
                onTap: () {
                  ref
                      .read(sessionProvider.notifier)
                      .setLocaleCode(option.code);
                  Navigator.of(sheetContext).pop();
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      );
    },
  );
}
