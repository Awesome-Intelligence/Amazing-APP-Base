#!/usr/bin/env bash
# 单文件行数门禁 —— 源码文件超过 800 行就失败。
#
# 为什么要有这道：文件一长，review 看不全、改动互相踩、职责容易糊在一起。
# 但数据密集型文件（i18n 表、主题色板、黄金样例测试）天生就长，硬拆反而更难读 ——
# 所以存量超限文件登记在基线里，基线只减不增：
#   1. 基线之外的文件超过 800 行 → 失败（新增超限）
#   2. 基线里的文件行数变大 → 失败（存量继续膨胀）
#   3. 基线里的文件行数没变或变小 → 通过；拆分达标后把那行删掉
#
# 计数：物理行数（awk END NR），含空行和注释，末行没换行也算一行。
# 阈值、范围、例外、拆分手法见 rules/FILE-SIZE.md。
set -o pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT" || exit 1

MAX=800

# 第一方源码包。skills/ 是第三方子模块，不在此列。
SCAN_DIRS=(kit kit-agent kit-membership chat-demo apps backend)

# 基线文件：file-size-baseline.tsv + fork 自己的 file-size-baseline.<app>.tsv。
# 用临时文件摊平成「路径<TAB>行数」，避开 bash 3.2 没有关联数组的问题（macOS 自带 3.2）。
BASELINES=(scripts/checks/file-size-baseline*.tsv)
TMP="$(mktemp "${TMPDIR:-/tmp}/file-size-baseline.XXXXXX")" || exit 1
trap 'rm -f "$TMP"' EXIT

for b in "${BASELINES[@]}"; do
  [ -f "$b" ] || continue
  # 跳过注释行和空行；取路径与行数两列
  awk -F '\t' '!/^#/ && NF >= 2 { print $1 "\t" $2 }' "$b" >> "$TMP"
done

FAILED=()
STALE=()

# 逐文件统计。用 -print0 + read -d '' 兜住路径里的空格。
while IFS= read -r -d '' f; do
  n=$(awk 'END { print NR+0 }' "$f")
  [ "$n" -le "$MAX" ] && continue

  # 基线里登记的行数（空 = 没登记）
  base=$(awk -F '\t' -v p="$f" '$1 == p { print $2; exit }' "$TMP")

  if [ -z "$base" ]; then
    FAILED+=("$f：${n} 行（阈值 $MAX，未登记基线）")
  elif [ "$n" -gt "$base" ]; then
    FAILED+=("$f：从基线的 ${base} 行涨到 ${n} 行（基线只减不增）")
  fi
done < <(find "${SCAN_DIRS[@]}" -type f \
  \( -name '*.dart' -o -name '*.ts' -o -name '*.tsx' -o -name '*.js' \) \
  -not -path '*/node_modules/*' \
  -not -path '*/build/*' \
  -not -path '*/.dart_tool/*' \
  -not -path '*/dist/*' \
  -not -name '*.g.dart' \
  -not -name '*.freezed.dart' \
  -not -name '*.pb.dart' \
  -not -name '*.gen.dart' \
  -print0 2>/dev/null)

# 基线里已达标或已删除的条目 —— 提示清理，不算失败（台账只减不增）。
while IFS=$'\t' read -r p base; do
  [ -n "$p" ] || continue
  if [ ! -f "$p" ]; then
    STALE+=("$p：文件已不存在，请从基线删除这一行")
  else
    n=$(awk 'END { print NR+0 }' "$p")
    [ "$n" -le "$MAX" ] && STALE+=("$p：已降到 ${n} 行，请从基线删除这一行")
  fi
done < "$TMP"

if [ ${#STALE[@]} -gt 0 ]; then
  printf '  基线可清理（不影响通过）：\n'
  printf '    - %s\n' "${STALE[@]}"
fi

if [ ${#FAILED[@]} -gt 0 ]; then
  printf '  超过 %s 行的源码文件：\n' "$MAX"
  printf '    - %s\n' "${FAILED[@]}"
  printf '  处理：拆分（见 rules/FILE-SIZE.md），或登记到 scripts/checks/file-size-baseline*.tsv 并写明理由。\n'
  exit 1
fi

exit 0
