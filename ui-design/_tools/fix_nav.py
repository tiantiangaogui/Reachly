import re

# 与 home_shell.dart 一致：纯图标、无文字标签、中键 54pt 圆形通话按钮
ICONS = [
    ("home", "Today"),
    ("group", "People"),
    (None, "Call"),
    ("chat_bubble", "Chats"),
    ("person", "Profile"),
]


def slot(icon, label, active):
    if icon is None:
        color = "#E85A1F" if active else "#FF7A45"
        return (
            '<div class="flex-1 flex items-center justify-center">'
            '<div class="w-[54px] h-[54px] rounded-full flex items-center justify-center" '
            'style="background:%s;box-shadow:0 16px 32px rgba(43,38,34,0.14)">'
            '<span class="material-symbols-outlined text-[26px] text-white" '
            'style="font-variation-settings:\'FILL\' 1;">videocam</span></div></div>'
        ) % color

    color = "#FF7A45" if active else "#9A928A"
    fill = "'FILL' 1" if active else "'FILL' 0"
    return (
        '<div class="flex-1 flex items-center justify-center" role="tab" aria-label="%s">'
        '<span class="material-symbols-outlined text-[26px]" style="color:%s;font-variation-settings:%s;">%s</span>'
        "</div>"
    ) % (label, color, fill, icon)


def nav(active_index):
    slots = "\n".join(
        "    " + slot(icon, label, i == active_index)
        for i, (icon, label) in enumerate(ICONS)
    )
    return (
        '<nav class="fixed bottom-0 left-0 w-screen max-w-[393px] z-50 '
        'bg-surface-container-lowest border-t border-outline-variant">\n'
        '  <div class="flex items-stretch h-[66px]">\n'
        + slots
        + "\n  </div>\n"
        '  <div class="flex justify-center pb-2 pt-0.5">'
        '<div class="w-[120px] h-1 rounded-full" style="background:rgba(43,38,34,0.20)"></div></div>\n'
        "</nav>"
    )


TARGETS = {
    "screens/01-home/screen-01.html": 0,
    "screens/02-people/screen-01.html": 1,
    "screens/04-chats/screen-01.html": 3,
    "screens/07-settings/screen-01.html": 4,
}

for path, idx in TARGETS.items():
    s = open(path, encoding="utf-8").read()
    new, n = re.subn(r"<nav\b[^>]*>.*?</nav>", nav(idx), s, count=1, flags=re.S)
    if n == 0:
        print("MISS", path)
        continue
    open(path, "w", encoding="utf-8").write(new)
    print("nav replaced", path, "active=", idx)
