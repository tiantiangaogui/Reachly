import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';

/// 语言代码 → `Locale`。空串返回 null，表示「跟随系统」。
///
/// 代码形态有两种：`de` 与 `zh_Hant` / `es_419`（下划线分隔语言与后半段）。
///
/// ⚠️ 后半段必须分清 **script** 与 **country**：`zh_Hant` 的 `Hant` 是书写
/// 系统，`es_419` 的 `419` 是地区。用 `Locale('zh', 'Hant')` 拼会把 Hant
/// 塞进 countryCode，`delegate.load` 于是落到 `zh`（简体）—— 界面上看不出来
/// （MaterialApp 的 locale 匹配会先纠正），但系统通知这类直接 load 的路径
/// 会拿到简体文案。4 位纯字母 = script，其余 = 地区。
Locale? localeOrNull(String code) {
  if (code.isEmpty) return null;
  final List<String> parts = code.split('_');
  if (parts.length == 1) return Locale(parts.first);
  if (RegExp(r'^[A-Za-z]{4}$').hasMatch(parts[1])) {
    return Locale.fromSubtags(languageCode: parts[0], scriptCode: parts[1]);
  }
  return Locale(parts[0], parts[1]);
}

/// 把「请求的 locale」落到本项目真正支持的语种上。
///
/// ⚠️ 这里的入参**永远**是请求的 locale（用户手动选的，或系统的），
/// 不是「系统语言」。早先 `localeResolutionCallback` 里无脑 `return en`，
/// 结果「设置里选西语、界面还是英文」—— 手动选择必须优先于回落规则。
///
/// 中文一律走繁体：本项目不提供简体。
Locale resolveAppLocale(Locale? requested) {
  if (requested == null) return const Locale('en');
  // 中文一律走繁体（本项目不提供简体）。这里必须用 scriptCode 构造，
  // 写成 `Locale('zh', 'Hant')` 会把 Hant 当国家，`delegate.load` 落回简体。
  if (requested.languageCode == 'zh') {
    return Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant');
  }
  for (final Locale candidate in AppL10n.supportedLocales) {
    if (candidate.languageCode == requested.languageCode) return candidate;
  }
  return const Locale('en');
}

/// 拿一份「没有 BuildContext 时」能用的译文。
///
/// 系统通知在 App 之外由操作系统弹出，文案在**排程那一刻**就固化进 OS，
/// 所以必须在排程时按用户存储的语言生成好。这里走的回落规则与界面完全
/// 一致（[resolveAppLocale]），避免出现「界面德语、通知英语」的错位。
Future<AppL10n> l10nFor(String code) {
  final Locale requested = localeOrNull(code) ??
      WidgetsBinding.instance.platformDispatcher.locale;
  return AppL10n.delegate.load(resolveAppLocale(requested));
}
