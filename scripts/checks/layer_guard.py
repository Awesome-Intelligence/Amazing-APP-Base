#!/usr/bin/env python3
"""分工门禁 —— 底座与应用层的源码边界检查。

四条规则：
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


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="底座与应用层的分工门禁")
    parser.add_argument(
        "--root",
        default=str(DEFAULT_ROOT),
        help="仓库根目录（默认本脚本所在仓库；可指向下游只读检查）",
    )
    args = parser.parse_args(argv)
    root = Path(args.root).resolve()
    if not root.is_dir():
        print(f"  ✗ 找不到仓库根目录：{root}")
        return 2

    problems: list[str] = []
    app_files = check_app_imports(root, problems)
    base_files, used = check_base_words(root, problems)
    reverse_files = check_base_reverse_deps(root, problems)
    theme_files, theme_whitelisted = check_app_themes(root, problems)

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
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
