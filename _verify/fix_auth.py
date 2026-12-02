import io
import json
import re

K = {
    "authAlreadyHasAccount": (
        "That email already has an account. Try signing in instead.",
        "這個電子郵件已經有帳號了，請改用登入。",
    ),
    "authInvalidEmail": ("That doesn't look like an email address.", "這看起來不像電子郵件地址。"),
    "authBadCredential": ("Email or password is incorrect.", "電子郵件或密碼不正確。"),
    "authDisabled": ("This account has been disabled.", "這個帳號已被停用。"),
    "authTooMany": ("Too many attempts. Wait a moment and try again.", "嘗試次數太多，請稍候再試。"),
    "authNetwork": ("No connection. Check your network and try again.", "沒有連線，請檢查網路後再試。"),
    "authNotEnabled": ("Email sign-in is not enabled for this project.", "此專案未啟用電子郵件登入。"),
    "authGeneric": ("We could not sign you in just now. Please try again.", "目前無法登入，請再試一次。"),
}

for path, idx in [("lib/l10n/app_en.arb", 0), ("lib/l10n/app_zh.arb", 1), ("lib/l10n/app_zh_Hant.arb", 1)]:
    d = json.load(io.open(path, encoding="utf-8"))
    for k, v in K.items():
        d[k] = v[idx]
    io.open(path, "w", encoding="utf-8", newline="\n").write(
        json.dumps(d, ensure_ascii=False, indent=2) + "\n"
    )

# 表单层：把服务端返回的英文错误按文案映射成当前语言
p = "lib/features/auth/email_sign_in_sheet.dart"
s = io.open(p, encoding="utf-8").read()
if "_authMessage" not in s:
    s = s.replace(
        "      _error = outcome.message;",
        "      _error = _authMessage(AppL10n.of(context), outcome.message);",
        1,
    )
    s += """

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
"""
io.open(p, "w", encoding="utf-8", newline="\n").write(s)

# call_setup 的 const 冲突
p = "lib/features/call/call_setup_page.dart"
s = io.open(p, encoding="utf-8").read()
s = re.sub(r"\bconst\s+([A-Z_]\w*\()", r"\1", s)
io.open(p, "w", encoding="utf-8", newline="\n").write(s)
print("done")
