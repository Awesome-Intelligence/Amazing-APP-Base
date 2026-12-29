#!/usr/bin/env python3
"""构建 iOS 26 主题打包字体与图标映射（开发期工具，构建 App 不需要运行）。

产物（提交进仓库，App 直接打包使用）：
- kit/assets/fonts/KitSfPro.ttf          SF Pro 可变字体子集（Latin + 标点，含 wght / opsz 轴）
- kit/assets/fonts/KitSfPro-Italic.ttf   上述字体的斜体子集
- kit/assets/fonts/KitSfSymbols.ttf      SF Symbols 矢量图标字体（AppKit 最终合成渲染 + potrace 描边）
- kit/assets/fonts/LICENSE-SF.txt        Apple 字体许可说明
- kit/lib/src/theme/sf_symbol_icons.dart Material IconData -> SF Symbols IconData 映射表

运行（macOS + Xcode/Swift；Python 依赖：pip install fonttools numpy potracer）：
  python3 scripts/sf_assets/build_sf_assets.py
"""

from __future__ import annotations

import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FONT_DIR = ROOT / "kit" / "assets" / "fonts"
DART_OUT = ROOT / "kit" / "lib" / "src" / "theme" / "sf_symbol_icons.dart"
PKG_DIR = ROOT / "kit"

SF_PRO_SRC = Path("/System/Library/Fonts/SFNS.ttf")
SF_PRO_ITALIC_SRC = Path("/System/Library/Fonts/SFNSItalic.ttf")


def load_valid_icon_names() -> set[str]:
    """从当前工作区解析出的 material_ui icons.dart 读取合法的 Icons.<name>。"""
    pkg_cfg = ROOT / ".dart_tool" / "package_config.json"
    cfg = json.loads(pkg_cfg.read_text())
    root_uri = next(
        p["rootUri"] for p in cfg["packages"] if p["name"] == "material_ui"
    )
    from urllib.parse import unquote, urlparse

    if root_uri.startswith("file://"):
        pkg_root = Path(unquote(urlparse(root_uri).path))
    else:
        pkg_root = (ROOT / root_uri).resolve()
    text = (pkg_root / "lib" / "src" / "icons.dart").read_text()
    return set(re.findall(r"static const IconData (\w+)", text))


def build_mapping(valid: set[str]) -> tuple[dict[str, tuple[str, bool]], set[str]]:
    """返回 {material_icon_name: (sf_name, rtl)} 与全部用到的 SF 符号名。"""
    m: dict[str, tuple[str, bool]] = {}

    def put(names, sf: str, rtl: bool = False):
        for n in names:
            if n in valid:
                m[n] = (sf, rtl)

    def put_all(bases, sf: str, rtl: bool = False):
        suffixes = ["", "_rounded", "_outlined", "_outline", "_sharp"]
        names = [b + s for b in bases for s in suffixes]
        put(names, sf, rtl)

    # 实心图标（避免 put_all 把同名 outline 覆盖）：后写覆盖先写。
    def put_solid(names, sf: str, rtl: bool = False):
        put(names, sf, rtl)

    put_all(["add"], "plus")
    put_all(["arrow_upward"], "arrow.up")
    put_all(["arrow_downward"], "arrow.down")
    put_all(["check"], "checkmark")
    put_all(["arrow_back"], "chevron.backward", rtl=True)
    put_all(["chevron_left"], "chevron.left", rtl=True)
    put_all(["chevron_right"], "chevron.right", rtl=True)
    put_all(["expand_more", "arrow_drop_down"], "chevron.down")
    put_all(["expand_less", "keyboard_arrow_up"], "chevron.up")
    put_all(["close", "clear"], "xmark")
    put_all(["search"], "magnifyingglass")
    put_all(["search_off"], "magnifyingglass.circle")
    put_all(["more_vert", "more_horiz"], "ellipsis")

    put_all(["delete_outline"], "trash")
    put_all(["delete"], "trash.fill")
    put(["delete_outline", "delete_outlined"], "trash")

    put_all(["check_circle_outline"], "checkmark.circle")
    put_all(["check_circle"], "checkmark.circle.fill")
    put(["check_circle_outline"], "checkmark.circle")

    put_all(["info"], "info.circle")
    put_all(["error"], "exclamationmark.circle")
    put_all(["warning", "warning_amber"], "exclamationmark.triangle")
    put_all(["cancel"], "xmark.circle")

    # 底栏 / 导航常用
    put(["home_outlined", "home_rounded", "home_outlined_rounded"], "house")
    put_solid(["home"], "house.fill")
    put_all(["mail_outline"], "envelope")
    put(["mail_outline", "mail_outlined"], "envelope")
    put_solid(["mail"], "envelope.fill")
    put_all(["person_outline"], "person")
    put(["person_outline", "person_outlined"], "person")
    put_solid(["person"], "person.fill")
    put_all(["person_add_alt_1_outlined", "person_add"], "person.badge.plus")

    put(["notifications_none", "notifications_none_rounded"], "bell")
    put_solid(["notifications"], "bell.fill")
    put_all(["notifications_active_outlined"], "bell.badge")
    put_all(["notifications_off_outlined"], "bell.slash")

    put(["widgets_outlined"], "square.grid.2x2")
    put_solid(["widgets"], "square.grid.2x2.fill")
    put(["dashboard_customize_outlined"], "rectangle.on.rectangle")
    put(["dashboard_customize"], "rectangle.on.rectangle.fill")
    put(["dashboard_customize_outlined"], "rectangle.on.rectangle")

    put_all(["chat_bubble_outline"], "message")
    put(["chat_bubble_outline", "chat_bubble_outlined"], "message")
    put(["chat_bubble"], "message.fill")
    put(["chat_bubble_rounded", "chat_bubble_sharp"], "message.fill")
    put(["chat_rounded", "chat", "chat_outlined"], "bubble.left.and.bubble.right")

    put_all(["checklist_rounded", "checklist"], "checklist")
    put_all(["schedule", "schedule_rounded", "schedule_outlined", "timelapse"], "clock")
    put_all(["alarm", "alarm_rounded", "alarm_outlined"], "alarm")
    put_all(["history_rounded", "history"], "arrow.counterclockwise")
    put_all(["undo_rounded", "undo"], "arrow.uturn.backward")
    put_all(["swap_vert"], "arrow.up.arrow.down")

    put_all(["settings_outlined", "settings_rounded"], "gearshape")
    put_solid(["settings"], "gearshape.fill")

    put_all(["edit_outlined", "edit"], "square.and.pencil")
    put_all(["send"], "paperplane.fill")
    put_all(["share_outlined", "share", "ios_share_outlined", "ios_share"], "square.and.arrow.up")
    put_all(["download_outlined", "download"], "arrow.down.to.line")
    put_all(["mic_none", "mic"], "microphone")
    put_all(["key_rounded", "key"], "key")
    put_all(["palette_outlined", "palette"], "paintpalette")
    put_all(["language_outlined", "language"], "globe")
    put_all(["dark_mode_outlined", "dark_mode"], "moon")
    put_all(["calendar_month", "calendar_today"], "calendar")
    put(["star_outline"], "star")
    put_solid(["star"], "star.fill")
    put(["flag_outline", "flag_outlined"], "flag")
    put_solid(["flag"], "flag.fill")
    put_all(["inbox"], "tray")
    put_all(["inventory_2_outlined", "inventory_2"], "archivebox")
    put_all(["view_list", "view_list_outlined"], "list.bullet")
    put_all(["tour_outlined", "tour"], "map")
    put_all(["file_open_outlined", "file_open"], "document")
    put_all(["drive_file_move_outline", "folder"], "folder")
    put_all(["auto_awesome_outlined", "auto_awesome"], "sparkles")
    put_all(["animation_outlined", "animation"], "play.rectangle")
    put_all(["menu"], "line.3.horizontal")
    put_all(["alarm_on"], "alarm")
    put_all(["grid_view"], "square.grid.2x2")
    put(["circle"], "circle")
    put(["lock_outline", "lock_outlined"], "lock")
    put(["lock"], "lock.fill")
    put(["brightness_6_outlined", "brightness_6"], "circle.lefthalf.filled")

    # 富文本 / 标注 / 对话场景：统一 SF 线条风格（与既有图标同一 Medium 比例、同一线宽）。
    put_all(["attach_file"], "paperclip")
    put_all(["bookmarks"], "bookmark")
    put_all(["bookmark_border"], "bookmark")
    put(["bookmark"], "bookmark.fill")
    put_all(["lightbulb_outline", "lightbulb"], "lightbulb")
    put_all(["touch_app_outlined", "touch_app"], "hand.tap")
    put_all(["description_outlined", "description"], "doc.text")
    put_all(["list_alt_outlined", "list_alt"], "list.bullet.rectangle")
    put_all(["edit_note"], "square.and.pencil")
    put_all(["notes_outlined", "notes"], "note.text")
    put_all(["article_outlined", "article"], "doc.plaintext")
    put_all(["push_pin_outlined", "push_pin"], "pin")
    put_all(["question_answer"], "bubble.left.and.bubble.right")

    used_sf = {sf for sf, _ in m.values()}
    return m, used_sf


def run_swift_bitmaps(sf_names: set[str], work: Path) -> list[str]:
    """用 AppKit 渲染 Regular / Medium 比例下的最终单色 SF Symbols 灰度位图。"""
    bmp_dir = work / "bitmaps"
    bmp_dir.mkdir(parents=True, exist_ok=True)
    cmd = [
        "swift",
        str(ROOT / "scripts" / "sf_assets" / "render_sf_bitmaps.swift"),
        str(bmp_dir),
        *sorted(sf_names),
    ]
    res = subprocess.run(cmd, check=True, capture_output=True, text=True)
    for line in res.stdout.splitlines():
        if "Rendered" in line:
            print(line)
    return sorted(sf for sf in sf_names if (bmp_dir / f"{sf}.gray").exists())


def build_symbol_font(bmp_dir: Path, sorted_sf: list[str], out_path: Path):
    import numpy as np
    import potrace
    from fontTools.fontBuilder import FontBuilder
    from fontTools.pens.cu2quPen import Cu2QuPen
    from fontTools.pens.ttGlyphPen import TTGlyphPen

    side = 1024
    cmap = {}
    glyphs = {}
    order = [".notdef"]
    glyphs[".notdef"] = TTGlyphPen(None).glyph()
    metrics = {".notdef": (1000, 0)}

    # 渲染时 pointSize=200 的符号放进 1.28 倍画布（256pt），所以 1em 若直接取画布宽度，
    # Flutter 的 Icon(size: S) 实际只得到 0.78×S 的符号字号（chevron 等偏小的符号会显得特别小）。
    # 这里把字形相对画布中心放大 1.25 倍并平移到以 (500, 470) 为中心的字身框，使 fontSize S 就等于
    # 符号 pointSize S（与 Apple `Image(systemName:).font(.system(size: S))` 视觉一致）。
    scale_em = 1.25
    center_x, center_y = 500.0, 470.0

    def xy(pt):
        # potrace 坐标 y 向下（像素行），TrueType 坐标 y 向上
        raw_x = pt.x
        raw_y = side - pt.y
        return (
            round((raw_x - 512) * scale_em + center_x),
            round((raw_y - 512) * scale_em + center_y),
        )

    for i, sf_name in enumerate(sorted_sf):
        cp = 0xE001 + i
        gname = f"sf_{cp:04x}"
        order.append(gname)
        arr = np.frombuffer(
            (bmp_dir / f"{sf_name}.gray").read_bytes(), dtype=np.uint8
        ).reshape((side, side))
        path = potrace.Bitmap(arr).trace(
            turdsize=10, alphamax=1.0, opticurve=True, opttolerance=0.2
        )
        tt_pen = TTGlyphPen(None)
        pen = Cu2QuPen(tt_pen, max_err=1.0, reverse_direction=False)
        xs = []
        for curve in path:
            # potrace 曲线语义：每段终点 c[2] 为上一点；角点段先画折角 c[1] 再画边中点 c[2]。
            raw = curve._curve
            start_x, start_y = xy(raw[-1].c[2])
            xs.append(start_x)
            pen.moveTo((start_x, start_y))
            for s in raw:
                if s.tag == potrace.POTRACE_CORNER:
                    cx, cy = xy(s.c[1])
                    ex, ey = xy(s.c[2])
                    xs.extend((cx, ex))
                    pen.lineTo((cx, cy))
                    pen.lineTo((ex, ey))
                else:
                    c1x, c1y = xy(s.c[0])
                    c2x, c2y = xy(s.c[1])
                    ex, ey = xy(s.c[2])
                    xs.extend((c1x, c2x, ex))
                    pen.curveTo((c1x, c1y), (c2x, c2y), (ex, ey))
            pen.closePath()
        glyphs[gname] = tt_pen.glyph()
        cmap[cp] = gname
        metrics[gname] = (1000, min(xs) if xs else 0)

    fb = FontBuilder(1000, isTTF=True)
    fb.setupGlyphOrder(order)
    fb.setupCharacterMap(cmap)
    fb.setupGlyf(glyphs)
    fb.setupHorizontalMetrics(metrics)
    fb.setupHorizontalHeader(ascent=1000, descent=0, lineGap=0)
    fb.setupOS2(
        usWinAscent=1000,
        usWinDescent=0,
        sTypoAscender=1000,
        sTypoDescender=0,
        sTypoLineGap=0,
        sxHeight=500,
        sCapHeight=700,
        fsSelection=64,
        usWeightClass=400,
        usWidthClass=5,
    )
    fb.setupNameTable(
        {
            "familyName": "Kit Sf Symbols",
            "styleName": "Regular",
            "psName": "KitSfSymbols",
            "fullName": "Kit Sf Symbols Regular",
            "version": "Version 1.0",
            "uniqueFontIdentifier": "KitSfSymbols-1.0",
            "manufacturer": "Bundled SF Symbols glyphs for iOS 26 theme",
        }
    )
    fb.setupPost(keepGlyphNames=False)
    fb.setupMaxp()
    out_path.parent.mkdir(parents=True, exist_ok=True)
    fb.save(out_path)
    print(f"Saved {out_path.name}: {out_path.stat().st_size} bytes, {len(sorted_sf)} glyphs")


def build_sf_pro_subset(src: Path, out_path: Path, italic: bool):
    from fontTools.subset import Subsetter, Options
    from fontTools.ttLib import TTFont
    from fontTools.varLib.instancer import instantiateVariableFont

    font = TTFont(str(src))
    opts = Options()
    opts.layout_features = ["kern", "liga", "calt", "ccmp", "locl"]
    opts.name_IDs = [0, 1, 2, 3, 4, 5, 6, 13, 16, 17]
    opts.name_languages = [0x409]
    opts.notdef_outline = True
    opts.hinting = False
    unicodes = (
        list(range(0x20, 0x100))
        + list(range(0x2000, 0x2070))
        + [0x20AC, 0x2122, 0x2190, 0x2191, 0x2192, 0x2193, 0x2212, 0x00D7, 0x00F7, 0x2026]
    )
    sub = Subsetter(options=opts)
    sub.populate(unicodes=unicodes)
    sub.subset(font)

    existing = {a.axisTag for a in font["fvar"].axes}
    axes = {"opsz": (17.0, 17.0, 96.0), "wght": (100.0, 400.0, 900.0)}
    if "wdth" in existing:
        axes["wdth"] = 100.0
    if "GRAD" in existing:
        axes["GRAD"] = 400.0
    inst = instantiateVariableFont(font, axes, inplace=False)

    style = "Italic" if italic else "Regular"
    family = "Kit SF Pro"
    full = f"{family} {style}"
    ps = f"KitSFPro-{style}"
    nt = inst["name"]
    for plat_id, enc_id in [(3, 1), (1, 0)]:
        lang = 0x409 if plat_id == 3 else 0
        nt.setName(family, 1, plat_id, enc_id, lang)
        nt.setName(family, 16, plat_id, enc_id, lang)
        nt.setName(style, 2, plat_id, enc_id, lang)
        nt.setName(style, 17, plat_id, enc_id, lang)
        nt.setName(full, 4, plat_id, enc_id, lang)
        nt.setName(ps, 6, plat_id, enc_id, lang)
    inst.save(str(out_path))
    print(f"Saved {out_path.name}: {out_path.stat().st_size} bytes, {inst['maxp'].numGlyphs} glyphs")


def write_license(out_path: Path):
    out_path.write_text(
        """San Francisco (SF Pro) and SF Symbols bundled assets notice
=================================================================

San Francisco font outlines in KitSfPro*.ttf:
  Copyright (c) 2015-2026 Apple Inc. All rights reserved.
  Your use of the San Francisco font is subject to the terms of the applicable
  Apple OS Software License Agreement (including the provisions on using Apple
  system fonts and SF Symbols in apps designed to run on Apple platforms).

SF Symbols vector glyphs in KitSfSymbols.ttf:
  Extracted from the macOS CoreGlyphs asset catalog as vector outlines for use
  in this app's iOS-style interface. Symbols subject to Apple's special symbol
  restrictions (symbol_restrictions) are not included; Apple symbols are
  intended for user interfaces running on Apple platforms.
""",
        encoding="utf-8",
    )


def write_dart_map(m: dict[str, tuple[str, bool]], sorted_sf: list[str]):
    code_of = {sf: 0xE001 + i for i, sf in enumerate(sorted_sf)}
    lines = [
        "// GENERATED by scripts/sf_assets/build_sf_assets.py — 请勿手改。",
        "//",
        "// iOS 26 主题专用：把 Material Icons 换成系统打包的 SF Symbols 矢量字形。",
        "// 字形来自本机 CoreGlyphs 资产库（Regular 权重），打包进 kit 包的 KitSfSymbols 字体。",
        "",
        "import 'package:material_ui/material_ui.dart' show IconData, Icons;",
        "",
        "/// iOS 26 打包的 SF Symbols 图标字体族（跨包引用需配 [kSfSymbolsFontPackage]）。",
        "const String kSfSymbolsFontFamily = 'KitSfSymbols';",
        "const String kSfSymbolsFontPackage = 'kit';",
        "",
        "/// Material 图标（含 outline/rounded/sharp 变体）到 SF Symbols 的映射。",
        "final Map<IconData, IconData> kSfSymbolIcons = <IconData, IconData>{",
    ]
    for name in sorted(m.keys()):
        sf, rtl = m[name]
        lines.append(
            f"  Icons.{name}: IconData(0x{code_of[sf]:04X}, fontFamily: kSfSymbolsFontFamily, "
            f"fontPackage: kSfSymbolsFontPackage, matchTextDirection: {'true' if rtl else 'false'}),"
        )
    lines.append("};")
    DART_OUT.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"Wrote {DART_OUT.relative_to(ROOT)} ({len(m)} Material icons mapped)")


def main():
    for pkg, module in (("fonttools", "fontTools"), ("numpy", "numpy"), ("potracer", "potrace")):
        try:
            __import__(module)
        except ImportError as e:
            raise SystemExit(f"缺少依赖 {pkg}，请先执行：pip3 install fonttools numpy potracer") from e

    FONT_DIR.mkdir(parents=True, exist_ok=True)
    valid = load_valid_icon_names()
    m, used_sf = build_mapping(valid)

    with tempfile.TemporaryDirectory(prefix="sf_assets_") as td:
        work = Path(td)
        sorted_sf = run_swift_bitmaps(used_sf, work)
        missing = used_sf - set(sorted_sf)
        if missing:
            raise SystemExit(f"SF 符号提取失败（需替换名称）: {sorted(missing)}")

        build_symbol_font(work / "bitmaps", sorted_sf, FONT_DIR / "KitSfSymbols.ttf")
        build_sf_pro_subset(SF_PRO_SRC, FONT_DIR / "KitSfPro.ttf", italic=False)
        build_sf_pro_subset(SF_PRO_ITALIC_SRC, FONT_DIR / "KitSfPro-Italic.ttf", italic=True)

    write_license(FONT_DIR / "LICENSE-SF.txt")
    write_dart_map(m, sorted_sf)


if __name__ == "__main__":
    main()
