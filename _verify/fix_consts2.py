import io
import re
import collections

# 1) router 里两个 const 调用（对应类的构造函数已非 const）
p = "lib/app/router.dart"
s = io.open(p, encoding="utf-8").read()
s = s.replace("const AddFriendPage()", "AddFriendPage()")
s = s.replace("const QuestBoardPage()", "QuestBoardPage()")
io.open(p, "w", encoding="utf-8", newline="\n").write(s)

# 2) 把被误删的 const 构造函数补回来
txt = io.open("../_verify/an5.txt", encoding="utf-8", errors="replace").read()
BS = chr(92)
pat = r"(lib[" + BS + BS + r"/][^\s:]+\.dart):(\d+):\d+ - prefer_const_constructors_in_immutables"
by = collections.defaultdict(list)
for m in re.finditer(pat, txt):
    by[m.group(1).replace(BS, "/")].append(int(m.group(2)))
for f, lines in by.items():
    src = io.open(f, encoding="utf-8").read().split("\n")
    n = 0
    for ln in lines:
        i = ln - 1
        if i < len(src):
            m = re.match(r"^(\s{2})([A-Za-z_]\w*)\(", src[i])
            if m and "const " not in src[i]:
                src[i] = m.group(1) + "const " + src[i][len(m.group(1)):]
                n += 1
    io.open(f, "w", encoding="utf-8", newline="\n").write("\n".join(src))
    print(f.split("/")[-1], "恢复 const:", n, "/", len(lines))
