#!/usr/bin/env bash
# 遍历 scenarios × candidates，跑 lint + 机械 rubric。
# 用法：
#   bash evals/commit/run.sh [候选根目录]          # 报告模式：打印矩阵；候选 FAIL 不影响退出码
#   bash evals/commit/run.sh --check [候选根目录]  # 门禁模式：与 candidates/<模型>/expected.txt 逐条比对
#   bash evals/commit/run.sh --selftest            # 自检：example-good 全过、example-bad 全失败
#   候选布局：<根>/<模型>/<场景id>.txt；期望布局：<根>/<模型>/expected.txt
# 退出码：0 通过/报告完成；1 期望不符或自检失败；2 用法/输入错误；3 期望文件缺失或评分器配置错误
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$ROOT/../.." && pwd)"
MODE=report
case "${1:-}" in
  --selftest) MODE=selftest; shift ;;
  --check) MODE=check; shift ;;
esac
CAND="${1:-${ROOT}/candidates}"
if [ "$MODE" = selftest ]; then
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

validate_scenarios() {
  local enum type f
  enum="$(sed -n "s/^TYPES='\(.*\)'$/\1/p" "$REPO/scaffold/quality/commit-lint.sh")"
  [ -n "$enum" ] || { echo "无法从 commit-lint.sh 提取 type 枚举" >&2; return 2; }
  for f in "$ROOT"/scenarios/*.md; do
    [ -f "$f" ] || continue
    type="$(awk -F': *' '/^type:/{print $2; exit}' "$f")"
    if [ -z "$type" ]; then
      echo "[FAIL] 场景缺 type：${f#"$ROOT"/}" >&2
      return 2
    fi
    case " $enum " in
      *" $type "*) ;;
      *)
        echo "[FAIL] 场景声明枚举外 type：${f#"$ROOT"/} (type=$type；合法: $enum)" >&2
        return 2
        ;;
    esac
  done
}
# 先校验全部场景声明，再跑候选：任一场景声明越界，--selftest 也必须红。
validate_scenarios || exit $?

TMPD=""
cleanup() { [ -n "${TMPD:-}" ] && rm -rf "$TMPD"; }
trap cleanup EXIT

model_dirs=()
if [ "$MODE" = selftest ]; then
  # 自检只认内置样例：仓库里并存真实模型目录时不得判红
  model_dirs=("$CAND/example-good" "$CAND/example-bad")
elif compgen -G "$CAND/*.txt" >/dev/null; then
  model_dirs=("$CAND")
else
  for d in "$CAND"/*/; do
    [ -d "$d" ] && model_dirs+=("${d%/}")
  done
fi

EXPECTED=""
SEEN=""
config_bad=0
if [ "$MODE" = check ]; then
  TMPD="$(mktemp -d)" || { echo "[check] mktemp 失败" >&2; exit 3; }
  EXPECTED="$TMPD/expected"
  SEEN="$TMPD/seen"
  : > "$EXPECTED"
  : > "$SEEN"

  for model_dir in "${model_dirs[@]}"; do
    model="$(basename "$model_dir")"
    case "$model" in example-good|example-bad) continue ;; esac
    exp="$model_dir/expected.txt"
    if [ ! -f "$exp" ]; then
      echo "[check] 缺期望文件：$exp（每行 <场景id> PASS|FAIL）" >&2
      config_bad=1
      continue
    fi
    while IFS= read -r line || [ -n "$line" ]; do
      case "$line" in ''|'#'*) continue ;; esac
      read -r eid est _rest <<< "$line"
      case "$est" in
        PASS|FAIL) ;;
        *)
          echo "[check] 期望文件格式错误：$exp -> $line（第二列必须是 PASS 或 FAIL）" >&2
          config_bad=1
          continue
          ;;
      esac
      printf '%s\t%s\t%s\n' "$model" "$eid" "$est" >> "$EXPECTED"
    done < "$exp"
  done
  [ "$config_bad" -eq 0 ] || exit 3
fi

found=0
check_bad=0
selftest_bad=0
tool_bad=0
for scenario in "$ROOT"/scenarios/*.md; do
  [ -f "$scenario" ] || continue
  id="$(basename "$scenario" .md)"
  for model_dir in "${model_dirs[@]}"; do
    msg="${model_dir}/${id}.txt"
    [ -f "$msg" ] || continue
    found=1
    model="$(basename "$model_dir")"
    rc=0
    python3 -I "$ROOT/score.py" --scenario "$scenario" --message "$msg" \
      --model "$model" || rc=$?

    # 评分器异常是工具故障（3），不是候选 FAIL（1）
    if [ "$rc" -gt 1 ]; then
      echo "[$MODE] 评分器异常（rc=$rc）：$model/$id" >&2
      tool_bad=1
      [ "$MODE" = check ] && config_bad=1
      continue
    fi

    if [ "$MODE" = selftest ]; then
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
      continue
    fi
    if [ "$MODE" = report ]; then
      continue
    fi

    actual=FAIL
    [ "$rc" -eq 0 ] && actual=PASS
    case "$model" in
      example-good)
        [ "$actual" = PASS ] || { echo "[check] example-good 应 PASS 却 FAIL：$id" >&2; check_bad=1; }
        ;;
      example-bad)
        [ "$actual" = FAIL ] || { echo "[check] example-bad 应 FAIL 却 PASS：$id" >&2; check_bad=1; }
        ;;
      *)
        exp_status="$(awk -F'\t' -v m="$model" -v i="$id" \
          '$1==m && $2==i {print $3; exit}' "$EXPECTED")"
        if [ -z "$exp_status" ]; then
          echo "[check] 缺期望：$model/$id（$model_dir/expected.txt）" >&2
          config_bad=1
        elif [ "$actual" != "$exp_status" ]; then
          echo "[check] 期望 $exp_status，实际 $actual：$model/$id" >&2
          check_bad=1
        fi
        printf '%s\t%s\n' "$model" "$id" >> "$SEEN"
        ;;
    esac
  done
done

if [ "$found" -eq 0 ]; then
  echo "没有找到候选：$CAND/<模型>/<场景id>.txt" >&2
  exit 2
fi

if [ "$MODE" = check ]; then
  [ "$config_bad" -eq 0 ] || exit 3
  stale="$(awk -F'\t' 'NR==FNR { seen[$1 FS $2]=1; next }
    !(($1 FS $2) in seen) { print $1 "/" $2 }' "$SEEN" "$EXPECTED")"
  if [ -n "$stale" ]; then
    printf '%s\n' "$stale" | while IFS= read -r key; do
      echo "[check] 期望文件有、候选文件无：$key" >&2
    done
    config_bad=1
  fi
  missing="$(awk -F'\t' 'NR==FNR { want[$1 FS $2]=1; next }
    !(($1 FS $2) in want) { print $1 "/" $2 }' "$EXPECTED" "$SEEN")"
  if [ -n "$missing" ]; then
    printf '%s\n' "$missing" | while IFS= read -r key; do
      echo "[check] 候选文件有、期望文件无：$key" >&2
    done
    config_bad=1
  fi
  [ "$config_bad" -eq 0 ] || exit 3
  [ "$check_bad" -eq 0 ] || exit 1
  echo "[check] ok（$(wc -l < "$SEEN" | tr -d ' ') 条真实候选与 expected.txt 一致；example-good/bad 规则通过）"
  exit 0
fi

if [ "$MODE" = selftest ]; then
  [ "$tool_bad" -eq 0 ] || exit 3
  [ "$selftest_bad" -eq 0 ] || exit 1
  echo "[selftest] ok（example-good 全过，example-bad 全失败）"
  exit 0
fi

[ "$tool_bad" -eq 0 ] || exit 3
echo "[report] 完成；候选 FAIL 不影响退出码；需要门禁请用 --check"
exit 0
