#!/usr/bin/env bash
# 旧项目对齐当前脚手架：安全机械步 + 剩余错误建议。
# 用法：bash migrate-project.sh --project <项目根> [--dry-run] [--worktrees] [--sync-scripts]
# 做：刷新 SCAFFOLD_ROOT/版本标签、补缺失模板、补缺失 quality 脚本、重链技能/角色
# 不做：改活台账内容、自动补根因栏、改 gates.conf 业务命令、git rm quality
# 覆盖策略：quality 脚本缺失才补；已存在且与脚手架分叉只报差异行数、不覆盖（项目侧可能带
#         脚手架还没有的能力，先回流 tpl 再同步）；--sync-scripts 才覆盖，覆盖前留 .bak-<时间戳>
# 退出码：0 迁移步完成且 check-deploy 错误 0；1 参数错误；2 迁移后仍有 check-deploy 错误
set -uo pipefail
SCAFFOLD="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$SCAFFOLD/.." && pwd)"

PROJECT=""; DRY=0; WITH_WT=0; SYNC_SCRIPTS=0
usage() {
  cat >&2 <<'EOF'
用法：bash migrate-project.sh --project <项目根> [--dry-run] [--worktrees] [--sync-scripts]
  -p, --project <项目根>   必填
  --dry-run                只打印将执行的动作
  --worktrees              技能重链时带上并行工作树
  --sync-scripts           覆盖已分叉的 quality/ 脚手架脚本（默认只补缺失，分叉只报差异；覆盖前备份 .bak）
退出码：0 对齐后 check-deploy 错误 0；2 仍有错误（建议已打印）；1 参数错误
EOF
  exit "${1:-0}"
}

while [ $# -gt 0 ]; do
  case "$1" in
    -p|--project) [ $# -ge 2 ] || usage 1; PROJECT="$2"; shift 2 ;;
    --dry-run) DRY=1; shift ;;
    --worktrees) WITH_WT=1; shift ;;
    --sync-scripts) SYNC_SCRIPTS=1; shift ;;
    -h|--help) usage 0 ;;
    *) echo "未知参数: $1" >&2; usage 1 ;;
  esac
done
[ -n "$PROJECT" ] || { echo "缺 --project <项目根>" >&2; usage 1; }
PROJECT="$(cd "$PROJECT" && pwd)" || exit 1
PJ="$PROJECT/pj-config.md"
[ -f "$PJ" ] || { echo "缺 $PJ：不是脚手架项目" >&2; exit 1; }

NAME="$(sed -n 's/^项目名:[[:space:]]*//p' "$PJ" | head -1)"
NAME="${NAME%%（*}"
NAME="$(printf '%s' "$NAME" | sed 's/[[:space:]]*$//')"
[ -n "$NAME" ] || NAME="$(basename "$PROJECT")"

run() {
  if [ "$DRY" -eq 1 ]; then
    printf '[dry-run]'; printf ' %q' "$@"; printf '\n'
    return 0
  fi
  "$@"
}

echo "=== 迁移：$PROJECT → scaffold $REPO ==="

# 1) SCAFFOLD_ROOT 指到当前脚手架（搬家后索引断链的第一修复点）
cur_root="$(sed -n 's/^SCAFFOLD_ROOT:[[:space:]]*//p' "$PJ" | head -1)"
if [ "$cur_root" != "$REPO" ]; then
  echo "[步骤] 更新 SCAFFOLD_ROOT：$cur_root → $REPO"
  if [ "$DRY" -eq 0 ]; then
    sed "s#^SCAFFOLD_ROOT:.*#SCAFFOLD_ROOT: $REPO#" "$PJ" > "$PJ.tmp" && mv "$PJ.tmp" "$PJ"
  fi
fi

# 2) bootstrap 无 --force：补缺失文件 + 刷新版本/标签；不覆盖已有项目文件与活台账
echo "[步骤] bootstrap 补缺 + 刷新版本标签（保留已有文件）"
run bash "$SCAFFOLD/bootstrap.sh" "$NAME" "$PROJECT" --no-skills

# 3) quality 脚本副本：缺失才补；已分叉只报差异不覆盖（项目侧可能已带脚手架还没有的能力）
echo "[步骤] 检查 quality 脚本副本"
sync_one() {  # sync_one <源> <目标> [x]
  local src="$1" dst="$2" mode="${3:-}" rel n bak
  [ -f "$src" ] || return 0
  rel="${dst#"$PROJECT"/}"
  if [ ! -f "$dst" ]; then
    if [ "$DRY" -eq 1 ]; then
      echo "[dry-run] cp $src → $rel"
      return 0
    fi
    mkdir -p "$(dirname "$dst")"
    cp "$src" "$dst"
    [ "$mode" = x ] && chmod +x "$dst"
    echo "[补齐] $rel"
    return 0
  fi
  if cmp -s "$src" "$dst"; then
    echo "[一致] $rel"
    return 0
  fi
  n="$(diff -u "$src" "$dst" | grep -c '^[+-][^+-]' || true)"
  if [ "$SYNC_SCRIPTS" -eq 0 ]; then
    echo "[分叉] $rel 与脚手架差 $n 行，未覆盖"
    echo "       看差异：diff -u \"$src\" \"$dst\""
    echo "       项目侧若带脚手架还没有的能力，先回流 tpl 再 --sync-scripts 同步"
    return 0
  fi
  if [ "$DRY" -eq 1 ]; then
    echo "[dry-run] 备份 + cp $src → $rel（差 $n 行）"
    return 0
  fi
  bak="$dst.bak-$(date +%Y%m%d-%H%M%S)"
  cp "$dst" "$bak"
  cp "$src" "$dst"
  [ "$mode" = x ] && chmod +x "$dst"
  echo "[覆盖] $rel（差 $n 行；备份 ${bak#"$PROJECT"/}）"
}
sync_one "$SCAFFOLD/quality/run_gate.sh.tpl"      "$PROJECT/quality/run_gate.sh" x
sync_one "$SCAFFOLD/quality/commit-lint.sh"       "$PROJECT/quality/commit-lint.sh" x
sync_one "$SCAFFOLD/quality/aggregate_quality.py" "$PROJECT/quality/aggregate_quality.py" x
sync_one "$SCAFFOLD/quality/rotate_records.py"    "$PROJECT/quality/rotate_records.py" x
sync_one "$SCAFFOLD/check-flywheel.sh"            "$PROJECT/quality/check-flywheel.sh" x

# 4) 技能与角色重链
echo "[步骤] 重链技能"
sk_args=(bash "$SCAFFOLD/install-skills.sh" --project "$PROJECT")
[ "$WITH_WT" -eq 1 ] && sk_args+=(--worktrees)
run "${sk_args[@]}"
if [ -f "$PROJECT/skills/skills.conf" ] && grep -q '^\[agents\]' "$PROJECT/skills/skills.conf"; then
  echo "[步骤] 重链角色"
  run bash "$SCAFFOLD/install-agents.sh" --project "$PROJECT"
fi

# 5) 复检 + 剩余错误建议（不自动改业务内容）
echo "--- 复检 check-deploy ---"
out=""; rc=0
if [ "$DRY" -eq 1 ]; then
  echo "[dry-run] bash $SCAFFOLD/check-deploy.sh --project $PROJECT"
  exit 0
fi
out="$(bash "$SCAFFOLD/check-deploy.sh" --project "$PROJECT" 2>&1)" || rc=$?
printf '%s\n' "$out"
if [ "$rc" -eq 0 ]; then
  echo "=== 迁移完成：check-deploy 错误 0 ==="
  exit 0
fi

echo "=== 仍有错误：下列建议需人工确认后执行（脚本不改业务内容）==="
printf '%s\n' "$out" | grep '^\[错误\]' | while IFS= read -r line; do
  case "$line" in
    *'脚手架版本不一致'*|*'脚手架已更新'*)
      echo "  · $line"
      echo "    → 已尝试刷新标签；生产环境请把 SCAFFOLD_ROOT 指到对应 tag worktree 后重跑本脚本"
      ;;
    *'缺 workflow/delivery/'*|*'模板清单要求'*)
      echo "  · $line"
      echo "    → 再跑：bash $SCAFFOLD/bootstrap.sh '$NAME' '$PROJECT'（仍无 --force）；或按提示从 templates/ 补齐"
      ;;
    *'根因栏未补齐'*)
      echo "  · $line"
      echo "    → 编辑问题台账补 根因/类别/门禁/反例；或 python3 quality/rotate_records.py --project . --dry-run"
      ;;
    *'超过 20KB'*)
      echo "  · $line"
      echo "    → python3 quality/rotate_records.py --project ."
      ;;
    *'已被 git 跟踪'*|*'未忽略'*)
      echo "  · $line"
      echo "    → 产品仓应本地-only：确认 .gitignore 或 .git/info/exclude 含该路径；历史已跟踪则 git rm -r --cached <路径>（先备份 runs 与台账）"
      ;;
    *'索引断链'*)
      echo "  · $line"
      echo "    → 修台账/进度里的断链路径，或删失效索引行后 rotate"
      ;;
    *'commit-lint.sh --selftest'*)
      echo "  · $line"
      echo "    → 看本脚本 quality 检查段的 [分叉]/[补齐] 行；确认后 --sync-scripts 覆盖或手工合，再重跑 check-deploy"
      ;;
    *'技能装载未就绪'*|*'worktree 无技能'*)
      echo "  · $line"
      echo "    → bash $SCAFFOLD/install-skills.sh --project $PROJECT --worktrees"
      ;;
    *'gates.conf 还是示例原文'*)
      echo "  · $line"
      echo "    → 编辑 workflow/quality/gates.conf，换成项目真实门禁命令（脚本不代写业务命令）"
      ;;
    *)
      echo "  · $line"
      echo "    → 见 scaffold/README.md「已有项目升级」与 check-deploy 原文"
      ;;
  esac
done
exit 2
