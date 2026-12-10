#!/usr/bin/env bash
# 遍历 scenarios × candidates，跑 lint + 机械 rubric。
# 用法：bash scaffold/quality/commit-evals/run.sh [候选根目录]
#   候选布局：<根>/<模型>/<场景id>.txt
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CAND="${1:-${ROOT}/candidates}"

if [ ! -d "$CAND" ]; then
  echo "候选目录不存在：$CAND" >&2
  echo "把每个模型生成的 message 放到 $CAND/<模型>/<场景id>.txt 再跑。" >&2
  exit 2
fi

model_dirs=()
if compgen -G "$CAND/*.txt" >/dev/null; then
  model_dirs=("$CAND")
else
  for d in "$CAND"/*/; do
    [ -d "$d" ] && model_dirs+=("$d")
  done
fi

found=0
failed=0
for scenario in "$ROOT"/scenarios/*.md; do
  [ -f "$scenario" ] || continue
  id="$(basename "$scenario" .md)"
  for model_dir in "${model_dirs[@]}"; do
    msg="${model_dir}/${id}.txt"
    [ -f "$msg" ] || continue
    found=1
    python3 -I "$ROOT/score.py" --scenario "$scenario" --message "$msg" \
      --model "$(basename "$model_dir")" || failed=1
  done
done

if [ "$found" -eq 0 ]; then
  echo "没有找到候选：$CAND/<模型>/<场景id>.txt" >&2
  exit 2
fi

[ "$failed" -eq 0 ]
