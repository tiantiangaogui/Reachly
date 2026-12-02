import io

p = "lib/features/friends/add_friend_page.dart"
s = io.open(p, encoding="utf-8").read()

pairs = [
    ("content: Text('Added \\u2014 they\\u2019re in your friends list')",
     "content: Text(AppL10n.of(context).inviteAdded)"),
    ("_copied ? AppL10n.of(context).inviteCopied : 'Copy code'",
     "_copied ? AppL10n.of(context).inviteCopied : AppL10n.of(context).inviteCopyCode"),
    ("setState(() => _error = 'That\\u2019s your own code');",
     "setState(() => _error = AppL10n.of(context).inviteOwnCode);"),
    ("setState(() => _error = 'That code doesn\\u2019t look right');",
     "setState(() => _error = AppL10n.of(context).inviteBadCode);"),
    ("setState(() => _error = 'Couldn\\u2019t add them. Try again.');",
     "setState(() => _error = AppL10n.of(context).inviteAddFailed);"),
    ("                'Invite someone you miss',",
     "                AppL10n.of(context).friendsEmptySub,"),
]
missed = []
for a, b in pairs:
    if a in s:
        s = s.replace(a, b, 1)
    else:
        missed.append(a[:50])
io.open(p, "w", encoding="utf-8", newline="\n").write(s)
print("未命中:", missed)
