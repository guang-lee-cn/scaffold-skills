#!/bin/bash
# 飞轮自检：批次关闭时问三个问题——复盘写了吗、规则命中表填了吗、回流候选裁决了吗
# 用法：bash check-flywheel.sh --project <项目根> [--batch <日期目录>]
#       bash check-flywheel.sh --project <项目根> --gate-batches   # 门禁前置：上一批没关就不许开下一批
# 判据：错误 = 飞轮这轮没转（下一轮脚手架不会变好）；待办 = 有零命中规则等着退役
# 退出码：0 无错误；2 有错误；1 参数错误
set -uo pipefail
PROJECT=""; BATCH=""; GATE_BATCHES=0; SELFTEST=0
usage() { sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//'; }
while [ $# -gt 0 ]; do
  case "$1" in
    -p|--project) [ $# -ge 2 ] || { usage >&2; exit 1; }
                  PROJECT="$2"; shift 2 ;;
    -b|--batch)   [ $# -ge 2 ] || { usage >&2; exit 1; }
                  BATCH="$2"; shift 2 ;;
    --gate-batches) GATE_BATCHES=1; shift ;;
    --selftest)   SELFTEST=1; shift ;;
    -h|--help)    usage; exit 0 ;;
    *) echo "未知参数: $1" >&2; exit 1 ;;
  esac
done

# ── 负样本自检：本文件自己必须能红 ─────────────────────────────────────────────
# 为什么需要：飞轮真正危险的坏法不是崩溃，而是**永远 exit 0**——那和没有检查等价。
# 2026-11 实测过一次：复盘路径基准写错，脚本连续数周只报「路径不存在」，
# 内容判据（规则命中表 / 批次指标）从未生效，而没人发现，因为它"从不报错"。
if [ "$SELFTEST" -eq 1 ]; then
  T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
  HDR='## 批次\n\n| 批次 | 范围 | 开始 | 状态 | 复盘 |\n|---|---|---|---|---|\n'
  # 负样本 1：最后一批已关闭，复盘列为空
  mkdir -p "$T/a/workflow/delivery/2026-01-01"
  printf "$HDR| 假批 | 负样本 | 2026-01-01 | 已关闭 | — |\n" \
    > "$T/a/workflow/delivery/进度.md"
  FLYWHEEL_RETRO_BASE=2026-01-01 bash "$0" --project "$T/a" >/dev/null 2>&1; rc=$?
  if [ "$rc" -ne 2 ]; then
    echo "[自检失败] 负样本 1（最后一批已关闭无复盘）应判红 exit 2，实得 $rc —— 判据已失效" >&2
    exit 1
  fi
  # 负样本 2：更早的已关闭批次复盘路径不存在，最后一批进行中
  mkdir -p "$T/b/workflow/delivery/2026-01-01" "$T/b/workflow/delivery/2026-01-02"
  printf "$HDR| 假批1 | 负样本 | 2026-01-01 | 已关闭 | 不存在.md |\n| 假批2 | 负样本 | 2026-01-02 | 进行中 | — |\n" \
    > "$T/b/workflow/delivery/进度.md"
  FLYWHEEL_RETRO_BASE=2026-01-01 bash "$0" --project "$T/b" >/dev/null 2>&1; rc=$?
  if [ "$rc" -ne 2 ]; then
    echo "[自检失败] 负样本 2（历史已关闭批次复盘路径不存在）应判红 exit 2，实得 $rc —— 判据已失效" >&2
    exit 1
  fi
  FLYWHEEL_RETRO_BASE=2026-01-01 bash "$0" --project "$T/a" --gate-batches >/dev/null 2>&1; rc=$?
  if [ "$rc" -ne 2 ]; then
    echo "[自检失败] 负样本 3（--gate-batches 对已关闭缺复盘批次）应判红 exit 2，实得 $rc —— 判据已失效" >&2
    exit 1
  fi
  echo "[自检通过] 三个负样本均判红（最后一批缺复盘 / 历史批次复盘路径不存在 / 关批缺复盘拦截下一批）"
  exit 0
fi

[ -n "$PROJECT" ] || { echo "缺 --project <项目根>" >&2; exit 1; }
PROJECT="$(cd "$PROJECT" && pwd)" || exit 1

errs=0; todos=0
bad()  { echo "[错误] $*"; errs=$((errs+1)); }
todo() { echo "[待办] $*"; todos=$((todos+1)); }

DOCS="$PROJECT/workflow/delivery"
PROG="$DOCS/进度.md"
check_tracked_report() {
  local f="$1" rel
  [ -d "$PROJECT/workflow/.git" ] || return 0
  case "$f" in "$DOCS"/*) ;; *) return 0 ;; esac
  rel="${f#"$DOCS"/}"
  git -C "$PROJECT/workflow" ls-files --error-unmatch "delivery/$rel" >/dev/null 2>&1 \
    || bad "复盘报告未纳入 workflow/.git：delivery/$rel（先 git -C workflow add/commit 再关批）"
}
retro_path() {
  local pr="$1" prel
  prel="$(printf '%s' "$pr" | awk -F'`' 'NF > 1 { print $2; exit }')"
  if [ -z "$prel" ]; then
    case "$pr" in ''|—|-|无|无（*|无\(*) prel="" ;; *) prel="$pr" ;; esac
  fi
  printf '%s' "$prel"
}

# ── 门禁前置：上一批没关门，这一批就没法开工 ─────────────────────────────────
# 为什么放在门禁里而不是写在 SOP 里：全自动流程没有外部触发者，「记得复盘」不可执行；
# 「这一批第一次跑门禁必然失败」才可执行。表不存在或为空 = 还没开始分批次，放行。
#
# 判据分两段，别把「进行中」也拦掉：
#   · 除最后一行外，全部必须「已关闭」——这就是「上一批没关，下一批起不来」；
#   · 最后一行是当前批：`进行中` 放行（批内要跑门禁），`待复盘` 拦下（活干完了，先关批）。
# 早期版本把任何非「已关闭」都算未关，结果是批内第一次跑门禁就红，规则本身不可用。
if [ "$GATE_BATCHES" -eq 1 ]; then
  if [ -f "$PROG" ]; then
    rows="$(awk -F'|' '
      /^## 批次/ {f=1; next}
      /^## /    {f=0}
      f && /^\|/ && $0 !~ /^\|[-|[:space:]]+\|$/ && $2 !~ /批次/ {
        b=$2; s=$5; r=$6
        gsub(/^[ \t]+|[ \t]+$/, "", b); gsub(/^[ \t]+|[ \t]+$/, "", s); gsub(/^[ \t]+|[ \t]+$/, "", r)
        print b "\t" s "\t" r
      }' "$PROG")"
    if [ -n "$rows" ]; then
      total="$(printf '%s\n' "$rows" | grep -c '' || true)"
      i=0
      blocked=0
      while IFS="$(printf '\t')" read -r label state retro; do
        i=$((i + 1))
        if [ "$i" -lt "$total" ]; then
          if [ "$state" != "已关闭" ]; then
            bad "更早的批次还没关闭：$label（$state）"
            blocked=1
          fi
        else
          case "$state" in
            进行中) ;;
            已关闭)
              prel="$(retro_path "$retro")"
              if [ -z "$prel" ] || { [ ! -f "$DOCS/$prel" ] && [ ! -f "$PROJECT/$prel" ]; }; then
                bad "最后一批「$label」已关闭但复盘路径缺失或不存在：${prel:-—}（先补报告路径再开下一批）"
                blocked=1
              fi ;;
            待复盘)
              bad "最后一批「$label」在待复盘：先把复盘报告写完、批次行改成「已关闭」再跑门禁"
              blocked=1 ;;
            *)
              bad "最后一批「$label」状态无法识别：$state（只允许 进行中/待复盘/已关闭）"
              blocked=1 ;;
          esac
        fi
      done <<EOF
$rows
EOF
      if [ "$blocked" -ne 0 ]; then
        echo "---"; echo "错误 $errs / 待办 $todos"; exit 2
      fi
      echo "[通过] 更早批次均已关闭，当前批「$(printf '%s\n' "$rows" | tail -1 | cut -f1)」状态允许跑门禁"
    else
      echo "[通过] 批次表还没有数据行（首批属正常）"
    fi
  else
    todo "没有进度.md 的批次表，跳过批次门禁（新项目首批属正常）"
  fi
  exit 0
fi

# 新项目没有批次数据行：不做批次关闭检查（--gate-batches 分支已放行）
batch_count="$(awk -F'|' '
  /^## 批次/ {f=1; next}
  /^## /    {f=0}
  f && /^\|/ && $0 !~ /^\|[-|[:space:]]+\|$/ && $2 !~ /批次/ { n++ }
  END { print n+0 }' "$PROG" 2>/dev/null || true)"
if [ ! -f "$PROG" ] || [ "${batch_count:-0}" -eq 0 ]; then
  echo "[跳过] 进度.md 尚无批次数据行（尚未开批）"
  exit 0
fi
# 批次目录：显式指定 > 最新的 20xx-xx-xx 目录
if [ -z "$BATCH" ]; then
  BATCH="$(find "$DOCS" -maxdepth 1 -type d -name '20[0-9][0-9]-[0-9][0-9]-[0-9][0-9]' 2>/dev/null | sort | tail -1)"
fi
[ -n "$BATCH" ] || { bad "找不到批次目录（$DOCS 下没有 20xx-xx-xx）"; echo "---"; echo "错误 $errs / 待办 $todos"; exit 2; }

# 1. 复盘报告：批末必须有一份，且规则命中表填了
#
# 路径以批次表为准：同一天可以有两批，两条批次行都写在同一个日期目录里。
# 只按「日期目录/复盘报告.md」找，第二批会拿到第一批的报告——校验照样通过，内容却是别人的。
# 所以先看批次表最后一行的「复盘」列：给了路径就以它为准，给了却不存在就是错，不退回猜测。
RETRO=""; last_state=""; report_error=0
if [ -f "$PROG" ]; then
  last_row="$(awk -F'|' '
    /^## 批次/ {f=1; next}
    /^## /     {f=0}
    f && /^\|/ && $0 !~ /^\|[-|[:space:]]+\|$/ && $2 !~ /批次/ {
      s=$5; r=$6
      gsub(/^[ \t]+|[ \t]+$/, "", s); gsub(/^[ \t]+|[ \t]+$/, "", r)
      ls=s; lr=r
    }
    END { print (ls == "" ? "" : ls) "\t" (lr == "" ? "" : lr) }' "$PROG")"
  last_state="$(printf '%s' "$last_row" | cut -f1)"
  last_retro="$(printf '%s' "$last_row" | cut -f2)"
  # 复盘列允许写成 `路径`（附注）：取反引号里的路径；没写反引号的裸路径也认。
  retro_rel="$(retro_path "$last_retro")"
  if [ -n "$retro_rel" ]; then
    if [ -f "$DOCS/$retro_rel" ]; then
      RETRO="$DOCS/$retro_rel"
      check_tracked_report "$RETRO"
    elif [ -f "$PROJECT/$retro_rel" ]; then
      RETRO="$PROJECT/$retro_rel"
    else
      bad "批次表最后一行的复盘路径不存在：$retro_rel（路径以该列为准，改了文件名就要同步这一列）"
      report_error=1
    fi
  elif [ "$last_state" = "已关闭" ]; then
    bad "最后一批已标「已关闭」，但复盘列没有可点的报告路径——补上该批报告路径（相对 workflow/delivery/）后重跑"
    report_error=1
  elif [ "$last_state" = "待复盘" ]; then
    # 待复盘的含义就是「活干完了，报告还没写完」：这一列的路径是关批的唯一凭据，
    # 空着就会在关批那一刻才发现无凭可依，所以在待复盘阶段就要它。
    bad "最后一批已标「待复盘」，但复盘列没有报告路径——待复盘到已关闭之间唯一要做的事就是填它"
    report_error=1
  fi

  # 1b. 更早的已关闭批次：复盘路径同样必须可达。
  # 只查最后一行时，历史报告被删、目录被改名都不会红——关批不是一次性动作，
  # 批次表是历史账本，账本里每一条都要能回查。
  # 基线日期前的批次不追溯：规则上线前没有要求的报告，不能事后判红。
  RETRO_BASE="${FLYWHEEL_RETRO_BASE:-}"
  all_rows="$(awk -F'|' '
    /^## 批次/ {f=1; next}
    /^## /     {f=0}
    f && /^\|/ && $0 !~ /^\|[-|[:space:]]+\|$/ && $2 !~ /批次/ {
      b=$2; s=$5; r=$6
      gsub(/^[ \t]+|[ \t]+$/, "", b); gsub(/^[ \t]+|[ \t]+$/, "", s)
      gsub(/^[ \t]+|[ \t]+$/, "", r)
      print b "\t" s "\t" r
    }' "$PROG")"
  if [ -n "$all_rows" ]; then
    total="$(printf '%s\n' "$all_rows" | grep -c '' || true)"
    i=0
    while IFS="$(printf '\t')" read -r pb ps pr; do
      i=$((i+1))
      [ "$i" -lt "$total" ] || continue
      [ "$ps" = "已关闭" ] || continue
      pdate="${pb:0:10}"
      if [ -n "$RETRO_BASE" ] && [[ "$pdate" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] && [[ "$pdate" < "$RETRO_BASE" ]]; then
        continue
      fi
      prel="$(retro_path "$pr")"
      if [ -z "$prel" ]; then
        bad "更早的已关闭批次「$pb」没有复盘路径"
      elif [ -f "$DOCS/$prel" ]; then
        check_tracked_report "$DOCS/$prel"
      elif [ ! -f "$PROJECT/$prel" ]; then
        bad "更早的已关闭批次「$pb」的复盘报告不存在：$prel"
      fi
    done <<EOF
$all_rows
EOF
  fi
fi
if [ -z "$last_state" ]; then
  # 向后兼容：没有批次表（老项目）时才按固定文件名找；命中要说明这是回退，不是权威路径。
  for f in "$BATCH/复盘报告.md" "$BATCH/review/复盘报告.md" "$BATCH/评审/复盘报告.md"; do
    [ -n "$RETRO" ] && break
    [ -f "$f" ] && RETRO="$f"
  done
  [ -n "$RETRO" ] && echo "[提示] 复盘报告以回退路径取到（${RETRO#"$DOCS"/}），进度表的复盘列没填——建议补上权威路径"
fi

if [ "$last_state" = "进行中" ]; then
  # 进行中的批次还没有报告可读：要求它存在等于逼人提前写一份假报告，
  # 或者把上一批的报告复制过来（两者都会让下面的内容校验变成空话）。
  echo "[跳过] 本批（$BATCH）进行中，不要求复盘报告"
elif [ -z "$RETRO" ]; then
  # 上面已按批次表的状态报过「没有路径」，不要再用另一句话说同一件事。
  [ "$report_error" -eq 1 ] || bad "批次 $BATCH 没有复盘报告（模板：workflow/delivery/templates/复盘报告.md）——没有它，规则命中表与退役都是空话"
else
  if ! grep -q '^## 规则命中表' "$RETRO"; then
    bad "$(basename "$RETRO") 缺「规则命中表」一节：不知道哪条规则这轮真的挡过东西"
  else
    # 命中表里的数据行：至少一行，且不能整表都是占位
    rows="$(awk '/^## 规则命中表/{f=1;next} /^## /{f=0}
                 f && /^\|/ && $0 !~ /^\|[-|[:space:]]+\|$/ && !/规则（文件/' "$RETRO")"
    if [ -z "$rows" ]; then
      bad "$(basename "$RETRO") 的规则命中表是空的"
    elif printf '%s\n' "$rows" | grep -q '<'; then
      bad "$(basename "$RETRO") 的规则命中表还有 <占位> 没填"
    else
      # 2. 零命中规则的退役提醒：连续两批才删，这里只点名，不替人决定
      zero="$(printf '%s\n' "$rows" | awk -F'|' '{gsub(/^[ \t]+|[ \t]+$/, "", $3); if ($3 == "否") {gsub(/^[ \t]+|[ \t]+$/, "", $2); print $2}}')"
      [ -n "$zero" ] && todo "本批零命中的规则（连续两批零命中即删除或降为样本）：$(printf '%s' "$zero" | tr '\n' ' ')"
    fi
  fi
  grep -q '<占位>' "$RETRO" && todo "$(basename "$RETRO") 仍有 <占位>（如仅示例处可忽略）"

  # 4. 批次指标：没有可比数字，改进只能凭印象，飞轮等于没转
  if ! grep -q '^## 批次指标' "$RETRO"; then
    bad "$(basename "$RETRO") 缺「批次指标」一节（逃逸率 / 假绿 / 变异覆盖 / 规则命中 / 返工）"
  else
    metrics_bad="$(awk '/^## 批次指标/{f=1;next} /^## /{f=0} f && /^\|/' "$RETRO" |
      grep -v '指标 *| *本批' | grep -v '^|-' | grep -E '[^[:space:]]' )"
    if [ -z "$metrics_bad" ]; then
      bad "$(basename "$RETRO") 的批次指标是空的（逃逸率/假绿/变异覆盖/规则命中/返工）"
    elif printf '%s\n' "$metrics_bad" | grep -q '<'; then
      bad "$(basename "$RETRO") 的批次指标还有占位没填"
    else
      for metric in 逃逸率 假绿次数 变异覆盖率 规则命中 返工轮次; do
        printf '%s\n' "$metrics_bad" | grep -q "| *$metric *|" || bad "$(basename "$RETRO") 批次指标缺 $metric 行"
      done
    fi
  fi

  # 5. 含 P0 / 逃逸 / 假绿的批次：复盘必须经独立评审
  needs_review=0
  grep -q 'P0' "$RETRO" && needs_review=1
  awk -F'|' '/逃逸率/ { v=$3; gsub(/[ \t<>]/, "", v); split(v, a, "/"); if (a[1]+0 > 0) f=1 } END { exit(f ? 0 : 1) }' "$RETRO" && needs_review=1
  awk -F'|' '/假绿次数/ { v=$3; gsub(/[ \t<>]/, "", v); if (v+0 > 0) f=1 } END { exit(f ? 0 : 1) }' "$RETRO" && needs_review=1
  if [ "$needs_review" -eq 1 ]; then
    review="$(dirname "$RETRO")/复盘评审.md"
    if [ ! -f "$review" ]; then
      bad "复盘含 P0/逃逸/假绿，缺独立评审：${review#"$DOCS"/}（模板：workflow/delivery/templates/复盘评审.md）"
    elif ! grep -Eq '^## 结论[:：][[:space:]]*(认可|需补证|驳回)' "$review"; then
      bad "$(basename "$review") 缺结论（认可/需补证/驳回）"
    fi
  fi
fi

# 3. 回流候选：这轮有没有新候选、有没有裁决。没有候选是合法结论，但必须写过
FLY="$DOCS/回流候选.md"
if [ ! -f "$FLY" ]; then
  bad "缺 workflow/delivery/回流候选.md（项目 → 脚手架无回路，飞轮不转）"
else
  real="$(awk -F'|' '/^\| *R-[0-9]/ { cand=$3; gsub(/^[ \t]+|[ \t]+$/, "", cand); if (cand !~ /^例：/) n++ } END { print n+0 }' "$FLY")"
  if [ "${real:-0}" -gt 0 ]; then
    # 示例行（候选列以「例：」开头）不算候选：模板自带的示例不该让每批都报错。
    # 裁决列取「最后一个非空字段」：表格行以 | 结尾时 $NF 恒为空，直接用 $NF 会全判未裁决。
    undisposed="$(awk -F'|' '/^\| *R-[0-9]/ {
        cand=$3; gsub(/^[ \t]+|[ \t]+$/, "", cand)
        if (cand ~ /^例：/) next
        disp=""
        for (i=NF; i>=2; i--) { v=$i; gsub(/^[ \t]+|[ \t]+$/, "", v); if (v != "") { disp=v; break } }
        if (disp == "" || disp ~ /^<.*>$/) print $2 }' "$FLY")"
    [ -n "$undisposed" ] && bad "回流候选有未裁决行：$(printf '%s' "$undisposed" | tr '\n' ' ')"
  else
    todo "回流候选还没有任何实际 R-xx 行——本项目至今没往回灌过东西？确认后在这一批写明"
  fi
fi

# 4. 出卡：卡是判据与边界的唯一载体；有交付目录却没有卡，等于这批没有验收面
# 基线日期前的批次不追溯；默认不设基线，需要迁移豁免时用 FLYWHEEL_CARD_BASE。
CARD_BASE="${FLYWHEEL_CARD_BASE:-}"
bdate="$(basename "$BATCH")"
delivery_root="${FLYWHEEL_DELIVERY_ROOT:-}"
if [ -z "$delivery_root" ] && [ -f "$PROJECT/pj-config.md" ]; then
  delivery_root="$(sed -n 's/^交付正文根:[[:space:]]*//p' "$PROJECT/pj-config.md" 2>/dev/null | head -1)"
fi
if [ -z "$delivery_root" ] || [ "$delivery_root" = "无" ]; then delivery_root=""; fi
case "$delivery_root" in 无（*|无\(*|*"<"*) delivery_root="" ;; esac
if [[ "$bdate" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] && { [ -z "$CARD_BASE" ] || [[ ! "$bdate" < "$CARD_BASE" ]]; }; then
  found_dir=0; found_card=0
  card_candidates=("$BATCH")
  [ -n "$delivery_root" ] && card_candidates+=("$PROJECT/$delivery_root/$bdate")
  for cand in "${card_candidates[@]}"; do
    [ -d "$cand" ] || continue
    found_dir=1
    if [ -n "$(find "$cand" -maxdepth 2 -name '卡.md' 2>/dev/null | head -1)" ]; then
      found_card=1; break
    fi
  done
  if [ "$found_dir" -eq 1 ] && [ "$found_card" -eq 0 ]; then
    bad "$bdate/ 有交付目录但没有 卡.md：没卡就没有判据与边界，规则无处携带（模板 templates/task-card.tpl）"
  fi
fi

EXC="$DOCS/开批例外.md"
if [ -f "$EXC" ]; then
  n_exc="$(grep -cE '^\| [0-9]{4}-[0-9]{2}-[0-9]{2}T' "$EXC" || true)"
  [ "${n_exc:-0}" -gt 0 ] && todo "开批例外 ${n_exc} 条（项目结束复审逐条裁决）"
fi

echo "---"
echo "批次: $BATCH"
echo "错误 $errs / 待办 $todos"
[ "$errs" -eq 0 ] || exit 2
exit 0
