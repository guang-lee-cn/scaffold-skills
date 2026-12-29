#!/bin/bash
# Scaffold 一键部署：骨架 + 占位 + 技能装载 + 自检
# 用法：bash bootstrap.sh <项目名> [目标目录] [--lang cpp|rust|python] [--force] [--force-ledgers] [--no-skills] [--no-git]
# 原则：公共流程与规范不在项目里复制副本，只留一份并在项目里放索引
# 幂等：已存在的项目文件一律保留（重跑不会覆盖台账/状态/配置）；--force 才用模板覆盖
# 活台账：进度 / 状态 / 台账 / 偏离 / 回流候选受保护，--force 不覆盖；确需重置加 --force-ledgers
# 工作区：目标不在任何仓库内时自动 git init -b main（--no-git 跳过）；不代做首次提交
set -euo pipefail
SCAFFOLD="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$SCAFFOLD/.." && pwd)"
NAME=""; DEST=""; LANG_CODE=""; FORCE=0; FORCE_LEDGERS=0; WITH_SKILLS=1; WITH_GIT=1
while [ $# -gt 0 ]; do
  case "$1" in
    --lang)
      [ $# -ge 2 ] || { echo "--lang 需要值：cpp|rust|python" >&2; exit 1; }
      LANG_CODE="$2"; shift 2 ;;
    --lang=*) LANG_CODE="${1#--lang=}"; shift ;;
    --force) FORCE=1; shift ;;
    --force-ledgers) FORCE=1; FORCE_LEDGERS=1; shift ;;
    --no-skills) WITH_SKILLS=0; shift ;;
    --no-git) WITH_GIT=0; shift ;;
    -h|--help) sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) echo "未知参数: $1" >&2; exit 1 ;;
    *) if [ -z "$NAME" ]; then NAME="$1"; else DEST="$1"; fi; shift ;;
  esac
done
[ -n "$NAME" ] || { echo "用法: bash bootstrap.sh <项目名> [目标目录] [--lang cpp|rust|python] [--force] [--force-ledgers] [--no-skills] [--no-git]"; exit 1; }
case "$LANG_CODE" in
  "") PROJECT_LANG="<语言/运行时>" ;;
  c++|cpp|C++|CPP) LANG_CODE=cpp; PROJECT_LANG="C++17" ;;
  rust|Rust) LANG_CODE=rust; PROJECT_LANG="Rust stable" ;;
  python|Python|python3) LANG_CODE=python; PROJECT_LANG="Python 3" ;;
  *) echo "未知语言: $LANG_CODE（只认 cpp/rust/python）" >&2; exit 1 ;;
esac
DEST="${DEST:-$PWD/$NAME}"
mkdir -p "$DEST"
DEST="$(cd "$DEST" && pwd)"
SCAFFOLD_REV="$(git -C "$REPO" rev-parse --short HEAD 2>/dev/null || echo unknown)"
SCAFFOLD_TAG="$(git -C "$REPO" describe --tags --always 2>/dev/null || echo unknown)"
written=0; kept=0

# 工作区。先判「目标在不在某个仓库里」：rev-parse 会向上找，光看 --git-dir 会把外层仓库当成自己的。
# 不做首次提交：提交是本项目第一次变更，留给用户/架构师，命令打在末尾的下一步里。
if [ "$WITH_GIT" -eq 1 ]; then
  top="$(git -C "$DEST" rev-parse --show-toplevel 2>/dev/null || true)"
  if [ -z "$top" ]; then
    git -C "$DEST" init -q -b main
    echo "[写入] git 仓库（分支 main）"
  elif [ "$top" != "$DEST" ]; then
    echo "[保留] 已在仓库 $top 内，跳过 git init"
  fi
fi
BRANCH="$(git -C "$DEST" symbolic-ref --short HEAD 2>/dev/null || echo '<branch>')"

is_live_ledger() {  # $1=目标绝对路径；活台账是事实唯一落点，重跑/--force 都不该把它清空
  case "$1" in
    "$DEST/workflow/delivery/进度.md"|"$DEST/workflow/delivery/开发状态.md"|\
    "$DEST/workflow/delivery/问题台账.md"|"$DEST/workflow/delivery/偏离记录.md"|\
    "$DEST/workflow/delivery/回流候选.md") return 0 ;;
  esac
  return 1
}

put() {  # put <源文件> <目标> [x]
  local src="$1" dst="$2" mode="${3:-}"
  if [ -e "$dst" ]; then
    if [ "$FORCE" -eq 0 ]; then
      echo "[保留] ${dst#"$DEST"/}"; kept=$((kept+1)); return 0
    fi
    if [ "$FORCE_LEDGERS" -eq 0 ] && is_live_ledger "$dst"; then
      echo "[保留] ${dst#"$DEST"/}（活台账受保护；确需重置加 --force-ledgers）"
      kept=$((kept+1)); return 0
    fi
  fi
  mkdir -p "$(dirname "$dst")"
  cp "$src" "$dst"
  if [ "$mode" = "x" ]; then chmod +x "$dst"; fi
  echo "[写入] ${dst#"$DEST"/}"; written=$((written+1))
}

local_only_note() {  # local_only_note <目录> <标题> <说明>
  local dir="$1" title="$2" body="$3"
  local dst="$DEST/$dir/README.md"
  [ -e "$dst" ] && return 0
  mkdir -p "$DEST/$dir"
  printf '# %s\n\n%s\n' "$title" "$body" > "$dst"
  echo "[写入] ${dst#"$DEST"/}"
}

gen() {  # gen <目标>  —— 内容从 stdin 读；存在即保留（先读完并丢弃 stdin）
  local dst="$1"
  if [ -e "$dst" ]; then
    if [ "$FORCE" -eq 0 ]; then
      cat >/dev/null; echo "[保留] ${dst#"$DEST"/}"; kept=$((kept+1)); return 0
    fi
    if [ "$FORCE_LEDGERS" -eq 0 ] && is_live_ledger "$dst"; then
      cat >/dev/null
      echo "[保留] ${dst#"$DEST"/}（活台账受保护；确需重置加 --force-ledgers）"
      kept=$((kept+1)); return 0
    fi
  fi
  mkdir -p "$(dirname "$dst")"
  cat > "$dst"
  echo "[写入] ${dst#"$DEST"/}"; written=$((written+1))
}

# sed 替换值转义：分支名/路径里的 \ & # 在 s#...#...# 中会破坏模板或发生反向引用
sed_repl_escape() { printf '%s' "$1" | sed 's/[\\&#]/\\&/g'; }
SED_NAME="$(sed_repl_escape "$NAME")"
SED_REPO="$(sed_repl_escape "$REPO")"
SED_LANG="$(sed_repl_escape "$PROJECT_LANG")"
SED_BRANCH="$(sed_repl_escape "$BRANCH")"
SED_REV="$(sed_repl_escape "$SCAFFOLD_REV")"
SED_TAG="$(sed_repl_escape "$SCAFFOLD_TAG")"

# ── 质量飞轮：唯一必须落在项目里的部分（含项目自己的门禁命令与历史数据）
put "$SCAFFOLD/quality/run_gate.sh.tpl"     "$DEST/quality/run_gate.sh" x
put "$SCAFFOLD/quality/aggregate_quality.py" "$DEST/quality/aggregate_quality.py" x
put "$SCAFFOLD/quality/rotate_records.py"   "$DEST/quality/rotate_records.py" x
GATES_SRC="$SCAFFOLD/quality/gates.conf.example"
if [ -n "$LANG_CODE" ] && [ -f "$SCAFFOLD/quality/gates.conf.$LANG_CODE.example" ]; then
  GATES_SRC="$SCAFFOLD/quality/gates.conf.$LANG_CODE.example"
fi
put "$GATES_SRC" "$DEST/workflow/quality/gates.conf"
# 飞轮闸门跟门禁一起落在项目里：run_gate 开跑前要它判批次表，它自己也得能被关批时直接调
put "$SCAFFOLD/check-flywheel.sh"           "$DEST/quality/check-flywheel.sh" x
put "$SCAFFOLD/quality/commit-lint.sh"      "$DEST/quality/commit-lint.sh" x
put "$SCAFFOLD/quality/commit-lint.conf.example" "$DEST/workflow/quality/commit-lint.conf.example"

# ── 模板部署（清单唯一权威：新增模板先登记 templates.manifest，再跑 check-assets.sh）
# 手写 put 列表的代价实测过：两个模板被引用、被写进策略，却从没被部署到任何新项目。
TPL_MANIFEST="$SCAFFOLD/templates/templates.manifest"
[ -f "$TPL_MANIFEST" ] || { echo "缺 $TPL_MANIFEST：模板清单是部署唯一权威" >&2; exit 1; }
while IFS='|' read -r tpl_rel tpl_dest tpl_mode || [ -n "$tpl_rel" ]; do
  tpl_rel="$(printf '%s' "$tpl_rel" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
  tpl_dest="$(printf '%s' "$tpl_dest" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
  tpl_mode="$(printf '%s' "$tpl_mode" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
  case "$tpl_rel" in ''|'#'*) continue ;; esac
  tpl_src="$SCAFFOLD/templates/$tpl_rel"
  [ -f "$tpl_src" ] || { echo "模板清单指向不存在的源：$tpl_rel" >&2; exit 1; }
  case "$tpl_mode" in
    put)          put "$tpl_src" "$DEST/$tpl_dest" ;;
    gen:project)  sed -e "s#__PROJECT__#$SED_NAME#g" "$tpl_src" | gen "$DEST/$tpl_dest" ;;
    gen:claude)   sed -e "s#__PROJECT__#$SED_NAME#g" -e "s#__SCAFFOLD_ROOT__#$SED_REPO#g" \
                    "$tpl_src" | gen "$DEST/$tpl_dest" ;;
    gen:full)     sed -e "s#__PROJECT__#$SED_NAME#g" \
                      -e "s#__SCAFFOLD_ROOT__#$SED_REPO#g" \
                      -e "s#__PROJECT_LANG__#$SED_LANG#g" \
                      -e "s#__BRANCH__#$SED_BRANCH#g" \
                      -e "s#__SCAFFOLD_REV__#$SED_REV#g" \
                      -e "s#__SCAFFOLD_TAG__#$SED_TAG#g" \
                      "$tpl_src" | gen "$DEST/$tpl_dest" ;;
    *) echo "模板清单的模式非法：$tpl_rel|$tpl_mode（只认 put / gen:project / gen:claude / gen:full）" >&2
       exit 1 ;;
  esac
done < "$TPL_MANIFEST"

# pj-config 保留（重跑）时只刷新版本行：这一行是布设快照，不是项目内容。
# 不刷新的话 check-deploy 的「脚手架已更新」警告会永久挂着，警告就被训练成噪声。
PJ_FILE="$DEST/pj-config.md"
if grep -q '^脚手架版本:' "$PJ_FILE"; then
  sed "s#^脚手架版本:.*#脚手架版本: $SED_REV#" "$PJ_FILE" > "$PJ_FILE.tmp" \
    && mv "$PJ_FILE.tmp" "$PJ_FILE"
fi
if grep -q '^脚手架标签:' "$PJ_FILE"; then
  sed "s#^脚手架标签:.*#脚手架标签: $SED_TAG#" "$PJ_FILE" > "$PJ_FILE.tmp" \
    && mv "$PJ_FILE.tmp" "$PJ_FILE"
elif grep -q '^脚手架版本:' "$PJ_FILE"; then
  sed "/^脚手架版本:/a 脚手架标签: $SCAFFOLD_TAG" "$PJ_FILE" > "$PJ_FILE.tmp" \
    && mv "$PJ_FILE.tmp" "$PJ_FILE"
fi

# ── 本地-only：装载产物、工作流状态、门禁脚本/run 都不进产品仓库
# 写 .git/info/exclude 而非跟踪的 .gitignore：脚手架布局是本机事实，不随产品仓分发
GI="$DEST/.git/info/exclude"
if [ ! -d "$DEST/.git" ]; then
  GI="$DEST/.gitignore" # 尚未 git init：暂落 .gitignore，init 后建议迁 info/exclude
fi
LOCAL_ONLY='/.claude/
/workflow/
/quality/
/skills/
/CLAUDE.md
/pj-config.md'
mkdir -p "$(dirname "$GI")"
if [ ! -f "$GI" ]; then
  printf '%s\n' "$LOCAL_ONLY" > "$GI"; echo "[写入] $GI"; written=$((written+1))
else
  for ig in $LOCAL_ONLY; do
    if ! grep -qxF "$ig" "$GI"; then
      printf '%s\n' "$ig" >> "$GI"; echo "[追加] $GI: $ig"; written=$((written+1))
    fi
  done
fi

# ── 本地工作流仓与证据仓：产品仓忽略它们，但各自独立 git 才能做证据可达校验
if [ "$WITH_GIT" -eq 1 ]; then
  for local_repo in workflow quality; do
    if [ ! -e "$DEST/$local_repo/.git" ]; then
      git -C "$DEST/$local_repo" init -q -b main
      echo "[写入] $local_repo/.git（本地仓，不代提交）"
    fi
  done
fi

# ── 提交信息检查装进 git 钩子：规则进不了执行路径，就等于没有规则 ────────────
if [ "$WITH_GIT" -eq 1 ]; then
  top="$(git -C "$DEST" rev-parse --show-toplevel 2>/dev/null || true)"
  if [ "$top" = "$DEST" ]; then
    # 钩子不一定在 .git/hooks：core.hooksPath 可能指向 tools/hooks 等目录。
    # 写死 .git/hooks 会让 commit-msg 在 hooksPath 生效后静默失效。
    HOOK_DIR="$DEST/.git/hooks"
    HP="$(git -C "$DEST" config --get core.hooksPath 2>/dev/null || true)"
    if [ -n "$HP" ]; then
      case "$HP" in
        /*)  HOOK_DIR="$HP" ;;
        '~/'*) HOOK_DIR="$HOME/${HP#\~/}" ;;
        *)   HOOK_DIR="$DEST/$HP" ;;
      esac
      echo "[提示] core.hooksPath=$HP：commit-msg 装到 $HOOK_DIR"
    fi
    HOOK="$HOOK_DIR/commit-msg"
    if [ -e "$HOOK" ] && ! grep -q 'commit-lint\.sh' "$HOOK" 2>/dev/null; then
      echo "[保留] $HOOK（已存在且不是本脚手架装的，不覆盖）"
    else
      mkdir -p "$HOOK_DIR"
      cat > "$HOOK" <<'HOOKEOF'
#!/bin/bash
# 由 scaffold bootstrap 安装：提交信息检查（规则见 policies/commit-messages.md）
exec bash "$(git rev-parse --show-toplevel)/quality/commit-lint.sh" "$1"
HOOKEOF
      chmod +x "$HOOK"
      echo "[写入] $HOOK（提交信息检查）"
    fi
  fi
fi

# ── 批次日期目录：只建一层。卡目录在发卡时按 SOP §9.1 创建，避免 bootstrap 先长出一套过时布局
BATCH_DATE="$(date +%F)"
mkdir -p "$DEST/workflow/delivery/$BATCH_DATE"
echo "[写入] workflow/delivery/$BATCH_DATE/"
echo "       卡目录 $BATCH_DATE/<卡号>/ 在发卡时创建，布局见 SOP §9.1（卡.md / thread.md / 交接.md / 评审.md）"

echo "=== Scaffold 布设：$DEST（写入 $written / 保留 $kept）==="

if [ "$WITH_SKILLS" -eq 1 ]; then
  echo "--- 装载技能 ---"
  bash "$SCAFFOLD/install-skills.sh" --project "$DEST" || echo "[警告] 技能未全部就绪，按上面提示补清单后重跑 --no-skills 那条命令"
  # 角色定义是另一支装载器。清单模板里默认声明了 [agents]，不一起装的话
  # 新项目第一次自检就是红的——那条错误是布设没做完，不是项目缺东西。
  echo "--- 装载角色定义 ---"
  bash "$SCAFFOLD/install-agents.sh" --project "$DEST" || echo "[警告] 角色定义未全部就绪，按上面提示补清单后重跑"
fi

local_only_note quality "quality/（本地证据仓）" "产品仓库忽略整个 quality/；本目录自带独立 .git，runs/ 证据与项目自建门禁脚本/基线由这个本地仓跟踪（git -C quality ls-files ...）。证据必须归档提交；不推产品远程。"
local_only_note skills "skills/（本地-only）" "本目录没有自己的 .git；git log 会向上显示产品仓库记录。技能清单与项目技能不跟踪；公共技能来自 SCAFFOLD_ROOT。"
case "$LANG_CODE" in
  cpp) local_only_note build "build/（本地-only）" "构建产物目录，没有自己的 .git；git log 会向上显示产品仓库记录。不要提交。" ;;
  rust) local_only_note target "target/（本地-only）" "cargo 构建产物目录，没有自己的 .git；git log 会向上显示产品仓库记录。不要提交。" ;;
esac

echo "--- 布设自检 ---"
bash "$SCAFFOLD/check-deploy.sh" --project "$DEST" || true

echo "下一步:"
echo "  1) 填 pj-config.md 的 <占位>（含 语言/运行时）"
echo "     术语表按需填：workflow/delivery/术语表.md（commit / 评审的白话解释落点）"
echo "  2) 填 workflow/quality/gates.conf（换成本项目真实命令；示例是 C++ 口径）"
echo "     可选：填 workflow/quality/deps.conf（门禁工具清单，check-deploy --deps 提前报缺失）"
if [ "$WITH_GIT" -eq 1 ]; then
  echo "  3) git add <产品文件> .gitignore && git commit -m 'chore(scaffold): 初始化项目骨架' -m '1. 首次布设：填 pj-config 与 workflow/quality/gates.conf'"
  echo "     —— 脚手架产出已在 .gitignore；提交信息必须带分条正文（commit-msg 钩子会拦，规则见 policies/commit-messages.md）"
  echo "  4) bash quality/run_gate.sh <batch标记> --stage S0 试跑首个批次"
  echo "     —— 示例 gates.conf 含 S1+ 门；不给 --stage 会被拒（不是失败，是缺阶段）"
  echo "  5) 让 AI 从项目根 CLAUDE.md 开始读"
else
  echo "  3) bash quality/run_gate.sh <batch标记> 试跑首个批次（非 git 项目：run 只能当调试记录）"
  echo "  4) 让 AI 从项目根 CLAUDE.md 开始读"
fi
