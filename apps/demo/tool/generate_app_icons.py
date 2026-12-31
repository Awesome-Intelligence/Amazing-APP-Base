#!/usr/bin/env python3
"""从公司 logo 源图生成 demo 的 iOS / Android 应用图标各尺寸。

用法：
    python3 apps/demo/tool/generate_app_icons.py <logo.png>

logo 要求：正方形、无透明通道（iOS 图标不许带 alpha），建议 >=1024x1024。
依赖 Pillow（pip install Pillow）。生成后直接覆盖下列文件，提交即可：
  - ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-*.png（与 Contents.json 对齐）
  - android/app/src/main/res/mipmap-*/ic_launcher.png
"""
import sys
from pathlib import Path

from PIL import Image

IOS_SIZES = {
    "Icon-App-20x20@1x.png": 20,
    "Icon-App-20x20@2x.png": 40,
    "Icon-App-20x20@3x.png": 60,
    "Icon-App-29x29@1x.png": 29,
    "Icon-App-29x29@2x.png": 58,
    "Icon-App-29x29@3x.png": 87,
    "Icon-App-40x40@1x.png": 40,
    "Icon-App-40x40@2x.png": 80,
    "Icon-App-40x40@3x.png": 120,
    "Icon-App-60x60@2x.png": 120,
    "Icon-App-60x60@3x.png": 180,
    "Icon-App-76x76@1x.png": 76,
    "Icon-App-76x76@2x.png": 152,
    "Icon-App-83.5x83.5@2x.png": 167,
    "Icon-App-1024x1024@1x.png": 1024,
}
ANDROID_SIZES = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    logo = Image.open(sys.argv[1]).convert("RGB")  # 去 alpha，iOS 图标硬要求
    if logo.width != logo.height:
        print(f"logo 必须正方形，当前 {logo.size}")
        return 1
    demo = Path(__file__).resolve().parent.parent
    ios_dir = demo / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    for name, size in IOS_SIZES.items():
        logo.resize((size, size), Image.LANCZOS).save(ios_dir / name)
        print("ios", name, size)
    for density, size in ANDROID_SIZES.items():
        out = demo / f"android/app/src/main/res/mipmap-{density}/ic_launcher.png"
        logo.resize((size, size), Image.LANCZOS).save(out)
        print("android", density, size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
