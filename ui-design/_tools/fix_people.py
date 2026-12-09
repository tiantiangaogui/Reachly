import re

path = "screens/02-people/screen-01.html"
s = open(path, encoding="utf-8").read()

# 1) 筛选条：Nearby（依赖定位，不在 1.2.0 范围）→ Close / Family（与 App 的四段筛选对齐）
nearby = re.search(
    r'<button class="filter-chip[^"]*" data-filter="nearby">\s*Nearby\s*</button>', s
)
assert nearby, "nearby chip not found"
chip_tpl = (
    '<button class="filter-chip px-4 py-2 rounded-full bg-surface-container-lowest text-on-surface '
    'border border-outline-variant font-label-lg text-label-lg whitespace-nowrap '
    'hover:bg-surface-container-low active:scale-95 transition-all duration-200" data-filter="%s">\n'
    "          %s\n        </button>"
)
s = s.replace(nearby.group(0), chip_tpl % ("close", "Close") + "\n" + chip_tpl % ("family", "Family"))

# 2) 用户卡：姓名旁补 Bond 徽标（App 的 _FriendTile 有，设计稿丢了）
BOND = {
    "Maya Lin": ("Close", "#E4EDDD", "#7BA05B"),
    "Lucas Bennett": ("Friend", "#FFE3D4", "#E85A1F"),
    "Chloe Rivera": ("Friend", "#FFE3D4", "#E85A1F"),
    "Ethan Park": ("New", "#EFEBE4", "#6B645E"),
    "Sofia Patel": ("Best", "#FFE3E3", "#FF6B6B"),
}

pattern = re.compile(
    r'<h2 class="font-title-md text-title-md text-on-surface truncate">([^<]+)</h2>'
)


def repl(m):
    name = m.group(1).strip()
    label, bg, fg = BOND.get(name, ("Friend", "#FFE3D4", "#E85A1F"))
    return (
        '<div class="flex items-center gap-1.5 min-w-0">'
        '<h2 class="font-title-md text-title-md text-on-surface truncate">%s</h2>'
        '<span class="shrink-0 px-1.5 py-0.5 rounded-full font-label-sm text-label-sm" '
        'style="background:%s;color:%s">%s</span>'
        "</div>"
    ) % (name, bg, fg, label)


s, n = pattern.subn(repl, s)
open(path, "w", encoding="utf-8").write(s)
print("bond badges:", n)
