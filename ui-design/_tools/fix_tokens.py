import re
import glob

PALETTE = {
    "primary": "#FF7A45", "on-primary": "#FFFFFF",
    "primary-container": "#FF7A45", "on-primary-container": "#FFFFFF",
    "primary-fixed": "#FFE3D4", "primary-fixed-dim": "#FFCDB0",
    "on-primary-fixed": "#2B2622", "on-primary-fixed-variant": "#E85A1F",
    "inverse-primary": "#FFE3D4", "surface-tint": "#FF7A45",
    "secondary": "#6B645E", "on-secondary": "#FFFFFF",
    "secondary-container": "#EFEBE4", "on-secondary-container": "#6B645E",
    "secondary-fixed": "#EFEBE4", "secondary-fixed-dim": "#E6E0D8",
    "on-secondary-fixed": "#2B2622", "on-secondary-fixed-variant": "#6B645E",
    "tertiary": "#7BA05B", "on-tertiary": "#FFFFFF",
    "tertiary-container": "#3E8E5A", "on-tertiary-container": "#FFFFFF",
    "tertiary-fixed": "#E4EDDD", "tertiary-fixed-dim": "#7BA05B",
    "on-tertiary-fixed": "#2B2622", "on-tertiary-fixed-variant": "#6B645E",
    "background": "#F5F2EE", "on-background": "#2B2622",
    "surface": "#FFFFFF", "on-surface": "#2B2622",
    "surface-bright": "#FFFFFF", "surface-dim": "#E6E0D8",
    "surface-variant": "#E6E0D8", "on-surface-variant": "#6B645E",
    "surface-container-lowest": "#FFFFFF", "surface-container-low": "#FFFFFF",
    "surface-container": "#EFEBE4", "surface-container-high": "#EFEBE4",
    "surface-container-highest": "#E6E0D8",
    "inverse-surface": "#2B2622", "inverse-on-surface": "#F2EDE8",
    "outline": "#E6E0D8", "outline-variant": "#E6E0D8",
    "error": "#D64545", "on-error": "#FFFFFF",
    "error-container": "#FBE9E9", "on-error-container": "#D64545",
}

SCALE = [
    ("display-lg", "34px", "42px", "-0.02em", "700"),
    ("display-lg-mobile", "28px", "36px", "-0.02em", "700"),
    ("headline-lg", "22px", "30px", "-0.015em", "700"),
    ("headline-md", "20px", "28px", "-0.01em", "600"),
    ("headline-sm", "17px", "24px", "-0.01em", "600"),
    ("title-lg", "17px", "22px", "-0.01em", "600"),
    ("title-md", "15px", "20px", "", "600"),
    ("body-lg", "16px", "24px", "", "400"),
    ("body-md", "15px", "22px", "", "400"),
    ("label-lg", "13px", "18px", "", "600"),
    ("label-sm", "11px", "16px", "", "500"),
]

colors_js = "{\n" + ",\n".join('            "%s": "%s"' % (k, v) for k, v in PALETTE.items()) + "\n          }"

fam_js = "{\n" + ",\n".join(
    '            "%s": ["Plus Jakarta Sans"]' % k for k, _, _, _, _ in SCALE
) + "\n          }"

size_lines = []
for k, size, lh, ls, fw in SCALE:
    if ls:
        size_lines.append(
            '            "%s": ["%s", { "lineHeight": "%s", "letterSpacing": "%s", "fontWeight": "%s" }]'
            % (k, size, lh, ls, fw)
        )
    else:
        size_lines.append(
            '            "%s": ["%s", { "lineHeight": "%s", "fontWeight": "%s" }]'
            % (k, size, lh, fw)
        )
size_js = "{\n" + ",\n".join(size_lines) + "\n          }"

BODY_OLD = "body {\n      background-color: #fcf9f5;"
BODY_NEW = (
    "body {\n"
    "      font-family: 'Plus Jakarta Sans', -apple-system, 'Segoe UI', sans-serif;\n"
    "      background-color: #F5F2EE;"
)

files = sorted(glob.glob("screens/*/screen-01.html"))
for f in files:
    s = open(f, encoding="utf-8").read()
    s = re.sub(r'"colors":\s*\{.*?\n          \},', '"colors": ' + colors_js + ',', s, count=1, flags=re.S)
    s = re.sub(r'"fontFamily":\s*\{.*?\n          \},', '"fontFamily": ' + fam_js + ',', s, count=1, flags=re.S)
    s = re.sub(r'"fontSize":\s*\{.*?\n          \}', '"fontSize": ' + size_js, s, count=1, flags=re.S)
    if "plus-jakarta.css" not in s:
        s = s.replace(
            '<script id="tailwind-config">',
            '<link href="../../assets/plus-jakarta.css" rel="stylesheet"/>\n<script id="tailwind-config">',
            1,
        )
    s = re.sub(r"box-shadow:\s*0 4px 16px rgba\(43,\s*38,\s*34,\s*0?\.0?6\);",
               "box-shadow: 0 8px 24px rgba(43, 38, 34, 0.10);", s)
    s = s.replace("max-w-[390px]", "max-w-[393px]")
    s = s.replace("min-height: max(844px, 100dvh);", "min-height: max(852px, 100dvh);")
    s = s.replace("h-[844px]", "h-[852px]")
    s = s.replace("background-color: #2E9E6B;", "background-color: #7BA05B;")
    s = s.replace(BODY_OLD, BODY_NEW)
    open(f, "w", encoding="utf-8").write(s)
    print("updated", f)
