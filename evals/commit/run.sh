#!/usr/bin/env bash
# 遍历 scenarios × candidates，跑 lint + 机械 rubric。
# 用法：bash evals/commit/run.sh [候选根目录]
#       bash evals/commit/run.sh --selftest   # 断言 example-good 全过、example-bad 全失败
#   候选布局：<根>/<模型>/<场景id>.txt
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SELFTEST=0
if [ "${1:-}" = "--selftest" ]; then
  SELFTEST=1
  shift
fi
CAND="${1:-${ROOT}/candidates}"
if [ "$SELFTEST" -eq 1 ]; then
  CAND="${ROOT}/candidates"
  for d in example-good example-bad; do
    [ -d "$CAND/$d" ] || { echo "[selftest] 缺候选目录：$CAND/$d" >&2; exit 2; }
  done
fi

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
selftest_bad=0
for scenario in "$ROOT"/scenarios/*.md; do
  [ -f "$scenario" ] || continue
  id="$(basename "$scenario" .md)"
  for model_dir in "${model_dirs[@]}"; do
    msg="${model_dir}/${id}.txt"
    [ -f "$msg" ] || continue
    found=1
    rc=0
    python3 -I "$ROOT/score.py" --scenario "$scenario" --message "$msg" \
      --model "$(basename "$model_dir")" || rc=$?
    if [ "$SELFTEST" -eq 1 ]; then
      model="$(basename "$model_dir")"
      case "$model" in
        example-good)
          [ "$rc" -eq 0 ] || { echo "[selftest] example-good 应 PASS 却失败：$id" >&2; selftest_bad=1; }
          ;;
        example-bad)
          [ "$rc" -ne 0 ] || { echo "[selftest] example-bad 应 FAIL 却通过：$id" >&2; selftest_bad=1; }
          ;;
        *)
          echo "[selftest] 未知候选目录：$model" >&2
          selftest_bad=1
          ;;
      esac
    elif [ "$rc" -ne 0 ]; then
      failed=1
    fi
  done
done

if [ "$found" -eq 0 ]; then
  echo "没有找到候选：$CAND/<模型>/<场景id>.txt" >&2
  exit 2
fi

if [ "$SELFTEST" -eq 1 ]; then
  [ "$selftest_bad" -eq 0 ] || exit 1
  echo "[selftest] ok（example-good 全过，example-bad 全失败）"
  exit 0
fi

[ "$failed" -eq 0 ]
