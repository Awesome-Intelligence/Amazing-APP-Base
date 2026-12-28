#!/usr/bin/env bash
# 分工门禁（自动发现入口）—— ci.sh verify 会跑 scripts/checks/*.sh。
# 逻辑在 scripts/checks/layer_guard.py：
#   1) 应用层（apps/*）只能用底座公开入口，不许 import package:kit/src/...
#   2) 底座源码不许出现具体 app 名/业务词
#   3) 底座不许反向依赖 apps/*
#
# 单独跑：bash scripts/checks/layer_guard.sh
# 只读检查下游：python3 scripts/checks/layer_guard.py --root /path/to/repo
set -o pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT" || exit 1

PY=""
for c in python3 python; do
  command -v "$c" >/dev/null 2>&1 && { PY="$c"; break; }
done
if [ -z "$PY" ]; then
  echo "  · 没有 python，跳过分工门禁（CI 的 verify job 有 python3）"
  exit 0
fi

exec "$PY" scripts/checks/layer_guard.py "$@"
