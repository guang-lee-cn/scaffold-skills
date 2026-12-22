#!/bin/bash
# 统一技能装载器：按项目清单把公共 / 项目自有技能链接到 .claude/skills
# 用法：
#   bash install-skills.sh --project <项目根> [--user] [--target-dir <dir>] [--worktrees] [--check] [--dry-run] [--list] [--prune] [--force]
# 清单：<项目根>/skills/skills.conf（格式见 templates/skills.conf.tpl）
#       [agents] 分组不属于本脚本，由 install-agents.sh 装载，这里跳过且不计入声明数
# 源库：$SKILLS_ROOT，默认 <本脚本所在仓库>/skills
# 退出码：0 全部就绪；1 参数/清单错误；2 有缺失或冲突（--check 同）
set -uo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$DIR/.." && pwd)"
SKILLS_ROOT="${SKILLS_ROOT:-$REPO/skills}"
PROJECT=""
LEVEL="project"
FORCE=0
PRUNE=0
DRY=0
CHECK=0
LIST=0
WORKTREES=0
TARGET_DIR=""

usage() {
  cat >&2 <<'EOF'
用法：
  bash install-skills.sh --project <项目根> [--user] [--target-dir <dir>] [--worktrees] [--check] [--dry-run] [--list] [--prune] [--force]
  --skills-root <dir>   覆盖源库（默认 $SKILLS_ROOT 或 ~/code/scaffold-skills/skills）
  --user               装到 ~/.claude/skills（并行工作树的兜底）
  --target-dir <dir>   显式指定技能装载目录（非 Claude Agent 适配用；不与 --user/--worktrees 同用）
  --worktrees          同时装进该项目的每棵 git worktree
清单：<项目根>/skills/skills.conf（格式见 templates/skills.conf.tpl）
退出码：0 全部就绪；1 参数/清单错误；2 有缺失或冲突（--check 同）
EOF
  exit "${1:-0}"
}

while [ $# -gt 0 ]; do
  case "$1" in
    # 带值的选项一律先验 $#：`shift 2` 在 $#=1 时失败但不移位，会 100% CPU 死循环
    -p|--project)
      [ $# -ge 2 ] || usage 1
      PROJECT="$2"; shift 2 ;;
    --user) LEVEL="user"; shift ;;
    --target-dir)
      [ $# -ge 2 ] || usage 1
      TARGET_DIR="$2"; shift 2 ;;
    --worktrees) WORKTREES=1; shift ;;
    --skills-root)
      [ $# -ge 2 ] || usage 1
      SKILLS_ROOT="$2"; shift 2 ;;
    --force) FORCE=1; shift ;;
    --prune) PRUNE=1; shift ;;
    --dry-run) DRY=1; shift ;;
    --check) CHECK=1; shift ;;
    --list) LIST=1; shift ;;
    -h|--help) usage 0 ;;
    *) echo "未知参数: $1" >&2; usage 1 ;;
  esac
done

# --check 是只读的，--prune 会删断链：两者同时给是用法错误，不静默容忍
if [ "$CHECK" -eq 1 ] && [ "$PRUNE" -eq 1 ]; then
  echo "--check 与 --prune 不能同时给（检查不该有副作用）" >&2
  usage 1
fi

[ -n "$PROJECT" ] || { echo "缺 --project <项目根>" >&2; usage 1; }
PROJECT="$(cd "$PROJECT" && pwd)" || { echo "项目目录不存在" >&2; exit 1; }
MANIFEST="$PROJECT/skills/skills.conf"
[ -f "$MANIFEST" ] || {
  echo "缺清单: $MANIFEST" >&2
  echo "参考 scaffold/templates/skills.conf.tpl 创建后重跑" >&2
  exit 1
}

if [ "$LEVEL" = "user" ] && [ -n "$TARGET_DIR" ]; then
  echo "--user 与 --target-dir 不能同时给（装载目标二选一）" >&2
  usage 1
fi
if [ "$WORKTREES" -eq 1 ] && [ -n "$TARGET_DIR" ]; then
  echo "--worktrees 与 --target-dir 不能同时给（worktree 路径由项目布局决定）" >&2
  usage 1
fi

if [ -n "$TARGET_DIR" ]; then
  case "$TARGET_DIR" in
    /*) TARGET="$TARGET_DIR" ;;
    *) TARGET="$PWD/$TARGET_DIR" ;;
  esac
  # 规整路径但不要求目录已存在（--check/--dry-run 只读）
  TARGET="$(realpath -m -- "$TARGET")"
elif [ "$LEVEL" = "user" ]; then
  TARGET="$HOME/.claude/skills"
else
  TARGET="$PROJECT/.claude/skills"
fi

# resolve <name> <group> → echo 源目录，失败返回 1
resolve() {
  local name="$1" group="$2" d
  case "$group" in
    project)
      d="$PROJECT/skills/$name"
      [ -f "$d/SKILL.md" ] && { printf '%s\n' "$d"; return 0; }
      ;;
    common|*)
      d="$SKILLS_ROOT/$name"
      if [ -f "$d/SKILL.md" ]; then printf '%s\n' "$d"; return 0; fi
      for d in "$SKILLS_ROOT"/*/"$name"; do
        [ -f "$d/SKILL.md" ] && { printf '%s\n' "$d"; return 0; }
      done
      ;;
  esac
  return 1
}

# link_one <src> <dst>：清单里的名字可以带子目录（review/incident-review），父目录不存在时 ln 会失败
# 失败必须计入冲突——曾出现「ln 报错但统计显示就绪」的假绿，装没装上不能靠日志里有没有报错来判
link_one() {
  local src="$1" dst="$2"
  mkdir -p "$(dirname "$dst")" || return 1
  ln -sfn "$src" "$dst"
}

# link_all：把清单里的技能链进 $TARGET（$TARGET 由调用方设置）
link_all() {
  local group="" raw line src dst cur skip_group=0
  # --check/--list/--dry-run 都是只读的：连目录都不该建，否则「检查」会顺手改变下一轮的判定
  if [ "$CHECK" -eq 0 ] && [ "$LIST" -eq 0 ] && [ "$DRY" -eq 0 ]; then
    mkdir -p "$TARGET"
  fi
  while IFS= read -r raw || [ -n "$raw" ]; do
    line="${raw%%#*}"
    line="$(printf '%s' "$line" | tr -d '[:space:]')"
    [ -z "$line" ] && continue
    case "$line" in
      \[*\]*)
        group="${line:1:${#line}-2}"
        skip_group=0
        case "$group" in
          common|project) ;;
          # 同一份清单两个装载器：本脚本只管技能，[agents] 归 install-agents.sh。
          # 认不得这个分组的话，角色名会被当成技能去源库找 SKILL.md，报「缺失」并让布设自检整片变红。
          agents) skip_group=1 ;;
          *)
            echo "[清单] 未知分组: [$group]" >&2; declared=$((declared+1)); continue ;;
        esac
        continue ;;
    esac
    # 不归本脚本管的分组：既不装也不计数，声明的分母只算技能
    [ "$skip_group" -eq 1 ] && continue
    [ -n "$group" ] || { echo "[清单] 条目 '$line' 不在任何分组下" >&2; declared=$((declared+1)); continue; }

    declared=$((declared+1))
    if ! src="$(resolve "$line" "$group")"; then
      echo "[缺失] $group/$line（源库 $SKILLS_ROOT 无 SKILL.md）"
      missing=$((missing+1))
      continue
    fi
    dst="$TARGET/$line"

    if [ "$LIST" -eq 1 ]; then
      echo "$group/$line -> $src"
      continue
    fi

    if [ -L "$dst" ]; then
      cur="$(readlink "$dst")"
      if [ "$cur" = "$src" ]; then
        echo "[就绪] $line"
        linked=$((linked+1))
        continue
      fi
      if [ "$CHECK" -eq 1 ]; then
        echo "[错链] $line -> $cur（应为 $src）"
        conflict=$((conflict+1))
        continue
      fi
      [ "$DRY" -eq 1 ] && { echo "[重链] $line -> $src"; linked=$((linked+1)); continue; }
      if link_one "$src" "$dst"; then
        echo "[重链] $line -> $src"; linked=$((linked+1))
      else
        echo "[失败] $line 无法链接到 $dst"; conflict=$((conflict+1))
      fi
      continue
    fi

    if [ -e "$dst" ]; then
      if [ "$FORCE" -eq 1 ] && [ "$DRY" -eq 0 ]; then
        rm -rf "$dst"
        if link_one "$src" "$dst"; then
          echo "[覆盖] $line -> $src"; linked=$((linked+1))
        else
          echo "[失败] $line 无法链接到 $dst"; conflict=$((conflict+1))
        fi
      else
        echo "[冲突] $dst 已存在且非软链（--force 可覆盖）"
        conflict=$((conflict+1))
      fi
      continue
    fi

    if [ "$CHECK" -eq 1 ]; then
      echo "[未装] $line（应链接到 $src）"
      conflict=$((conflict+1))
      continue
    fi

    if [ "$DRY" -eq 1 ]; then
      echo "[新建] $line -> $src"; linked=$((linked+1))
    elif link_one "$src" "$dst"; then
      echo "[新建] $line -> $src"; linked=$((linked+1))
    else
      echo "[失败] $line 无法链接到 $dst"; conflict=$((conflict+1))
    fi
  done < "$MANIFEST"

  if [ "$PRUNE" -eq 1 ] && [ "$DRY" -eq 0 ]; then
    while IFS= read -r d; do
      [ -n "$d" ] || continue
      rm -f "$d"
      echo "[清理] 断链 $(basename "$d")"
      pruned=$((pruned+1))
    done < <(find "$TARGET" -type l ! -exec test -e {} \; -print)
  fi
}

declared=0; linked=0; missing=0; conflict=0; pruned=0
link_all
echo "---"
echo "目标: $TARGET"
echo "声明 $declared / 就绪 $linked / 缺失 $missing / 冲突 $conflict / 清理 $pruned"

# 并行执行形态：SOP §1 要求 subagent 在隔离工作树里干活，工作树里没有 .claude 就等于清单失效
if [ "$WORKTREES" -eq 1 ] && [ "$LEVEL" = "project" ]; then
  if ! git -C "$PROJECT" rev-parse --git-dir >/dev/null 2>&1; then
    echo "[警告] 不是 git 仓库，--worktrees 无意义"
  else
    wt_declared=0; wt_linked=0; wt_missing=0; wt_conflict=0
    while IFS= read -r wt; do
      [ -n "$wt" ] || continue
      [ "$wt" = "$PROJECT" ] && continue
      [ -d "$wt" ] || continue
      echo "--- worktree: $wt"
      TARGET="$wt/.claude/skills"
      d0=$declared; l0=$linked; m0=$missing; c0=$conflict
      link_all
      wt_declared=$((wt_declared + declared - d0))
      wt_linked=$((wt_linked + linked - l0))
      wt_missing=$((wt_missing + missing - m0))
      wt_conflict=$((wt_conflict + conflict - c0))
      echo "  声明 $((declared - d0)) / 就绪 $((linked - l0)) / 缺失 $((missing - m0)) / 冲突 $((conflict - c0))"
    done < <(git -C "$PROJECT" worktree list --porcelain 2>/dev/null | sed -n 's/^worktree //p')
    echo "---"
    echo "worktree 合计: 声明 $wt_declared / 就绪 $wt_linked / 缺失 $wt_missing / 冲突 $wt_conflict"
  fi
fi

[ "$missing" -eq 0 ] && [ "$conflict" -eq 0 ] && exit 0
exit 2
