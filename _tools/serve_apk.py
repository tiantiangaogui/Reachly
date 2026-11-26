#!/usr/bin/env python3
"""一条命令：生成下载页 → 起局域网服务 → 打印手机可访问的地址。

用法：
    python _tools/serve_apk.py              # 默认 8080
    python _tools/serve_apk.py --port 8888

手机与电脑需在同一 Wi-Fi。脚本会自动探测本机局域网 IPv4，
把它写进下载页的二维码里，扫码即可安装。

注意：Windows 首次监听入站端口时可能被防火墙拦下。若手机打不开，
在弹窗里允许 Python，或手动放行该端口。
"""
from __future__ import annotations

import argparse
import socket
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DIST = ROOT / "dist"


def lan_ip() -> str:
    """取本机局域网 IPv4。

    技巧：向一个外部地址发 UDP 包不会真的发包，但能让内核选出默认出口网卡，
    于是 getsockname() 给出该网卡的地址。没有外网时退回主机名解析。
    """
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.connect(("8.8.8.8", 80))
        return s.getsockname()[0]
    except OSError:
        try:
            return socket.gethostbyname(socket.gethostname())
        except OSError:
            return "127.0.0.1"
    finally:
        s.close()


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, default=8080)
    args = parser.parse_args()

    if not any(DIST.glob("*.apk")):
        sys.exit("✗ dist/ 下没有 APK，先跑：python _tools/build_apk.py")

    ip = lan_ip()
    base = f"http://{ip}:{args.port}"
    print(f"① 生成下载页（{base}/download/）")
    subprocess.run([
        sys.executable, str(ROOT / "_tools" / "make_download_page.py"),
        "--base-url", base,
    ], check=True)

    print(f"② 手机打开  {base}/download/   （或在电脑上扫码 {DIST / 'download' / 'qr.png'}）")
    print("   按 Ctrl+C 停止服务\n")
    try:
        subprocess.run([
            sys.executable, "-m", "http.server", str(args.port),
            "--bind", ip, "--directory", str(DIST),
        ], check=False)
    except KeyboardInterrupt:
        print("\n已停止")


if __name__ == "__main__":
    main()
