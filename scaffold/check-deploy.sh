#!/bin/bash
# 布设自检：验证一个由 bootstrap.sh 生成的项目，现在还能不能按 SOP 跑起来
# 用法：bash check-deploy.sh --project <项目根>
# 判据：错误 = 跑不起来（断链 / 缺入口 / 门禁未配置 / 技能装不上）；待办 = 占位没填；警告 = 能跑但有风险
# 退出码：0 无错误；2 有错误
set -uo pipefail
SCAFFOLD="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$SCAFFOLD/.." && pwd)"
usage() {
  cat >&2 <<'EOF'
用法：bash check-deploy.sh --project <项目根> [--deps]
  -p, --project <项目根>   必填
  --deps                   只查 workflow/quality/deps.conf（工具依赖），跳过其余检查
退出码：0 无错误；2 有错误；1 参数错误
EOF
  exit "${1:-0}"
}

PROJECT=""; DEPS_ONLY=0
while [ $# -gt 0 ]; do
  case "$1" in
    -p|--project)
      # 缺值必须显式报错：`shift 2` 在 $#=1 时失败但不移位，会 100% CPU 死循环
      [ $# -ge 2 ] || usage 1
      PROJECT="$2"; shift 2 ;;
    --deps) DEPS_ONLY=1; shift ;;
    -h|--help) usage 0 ;;
    *) echo "未知参数: $1" >&2; usage 1 ;;
  esac
done
[ -n "$PROJECT" ] || { echo "缺 --project <项目根>" >&2; usage 1; }
PROJECT="$(cd "$PROJECT" && pwd)" || exit 1

errs=0; todos=0; warns=0
bad()  { echo "[错误] $*"; errs=$((errs+1)); }
todo() { echo "[待办] $*"; todos=$((todos+1)); }
warn() { echo "[警告] $*"; warns=$((warns+1)); }

# 5b. 工具依赖：声明 / 解析 / 上报，不安装。
# 工具缺失此前只在「跑到那道门」才 FAIL（每个 gate 脚本各有一份 need()），
# 这里把它提前到布设自检：缺什么、从哪来、怎么补，一次说清。
# gate 里的 need() 不删——清单会漂移，闸门不能指望清单，两层不是替换。
trim() { printf '%s' "$1" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//'; }
_dep_ok() {  # $1=PATH 前缀（空=不加） $2=验证命令
  if [ -n "$1" ]; then
    PATH="$1:${PATH:-/usr/local/bin:/usr/bin:/bin}" bash -c "$2" >/dev/null 2>&1
  else
    bash -c "$2" >/dev/null 2>&1
  fi
}
_dep_resolve() {  # $1=PATH 前缀（空=不加） $2=可执行名 -> 打印 command -v 的结果
  if [ -n "$1" ]; then
    PATH="$1:${PATH:-/usr/local/bin:/usr/bin:/bin}" command -v "$2" 2>/dev/null
  else
    command -v "$2" 2>/dev/null
  fi
}
_dep_fix() {  # $1=来源 $2=定位提示 $3=自带路径
  if [ "$1" = "project" ]; then
    printf '按项目文档重布设自带工具到 %s' "$3"
    return
  fi
  case "$2" in
    apt:*|apt-get:*) printf 'sudo apt-get install -y %s' "${2#*:}" ;;
    dnf:*|yum:*)     printf 'sudo dnf install -y %s'     "${2#*:}" ;;
    brew:*)          printf 'brew install %s'            "${2#*:}" ;;
    '')              printf '按项目文档安装' ;;
    *)               printf '手工安装：%s' "$2" ;;
  esac
}
check_deps() {
  local DC="$PROJECT/workflow/quality/deps.conf"
  if [ ! -f "$DC" ]; then
    [ "$DEPS_ONLY" -eq 1 ] && echo "未声明 workflow/quality/deps.conf（可选：不声明就跳过工具依赖检查）"
    return 0
  fi
  local n=0 ready=0 missing=0 mismatch=0
  local line name cmd src hint req ppath where msg r probe
  while IFS= read -r line || [ -n "$line" ]; do
    line="$(trim "${line%%#*}")"
    [ -n "$line" ] || continue
    IFS='|' read -r name cmd src hint req <<< "$line"
    name="$(trim "$name")"; cmd="$(trim "$cmd")"; src="$(trim "$src")"
    hint="$(trim "$hint")"; req="$(trim "$req")"
    if [ -z "$name" ] || [ -z "$cmd" ] || [ -z "$src" ]; then
      bad "workflow/quality/deps.conf 字段不全：$line（至少要 名字|验证命令|来源）"; continue
    fi
    case "$src" in
      system|project|any) ;;
      *) bad "workflow/quality/deps.conf 的 $name 来源非法：$src（只认 system/project/any）"; continue ;;
    esac
    case "$req" in
      ''|required) req=1 ;;
      optional) req=0 ;;
      *) bad "workflow/quality/deps.conf 的 $name 必需性非法：$req（只认 required/optional）"; continue ;;
    esac
    n=$((n+1))
    ppath="$PROJECT${hint:+/$hint}"
    where=""
    # 自带来源必须证明命中的是自带副本：先解析可执行名落到哪，再看那个副本跑不跑得起来。
    # 只看「加了前缀 PATH 后命令能以 0 退出」会把系统副本也算成自带——版本错的工具照样 --version 成功。
    probe=0
    case "$src" in
      project) probe=1 ;;
      any) [ -n "$hint" ] && probe=1 ;;
    esac
    if [ "$probe" -eq 1 ]; then
      r="$(_dep_resolve "$ppath" "${cmd%% *}")"
      if [ -z "$r" ]; then
        where=""
      elif [ "${r#"$ppath"/}" != "$r" ]; then
        if _dep_ok "$ppath" "$cmd"; then where="项目自带 ${hint:-.}"; else where="__broken__"; fi
      elif [ "$src" = "project" ]; then
        where="__mismatch__"
      else
        where="系统"
      fi
    else
      _dep_ok "" "$cmd" && where="系统"
    fi
    if [ "$where" = "__broken__" ]; then
      mismatch=$((mismatch+1))
      msg="$name 项目自带的副本存在但验证命令失败（${ppath}）；按项目文档重布设（验证：$cmd）"
      if [ "$req" -eq 1 ]; then bad "$msg"; else warn "$msg"; fi
    elif [ "$where" = "__mismatch__" ]; then
      mismatch=$((mismatch+1))
      msg="$name 命中的是 $r，但清单要求项目自带（${ppath}）；$(_dep_fix project "$hint" "$ppath")"
      if [ "$req" -eq 1 ]; then bad "$msg"; else warn "$msg"; fi
    elif [ -n "$where" ]; then
      ready=$((ready+1))
      # 就绪项只在 --deps 模式下逐条打印；常规自检保持「只报问题」，否则告警被训练成噪声
      [ "$DEPS_ONLY" -eq 1 ] && echo "[就绪] $name（$where）"
    else
      missing=$((missing+1))
      msg="$name 缺失；补：$(_dep_fix "$src" "$hint" "$ppath")（验证：$cmd）"
      if [ "$req" -eq 1 ]; then bad "$msg"; else warn "$msg"; fi
    fi
  done < "$DC"
  if [ "$n" -gt 0 ]; then
    echo "---"
    echo "依赖: 声明 $n / 就绪 $ready / 缺失 $missing / 来源不符 $mismatch"
  elif [ "$DEPS_ONLY" -eq 1 ]; then
    echo "workflow/quality/deps.conf 没有有效条目（全是注释或空行）"
  fi
}

if [ "$DEPS_ONLY" -eq 1 ]; then
  check_deps
  echo "---"
  echo "项目: $PROJECT"
  echo "错误 $errs / 待办 $todos / 警告 $warns"
  [ "$errs" -eq 0 ] || exit 2
  exit 0
fi

# 1. AI 入口
ENTRY="$PROJECT/CLAUDE.md"
if [ ! -f "$ENTRY" ]; then
  bad "缺项目入口 CLAUDE.md（新 AI 无从下手）——重跑 bootstrap.sh 或从 templates/CLAUDE.md.tpl 补"
else
  for ref in pj-config.md workflow/delivery/工程流程.md workflow/delivery/开发状态.md workflow/delivery/问题台账.md; do
    [ -f "$PROJECT/$ref" ] || bad "CLAUDE.md 指向的 $ref 不存在"
  done
  # 存在不等于生效：项目原有 CLAUDE.md 会被 bootstrap 保留，入口也就没落盘
  for key in pj-config.md 工程流程.md; do
    grep -qF "$key" "$ENTRY" || bad "CLAUDE.md 没有路由到 $key（多半是项目原有文件被保留，入口没写入）"
  done
  # 占位口径与 pj-config 一致：只把「不在路径里」的 <...> 算未填。路径模板
  # （`quality/runs/<日期>/<run>/summary.json`）里的尖括号是路径声明本身，
  # 算成待办会让每个项目长期挂一条假待办。判据：紧邻 / 的 <...> 先剥掉再数。
  n_e="$(sed -E -e 's#/<[^<>]+>#/#g' -e 's#<[^<>]+>/#/#g' "$ENTRY" \
    | grep -c '<[^<>][^<>]*>' || true)"
  [ "$n_e" -gt 0 ] && todo "CLAUDE.md 还有 $n_e 个 <占位> 没填"
fi

# 2. 脚手架锚点
PJ="$PROJECT/pj-config.md"
if [ ! -f "$PJ" ]; then
  bad "缺 pj-config.md"
else
  root="$(sed -n 's/^SCAFFOLD_ROOT:[[:space:]]*//p' "$PJ" | head -1)"
  if [ -z "$root" ]; then
    bad "pj-config.md 无 SCAFFOLD_ROOT（脚手架移动后无法定位规范）"
  elif [ ! -f "$root/scaffold/sop/collaboration-flow.md" ]; then
    bad "SCAFFOLD_ROOT=$root 下找不到 scaffold/sop/collaboration-flow.md"
  elif [ "$root" != "$REPO" ]; then
    warn "SCAFFOLD_ROOT=$root，但当前脚手架在 $REPO（两处不一致，择一改）"
  fi
  # 产物落点是 ISO 判「这一阶段有没有产出」的唯一依据：整段缺失 = 没声明 = 下一阶段不许开工。
  # 占位口径与下面 pj-config 的总计数一致：只把「值以 <...> 开头」算未填；
  # 路径模板里的 <日期>/<卡号> 是声明本身的一部分，不算占位。
  if ! grep -q '^产物落点:' "$PJ"; then
    bad "pj-config.md 缺「产物落点」一节（ISO 按它判产出，未声明 = 没产出）"
  else
    sec_pl="$(awk '
      /^产物落点:/ { f=1; next }
      /^[^[:space:]]/ { f=0 }
      f && /: <[^>]*>/ { n++ }
      END { print n+0 }' "$PJ")"
    [ "${sec_pl:-0}" -gt 0 ] && todo "pj-config.md 的产物落点还有 $sec_pl 个 <占位> 没填（没有就写「无」）"
    # 键在、值为空：既不是声明也不是占位，ISO 按「声明了但空着 = 断链」处理，这里先报出来
    sec_empty="$(awk '
      /^产物落点:/ { f=1; next }
      /^[^[:space:]]/ { f=0 }
      f && /^[[:space:]]+[^:#]+:[[:space:]]*$/ { n++ }
      END { print n+0 }' "$PJ")"
    [ "${sec_empty:-0}" -gt 0 ] && todo "pj-config.md 的产物落点有 $sec_empty 个键是空的（写路径，或写「无」）"
  fi
  n="$(awk '
    /^产物落点:/ { f=1; next }
    /^[^[:space:]]/ { f=0 }
    !f && /: <[^>]*>/ { n++ }
    END { print n+0 }' "$PJ")"
  [ "${n:-0}" -gt 0 ] && todo "pj-config.md 还有 $n 个占位没填"
  # 版本漂移：模板只在 bootstrap 时落盘，脚手架前进后项目里的索引可能已过期
  rec_tag="$(sed -n 's/^脚手架标签:[[:space:]]*//p' "$PJ" | head -1)"
  if [ -n "$rec_tag" ]; then
    cur_tag="$(git -C "${root:-$REPO}" describe --tags --always 2>/dev/null || true)"
    if [ -z "$cur_tag" ]; then
      warn "SCAFFOLD_ROOT 不是 git 仓库或无法识别版本（pj-config 记 $rec_tag）：无法核验版本"
    elif [ "$rec_tag" != "$cur_tag" ]; then
      bad "脚手架版本不一致：pj-config 记 $rec_tag / SCAFFOLD_ROOT 是 $cur_tag（生产项目应指向记录的 tag worktree）"
    elif printf '%s' "$cur_tag" | grep -q -- '-g[0-9a-f]'; then
      warn "SCAFFOLD_ROOT 不在 tag 点上（$cur_tag）；生产项目建议用 tag worktree"
    fi
  else
    # 旧项目没有标签字段：退回短哈希提醒，避免历史项目一升级就红
    rec="$(sed -n 's/^脚手架版本:[[:space:]]*//p' "$PJ" | head -1)"
    cur="$(git -C "${root:-$REPO}" rev-parse --short HEAD 2>/dev/null || true)"
    if [ -n "$rec" ] && [ -n "$cur" ] && [ "$rec" != "$cur" ]; then
      warn "脚手架已更新（pj-config 记 $rec / 当前 $cur）：规范可能变了，核对差异后按需同步"
    fi
  fi
fi

# 3. 模板索引里的绝对路径（脚手架移动后最先断的就是这些）
# 扫描全部已部署模板目标，不只 CLAUDE/工程流程：gen:claude 会把根路径写入多份角色/模板文件。
scan_files=()
if [ -f "$SCAFFOLD/templates/templates.manifest" ]; then
  while IFS='|' read -r _src _dst _mode || [ -n "$_src" ]; do
    _src="$(trim "$_src")"; _dst="$(trim "$_dst")"
    case "$_src" in ''|'#'*) continue ;; esac
    case "$_dst" in *.md|*.conf)
      [ -f "$PROJECT/$_dst" ] && scan_files+=("$PROJECT/$_dst")
      ;;
    esac
  done < "$SCAFFOLD/templates/templates.manifest"
else
  scan_files=("$PROJECT/CLAUDE.md" "$PROJECT/workflow/delivery/工程流程.md")
fi
for f in "${scan_files[@]}"; do
  [ -f "$f" ] || continue
  rel="${f#"$PROJECT"/}"
  # shellcheck disable=SC2016  # 单引号是刻意的：正则里的反引号要被 grep 原样收到
  while IFS= read -r p; do
    case "$p" in *'<'*|*'*'*) continue ;; esac  # 路径模板占位，不是可解析引用
    [ -e "$p" ] && continue
    case "$p" in
      */scaffold/skills/skill-writing-principles.md)
        bad "$rel 索引断链 -> $p（旧路径；改为 $REPO/scaffold/policies/skill-writing-principles.md，或删掉该文件后重跑 bootstrap）"
        ;;
      *)
        bad "$rel 索引断链 -> $p"
        ;;
    esac
  done < <(grep -oE '`/[^`]+`' "$f" 2>/dev/null | tr -d '`' | sort -u)
done

# 4. 装载产物不入库。问 git 本身，不认字面行：`/.claude/` 这类父目录写法同样有效，
# 按行匹配会把已经生效的规则报成缺陷，警告就被训练成噪声了。
if git -C "$PROJECT" rev-parse --git-dir >/dev/null 2>&1; then
  if ! git -C "$PROJECT" check-ignore -q .claude/skills 2>/dev/null; then
    bad ".gitignore 未忽略 .claude/skills（软链含绝对路径，会被提交）"
  fi
  # 脚手架产出必须本地-only：既不能被跟踪，也不能漏掉 ignore
  for p in workflow quality skills CLAUDE.md pj-config.md; do
    if git -C "$PROJECT" ls-files --error-unmatch "$p" >/dev/null 2>&1; then
      bad "$p 已被 git 跟踪；脚手架产出应本地-only（git rm --cached $p）"
    fi
    if ! git -C "$PROJECT" check-ignore -q "$p" 2>/dev/null; then
      bad ".gitignore 未忽略 $p（脚手架产出应本地-only）"
    fi
  done
  # 证据可达靠本地 quality 仓，不靠产品仓；缺独立仓则 runs 无处归档。
  if [ -d "$PROJECT/quality" ]; then
    qtop="$(git -C "$PROJECT/quality" rev-parse --show-toplevel 2>/dev/null || true)"
    qabs="$(cd "$PROJECT/quality" && pwd)"
    if [ -z "$qtop" ] || [ "$qtop" != "$qabs" ]; then
      warn "quality/ 无独立本地证据仓：runs 证据无法归档（重跑 bootstrap 或 git -C quality init -b main）"
    fi
  fi
  if [ -d "$PROJECT/workflow" ]; then
    wtop="$(git -C "$PROJECT/workflow" rev-parse --show-toplevel 2>/dev/null || true)"
    wabs="$(cd "$PROJECT/workflow" && pwd)"
    if [ -z "$wtop" ] || [ "$wtop" != "$wabs" ]; then
      warn "workflow/ 无独立本地工作流仓：进度/台账/报告无法按 workflow/.git 归档（重跑 bootstrap 或 git -C workflow init -b main）"
    fi
  fi
else
  todo "非 git 仓库：无法验证 .gitignore 是否忽略 .claude/skills，git init 后重跑本自检"
fi

# 5. 门禁配置
GC="$PROJECT/workflow/quality/gates.conf"
gates_is_example=0
if [ ! -f "$GC" ]; then
  bad "缺 workflow/quality/gates.conf"
else
  n_gates="$(grep -vcE '^[[:space:]]*(#|$)' "$GC" || true)"
  # 零门禁 = 全链路假绿（run_gate 会 exit 1，这里提前说清是哪份文件）
  [ "${n_gates:-0}" -gt 0 ] || bad "workflow/quality/gates.conf 里没有任何门禁（只有注释/空行）"
  ex_files=( "$SCAFFOLD"/quality/gates.conf.example "$SCAFFOLD"/quality/gates.conf.*.example )
  same_example=0
  for ex in "${ex_files[@]}"; do
    [ -f "$ex" ] || continue
    if cmp -s "$GC" "$ex"; then same_example=1; break; fi
  done
  if [ "$same_example" -eq 1 ]; then
    gates_is_example=1
    bad "workflow/quality/gates.conf 还是示例原文（门禁命令没换成本项目的）"
  # 「还是示例」不能只靠与当前 example 字节比较：示例一改，老部署就全逃过检查（本轮实测过）。
  # 再看内容——所有门禁命令都还是示例里那几条，等于没换。口径只有一条，所以与上面是 elif。
  elif [ "${n_gates:-0}" -gt 0 ]; then
    ex_cmds="$(for ex in "${ex_files[@]}"; do
        [ -f "$ex" ] || continue
        grep -vE '^[[:space:]]*(#|$)' "$ex"
      done | cut -d'|' -f2 | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' | sort -u)"
    n_same=0; n_all=0
    while IFS='|' read -r nm cm _rest || [ -n "$nm" ]; do
      nm="$(printf '%s' "$nm" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
      case "$nm" in ''|'#'*) continue;; esac
      n_all=$((n_all+1))
      cm="$(printf '%s' "$cm" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
      printf '%s\n' "$ex_cmds" | grep -qxF "$cm" && n_same=$((n_same+1))
    done < "$GC"
    if [ "$n_all" -gt 0 ] && [ "$n_same" -eq "$n_all" ]; then
      gates_is_example=1
      bad "workflow/quality/gates.conf 的命令全部来自示例（没换成本项目的）"
    fi
  fi
fi
[ -f "$PROJECT/quality/run_gate.sh" ] || bad "缺 quality/run_gate.sh"
[ -f "$PROJECT/quality/aggregate_quality.py" ] || bad "缺 quality/aggregate_quality.py（CLAUDE.md 的分析环命令跑不了）"
[ -f "$PROJECT/quality/rotate_records.py" ] || bad "缺 quality/rotate_records.py（进度/台账无法按天+20KB 轮转）"

# 5a. 质量能力声明：C1-C7 是项目侧判据，缺声明 = 该能力不可判。
# 新项目由 bootstrap 落模板；老项目重跑 bootstrap 后补齐。占位是待办，缺行是错误。
QG="$PROJECT/docs/quality-gates.md"
# 缺文件由 8d 的模板部署一致性检查报；这里只判文件存在时的内容。
if [ -f "$QG" ]; then
  n_qg="$(grep -c '<[^<>][^<>]*>' "$QG" || true)"
  [ "${n_qg:-0}" -gt 0 ] && todo "docs/quality-gates.md 还有 $n_qg 个 <占位> 没填"
  miss=""
  for c in C1 C2 C3 C4 C5 C6; do
    grep -qE "^\|[[:space:]]*$c([[:space:]]|\|)" "$QG" || miss="$miss $c"
  done
  [ -z "$miss" ] || bad "docs/quality-gates.md 缺能力行：$miss"
  # C7 是否适用取决于项目有没有公开面，脚本判不了，缺失只提示：
  # 无公开面的项目应写「不适用 + 理由」，留空等于让读者猜。
  grep -qE '^\|[[:space:]]*C7([[:space:]]|\|)' "$QG" || warn "docs/quality-gates.md 未声明 C7 API 契约面（无公开面请写「不适用 + 理由」）"

  # 5a-2. 声明 ↔ 执行对账：quality-gates.md 写了工具，gates.conf 里没有对应命令，
  #       就是「有声明、无执行门」——该能力永远绿。gates.conf 本身是示例原文时跳过：
  #       那份文件已单独报过，再逐条点名只是把同一个根因说六遍。
  if [ -f "$GC" ] && [ "${gates_is_example:-0}" -eq 0 ]; then
    # 聚合门禁（一条命令内部跑多个工具）允许 quality-gates.md 的命令列直接写
    # gates.conf 的门禁名；按门禁名命中即视为该能力已接入，不再猜命令文本里的工具名。
    gate_names="$(grep -vE '^[[:space:]]*#' "$GC" | awk -F'|' 'NF { n=$1; gsub(/^[[:space:]]+|[[:space:]]+$/, "", n); if (n != "") print n }')"
    while IFS= read -r qline; do
      [ -n "$qline" ] || continue
      qcap="$(printf '%s' "$qline" | cut -d'|' -f2 | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
      qcmd="$(printf '%s' "$qline" | cut -d'|' -f5)"
      covered=0
      while IFS= read -r gname; do
        [ -n "$gname" ] || continue
        if printf '%s' "$qcmd" | grep -qF -- "$gname"; then covered=1; break; fi
      done <<< "$gate_names"
      [ "$covered" -eq 1 ] && continue
      qtool="$(printf '%s' "$qline" | cut -d'|' -f4 | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' | tr '/、' '  ')"
      case "$qtool" in *"<"*) continue ;; esac
      tname="$(printf '%s' "$qtool" | tr -d '`' | awk '{for(i=1;i<=NF;i++) if ($i ~ /^[A-Za-z][A-Za-z0-9._+-]*$/) {print $i; exit}}')"
      case "$tname" in
        bash|sh|python|python3|cmake|make|ctest|node)
          tname="$(printf '%s' "$qtool" | tr -d '`' | awk '{for(i=2;i<=NF;i++) if ($i ~ /^[A-Za-z][A-Za-z0-9._+-]*$/ && $i !~ /^-/) {print $i; exit}}')" ;;
        # 编译器由构建系统调用：声明写编译器名、执行是 cmake 门，属正常
        gcc|g++|clang|clang++|cc|c++|ld|ar) tname="" ;;
      esac
      [ -n "$tname" ] || continue
      # 注释里提到不算接线：写「clang-tidy 配置在 .clang-tidy」不等于有门跑它
      grep -vE '^[[:space:]]*#' "$GC" | grep -qiF -- "$tname" ||
        warn "$qcap 声明了 $tname，但 gates.conf 里没有对应命令——该能力没有执行门"
    done <<< "$(grep -E '^\|[[:space:]]*C[1-7]' "$QG")"
  fi
fi

# 5b. 工具依赖（workflow/quality/deps.conf 不存在就整段跳过）
check_deps

# 6. 技能清单与装载
CONF="$PROJECT/skills/skills.conf"
if [ ! -f "$CONF" ]; then
  bad "缺 skills/skills.conf（技能清单是唯一权威）"
else
  if ! bash "$SCAFFOLD/install-skills.sh" --project "$PROJECT" --check >/dev/null 2>&1; then
    # user 级安装是合法形态（README/SOP 都允许），与下面 worktree 分支同一判据。
    # 但不能只看目录在不在：目录存在而技能没链上，等于放行一个空目录。
    if bash "$SCAFFOLD/install-skills.sh" --project "$PROJECT" --user --check >/dev/null 2>&1; then
      warn "项目级技能未装，当前靠 user 级 ~/.claude/skills 兜底（清单对项目不生效）"
    else
      bad "技能装载未就绪——跑 install-skills.sh --project $PROJECT 看明细"
    fi
  fi
  # 7. 并行执行形态：worktree 里必须也有技能
  if git -C "$PROJECT" rev-parse --git-dir >/dev/null 2>&1; then
    wts="$(git -C "$PROJECT" worktree list --porcelain 2>/dev/null | sed -n 's/^worktree //p')"
    n_wt="$(printf '%s\n' "$wts" | grep -c . || true)"
    if [ "${n_wt:-0}" -gt 1 ]; then
      naked=""
      while IFS= read -r wt; do
        [ -n "$wt" ] || continue
        [ -d "$wt/.claude/skills" ] || naked="$naked $wt"
      done <<< "$wts"
      if [ -n "$naked" ]; then
        if [ -d "$HOME/.claude/skills" ]; then
          warn "有 $n_wt 个 worktree，其中这些没有 .claude/skills：$naked（当前靠 user 级安装兜底，清单对工作树无效）"
        else
          bad "worktree 无技能且无 user 级安装：$naked（执行期 subagent 拿不到技能）"
        fi
      fi
    fi
  fi
fi

# 6b. 技能库自检：router / catalog / 默认清单三者一致
if command -v python3 >/dev/null 2>&1 && [ -f "$SCAFFOLD/skill-lint.py" ]; then
  if ! python3 "$SCAFFOLD/skill-lint.py" >/dev/null 2>&1; then
    bad "技能库自检失败——跑 python3 $SCAFFOLD/skill-lint.py 看明细"
  fi
else
  warn "跳过技能库自检：缺 python3 或 $SCAFFOLD/skill-lint.py"
fi

# 6c. 项目侧技能路由：router → 项目清单（警告）；卡.md 必装技能名（错误）
if command -v python3 >/dev/null 2>&1 && [ -f "$SCAFFOLD/skill-lint.py" ]; then
  routing_out="$(python3 "$SCAFFOLD/skill-lint.py" --project "$PROJECT" 2>&1)"; routing_rc=$?
  if [ "$routing_rc" -ne 0 ]; then
    [ -n "$routing_out" ] && printf '%s\n' "$routing_out"
    bad "项目技能路由/任务卡自检失败（见上）"
  elif [ -n "$routing_out" ]; then
    printf '%s\n' "$routing_out"
    warn "项目技能路由有提示（见上，不阻塞）"
  fi
fi

# 7b. 角色定义装载（.claude/agents）。清单里没有 [agents] 分组是合法形态：不是每个项目都派子角色，
# 所以这里只在「声明了却装不上」时报警；声明了就等于承认角色定义影响产出，装不上必须挡住。
if grep -q '^\[agents\]' "$CONF" 2>/dev/null; then
  if ! bash "$SCAFFOLD/install-agents.sh" --project "$PROJECT" --check >/dev/null 2>&1; then
    bad "角色定义未装就绪——跑 bash $SCAFFOLD/install-agents.sh --project $PROJECT 看明细"
  fi
  # 角色定义的「开工先读」路径必须存在；缺了 agent 会在执行时少上下文
  agent_names="$(awk '/^\[agents\]/{f=1;next} /^\[/{f=0} f && $0 !~ /^#/ && NF {print $1}' "$CONF" 2>/dev/null)"
  for a in $agent_names; do
    af="$SCAFFOLD/agents/$a.md"
    [ -f "$af" ] || continue
    while IFS= read -r p; do
      case "$p" in
        skills/*|scaffold/*) target="${root:-$REPO}/$p" ;;
        *) target="$PROJECT/$p" ;;
      esac
      [ -e "$target" ] || bad "agent $a.md 的开工先读路径不存在：$p"
    done < <(grep -oE '`[^`]+`' "$af" 2>/dev/null | tr -d '`' | grep -E '^(pj-config\.md$|workflow/delivery/|docs/|CLAUDE\.md$|skills/|scaffold/)' | grep -v '[<*$ ]' | sort -u)
  done
  # 与技能同一判据：软链含绝对路径，进了库换台机器就是断链
  if git -C "$PROJECT" rev-parse --git-dir >/dev/null 2>&1; then
    if ! git -C "$PROJECT" check-ignore -q .claude/agents 2>/dev/null; then
      bad ".gitignore 未忽略 .claude/agents（角色定义软链含绝对路径，会被提交）"
    fi
  else
    todo "非 git 仓库：无法验证 .gitignore 是否忽略 .claude/agents，git init 后重跑本自检"
  fi
fi

# 8. 回流入口与偏离台账
[ -f "$PROJECT/workflow/delivery/回流候选.md" ] || warn "缺 workflow/delivery/回流候选.md（项目 → 脚手架无回路）"
[ -f "$PROJECT/workflow/delivery/偏离记录.md" ] || warn "缺 workflow/delivery/偏离记录.md（偏离无台账，收尾无从回灌）"

# 8b. 进度：卡片状态的唯一落点。只查「卡片」表：「closed 必须有证据」「状态在枚举内」。
# 不查里程碑表——它的列不同，状态又是枚举子集，混查会造出假阳性。
PROG="$PROJECT/workflow/delivery/进度.md"
if [ ! -f "$PROG" ]; then
  bad "缺 workflow/delivery/进度.md（卡片做到哪没有落点，只能靠问人）"
else
  prog_bad="$(awk -F'|' '
    /^## / { in_cards = ($0 ~ /^## 卡片/) ? 1 : 0; next }
    !in_cards || $0 !~ /^\|/ || NF < 7 { next }
    {
      id=$2; st=$5; ev=$6
      gsub(/^[ \t]+|[ \t]+$/, "", id); gsub(/^[ \t]+|[ \t]+$/, "", st); gsub(/^[ \t]+|[ \t]+$/, "", ev)
      if (id == "卡号" || id ~ /^-+$/) next
      if (st != "planned" && st != "open" && st != "fixing" && st != "verifying" && st != "closed" && st != "wontfix")
        { print id " 的状态不在枚举内: [" st "]"; next }
      if (st == "closed" && (ev == "" || ev == "—" || ev == "-"))
        print id " 已 closed 但没有证据（commit / run / 报告路径都算）"
    }' "$PROG")"
  if [ -n "$prog_bad" ]; then
    while IFS= read -r line; do bad "进度.md: $line"; done <<< "$prog_bad"
  fi
fi


# 8b-2. 问题台账：状态枚举 + 终止态根因/验证方式/关闭时间完整性
LEDGER="$PROJECT/workflow/delivery/问题台账.md"
if [ -f "$LEDGER" ]; then
  ledger_bad="$(awk -F'|' '
    function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
    function clean(s) { s = trim(s); gsub(/`|\*/, "", s); return trim(s) }
    function filled(s) { s = clean(s); return s != "" && s != "-" && s != "—" && s != "–" }
    /^## / { sec = $0; next }
    /^\|/ {
      if (sec ~ /记录字段/ && !rec_hdr && $0 ~ /编号/ && $0 ~ /状态/) {
        for (i = 1; i <= NF; i++) {
          v = trim($i)
          if (v == "编号") rid_i = i
          else if (v == "状态") rst_i = i
          else if (v == "证据定位") rev_i = i
          else if (v == "验证方式") rver_i = i
          else if (v == "关闭时间") rcls_i = i
        }
        rec_hdr = 1; next
      }
      if (sec ~ /根因栏/ && !root_hdr && $0 ~ /编号/ && $0 ~ /根因/) {
        for (i = 1; i <= NF; i++) {
          v = trim($i)
          if (v == "编号") oid_i = i
          else if (v == "根因") orc_i = i
          else if (v == "根因类别") ocat_i = i
          else if (v == "本可被哪道门禁发现") ogate_i = i
          else if (v == "反例检验") octr_i = i
        }
        root_hdr = 1; next
      }
      if ($0 ~ /^\|[-|[:space:]]+\|$/) next
      if (sec ~ /记录字段/ && rec_hdr) {
        id = clean($rid_i); st = tolower(clean($rst_i))
        if (id == "" || id == "编号") next
        if (st != "open" && st != "fixing" && st != "verifying" && st != "closed" && st != "wontfix") {
          print id " 的状态不在枚举内: [" st "]"; next
        }
        if (st == "closed" || st == "wontfix") {
          term[id] = st
          if (!filled($rev_i)) print id " 状态 " st " 但证据定位为空"
          if (!filled($rver_i)) print id " 状态 " st " 但验证方式为空"
          if (!filled($rcls_i)) print id " 状态 " st " 但关闭时间为空"
        }
        next
      }
      if (sec ~ /根因栏/ && root_hdr) {
        id = clean($oid_i)
        if (id == "" || id == "编号") next
        root[id] = filled($orc_i) && filled($ocat_i) && filled($ogate_i) && filled($octr_i)
        next
      }
    }
    END {
      for (id in term) {
        if (!(id in root) || !root[id]) print id " 状态 " term[id] " 但根因栏未补齐（根因/类别/门禁/反例）"
      }
    }' "$LEDGER" 2>/dev/null)"
  if [ -n "$ledger_bad" ]; then
    while IFS= read -r line; do bad "问题台账.md: $line"; done <<< "$ledger_bad"
  fi
fi

# 8c. 常驻链预算：链上文件每轮对话都要读，它们的大小直接决定推理空间。
# 常驻链预算判据用总字节而不是行数：中文行与英文行差 3 倍，按行数算会被长行逃过去。
# 常驻链总预算超限只 warn：未到归档条件的当前批也会计入；单记录文件超 20KB 下面单独 bad，必须先切归档。
CHAIN_FILES="CLAUDE.md pj-config.md workflow/delivery/工程流程.md docs/quality-gates.md workflow/delivery/进度.md workflow/delivery/开发状态.md workflow/delivery/问题台账.md"
BUDGET_KB="${CHAIN_BUDGET_KB:-60}"
RECORD_MAX_KB="${RECORD_MAX_KB:-20}"
chain_total=0; chain_detail=""
for f in $CHAIN_FILES; do
  [ -f "$PROJECT/$f" ] || continue
  bytes=$(( $(wc -c < "$PROJECT/$f") ))
  kb=$(( (bytes + 1023) / 1024 ))
  chain_total=$((chain_total + kb))
  # 单文件超过总预算的一半就点名：它一定是主因
  [ "$kb" -gt $((BUDGET_KB / 2)) ] && chain_detail="$chain_detail $(basename "$f")=${kb}KB"
done
if [ "$chain_total" -gt "$BUDGET_KB" ]; then
  warn "常驻链 ${chain_total}KB > 预算 ${BUDGET_KB}KB（超出的应拆到归档，只留当前批与未决）${chain_detail:+；主因：$chain_detail}"
fi
# 活跃记录文件按天 + 大小切割：单文件超过 20KB 必须先归档，不靠下一次检查再拆。
for f in workflow/delivery/进度.md workflow/delivery/问题台账.md; do
  [ -f "$PROJECT/$f" ] || continue
  bytes=$(( $(wc -c < "$PROJECT/$f") ))
  if [ "$bytes" -gt $((RECORD_MAX_KB * 1024)) ]; then
    bad "$f 超过 ${RECORD_MAX_KB}KB：先运行 python3 quality/rotate_records.py --project . 切割归档"
  fi
done
# 拆过却没留索引 = 证据被埋：归档目录里有文件，主文件里就必须能查到往哪找，
# 否则「台账唯一落点」变成了「有人记得就行」。
ADIR="$PROJECT/workflow/delivery/archive"
if [ -d "$ADIR" ] && [ -n "$(ls -A "$ADIR" 2>/dev/null)" ]; then
  if [ -f "$PROJECT/workflow/delivery/开发状态.md" ] && ! grep -q '归档' "$PROJECT/workflow/delivery/开发状态.md"; then
    bad "workflow/delivery/archive/ 里已有文件，但 开发状态.md 没有归档索引（拆出去的东西查不回来）"
  fi
  for f in 进度.md 问题台账.md; do
    [ -f "$PROJECT/workflow/delivery/$f" ] || continue
    idx_block="$(awk '/^## 归档索引/{f=1;next} /^## /{f=0} f' "$PROJECT/workflow/delivery/$f")"
    printf '%s\n' "$idx_block" | grep -q 'archive/' \
      || bad "workflow/delivery/archive/ 里已有文件，但 $f 的归档索引没有 archive/ 链接（拆出去的东西查不回来）"
  done
fi

# 8d. 模板部署一致性。清单是唯一权威：新项目漏了模板，格式就退回靠记忆维持。
# 实测过一次：两个模板被策略引用、却从没进过 bootstrap 的 put 列表——引用检查干净，
# 部署面缺失。判据只看「清单声明的目标在不在」，不看项目是否真的用了它。
MANIFEST="$SCAFFOLD/templates/templates.manifest"
if [ -f "$MANIFEST" ]; then
  n_tpl=0
  while IFS='|' read -r t_src t_dst t_mode || [ -n "$t_src" ]; do
    t_src="$(printf '%s' "$t_src" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
    t_dst="$(printf '%s' "$t_dst" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
    case "$t_src" in ''|'#'*) continue ;; esac
    n_tpl=$((n_tpl+1))
    [ -f "$SCAFFOLD/templates/$t_src" ] \
      || bad "模板清单的源不存在：templates/$t_src（脚手架自身损坏）"
    [ -f "$PROJECT/$t_dst" ] \
      || bad "缺 $t_dst（模板清单要求；从 $SCAFFOLD/templates/$t_src 补齐或重跑 bootstrap）"
  done < "$MANIFEST"
  [ "$n_tpl" -gt 0 ] || bad "模板清单为空：$MANIFEST"
fi

# 8b. 术语表：存在但仍是模板占位，commit 的「白话解释」就没有落点
GLOSSARY="$PROJECT/workflow/delivery/术语表.md"
if [ -f "$GLOSSARY" ] && grep -q '<术语>' "$GLOSSARY"; then
  todo "术语表还有占位没填：workflow/delivery/术语表.md（commit/评审的术语解释落点）"
fi

# 8e. 待办索引：README 是唯一入口，索引与条目必须双向一致且指向真实文件
TODO_DIR="$PROJECT/workflow/delivery/todo"
if [ -f "$TODO_DIR/README.md" ]; then
  n_idx="$(grep -cE '^\| *\[T-[0-9]{8}-' "$TODO_DIR/README.md" || true)"
  n_todo="$(ls "$TODO_DIR"/T-*.md 2>/dev/null | wc -l || true)"
  if [ "${n_idx:-0}" -ne "${n_todo:-0}" ]; then
    todo "待办索引与条目不一致：索引 ${n_idx:-0} 行 / 条目 $n_todo 个"
  fi
  while IFS= read -r t; do
    [ -f "$TODO_DIR/$t" ] || bad "待办索引指向不存在的条目：$t"
  done < <(grep -oE '\]\([^)]+\.md\)' "$TODO_DIR/README.md" | sed -E 's/^\]\(|\)$//g' | grep -v '<' | sort -u)
fi

# 9. 证据链前置：没有仓库 / 没有 commit，run_gate 的 commit 永远为空，一条证据也攒不下
if ! git -C "$PROJECT" rev-parse --git-dir >/dev/null 2>&1; then
  warn "不是 git 仓库：门禁 run 拿不到 commit，只能当调试记录（git init -b main 后做首次提交）"
else
  n_commit="$(git -C "$PROJECT" rev-list --count HEAD 2>/dev/null || echo 0)"
  [ "${n_commit:-0}" -eq 0 ] && warn "仓库还没有任何 commit：门禁 run 的 commit 为空，不是证据级"
fi

# 10. 两个飞轮闸门：批次表 + 提交信息钩子。缺了它们，复盘与提交规范都只剩文档
[ -f "$PROJECT/quality/check-flywheel.sh" ] \
  || bad "缺 quality/check-flywheel.sh：run_gate 的批次前置会静默跳过，飞轮退回靠记性"
# 存在还不够：判据本身可能已经失效（实测过——路径基准写错后连续数周只报「路径不存在」，
# 内容判据从未生效，因为脚本「从不报错」）。用负样本自检确认它还能红。
if [ -f "$PROJECT/quality/check-flywheel.sh" ]; then
  bash "$PROJECT/quality/check-flywheel.sh" --selftest >/dev/null 2>&1 \
    || bad "quality/check-flywheel.sh --selftest 未通过：判据可能已失效（永远 exit 0 等于没有检查）"
fi
[ -f "$PROJECT/quality/commit-lint.sh" ] \
  || warn "缺 quality/commit-lint.sh：提交信息规范没有执行路径"
if [ -f "$PROJECT/quality/commit-lint.sh" ]; then
  # 判据自己也可能坏：好样例被拒 / 坏样例放行，等于没有闸。用脚本内置自检验一次。
  bash "$PROJECT/quality/commit-lint.sh" --selftest >/dev/null 2>&1 \
    || bad "quality/commit-lint.sh --selftest 未通过：好样例被拒或坏样例放行（旧版脚本请重跑 bootstrap）"
  # TYPES 冻结；项目配置覆盖会被 commit-lint 拒绝，但别等到提交才发现。
  CL_CONF="$PROJECT/workflow/quality/commit-lint.conf"
  if [ -f "$CL_CONF" ] && grep -qE '^[[:space:]]*TYPES=' "$CL_CONF"; then
    ptypes="$(bash -c 'set -u; . "$1" >/dev/null 2>&1; printf "%s" "${TYPES:-}"' _ "$CL_CONF" 2>/dev/null || true)"
    ctypes="$(sed -n "s/^TYPES='\(.*\)'$/\1/p" "$PROJECT/quality/commit-lint.sh" | head -1)"
    if [ "$ptypes" != "$ctypes" ]; then
      bad "workflow/quality/commit-lint.conf 覆盖 TYPES（${ptypes:-空}），与冻结枚举（${ctypes:-空}）分叉；删掉 TYPES 行"
    fi
  fi
fi
if git -C "$PROJECT" rev-parse --git-dir >/dev/null 2>&1; then
  top="$(git -C "$PROJECT" rev-parse --show-toplevel 2>/dev/null || true)"
  if [ "$top" = "$PROJECT" ]; then
    # 钩子不一定在 .git/hooks：core.hooksPath 可能指向 tools/hooks 等目录。
    # 只查 .git/hooks/commit-msg 会把「钩子已搬走但没搬 commit-msg」误判成就绪。
    hp="$(git -C "$PROJECT" config --get core.hooksPath 2>/dev/null || true)"
    if [ -n "$hp" ]; then
      case "$hp" in
        /*)  hook="$hp/commit-msg" ;;
        '~/'*) hook="$HOME/${hp#\~/}/commit-msg" ;;
        *)   hook="$PROJECT/$hp/commit-msg" ;;
      esac
      where="core.hooksPath=$hp"
    else
      hook_rel="$(git -C "$PROJECT" rev-parse --git-path hooks/commit-msg 2>/dev/null || true)"
      case "$hook_rel" in
        '') hook="$PROJECT/.git/hooks/commit-msg" ;;
        /*) hook="$hook_rel" ;;
        *)  hook="$PROJECT/$hook_rel" ;;
      esac
      where=".git/hooks"
    fi
    if [ ! -f "$hook" ]; then
      bad "commit-msg 未生效：$hook 不存在（$where）；提交信息检查不会跑，重跑 bootstrap 或把 commit-msg 装到该目录"
    elif [ ! -x "$hook" ]; then
      bad "commit-msg 不可执行：$hook"
    elif ! grep -q 'commit-lint\.sh' "$hook" 2>/dev/null; then
      warn "commit-msg 存在但没调 commit-lint.sh（$hook，可能是项目自己的钩子）"
    fi
  fi
fi
if [ -f "$PROG" ]; then
  grep -q '^## 批次' "$PROG" || bad "进度.md 缺「批次」一节：run_gate 的批次前置无表可读，飞轮不会自动转"
fi

echo "---"
echo "项目: $PROJECT"
echo "错误 $errs / 待办 $todos / 警告 $warns"
if [ "$errs" -gt 0 ]; then
  echo "建议：bash $SCAFFOLD/migrate-project.sh --project $PROJECT [--worktrees]  # 安全机械对齐；剩余业务债脚本只打印建议"
  exit 2
fi
exit 0
