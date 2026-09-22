import re
from pathlib import Path

root = Path(r"C:\project\Reachly\reachly_app\lib")
pattern = re.compile(r"(icon: Icons\.arrow_back,\n)(\s*)(onTap:)")
total = 0
for f in root.rglob("*.dart"):
    src = f.read_text(encoding="utf-8")
    if "icon: Icons.arrow_back," not in src:
        continue
    if "semanticLabel: 'Back'," in src:
        print(f"skip (already): {f.name}")
        continue
    new, n = pattern.subn(lambda m: f"{m.group(1)}{m.group(2)}semanticLabel: 'Back',\n{m.group(2)}{m.group(3)}", src)
    if n:
        f.write_text(new, encoding="utf-8")
        total += n
        print(f"{f.name}: +{n}")
print(f"TOTAL: {total}")
