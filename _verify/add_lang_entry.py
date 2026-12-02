import io
import re

# 1) 设置页：删掉本地实现，改用公共组件
p = "lib/features/settings/settings_page.dart"
s = io.open(p, encoding="utf-8").read()
i = s.find("/// 语言代码 → 展示名。空串表示跟随系统。")
if i > 0:
    s = s[:i].rstrip() + "\n"
if "app/widgets/language_picker.dart" not in s:
    s = s.replace("import '../../l10n/app_localizations.dart';",
                  "import '../../app/widgets/language_picker.dart';\nimport '../../l10n/app_localizations.dart';", 1)
io.open(p, "w", encoding="utf-8", newline="\n").write(s)

# 2) 登录页：加语言入口
p = "lib/features/auth/sign_in_page.dart"
s = io.open(p, encoding="utf-8").read()
if "app/widgets/language_picker.dart" not in s:
    s = s.replace("import '../../l10n/app_localizations.dart';",
                  "import '../../app/widgets/language_picker.dart';\nimport '../../l10n/app_localizations.dart';", 1)

old = """                        if (kEnableEmailLogin) ...[
                          const SizedBox(height: 10),
                          _EmailTestEntry(
                              onTap: _busy ? null : _signInWithEmail),
                        ],
                        const SizedBox(height: 20),"""
new = """                        if (kEnableEmailLogin) ...[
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
                            languageLabel(
                                ref.watch(sessionProvider).localeCode),
                            style: const TextStyle(fontSize: 12),
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: ReachlyColors.inkTertiary,
                          ),
                        ),
                        const SizedBox(height: 12),"""
assert old in s
s = s.replace(old, new, 1)
io.open(p, "w", encoding="utf-8", newline="\n").write(s)
print("登录页语言入口已加")
