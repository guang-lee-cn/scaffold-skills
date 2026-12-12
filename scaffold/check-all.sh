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

deploy_smoke() {
  local tmp out rc
  tmp="$(mktemp -d)" || return 1
  if ! bash "$SCAFFOLD/bootstrap.sh" check-all "$tmp/proj" --lang cpp >"$tmp/bootstrap.log" 2>&1; then
    echo "[FAIL] bootstrap"; tail -n 20 "$tmp/bootstrap.log"
    rm -rf "$tmp"
    return 1
  fi
  printf 'smoke|true||S0|\n' > "$tmp/proj/workflow/quality/gates.conf"
  out="$(bash "$SCAFFOLD/check-deploy.sh" --project "$tmp/proj" 2>&1)"; rc=$?
  if [ "$rc" -ne 0 ] || ! printf '%s\n' "$out" | grep -q '错误 0'; then
    echo "[FAIL] check-deploy"; printf '%s\n' "$out" | tail -n 20
    rm -rf "$tmp"
    return 1
  fi
  rm -rf "$tmp"
  return 0
}

check_platform_note() {
  grep -q '平台前提' "$REPO/README.md" && grep -q '平台前提' "$SCAFFOLD/README.md"
}

check_commit_type_enum() {
  local md lint
  md="$(awk '/^## 2\. type 枚举/{found=1; next} found && NF {print; exit}' \
    "$SCAFFOLD/policies/commit-messages.md" | grep -oE '`[^`]+`' | tr -d '`' | sort)"
  lint="$(sed -n "s/^TYPES='\(.*\)'$/\1/p" "$SCAFFOLD/quality/commit-lint.sh" |
    tr ' ' '\n' | sort)"
  if [ -z "$md" ] || [ -z "$lint" ]; then
    echo "[FAIL] 无法从 commit-messages.md 或 commit-lint.sh 提取 type 枚举"
    return 1
  fi
  if [ "$md" != "$lint" ]; then
    diff -u <(printf '%s\n' "$md") <(printf '%s\n' "$lint")
    echo "[FAIL] type 枚举分叉：commit-messages.md vs commit-lint.sh"
    return 1
  fi
  return 0
}

run "skill-lint" python3 "$SCAFFOLD/skill-lint.py"
run "platform note" check_platform_note
run "commit type enum" check_commit_type_enum
run "deploy smoke" deploy_smoke
run "check-assets --selftest" bash "$SCAFFOLD/check-assets.sh" --selftest
run "commit-lint --selftest" bash "$SCAFFOLD/quality/commit-lint.sh" --selftest
run "check-flywheel --selftest" bash "$SCAFFOLD/check-flywheel.sh" --selftest
run "commit-evals --selftest" bash "$REPO/evals/commit/run.sh" --selftest
run "skill-evals --selftest" bash "$REPO/evals/skills/run.sh" --selftest
run "third-party catalog" python3 "$REPO/3rd/check-updates.py" --offline

echo "== shell syntax"
shells=(
  "$SCAFFOLD/bootstrap.sh"
  "$SCAFFOLD/check-all.sh"
  "$SCAFFOLD/check-assets.sh"
  "$SCAFFOLD/check-deploy.sh"
  "$SCAFFOLD/check-flywheel.sh"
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
