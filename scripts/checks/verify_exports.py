#!/usr/bin/env python3
"""公开入口 export 检查 —— `lib/src` 里的每个文件都要被公开入口导出，导出的路径也必须存在。

为什么需要它：Dart 的 `export` 是手动维护的清单，加了一个 `lib/src/foo.dart`
忘了写进 `kit.dart` / `kit_ui.dart` / `kit_agent.dart`，编译器不会报错 —— 下游只能
`import 'package:kit/src/...'` 绕过公开入口，等到某天重排目录就全线炸掉。
反过来，删了或改名了一个文件却没删 export，只会在别人编译到那个入口时才炸。

检查范围：
- `kit`：`kit/lib/kit.dart` + `kit/lib/kit_io.dart` + `kit/lib/kit_ui.dart` +
  `kit/lib/kit_billing.dart`（Flutter 支付适配层入口，四个入口合起来覆盖 `kit/lib/src/`）
- `kit-agent`：`kit-agent/lib/kit_agent.dart`（覆盖 `kit-agent/lib/src/`）

`export 'package:...'` 之类的包外再导出不参与文件存在性检查。

用法：python scripts/checks/verify_exports.py
退出码：0 通过，1 有对不上的地方。
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent

# 每个包：一组公开入口（同一包多个入口合起来覆盖 lib/src）。
ENTRY_GROUPS: dict[str, list[str]] = {
    "kit": [
        "lib/kit.dart",
        "lib/kit_io.dart",
        "lib/kit_ui.dart",
        "lib/kit_billing.dart",
    ],
    "kit-agent": ["lib/kit_agent.dart"],
}

EXPORT_RE = re.compile(r"^\s*export\s+['\"]([^'\"]+)['\"]", re.MULTILINE)


def src_files(pkg_dir: Path) -> set[Path]:
    src = pkg_dir / "lib" / "src"
    return {p.resolve() for p in src.rglob("*.dart")} if src.is_dir() else set()


def main() -> int:
    problems = 0
    summary: list[str] = []

    for pkg, entries in ENTRY_GROUPS.items():
        pkg_dir = ROOT / pkg
        if not pkg_dir.is_dir():
            print(f"  ✗ 找不到包目录：{pkg}/")
            problems += 1
            continue

        exported: dict[Path, str] = {}
        for entry_rel in entries:
            entry = pkg_dir / entry_rel
            if not entry.is_file():
                print(f"  ✗ 找不到公开入口：{entry.relative_to(ROOT)}")
                problems += 1
                continue

            text = entry.read_text(encoding="utf-8")
            for m in EXPORT_RE.finditer(text):
                target = m.group(1)
                if target.startswith("package:") or target.startswith("dart:"):
                    continue
                target_path = (entry.parent / target).resolve()
                rel_target = target_path.relative_to(ROOT) if target_path.is_relative_to(ROOT) else target_path
                if not target_path.is_file():
                    print(f"  ✗ {entry.relative_to(ROOT)} 导出的 {rel_target} 不存在")
                    problems += 1
                    continue
                exported.setdefault(target_path, str(entry.relative_to(ROOT)))

        sources = src_files(pkg_dir)
        unexported = sorted(sources - set(exported))
        for missing in unexported:
            print(
                f"  ✗ {missing.relative_to(ROOT)} 没有从公开入口导出"
                f"（{' / '.join(entries)} 至少一个）"
            )
            problems += 1

        summary.append(f"{pkg} {len(sources)} 个文件 / {len(entries)} 个入口")

    if problems == 0:
        print(f"  · 公开入口与 lib/src 对齐（{'，'.join(summary)}）")
        return 0
    return 1


if __name__ == "__main__":
    sys.exit(main())
