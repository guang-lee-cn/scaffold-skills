#!/usr/bin/env bash
# 仓库级自检总入口：本地开发与 CI 共用。
# 用法：bash scaffold/check-all.sh
# 退出码：0 全过；1 有检查失败
set -uo pipefail
SCAFFOLD="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$SCAFFOLD/.." && pwd)"
errs=0

run() {  # run <名字> <命令...>
  local name="$1"; shift
  echo "== $name"
  if "$@"; then
    echo "[PASS] $name"
  else
    echo "[FAIL] $name"
    errs=$((errs+1))
  fi
}

deploy_smoke_lang() {  # deploy_smoke_lang <lang> <tmpdir>
  local lang="$1" tmp="$2" out rc ev proj
  proj="$tmp/proj-$lang"
  if ! bash "$SCAFFOLD/bootstrap.sh" "check-all-$lang" "$proj" --lang "$lang" \
      >"$tmp/bootstrap-$lang.log" 2>&1; then
    echo "[FAIL] bootstrap --lang $lang"; tail -n 20 "$tmp/bootstrap-$lang.log"
    return 1
  fi
  printf 'smoke|true||S0|\n' > "$proj/workflow/quality/gates.conf"
  # 证据与项目门禁资产走 quality 本地证据仓；产品仓仍忽略整个 quality/
  ev="$proj/quality/runs/2026-01-01/B1-smoke/summary.json"
  mkdir -p "$(dirname "$ev")"
  printf '{"git":{"commit":"smoke","dirty":0},"status":"PASS"}\n' > "$ev"
  printf '#!/usr/bin/env python3\n' > "$proj/quality/c1_check.py"
  printf 'smoke-api\n' > "$proj/quality/api-baseline.txt"
  if [ ! -d "$proj/quality/.git" ] || [ ! -d "$proj/workflow/.git" ]; then
    echo "[FAIL] bootstrap --lang $lang 未初始化本地工作流仓/证据仓"; return 1
  fi
  git -C "$proj/quality" add runs c1_check.py api-baseline.txt
  git -C "$proj/quality" ls-files --error-unmatch runs/2026-01-01/B1-smoke/summary.json >/dev/null 2>&1 || {
    echo "[FAIL] --lang $lang：quality 本地证据仓未跟踪 summary.json"; return 1; }
  git -C "$proj/quality" ls-files --error-unmatch c1_check.py >/dev/null 2>&1 || {
    echo "[FAIL] --lang $lang：quality 本地证据仓未跟踪项目门禁脚本"; return 1; }
  out="$(bash "$SCAFFOLD/check-deploy.sh" --project "$proj" 2>&1)"; rc=$?
  if [ "$rc" -ne 0 ] || ! printf '%s\n' "$out" | grep -q '错误 0'; then
    echo "[FAIL] check-deploy --lang $lang"; printf '%s\n' "$out" | tail -n 20
    return 1
  fi
  echo "[ok] deploy smoke --lang $lang"
  return 0
}

deploy_smoke() {
  local tmp lang fail=0
  tmp="$(mktemp -d)" || return 1
  for lang in cpp python rust; do
    deploy_smoke_lang "$lang" "$tmp" || fail=1
  done
  rm -rf "$tmp"
  [ "$fail" -eq 0 ]
}

check_platform_note() {
  grep -q '平台前提' "$REPO/README.md" && grep -q '平台前提' "$SCAFFOLD/README.md"
}

check_qa_boundary_consistency() {
  local missing=0 f
  local files=(
    "scaffold/templates/role-qa.tpl"
    "scaffold/agents/qa.md"
    "scaffold/agents/arch.md"
    "scaffold/templates/task-card.tpl"
    "scaffold/templates/CLAUDE.md.tpl"
    "scaffold/templates/workflow-index.md.tpl"
    "scaffold/templates/pj-config.md.tpl"
    "scaffold/templates/qa-review-report.tpl"
    "scaffold/sop/collaboration-flow.md"
    "scaffold/policies/parallel-worktrees-and-dispatch.md"
    "scaffold/README.md"
    "skills/router/SKILL.md"
    "skills/ai-code-review/SKILL.md"
    "skills/ai-code-review/references/review-plan.md"
    "skills/ai-code-review/references/duel-protocol.md"
  )
  for f in "${files[@]}"; do
    if ! grep -q '被测树只读' "$REPO/$f" || ! grep -q '隔离区可写' "$REPO/$f"; then
      echo "[FAIL] QA 边界口径缺失：$f（必须同时写明「被测树只读」「隔离区可写」）"
      missing=1
    fi
    if grep -qE '修改代码或替 Dev 修|只读命令输出|仅只读|审查阶段\*\*不可修改任何内容\*\*' "$REPO/$f"; then
      echo "[FAIL] QA 边界口径残留旧措辞：$f"
      grep -nE '修改代码或替 Dev 修|只读命令输出|仅只读|审查阶段\*\*不可修改任何内容\*\*' "$REPO/$f" || true
      missing=1
    fi
  done
  return "$missing"
}

check_commit_type_enum() {
  local md lint conf skill scenario extra missing mismatch=0
  md="$(awk '/^## 2\. type 枚举/{found=1; next} found && NF {print; exit}' \
    "$SCAFFOLD/policies/commit-messages.md" | grep -oE '`[^`]+`' | tr -d '`' | sort -u)"
  lint="$(sed -n "s/^TYPES='\(.*\)'$/\1/p" "$SCAFFOLD/quality/commit-lint.sh" |
    tr ' ' '\n' | sed '/^$/d' | sort -u)"
  conf="$(sed -n "s/^# TYPES='\(.*\)'$/\1/p" "$SCAFFOLD/quality/commit-lint.conf.example" |
    tr ' ' '\n' | sed '/^$/d' | sort -u)"
  skill="$(awk -F'|' '/^\| `/{print $2}' "$REPO/skills/commit-message/SKILL.md" |
    grep -oE '`[^`]+`' | tr -d '`' | tr '/' '\n' | tr -d ' ' | sed '/^$/d' | sort -u)"
  scenario="$(for f in "$REPO"/evals/commit/scenarios/*.md; do
      [ -f "$f" ] || continue
      awk -F': *' '/^type:/{print $2; exit}' "$f"
    done | sed '/^$/d' | sort -u)"

  if [ -z "$md" ] || [ -z "$lint" ] || [ -z "$skill" ] || [ -z "$scenario" ]; then
    echo "[FAIL] 无法完整提取 type 枚举：规范 / lint / 技能表 / 评测场景"
    return 1
  fi
  if [ "$md" != "$lint" ]; then
    echo "[FAIL] type 枚举分叉：commit-messages.md vs commit-lint.sh"
    diff -u <(printf '%s\n' "$md") <(printf '%s\n' "$lint") || true
    mismatch=1
  fi
  if [ -n "$conf" ] && [ "$md" != "$conf" ]; then
    echo "[FAIL] type 枚举分叉：commit-messages.md vs commit-lint.conf.example"
    diff -u <(printf '%s\n' "$md") <(printf '%s\n' "$conf") || true
    mismatch=1
  fi

  # 技能表是枚举的消费方，不是第四份枚举：不得教枚举外 type；
  # 除 merge（合并提交不写正文骨架）外，也不得漏掉任何 type 的骨架。
  extra="$(comm -23 <(printf '%s\n' "$skill") <(printf '%s\n' "$md"))"
  if [ -n "$extra" ]; then
    echo "[FAIL] skills/commit-message/SKILL.md 含枚举外 type：$(printf '%s' "$extra" | tr '\n' ' ')"
    mismatch=1
  fi
  missing="$(comm -23 <(printf '%s\n' "$md" | grep -vx 'merge') <(printf '%s\n' "$skill"))"
  if [ -n "$missing" ]; then
    echo "[FAIL] skills/commit-message/SKILL.md 缺 type 骨架：$(printf '%s' "$missing" | tr '\n' ' ')"
    mismatch=1
  fi

  # 评测场景声明也必须落在枚举内，否则该场景对任何候选都恒红。
  extra="$(comm -23 <(printf '%s\n' "$scenario") <(printf '%s\n' "$md"))"
  if [ -n "$extra" ]; then
    echo "[FAIL] evals/commit/scenarios 含枚举外 type：$(printf '%s' "$extra" | tr '\n' ' ')"
    mismatch=1
  fi
  return "$mismatch"
}

run "skill-lint" python3 "$SCAFFOLD/skill-lint.py"
run "platform note" check_platform_note
run "qa boundary consistency" check_qa_boundary_consistency
run "commit type enum" check_commit_type_enum
run "deploy smoke" deploy_smoke
run "check-assets --selftest" bash "$SCAFFOLD/check-assets.sh" --selftest
run "commit-lint --selftest" bash "$SCAFFOLD/quality/commit-lint.sh" --selftest
run "run_gate --selftest" bash "$SCAFFOLD/quality/run_gate.sh.tpl" --selftest
run "check-flywheel --selftest" bash "$SCAFFOLD/check-flywheel.sh" --selftest
run "rotate-records --selftest" python3 "$SCAFFOLD/quality/rotate_records.py" --selftest
run "commit-evals --selftest" bash "$REPO/evals/commit/run.sh" --selftest
run "commit-evals --check" bash "$REPO/evals/commit/run.sh" --check
run "skill-evals --selftest" bash "$REPO/evals/skills/run.sh" --selftest
run "skill-evals --check" bash "$REPO/evals/skills/run.sh" --check
run "third-party catalog" python3 "$REPO/3rd/check-updates.py" --offline

echo "== shell syntax"
shells=(
  "$SCAFFOLD/bootstrap.sh"
  "$SCAFFOLD/check-all.sh"
  "$SCAFFOLD/check-assets.sh"
  "$SCAFFOLD/check-deploy.sh"
  "$SCAFFOLD/check-flywheel.sh"
  "$SCAFFOLD/migrate-project.sh"
  "$SCAFFOLD/install-agents.sh"
  "$SCAFFOLD/install-skills.sh"
  "$SCAFFOLD/quality/commit-lint.sh"
  "$SCAFFOLD/quality/run_gate.sh.tpl"
  "$REPO/evals/commit/run.sh"
)
for f in "${shells[@]}"; do
  if bash -n "$f"; then
    echo "[PASS] bash -n ${f#"$REPO"/}"
  else
    echo "[FAIL] bash -n ${f#"$REPO"/}"
    errs=$((errs+1))
  fi
done

echo "== python syntax"
python_files=(
  "$SCAFFOLD/skill-lint.py"
  "$SCAFFOLD/quality/aggregate_quality.py"
  "$SCAFFOLD/quality/rotate_records.py"
  "$REPO/evals/commit/score.py"
  "$REPO/evals/skills/score.py"
  "$REPO/3rd/check-updates.py"
)
for f in "${python_files[@]}"; do
  if python3 -c 'import ast, sys; ast.parse(open(sys.argv[1], encoding="utf-8").read())' "$f"; then
    echo "[PASS] python parse ${f#"$REPO"/}"
  else
    echo "[FAIL] python parse ${f#"$REPO"/}"
    errs=$((errs+1))
  fi
done

echo "---"
echo "错误 $errs"
[ "$errs" -eq 0 ]
