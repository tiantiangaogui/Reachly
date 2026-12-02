import collections
import io
import re
import subprocess
import sys

env = None
out = subprocess.run(
    ["flutter", "analyze"],
    cwd=".",
    capture_output=True,
    text=True,
    encoding="utf-8",
    errors="replace",
    shell=True,
).stdout

BS = chr(92)
pat = r"(lib[" + BS + BS + r"/][^\s:]+\.dart):(\d+):\d+ - prefer_const_constructors_in_immutables"
by = collections.defaultdict(list)
for m in re.finditer(pat, out):
    by[m.group(1).replace(BS, "/")].append(int(m.group(2)))

for f, lines in by.items():
    src = io.open(f, encoding="utf-8").read().split("\n")
    n = 0
    for ln in lines:
        i = ln - 1
        if i >= len(src):
            continue
        m = re.match(r"^(\s{2})([A-Za-z_]\w*)\(", src[i])
        if m and "const " not in src[i]:
            src[i] = m.group(1) + "const " + src[i][len(m.group(1)):]
            n += 1
    io.open(f, "w", encoding="utf-8", newline="\n").write("\n".join(src))
    print(f.split("/")[-1], "恢复 const:", n, "/", len(lines))
