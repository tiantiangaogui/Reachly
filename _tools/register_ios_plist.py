"""把 GoogleService-Info.plist 注册进 Xcode 工程的 Resources 构建阶段。

Flutter 脚手架生成的 pbxproj 只包含 Runner/Info.plist 与
AppFrameworkInfo.plist，任何手动放进 Runner/ 的文件都不会被打包。
不注册的话编译能过、运行时 Firebase 报 "could not find default app"，
排查起来很不直观。

需要往三个地方插：
  1. PBXBuildFile 段：定义一个「参与构建」的条目
  2. PBXFileReference 段：定义文件引用
  3. PBXGroup（Runner 组）children：让文件在 Xcode 里可见
  4. PBXResourcesBuildPhase files：真正决定是否拷贝进 bundle
"""

import re
import uuid
from pathlib import Path

ROOT = Path(__file__).parent.parent / "reachly_app" / "ios"
PBX = ROOT / "Runner.xcodeproj" / "project.pbxproj"
FILENAME = "GoogleService-Info.plist"

# Xcode 用的是 24 位大写十六进制 UUID
def new_uuid() -> str:
    return uuid.uuid4().hex[:24].upper()


def main():
    src = PBX.read_text(encoding="utf-8")

    if FILENAME in src:
        print(f"{FILENAME} 已在工程中，跳过")
        return

    build_uuid = new_uuid()
    file_uuid = new_uuid()

    # 1) PBXBuildFile
    anchor = "\t\t3B3967161E833CAA004F5970 /* AppFrameworkInfo.plist in Resources */ = {isa = PBXBuildFile; fileRef = 3B3967151E833CAA004F5970 /* AppFrameworkInfo.plist */; };\n"
    if anchor not in src:
        raise SystemExit("找不到 PBXBuildFile 锚点")
    src = src.replace(
        anchor,
        anchor
        + f"\t\t{build_uuid} /* {FILENAME} in Resources */ = {{isa = PBXBuildFile; fileRef = {file_uuid} /* {FILENAME} */; }};\n",
        1,
    )

    # 2) PBXFileReference
    anchor = "\t\t3B3967151E833CAA004F5970 /* AppFrameworkInfo.plist */ = {isa = PBXFileReference; fileEncoding = 4; lastKnownFileType = text.plist.xml; name = AppFrameworkInfo.plist; path = Flutter/AppFrameworkInfo.plist; sourceTree = \"<group>\"; };\n"
    if anchor not in src:
        raise SystemExit("找不到 PBXFileReference 锚点")
    src = src.replace(
        anchor,
        anchor
        + f"\t\t{file_uuid} /* {FILENAME} */ = {{isa = PBXFileReference; fileEncoding = 4; lastKnownFileType = text.plist.xml; path = \"{FILENAME}\"; sourceTree = \"<group>\"; }};\n",
        1,
    )

    # 3) Runner 组的 children（挂在 Info.plist 引用那一行之后）
    anchor = "\t\t\t\t97C147021CF9000F007C117D /* Info.plist */,\n"
    if anchor not in src:
        raise SystemExit("找不到 PBXGroup 锚点")
    src = src.replace(
        anchor,
        anchor + f"\t\t\t\t{file_uuid} /* {FILENAME} */,\n",
        1,
    )

    # 4) PBXResourcesBuildPhase
    anchor = "\t\t\t\t3B3967161E833CAA004F5970 /* AppFrameworkInfo.plist in Resources */,\n"
    if anchor not in src:
        raise SystemExit("找不到 Resources 阶段锚点")
    src = src.replace(
        anchor,
        anchor + f"\t\t\t\t{build_uuid} /* {FILENAME} in Resources */,\n",
        1,
    )

    PBX.write_text(src, encoding="utf-8", newline="")
    print(f"已注册 {FILENAME}（build={build_uuid}, file={file_uuid}）")


if __name__ == "__main__":
    main()
