#!/usr/bin/env python3
"""分工门禁 —— 底座与应用层的源码边界检查。

十一条规则（分工 R1–R3 / 主题 R4 / UI 范式 R5–R9 / 文案 R10 / 外壳导航接线 R11）：
  1. 应用层（`apps/*`）不得直接导入底座内部实现文件，只能用公开入口：
     - kit：`kit.dart` / `kit_io.dart` / `kit_ui.dart` / `kit_billing.dart`
     - kit_agent：`kit_agent.dart`
     - kit_membership：`membership.dart`
     也不允许用相对路径绕过 `src/` 直接摸到底座目录。
  2. 底座源码（`kit/lib` / `kit-agent/lib` / `kit-membership/lib`）不得出现
     具体 app 名或业务词。只扫代码与字符串字面量，注释不算（注释里的出处、
     反例说明不是产品词汇）；豁免必须写明理由，见下方 EXEMPTIONS。
  3. 底座不得反向依赖 `apps/*`：包名 import、相对路径逃逸、pubspec path 依赖都算。
  4. 应用层（`apps/*/lib`）不得自定义主题：主题风格与开关只能通过
     `ThemeOptions` 声明，禁止构造/改写主题 tokens、自造 ColorScheme/ThemeData、
     禁止主题风格为空或自造风格、禁止绕过底座主题入口直接拼 ThemeData。
     只拦「定义主题」，不拦 `Theme.of(context)` / `KitTheme.of(context)` 读取与
     用 tokens 公开字段做布局。例外按文件逐条登记在
     `scripts/checks/theme-guard-whitelist.tsv` 并写明理由（默认无白名单）。
  5–9. UI 范式：Material 原语 / 整页底色 / 已删 token / 自画图标 / 自调表面颜色。
  10. 应用层界面代码不得硬编码中文文案：文案走 app 自己的 `AppStrings` 类族
      （见 docs/I18N.md）。注释、日志、断言/异常信息、测试数据不算；例外用
      `// i18n:allow: 理由` 或逐文件登记在
      `scripts/checks/i18n-guard-whitelist.tsv`（可带 `max=N` 冻结存量基线）。
  11. 外壳导航接线提示：app 只用了主题层 `KitAppShell` 却没接任何导航层
      （`KitShell` / `KitAdaptiveShell` / `KitShellRoute`）时提示漏接侧边栏。
      默认 warn（仅提示、退出码 0），设 `LAYER_GUARD_SHELL_MODE=error` 或
      `--shell-mode error` 升级为失败，`off` 关闭。

为什么放在 scripts/checks/：`ci.sh verify` 会自动执行这里的每个 `.sh`，
不用改 ci.sh 或 `.github/workflows/`；`kit/test/architecture/layer_guard_test.dart`
也在常规 `flutter test` 里跑同一份脚本。

单独跑：
  python3 scripts/checks/layer_guard.py
  python3 scripts/checks/layer_guard.py --root ../DayDayUP   # 只读检查下游

退出码：0 通过，1 有违规。
"""

from __future__ import annotations

import argparse
import bisect
import os
import posixpath
import re
import sys
from pathlib import Path

DEFAULT_ROOT = Path(__file__).resolve().parent.parent.parent

# 底座包名 → 允许应用层导入的公开入口文件（lib 下的相对路径）。
# 加公开入口时同步这里、scripts/checks/verify_exports.py 和 docs/LAYER-GUARD.md。
BASE_PUBLIC_ENTRIES: dict[str, set[str]] = {
    "kit": {"kit.dart", "kit_io.dart", "kit_ui.dart", "kit_billing.dart"},
    "kit_agent": {"kit_agent.dart"},
    "kit_membership": {"membership.dart"},
}

BASE_DIRS = ("kit", "kit-agent", "kit-membership")
SKIP_DIRS = {
    "build",
    ".dart_tool",
    "node_modules",
    ".git",
    "ios",
    "android",
    "macos",
    "linux",
    "windows",
    "web",
    ".symlinks",
    "Pods",
}

# ── 底座源码词表 ─────────────────────────────────────────────────
# 具体 app 名：大小写不敏感，变体也一起拦。
APP_NAME_PATTERNS: list[tuple[str, re.Pattern[str]]] = [
    ("app 名「DayDayUp」", re.compile(r"day[\s_-]*day[\s_-]*up", re.IGNORECASE)),
    ("app 名「Trace」", re.compile(r"(?<![A-Za-z_])[Tt][Rr][Aa][Cc][Ee](?![a-z_])")),
]

# 业务词：`todo` 用显式大小写类，避免误伤 `toDouble` 里的 `toDo`。
# `版本清单` 是 update manifest 的通用译名，不是业务「清单」，用负向后行排除。
BUSINESS_WORD_PATTERNS: list[tuple[str, re.Pattern[str]]] = [
    ("业务词「待办」", re.compile(r"待办")),
    ("业务词「提醒」", re.compile(r"提醒")),
    ("业务词「清单」", re.compile(r"(?<!版本)清单")),
    ("业务词「笔记」", re.compile(r"笔记")),
    ("业务词「todo」", re.compile(r"(?<![A-Za-z0-9_])[Tt][Oo][Dd][Oo](?:[Ss])?(?![a-z0-9])")),
]

# 豁免清单：每条都必须对应 docs/LAYER-GUARD.md 的豁免表，写清理由。
# file 是相对仓库根的路径；line_pattern 匹配去掉注释后的那一行。
EXEMPTIONS: list[dict[str, str | re.Pattern[str]]] = [
    {
        "rule": "app-name",
        "file": "kit/lib/src/deeplink/app_deep_link.dart",
        "line_pattern": re.compile(r"scheme\s*=\s*'trace'"),
        "reason": "AppDeepLink 历史默认 scheme 是公开 API 默认值；改动会破坏现有深链和下游配置，"
        "保留为兼容豁免，新代码不得再用 trace",
    },
]

DIRECTIVE_RE = re.compile(r"(?m)^[ \t]*(?:import|export|part(?:\s+of)?)\s+([^;]*);")
STRING_RE = re.compile(r"'([^'\\]*(?:\\.[^'\\]*)*)'|\"([^\"\\]*(?:\\.[^\"\\]*)*)\"")

# ── 主题门禁（规则 4）──────────────────────────────────────────────
# 下游只能用底座主题：入口声明 `ThemeOptions(themeStyles: {...})` 选风格/开关，
# 经 KitApp / KitAppShell / AppTheme 等底座入口落地。这里只拦「定义主题」，
# 不拦读取（Theme.of / KitTheme.of / tokens.xxx 字段布局）。
# 规则 id 同时是白名单里的规则名，改 id 要同步 docs/LAYER-GUARD.md。
THEME_RULE_PATTERNS: list[tuple[str, str, re.Pattern[str]]] = [
    (
        "theme-custom-tokens",
        "自定义主题 tokens（ThemeTokens 构造）",
        re.compile(r"(?<![A-Za-z0-9_])ThemeTokens\s*\("),
    ),
    (
        "theme-custom-tokens",
        "自定义主题 tokens（themeTokens 工厂）",
        re.compile(r"(?<![A-Za-z0-9_])themeTokens\s*\("),
    ),
    (
        "theme-custom-tokens",
        "自定义 ColorScheme 色板",
        re.compile(
            r"(?<![A-Za-z0-9_])ColorScheme\s*(?:\.\s*(?:fromSeed|fromImageProvider|fromSwatch|fromHct|fromARGB|light|dark)\s*)?\("
        ),
    ),
    (
        "theme-custom-tokens",
        "自定义 ExtendedColors 语义色",
        re.compile(r"(?<![A-Za-z0-9_])ExtendedColors\s*\("),
    ),
    (
        "theme-custom-tokens",
        "自定义 ColorSchemeExtras",
        re.compile(r"(?<![A-Za-z0-9_])ColorSchemeExtras\s*\("),
    ),
    (
        "theme-custom-tokens",
        "自定义 KitShapes 圆角桶",
        re.compile(r"(?<![A-Za-z0-9_])KitShapes\s*\("),
    ),
    (
        "theme-custom-tokens",
        "继承/实现 ThemeTokens 自造主题类",
        re.compile(r"\b(?:extends|implements|with)\s+ThemeTokens\b"),
    ),
    (
        "theme-bypass",
        "绕过底座主题入口直接构造 ThemeData",
        re.compile(r"(?<![A-Za-z0-9_])ThemeData\s*(?:\.\s*(?:from|light|dark|localize)\s*)?\("),
    ),
    (
        "theme-bypass",
        "绕过 ThemeOptions 直接拼主题（kitThemeData）",
        re.compile(r"(?<![A-Za-z0-9_])kitThemeData\s*\("),
    ),
    (
        "theme-bypass",
        "绕过 ThemeOptions 直接取 tokens（tokensFor / 预设 tokens 函数）",
        re.compile(
            r"(?<![A-Za-z0-9_])(?:tokensFor|swissThemeTokens|eInkThemeTokens|ios26ThemeTokens)\s*\("
        ),
    ),
    (
        "theme-bypass",
        "在应用层用 Theme.of(context).copyWith 覆盖主题",
        re.compile(r"Theme\s*\.\s*of\s*\([^)\n]*\)\s*\.\s*copyWith\s*\("),
    ),
    (
        "theme-style",
        "主题风格为空（themeStyle: null）",
        re.compile(r"\bthemeStyle\s*:\s*null\b"),
    ),
    (
        "theme-style",
        "自造主题风格声明",
        re.compile(r"\b(?:enum|class|mixin)\s+\w*ThemeStyle\w*\b"),
    ),
    (
        "theme-style",
        "主题风格集合为空（themeStyles 至少保留一种底座风格）",
        re.compile(r"\bthemeStyles\s*:\s*(?:const\s+)?(?:<\s*ThemeStyle\s*>\s*)?\{\s*\}"),
    ),
]

THEME_WHITELIST_FILE = "scripts/checks/theme-guard-whitelist.tsv"


def load_theme_whitelist(
    root: Path, problems: list[str]
) -> dict[str, tuple[set[str], str]]:
    """读 `路径<TAB>规则id(逗号分隔或 *)<TAB>理由` 的白名单；缺理由算违规。"""
    path = root / THEME_WHITELIST_FILE
    entries: dict[str, tuple[set[str], str]] = {}
    if not path.is_file():
        return entries
    known_rules = {rule for rule, _, _ in THEME_RULE_PATTERNS}
    for line_no, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        parts = raw.rstrip("\n").split("\t")
        if len(parts) < 3 or not parts[0].strip() or not parts[1].strip() or not parts[2].strip():
            problems.append(
                f"{THEME_WHITELIST_FILE}:{line_no} 白名单格式应为：路径<TAB>规则id<TAB>理由（理由必填）"
            )
            continue
        rel = parts[0].strip()
        rules_raw = parts[1].strip()
        reason = parts[2].strip()
        rules = set(known_rules) if rules_raw == "*" else {
            r.strip() for r in rules_raw.split(",") if r.strip()
        }
        unknown = sorted(rules - known_rules)
        if unknown:
            problems.append(
                f"{THEME_WHITELIST_FILE}:{line_no} 未知规则 id：{', '.join(unknown)}"
            )
            continue
        entries[rel] = (rules, reason)
    return entries


def check_app_themes(root: Path, problems: list[str]) -> tuple[int, int]:
    """规则 4：apps/*/lib 不得自定义主题。返回 (扫描文件数, 白名单命中文件数)。"""
    apps = root / "apps"
    scanned = 0
    used = 0
    if not apps.is_dir():
        return scanned, used
    whitelist = load_theme_whitelist(root, problems)
    for app_dir in sorted(p for p in apps.iterdir() if p.is_dir()):
        for dart in dart_files_under(app_dir / "lib"):
            scanned += 1
            rel = dart.relative_to(root).as_posix()
            allowed_rules, _reason = whitelist.get(rel, (set(), ""))
            if allowed_rules:
                used += 1
            code = strip_dart_comments(dart.read_text(encoding="utf-8"))
            for line_no, line in enumerate(code.splitlines(), 1):
                for rule, label, pattern in THEME_RULE_PATTERNS:
                    if rule in allowed_rules:
                        continue
                    if not pattern.search(line):
                        continue
                    problems.append(
                        f"{rel}:{line_no} [{rule}] {label}：{line.strip()[:80]}"
                        f"（下游只能通过 ThemeOptions 选用底座主题；见 docs/THEME_OPTIONS.md）"
                    )
    return scanned, used


def strip_dart_comments(text: str) -> str:
    """去掉 // 和 /* */ 注释，保留字符串和换行，行号不变。"""
    out: list[str] = []
    i = 0
    n = len(text)
    while i < n:
        c = text[i]
        if c == "/" and i + 1 < n and text[i + 1] == "/":
            i += 2
            while i < n and text[i] != "\n":
                out.append(" ")
                i += 1
            continue
        if c == "/" and i + 1 < n and text[i + 1] == "*":
            depth = 1
            i += 2
            out.append("  ")
            while i < n and depth > 0:
                if text.startswith("/*", i):
                    depth += 1
                    out.append("  ")
                    i += 2
                    continue
                if text.startswith("*/", i):
                    depth -= 1
                    out.append("  ")
                    i += 2
                    continue
                out.append("\n" if text[i] == "\n" else " ")
                i += 1
            continue
        if c in "'\"":
            triple = text.startswith(c * 3, i)
            quote = c * 3 if triple else c
            raw = i > 0 and text[i - 1] in "rR" and (
                i < 2 or not (text[i - 2].isalnum() or text[i - 2] == "_")
            )
            out.append(quote)
            i += len(quote)
            while i < n:
                if not raw and text[i] == "\\":
                    out.append(text[i])
                    i += 1
                    if i < n:
                        out.append(text[i])
                        i += 1
                    continue
                if text.startswith(quote, i):
                    out.append(quote)
                    i += len(quote)
                    break
                out.append(text[i])
                i += 1
            continue
        out.append(c)
        i += 1
    return "".join(out)


def directive_targets(text: str) -> list[tuple[int, str]]:
    """返回 (行号, URI) —— 一行指令里的每个字符串 URI 都算。"""
    code = strip_dart_comments(text)
    targets: list[tuple[int, str]] = []
    for m in DIRECTIVE_RE.finditer(code):
        line = code.count("\n", 0, m.start()) + 1
        for sm in STRING_RE.finditer(m.group(1)):
            uri = sm.group(1) if sm.group(1) is not None else sm.group(2)
            if uri is not None:
                targets.append((line, uri))
    return targets


def dart_files_under(directory: Path) -> list[Path]:
    if not directory.is_dir():
        return []
    files: list[Path] = []
    for path in directory.rglob("*.dart"):
        rel_parts = path.relative_to(directory).parts
        if any(part in SKIP_DIRS for part in rel_parts):
            continue
        files.append(path)
    return sorted(files)


def app_package_names(root: Path) -> dict[str, str]:
    """apps/*/pubspec.yaml 的包名 → app 目录名。"""
    names: dict[str, str] = {}
    apps = root / "apps"
    if not apps.is_dir():
        return names
    for pubspec in sorted(apps.glob("*/pubspec.yaml")):
        m = re.search(
            r"^name:\s*([A-Za-z0-9_]+)",
            pubspec.read_text(encoding="utf-8"),
            re.MULTILINE,
        )
        if m:
            names[m.group(1)] = pubspec.parent.name
    return names


def check_app_imports(root: Path, problems: list[str]) -> int:
    """规则 1：apps/* 只能 import 底座公开入口。返回扫描的文件数。"""
    apps = root / "apps"
    scanned = 0
    if not apps.is_dir():
        return scanned
    for app_dir in sorted(p for p in apps.iterdir() if p.is_dir()):
        for dart in dart_files_under(app_dir):
            scanned += 1
            rel = dart.relative_to(root).as_posix()
            text = dart.read_text(encoding="utf-8")
            for line, uri in directive_targets(text):
                if uri.startswith("package:"):
                    rest = uri[len("package:") :]
                    pkg, _, path = rest.partition("/")
                    entries = BASE_PUBLIC_ENTRIES.get(pkg)
                    if entries is None:
                        continue
                    if path not in entries:
                        allowed = " / ".join(sorted(entries))
                        problems.append(
                            f"{rel}:{line} 应用层导入了底座内部文件 {uri}"
                            f"（只能从公开入口导入：{allowed}）"
                        )
                elif not uri.startswith(("dart:", "http:", "https:", "data:")):
                    resolved = posixpath.normpath(
                        posixpath.join(posixpath.dirname(rel), uri)
                    )
                    if any(
                        resolved == base or resolved.startswith(base + "/")
                        for base in BASE_DIRS
                    ):
                        problems.append(
                            f"{rel}:{line} 应用层用相对路径 {uri} 直接导入了底座目录"
                            f"（请改用 package: 公开入口）"
                        )
    return scanned


def check_base_words(root: Path, problems: list[str]) -> tuple[int, set[tuple[str, int]]]:
    """规则 2：底座 lib 源码不得出现具体 app 名或业务词。返回 (扫描文件数, 用到的豁免)。"""
    scanned = 0
    used_exemptions: set[tuple[str, int]] = set()
    rules: list[tuple[str, str, re.Pattern[str]]] = [
        *[("app-name", label, pattern) for label, pattern in APP_NAME_PATTERNS],
        *[("business-word", label, pattern) for label, pattern in BUSINESS_WORD_PATTERNS],
    ]
    for base in BASE_DIRS:
        for dart in dart_files_under(root / base / "lib"):
            scanned += 1
            rel = dart.relative_to(root).as_posix()
            code = strip_dart_comments(dart.read_text(encoding="utf-8"))
            for line_no, line in enumerate(code.splitlines(), 1):
                for rule, label, pattern in rules:
                    if not pattern.search(line):
                        continue
                    if is_exempted(rel, line, rule):
                        used_exemptions.add((rel, line_no))
                        continue
                    problems.append(
                        f"{rel}:{line_no} 底座源码里出现了 {label}：{line.strip()[:80]}"
                    )
    return scanned, used_exemptions


def is_exempted(rel: str, line: str, rule: str) -> bool:
    for ex in EXEMPTIONS:
        if ex["rule"] != rule or ex["file"] != rel:
            continue
        pattern = ex["line_pattern"]
        if isinstance(pattern, re.Pattern) and pattern.search(line):
            return True
    return False


def check_base_reverse_deps(root: Path, problems: list[str]) -> int:
    """规则 3：底座（lib + test + pubspec）不得反向依赖 apps/*。返回扫描文件数。"""
    app_names = app_package_names(root)
    scanned = 0
    for base in BASE_DIRS:
        pkg_dir = root / base
        pubspec = pkg_dir / "pubspec.yaml"
        if pubspec.is_file():
            scanned += 1
            text = pubspec.read_text(encoding="utf-8")
            for m in re.finditer(r"^\s*path:\s*['\"]?([^'\"\s#]+)", text, re.MULTILINE):
                target = m.group(1)
                resolved = (pkg_dir / target).resolve()
                try:
                    rel_target = resolved.relative_to(root.resolve()).as_posix()
                except ValueError:
                    rel_target = resolved.as_posix()
                if rel_target == "apps" or rel_target.startswith("apps/"):
                    problems.append(
                        f"{pubspec.relative_to(root).as_posix()} 的 path 依赖指向了 app：{target}"
                    )
        for dart in dart_files_under(pkg_dir):
            scanned += 1
            rel = dart.relative_to(root).as_posix()
            text = dart.read_text(encoding="utf-8")
            for line, uri in directive_targets(text):
                if uri.startswith("package:"):
                    pkg = uri[len("package:") :].split("/", 1)[0]
                    if pkg in app_names:
                        problems.append(
                            f"{rel}:{line} 底座反向依赖了 app 包 {pkg}（{uri}）"
                        )
                elif not uri.startswith(("dart:", "http:", "https:", "data:")):
                    resolved = posixpath.normpath(
                        posixpath.join(posixpath.dirname(rel), uri)
                    )
                    if resolved == "apps" or resolved.startswith("apps/"):
                        problems.append(
                            f"{rel}:{line} 底座用相对路径 {uri} 反向依赖了 apps/"
                        )
    return scanned


# ── UI 范式源码门禁（规则 5–7）──────────────────────────────────────
# R5 Material 原语必须走 kit_ui 封装；页面里确实要直接用时，同一行或上一行必须写
#    `// ui:allow-raw: <理由>`（理由必填；无理由的标记不算豁免）。
# R6 整页底色只许既定 token：Colors.transparent / tokens.extras.background /
#    tokens.colorScheme.surface（或 null）；不许写死 Color(...) / 其它 Colors.*。
# R7 已删除 token 不许复活：Mono / Notion / MacOS 三套预设及其常量已移除，
#    代码里再出现即失败（注释不算）。

RAW_ALLOW_RE = re.compile(r"//\s*ui:allow-raw\b(.*)$")

MATERIAL_PRIMITIVE_PATTERNS: list[tuple[str, re.Pattern[str]]] = [
    ("FilledButton", re.compile(r"(?<![A-Za-z0-9_])FilledButton(?:\.\w+)?\s*\(")),
    ("ElevatedButton", re.compile(r"(?<![A-Za-z0-9_])ElevatedButton(?:\.\w+)?\s*\(")),
    ("OutlinedButton", re.compile(r"(?<![A-Za-z0-9_])OutlinedButton(?:\.\w+)?\s*\(")),
    ("TextButton", re.compile(r"(?<![A-Za-z0-9_])TextButton(?:\.\w+)?\s*\(")),
    ("Card", re.compile(r"(?<![A-Za-z0-9_])Card\s*\(")),
    ("TextField", re.compile(r"(?<![A-Za-z0-9_])TextField\s*\(")),
    ("TextFormField", re.compile(r"(?<![A-Za-z0-9_])TextFormField\s*\(")),
    ("AlertDialog", re.compile(r"(?<![A-Za-z0-9_])AlertDialog\s*\(")),
    ("Dialog", re.compile(r"(?<![A-Za-z0-9_])Dialog\s*\(")),
    ("DropdownButton", re.compile(r"(?<![A-Za-z0-9_])DropdownButton(?:FormField)?\s*\(")),
    ("AppBar", re.compile(r"(?<![A-Za-z0-9_])AppBar\s*\(")),
    ("LinearProgressIndicator", re.compile(r"(?<![A-Za-z0-9_])LinearProgressIndicator\s*\(")),
    ("CircularProgressIndicator", re.compile(r"(?<![A-Za-z0-9_])CircularProgressIndicator\s*\(")),
    ("SnackBar", re.compile(r"(?<![A-Za-z0-9_])SnackBar\s*\(")),
    ("ScaffoldMessenger", re.compile(r"(?<![A-Za-z0-9_])ScaffoldMessenger\s*\.")),
    ("showSnackBar", re.compile(r"(?<![A-Za-z0-9_])showSnackBar\s*\(")),
    ("ListTile", re.compile(r"(?<![A-Za-z0-9_])ListTile\s*\(")),
    ("Switch", re.compile(r"(?<![A-Za-z0-9_])Switch(?:ListTile)?\s*\(")),
    ("Checkbox", re.compile(r"(?<![A-Za-z0-9_])Checkbox(?:ListTile)?\s*\(")),
    ("Radio", re.compile(r"(?<![A-Za-z0-9_])Radio(?:ListTile)?\s*\(")),
    ("Slider", re.compile(r"(?<![A-Za-z0-9_])Slider\s*\(")),
    ("PopupMenuButton", re.compile(r"(?<![A-Za-z0-9_])PopupMenuButton(?:<[^>\n]*>)?\s*\(")),
    ("PopupMenuItem", re.compile(r"(?<![A-Za-z0-9_])PopupMenu(?:Item|Divider)\b")),
    ("CheckedPopupMenuItem", re.compile(r"(?<![A-Za-z0-9_])CheckedPopupMenuItem\b")),
    ("FloatingActionButton", re.compile(r"(?<![A-Za-z0-9_])FloatingActionButton(?:\.\w+)?\s*\(")),
    ("ChoiceChip", re.compile(r"(?<![A-Za-z0-9_])ChoiceChip\s*\(")),
    (
        "showDialog",
        re.compile(r"(?<![A-Za-z0-9_])showDialog(?:<[^>\n]*>)?\s*\("),
    ),
    ("showTimePicker", re.compile(r"(?<![A-Za-z0-9_])showTimePicker\s*\(")),
    ("showDatePicker", re.compile(r"(?<![A-Za-z0-9_])showDatePicker\s*\(")),
    ("showModalBottomSheet", re.compile(r"(?<![A-Za-z0-9_])showModalBottomSheet\s*\(")),
]

PAGE_WIDGETS = (
    "Scaffold",
    "KitListScreen",
    "KitFormScreen",
    "SettingsScreen",
    "KitAdaptiveShell",
)
ALLOWED_PAGE_BG_TOKENS = {
    "Colors.transparent",
    "tokens.extras.background",
    "tokens.colorScheme.surface",
}
BG_TOKEN_REF_RE = re.compile(
    r"\b(?:Colors|Ios26Colors)\.[A-Za-z0-9_]+"
    r"|\bColor(?:\.[A-Za-z0-9_]+)?\s*\("
    r"|\b(?:ui\.)?tokens\.[A-Za-z0-9_.]+"
)

DELETED_TOKEN_PATTERNS: list[tuple[str, re.Pattern[str]]] = [
    ("已删除 token「Mono」", re.compile(r"(?<![A-Za-z0-9_])Mono(?![A-Za-z0-9_])")),
    ("已删除 token「Notion」", re.compile(r"(?<![A-Za-z0-9_])Notion(?![A-Za-z0-9_])")),
    ("已删除 token「MacOS」", re.compile(r"(?<![A-Za-z0-9_])MacOS(?![A-Za-z0-9_])")),
    ("已删除 token「monoThemeTokens」", re.compile(r"\bmonoThemeTokens\b")),
    ("已删除 token「notionThemeTokens」", re.compile(r"\bnotionThemeTokens\b")),
    ("已删除 token「macOSThemeTokens」", re.compile(r"\bmacOSThemeTokens\b")),
    ("已删除 token「notionTextTheme」", re.compile(r"\bnotionTextTheme\b")),
    ("已删除 token「macOSTextTheme」", re.compile(r"\bmacOSTextTheme\b")),
    (
        "已删除扩展色板（Notion/MacOS Extended）",
        re.compile(r"\b(?:Notion|MacOS)\w*Extended\b"),
    ),
    (
        "已删除主题风格 ThemeStyle.mono/notion/macOS",
        re.compile(r"\bThemeStyle\s*\.\s*(?:mono|notion|macOS)\b"),
    ),
    (
        "已删除圆角/间距预设（KitShapes.notion/macOS、KitSpacing.mono/notion/macOS）",
        re.compile(
            r"\bKitShapes\s*\.\s*(?:notion|macOS)\b"
            r"|\bKitSpacing\s*\.\s*(?:mono|notion|macOS)\b"
        ),
    ),
]


def _raw_allow_status(raw_lines: list[str], idx: int) -> tuple[bool, bool]:
    """返回 (是否允许, 标记是否缺理由)。标记可写在同一行、上一行或下一行（格式化会换行）。"""
    for i in (idx, idx - 1, idx + 1):
        if 0 <= i < len(raw_lines):
            m = RAW_ALLOW_RE.search(raw_lines[i])
            if m:
                reason = m.group(1).lstrip(":： \t").strip()
                return (bool(reason), not bool(reason))
    return (False, False)


def check_app_material_primitives(root: Path, problems: list[str]) -> int:
    """规则 5：apps/*/lib 不直接使用 Material 原语；确需使用须标 `// ui:allow-raw: 理由`。"""
    scanned = 0
    apps = root / "apps"
    if not apps.is_dir():
        return scanned
    for app_dir in sorted(p for p in apps.iterdir() if p.is_dir()):
        for dart in dart_files_under(app_dir / "lib"):
            scanned += 1
            rel = dart.relative_to(root).as_posix()
            raw_text = dart.read_text(encoding="utf-8")
            raw_lines = raw_text.splitlines()
            code_lines = strip_dart_comments(raw_text).splitlines()
            for idx, line in enumerate(code_lines):
                hits = [label for label, pat in MATERIAL_PRIMITIVE_PATTERNS if pat.search(line)]
                if not hits:
                    continue
                allowed, missing_reason = _raw_allow_status(raw_lines, idx)
                if allowed:
                    continue
                reason_hint = (
                    "`// ui:allow-raw` 必须写明理由"
                    if missing_reason
                    else "请改用 kit_ui 封装，或加 `// ui:allow-raw: 理由` 并同步 docs/LAYER-GUARD.md"
                )
                problems.append(
                    f"{rel}:{idx + 1} [ui-material-primitive] 直接使用 Material 原语"
                    f" {'/'.join(hits)}：{reason_hint}"
                )
    return scanned


RAW_ICON_PATTERNS: list[tuple[str, re.Pattern[str]]] = [
    (
        "IconData 构造",
        re.compile(r"(?<![A-Za-z0-9_])IconData\s*\("),
    ),
]

# 表面颜色表达式里「明显绕过 token」的写法：直接 Color(...) 或 Colors.xxx（transparent 除外）。
RAW_SURFACE_COLOR_RE = re.compile(
    r"(?<![A-Za-z0-9_])Color\s*(?:\.\s*[A-Za-z0-9_]+\s*)?\("
    r"|(?<![A-Za-z0-9_])Colors\s*\.\s*(?!transparent\b)[A-Za-z0-9_]+"
)
RAW_SURFACE_WIDGETS = ("Container", "ColoredBox", "Material", "DecoratedBox", "BoxDecoration")


def check_app_raw_icons(root: Path, problems: list[str]) -> int:
    """规则 8：apps/*/lib 不得自画图标（构造 IconData）；只选 KitSymbols / themedIcon。

    豁免：同一行 / 上一行 / 下一行写 `// ui:allow-raw: <理由>`。
    """
    scanned = 0
    apps = root / "apps"
    if not apps.is_dir():
        return scanned
    for app_dir in sorted(p for p in apps.iterdir() if p.is_dir()):
        for dart in dart_files_under(app_dir / "lib"):
            scanned += 1
            rel = dart.relative_to(root).as_posix()
            raw_text = dart.read_text(encoding="utf-8")
            raw_lines = raw_text.splitlines()
            code_lines = strip_dart_comments(raw_text).splitlines()
            for idx, line in enumerate(code_lines):
                hits = [label for label, pat in RAW_ICON_PATTERNS if pat.search(line)]
                if not hits:
                    continue
                allowed, _ = _raw_allow_status(raw_lines, idx)
                if allowed:
                    continue
                problems.append(
                    f"{rel}:{idx + 1} [ui-raw-icon] 应用层自画图标 {'/'.join(hits)}："
                    "请从 kit_ui 的 KitSymbols / KitIcon / themedIcon 选名，"
                    "确需例外写 `// ui:allow-raw: 理由`"
                )
    return scanned


def check_app_raw_surfaces(root: Path, problems: list[str]) -> tuple[int, int]:
    """规则 9：apps/*/lib 不得自调表面颜色（Container/Material/BoxDecoration 等 color:）。

    只拦表达式里直接出现 `Color(...)` / `Colors.xxx`（`Colors.transparent` 放行）
    的写法；读 `tokens.*` / `scheme.*` / `Theme.of(...)` 派生色不算违规。
    豁免同 R5：同一行 / 上一行 / 下一行 `// ui:allow-raw: <理由>`。
    返回 (扫描文件数, 扫到的颜色参数数)。
    """
    scanned = 0
    args_seen = 0
    apps = root / "apps"
    if not apps.is_dir():
        return scanned, args_seen
    for app_dir in sorted(p for p in apps.iterdir() if p.is_dir()):
        for dart in dart_files_under(app_dir / "lib"):
            scanned += 1
            rel = dart.relative_to(root).as_posix()
            raw_text = dart.read_text(encoding="utf-8")
            raw_lines = raw_text.splitlines()
            code = strip_dart_comments(raw_text)
            for start, _arg_start, args in _iter_widget_calls(code, RAW_SURFACE_WIDGETS):
                expr = _find_named_arg(args, "color")
                if expr is None:
                    continue
                args_seen += 1
                stripped = expr.strip()
                if (
                    stripped in {"null", "Colors.transparent", "widget.backgroundColor"}
                    or stripped.startswith("widget.")
                ):
                    continue
                if not RAW_SURFACE_COLOR_RE.search(expr):
                    continue
                line = code.count("\n", 0, start)
                # 标记可写在同一行、上一行或下一行（与 R5 相同）。
                allowed, missing_reason = _raw_allow_status(raw_lines, line)
                if allowed:
                    continue
                hint = (
                    "`// ui:allow-raw` 必须写明理由"
                    if missing_reason
                    else "请改用 tokens.ios26Surfaces / SurfacePanel / GroupedSection / "
                    "GlassFloatingBar 等底座表面组件"
                )
                problems.append(
                    f"{rel}:{line + 1} [ui-raw-surface] 应用层自调表面颜色"
                    f"（{stripped[:60]}）：{hint}"
                )
    return scanned, args_seen


def _iter_widget_calls(text: str, names: tuple[str, ...]):
    """产出 (start, 参数起点, 参数文本)，按括号配平截取调用参数。"""
    pat = re.compile(
        r"(?<![A-Za-z0-9_])(" + "|".join(names) + r")(?:\s*<[^>\n]*>)?\s*\("
    )
    n = len(text)
    for m in pat.finditer(text):
        i = m.end() - 1  # '('
        depth = 0
        j = i
        in_str: str | None = None
        while j < n:
            c = text[j]
            if in_str:
                if c == "\\":
                    j += 2
                    continue
                if c == in_str:
                    in_str = None
                j += 1
                continue
            if c in "'\"":
                in_str = c
                j += 1
                continue
            if c in "([{":
                depth += 1
            elif c in ")]}":
                depth -= 1
                if depth == 0:
                    break
            j += 1
        yield m.start(), i + 1, text[i + 1 : j]


def _find_named_arg(args: str, argname: str) -> str | None:
    """在调用参数顶层找 `name: <expr>`，返回表达式（到顶层逗号/结尾）。"""
    pat = re.compile(r"(?<![A-Za-z0-9_])" + re.escape(argname) + r"\s*:")
    n = len(args)
    depth = 0
    in_str: str | None = None
    j = 0
    while j < n:
        c = args[j]
        if in_str:
            if c == "\\":
                j += 2
                continue
            if c == in_str:
                in_str = None
            j += 1
            continue
        if c in "'\"":
            in_str = c
            j += 1
            continue
        if depth == 0:
            m = pat.match(args, j)
            if m:
                k = m.end()
                edepth = 0
                instr: str | None = None
                start = k
                while k < n:
                    ch = args[k]
                    if instr:
                        if ch == "\\":
                            k += 2
                            continue
                        if ch == instr:
                            instr = None
                        k += 1
                        continue
                    if ch in "'\"":
                        instr = ch
                        k += 1
                        continue
                    if ch in "([{":
                        edepth += 1
                    elif ch in ")]}":
                        edepth -= 1
                    elif ch == "," and edepth == 0:
                        break
                    k += 1
                return args[start:k].strip()
        if c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
        j += 1
    return None


def _validate_page_bg(expr: str) -> str | None:
    stripped = expr.strip()
    # 底座页面组件把调用方传入的底色原样透传给 Scaffold：不算写死颜色。
    if stripped in {"null", "widget.backgroundColor", "backgroundColor"}:
        return None
    refs = [m.group(0) for m in BG_TOKEN_REF_RE.finditer(expr)]
    if not refs:
        return f"整页底色只许既定 token：{stripped[:60]}"
    for ref in refs:
        normalized = ref[3:] if ref.startswith("ui.") else ref
        if normalized.startswith(("Color(", "Color.")):
            return f"整页底色不许直接构造 Color：{ref}"
        if normalized.startswith("Ios26Colors."):
            return f"整页底色不许写死系统色：{ref}"
        if normalized.startswith("Colors.") and normalized != "Colors.transparent":
            return f"整页底色不许用 {normalized}（只许 Colors.transparent）"
        if normalized.startswith("tokens.") and normalized not in ALLOWED_PAGE_BG_TOKENS:
            return (
                f"整页底色只许既定 token（{normalized} 不在白名单："
                f"{', '.join(sorted(ALLOWED_PAGE_BG_TOKENS))}）"
            )
    return None


def check_page_backgrounds(root: Path, problems: list[str]) -> tuple[int, int]:
    """规则 6：整页底色只许既定 token。返回 (扫描文件数, 扫描到的底色参数数)。"""
    scanned = 0
    args_seen = 0
    targets: list[tuple[Path, bool]] = []
    for base in BASE_DIRS:
        for dart in dart_files_under(root / base / "lib"):
            targets.append((dart, False))
    apps = root / "apps"
    if apps.is_dir():
        for app_dir in sorted(p for p in apps.iterdir() if p.is_dir()):
            for dart in dart_files_under(app_dir / "lib"):
                targets.append((dart, True))
    for dart, is_app in targets:
        scanned += 1
        rel = dart.relative_to(root).as_posix()
        code = strip_dart_comments(dart.read_text(encoding="utf-8"))
        for start, _arg_start, args in _iter_widget_calls(code, PAGE_WIDGETS):
            expr = _find_named_arg(args, "backgroundColor")
            if expr is None:
                continue
            args_seen += 1
            err = _validate_page_bg(expr)
            if err:
                line = code.count("\n", 0, start) + 1
                problems.append(f"{rel}:{line} [ui-page-background] {err}")
        if is_app:
            for start, _arg_start, args in _iter_widget_calls(code, ("ColoredBox",)):
                expr = _find_named_arg(args, "color")
                if expr is None:
                    continue
                args_seen += 1
                err = _validate_page_bg(expr)
                if err:
                    line = code.count("\n", 0, start) + 1
                    problems.append(f"{rel}:{line} [ui-page-background] {err}")
    return scanned, args_seen


def check_deleted_tokens(root: Path, problems: list[str]) -> int:
    """规则 7：已删除的主题 token / 预设不许复活（注释不算）。返回扫描文件数。"""
    scanned = 0
    targets: list[Path] = []
    for base in BASE_DIRS:
        targets.extend(dart_files_under(root / base / "lib"))
    apps = root / "apps"
    if apps.is_dir():
        for app_dir in sorted(p for p in apps.iterdir() if p.is_dir()):
            targets.extend(dart_files_under(app_dir / "lib"))
    for dart in targets:
        scanned += 1
        rel = dart.relative_to(root).as_posix()
        code = strip_dart_comments(dart.read_text(encoding="utf-8"))
        for line_no, line in enumerate(code.splitlines(), 1):
            for label, pat in DELETED_TOKEN_PATTERNS:
                if pat.search(line):
                    problems.append(
                        f"{rel}:{line_no} [token-no-revive] {label}：{line.strip()[:80]}"
                    )
    return scanned


# ── 文案门禁（规则 10）──────────────────────────────────────────────
# R10 应用层（apps/*/lib）界面代码不得硬编码中文文案：文案走 app 自己的
#     AppStrings 类族（docs/I18N.md）。注释不算；日志 / 断言 / 异常信息
#     （开发期文本）不算；测试数据放 test/ 或标 `// i18n:allow: 理由`。
#     存量按文件登记 scripts/checks/i18n-guard-whitelist.tsv，可带 `max=N`
#     冻结基线行数：超过基线（新增硬编码）即失败，迁移后删行。
I18N_RULE_ID = "hardcoded-zh"
I18N_WHITELIST_FILE = "scripts/checks/i18n-guard-whitelist.tsv"
CJK_RE = re.compile("[\\u3400-\\u4dbf\\u4e00-\\u9fff]")
I18N_ALLOW_RE = re.compile(r"//\s*i18n:allow(?:\s*[:：]\s*(.*))?")

# 开发期文本：日志 / 断言 / 异常构造函数。字符串字面量往前找到最近语句边界，
# 前缀命中这些调用就视为不进界面的文本。
DEV_TEXT_CALL_RE = re.compile(
    r"(?<![A-Za-z0-9_])(?:"
    r"KitLog\s*\.\s*[A-Za-z_]+|debugPrint|print|developer\s*\.\s*log|"
    r"assert|[A-Za-z_][A-Za-z0-9_]*(?:Exception|Error)"
    r")\s*(?:\.\s*[A-Za-z_]+\s*)?\("
)


def dart_string_literals(text: str) -> list[tuple[int, int, str]]:
    """产出所有字符串字面量的 (起始下标, 起始行号, 内容)；跳过 // 与 /* */ 注释。

    处理 raw 字符串（r'...'）、三引号多行字符串、转义和 `${...}` 插值，
    保证字符串里的 `//` 不被当注释、插值里的嵌套引号不提前截断。
    """
    newlines = [i for i, ch in enumerate(text) if ch == "\n"]

    def line_of(index: int) -> int:
        return bisect.bisect_right(newlines, index) + 1

    out: list[tuple[int, int, str]] = []
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if c == "/" and i + 1 < n and text[i + 1] == "/":
            nl = text.find("\n", i)
            i = n if nl < 0 else nl
            continue
        if c == "/" and i + 1 < n and text[i + 1] == "*":
            depth, i = 1, i + 2
            while i < n and depth > 0:
                if text.startswith("/*", i):
                    depth += 1
                    i += 2
                elif text.startswith("*/", i):
                    depth -= 1
                    i += 2
                else:
                    i += 1
            continue
        if c in "'\"":
            start = i
            raw = (
                i > 0
                and text[i - 1] in "rR"
                and (i < 2 or not (text[i - 2].isalnum() or text[i - 2] == "_"))
            )
            triple = text.startswith(c * 3, i)
            quote = c * 3 if triple else c
            i += len(quote)
            content_start = i
            while i < n:
                if not raw and text[i] == "\\":
                    i += 2
                    continue
                if not raw and text.startswith("${", i):
                    i = _skip_interpolation(text, i + 2)
                    continue
                if text.startswith(quote, i):
                    out.append((start, line_of(start), text[content_start:i]))
                    i += len(quote)
                    break
                i += 1
            continue
        i += 1
    return out


def _skip_interpolation(text: str, i: int) -> int:
    """跳过 `${ ... }` 插值表达式（含嵌套花括号与嵌套字符串）。"""
    n, depth = len(text), 1
    while i < n and depth > 0:
        c = text[i]
        if c in "'\"":
            triple = text.startswith(c * 3, i)
            quote = c * 3 if triple else c
            i += len(quote)
            while i < n:
                if text[i] == "\\":
                    i += 2
                    continue
                if text.startswith(quote, i):
                    i += len(quote)
                    break
                i += 1
            continue
        if c == "{":
            depth += 1
        elif c == "}":
            depth -= 1
        i += 1
    return i


def _statement_prefix(text: str, index: int) -> str:
    """从字符串字面量位置往前找到最近的 ; { } 语句边界，返回前面的代码前缀。"""
    j = index - 1
    while j >= 0 and text[j] not in ";{}":
        j -= 1
    return text[j + 1 : index]


def _i18n_allow_status(raw_lines: list[str], idx: int) -> tuple[bool, bool]:
    """返回 (是否允许, 标记是否缺理由)。标记写在同一行 / 上一行 / 下一行。"""
    for i in (idx, idx - 1, idx + 1):
        if 0 <= i < len(raw_lines):
            m = I18N_ALLOW_RE.search(raw_lines[i])
            if m:
                reason = (m.group(1) or "").lstrip(":： \t").strip()
                return (bool(reason), not bool(reason))
    return (False, False)


def collect_hardcoded_hits(
    root: Path,
) -> tuple[dict[str, dict[int, str]], dict[str, set[int]]]:
    """扫 apps/*/lib：返回 ({相对路径: {行号: 片段}}, {相对路径: {缺理由的 i18n:allow 行}})。"""
    hits: dict[str, dict[int, str]] = {}
    missing_markers: dict[str, set[int]] = {}
    apps = root / "apps"
    if not apps.is_dir():
        return hits, missing_markers
    for app_dir in sorted(p for p in apps.iterdir() if p.is_dir()):
        for dart in dart_files_under(app_dir / "lib"):
            # app strings 定义文件本身就是翻译数据（约定放 lib/i18n/），不算硬编码。
            if "i18n" in dart.relative_to(app_dir / "lib").parts[:-1]:
                continue
            rel = dart.relative_to(root).as_posix()
            raw_text = dart.read_text(encoding="utf-8")
            raw_lines = raw_text.splitlines()
            file_hits: dict[int, str] = {}
            for start, line_no, content in dart_string_literals(raw_text):
                if not CJK_RE.search(content):
                    continue
                if DEV_TEXT_CALL_RE.search(_statement_prefix(raw_text, start)):
                    continue
                allowed, missing = _i18n_allow_status(raw_lines, line_no - 1)
                if allowed:
                    continue
                if missing:
                    missing_markers.setdefault(rel, set()).add(line_no)
                snippet = " ".join(content.split())[:60]
                file_hits.setdefault(line_no, snippet)
            if file_hits:
                hits[rel] = file_hits
    return hits, missing_markers


def load_i18n_whitelist(
    root: Path, problems: list[str]
) -> dict[str, tuple[set[str], int | None, str]]:
    """读 `路径<TAB>规则id<TAB>理由[<TAB>max=N]` 白名单；缺理由 / 未知规则算违规。"""
    path = root / I18N_WHITELIST_FILE
    entries: dict[str, tuple[set[str], int | None, str]] = {}
    if not path.is_file():
        return entries
    known_rules = {I18N_RULE_ID}
    for line_no, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        parts = raw.rstrip("\n").split("\t")
        if (
            len(parts) < 3
            or not parts[0].strip()
            or not parts[1].strip()
            or not parts[2].strip()
        ):
            problems.append(
                f"{I18N_WHITELIST_FILE}:{line_no} 白名单格式应为："
                "路径<TAB>规则id<TAB>理由[<TAB>max=存量行数]（理由必填）"
            )
            continue
        rel = parts[0].strip()
        rules_raw = parts[1].strip()
        reason = parts[2].strip()
        rules = (
            set(known_rules)
            if rules_raw == "*"
            else {r.strip() for r in rules_raw.split(",") if r.strip()}
        )
        unknown = sorted(rules - known_rules)
        if unknown:
            problems.append(
                f"{I18N_WHITELIST_FILE}:{line_no} 未知规则 id：{', '.join(unknown)}"
            )
            continue
        max_count: int | None = None
        extra_bad = False
        for extra in parts[3:]:
            token = extra.strip()
            if not token:
                continue
            m = re.fullmatch(r"max=(\d+)", token)
            if m:
                max_count = int(m.group(1))
            else:
                extra_bad = True
        if extra_bad:
            problems.append(
                f"{I18N_WHITELIST_FILE}:{line_no} 第四列只支持 max=N（存量行数上限）"
            )
            continue
        entries[rel] = (rules, max_count, reason)
    return entries


def check_app_hardcoded_strings(
    root: Path, problems: list[str]
) -> tuple[int, int, int]:
    """规则 10：apps/*/lib 界面代码不得硬编码中文文案。

    返回 (扫描文件数, 白名单命中文件数, 检测到的命中行数)。
    白名单条目可带 `max=N` 冻结存量基线：当前命中行数超过 N 即失败（迁移后删行）。
    """
    apps = root / "apps"
    if not apps.is_dir():
        return 0, 0, 0
    whitelist = load_i18n_whitelist(root, problems)
    hits, missing_markers = collect_hardcoded_hits(root)
    scanned = 0
    whitelisted = 0
    total = 0
    for app_dir in sorted(p for p in apps.iterdir() if p.is_dir()):
        for dart in dart_files_under(app_dir / "lib"):
            scanned += 1
            rel = dart.relative_to(root).as_posix()
            file_hits = hits.get(rel, {})
            total += len(file_hits)
            allowed_rules, max_count, _reason = whitelist.get(rel, (set(), None, ""))
            if allowed_rules:
                whitelisted += 1
            if I18N_RULE_ID not in allowed_rules:
                for line_no in sorted(file_hits):
                    if line_no in missing_markers.get(rel, set()):
                        hint = "`// i18n:allow` 必须写明理由"
                    else:
                        hint = "界面文案改走 app strings（docs/I18N.md）"
                    problems.append(
                        f"{rel}:{line_no} [{I18N_RULE_ID}] 应用层硬编码中文文案："
                        f"{file_hits[line_no]}（{hint}）"
                    )
                continue
            if max_count is None:
                continue
            if len(file_hits) > max_count:
                for line_no in sorted(file_hits):
                    problems.append(
                        f"{rel}:{line_no} [{I18N_RULE_ID}] 硬编码中文超过存量基线"
                        f"（max={max_count}，当前 {len(file_hits)}）：{file_hits[line_no]}"
                        "（新文案改走 app strings；迁移后删白名单行）"
                    )
    return scanned, whitelisted, total


SHELL_RULE_ID = "shell-missing-navigation"
SHELL_GUARD_MODES = ("warn", "error", "off")
THEME_SHELL_USE_RE = re.compile(r"(?<![A-Za-z0-9_])KitAppShell\s*\(")
NAV_SHELL_USE_RE = re.compile(
    r"(?<![A-Za-z0-9_])(?:KitShell|KitAdaptiveShell|KitShellRoute|KitShellNavigationView)\s*\("
)


def find_apps_missing_shell_navigation(root: Path) -> tuple[int, list[str]]:
    """规则 11：只接了主题层 KitAppShell、没接导航层的 app 提示漏接侧边栏。

    统一入口是 `KitShell(..., navigation: KitShellNavigation(...))`；旧两层入口
    `KitAppShell` + `KitAdaptiveShell` / `KitShellRoute` 仍兼容。只有在整个 app 的
    `lib/` 里用了 `KitAppShell(` 却找不到任何一个导航层入口时才提示 —— 漏接侧边栏
    最典型的原因就是「只声明了主题外壳，忘了导航外壳」，这正是统一入口要消灭的坑。
    """
    apps = root / "apps"
    if not apps.is_dir():
        return 0, []
    scanned = 0
    issues: list[str] = []
    for app_dir in sorted(p for p in apps.iterdir() if p.is_dir()):
        scanned += 1
        uses_theme = False
        uses_nav = False
        for dart in dart_files_under(app_dir / "lib"):
            code = strip_dart_comments(dart.read_text(encoding="utf-8"))
            if THEME_SHELL_USE_RE.search(code):
                uses_theme = True
            if NAV_SHELL_USE_RE.search(code):
                uses_nav = True
        if uses_theme and not uses_nav:
            issues.append(
                f"apps/{app_dir.name}: [{SHELL_RULE_ID}] 只接了主题层 KitAppShell，"
                "没接导航层（侧边栏 / 底栏会缺失）：请改用统一入口 "
                "KitShell(..., navigation: KitShellNavigation(...))，"
                "或显式挂旧导航层 KitAdaptiveShell / KitShellRoute"
            )
    return scanned, issues


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="底座与应用层的分工门禁")
    parser.add_argument(
        "--root",
        default=str(DEFAULT_ROOT),
        help="仓库根目录（默认本脚本所在仓库；可指向下游只读检查）",
    )
    parser.add_argument(
        "--i18n-inventory",
        action="store_true",
        help="只输出 apps/*/lib 硬编码中文文案清单（路径<TAB>行数）后退出，用于生成迁移清单",
    )
    parser.add_argument(
        "--shell-mode",
        choices=SHELL_GUARD_MODES,
        default=None,
        help="规则 11 外壳导航接线提示级别：warn（默认，退出码仍 0）/ error（失败）/ off；"
        "也可用环境变量 LAYER_GUARD_SHELL_MODE 配置",
    )
    args = parser.parse_args(argv)
    root = Path(args.root).resolve()
    if not root.is_dir():
        print(f"  ✗ 找不到仓库根目录：{root}")
        return 2
    if args.i18n_inventory:
        hits, _missing = collect_hardcoded_hits(root)
        total = 0
        for rel in sorted(hits):
            print(f"{rel}\t{len(hits[rel])}")
            total += len(hits[rel])
        print(f"# total\t{total}")
        return 0

    problems: list[str] = []
    app_files = check_app_imports(root, problems)
    base_files, used = check_base_words(root, problems)
    reverse_files = check_base_reverse_deps(root, problems)
    theme_files, theme_whitelisted = check_app_themes(root, problems)
    material_files = check_app_material_primitives(root, problems)
    bg_files, bg_args = check_page_backgrounds(root, problems)
    token_files = check_deleted_tokens(root, problems)
    icon_files = check_app_raw_icons(root, problems)
    raw_surface_files, raw_surface_args = check_app_raw_surfaces(root, problems)
    i18n_files, i18n_whitelisted, i18n_hits = check_app_hardcoded_strings(root, problems)

    shell_mode = (
        args.shell_mode
        or os.environ.get("LAYER_GUARD_SHELL_MODE", "warn").strip().lower()
    )
    if shell_mode not in SHELL_GUARD_MODES:
        shell_mode = "warn"
    shell_scanned = 0
    shell_warnings: list[str] = []
    if shell_mode != "off":
        shell_scanned, shell_issues = find_apps_missing_shell_navigation(root)
        if shell_mode == "error":
            problems.extend(shell_issues)
        else:
            shell_warnings.extend(shell_issues)

    if problems:
        print(f"  分工门禁失败（{len(problems)} 处）：")
        for p in problems:
            print(f"    ✗ {p}")
        print("  规则与豁免说明见 docs/LAYER-GUARD.md；修规则不关门禁。")
        return 1

    print(
        f"  · 分工门禁通过：应用层 {app_files} 个文件只用公开入口；"
        f"底座 {base_files} 个源码文件无业务词；"
        f"底座 {reverse_files} 个文件与 pubspec 无反向依赖；"
        f"应用层 {theme_files} 个 lib 文件无自定义主题"
        + (f"（白名单 {theme_whitelisted} 个文件，见 {THEME_WHITELIST_FILE}）" if theme_whitelisted else "")
        + (f"（词表豁免 {len(used)} 处，见 docs/LAYER-GUARD.md）" if used else "")
        + f"；应用层 {material_files} 个 lib 文件无未豁免 Material 原语；"
        f"整页底色 {bg_args} 处均为既定 token（扫 {bg_files} 个文件）；"
        f"已删除 token 无复活（扫 {token_files} 个文件）；"
        f"应用层 {icon_files} 个 lib 文件无自画图标；"
        f"表面颜色 {raw_surface_args} 处未直写 Color/Colors（扫 {raw_surface_files} 个文件）；"
        f"硬编码中文 {i18n_hits} 行已登记/无违规（扫 {i18n_files} 个 lib 文件"
        + (
            f"，白名单 {i18n_whitelisted} 个文件，见 {I18N_WHITELIST_FILE}"
            if i18n_whitelisted
            else ""
        )
        + "）"
        + (
            f"；外壳导航接线检查 {shell_scanned} 个 app（{shell_mode}）"
            if shell_mode != "off"
            else "；外壳导航接线检查已关闭"
        )
    )
    if shell_warnings:
        print("  ⚠ 外壳导航接线提示（warn；设 LAYER_GUARD_SHELL_MODE=error 可升级为报错）：")
        for issue in shell_warnings:
            print(f"    ⚠ {issue}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
