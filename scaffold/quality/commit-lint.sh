#!/bin/bash
# 提交信息检查。规则唯一权威在 scaffold/policies/commit-messages.md，本脚本只执行、不新增规则。
# 用法：bash quality/commit-lint.sh <msg-file>      # 手工跑或给别的脚本调
#       bash quality/commit-lint.sh --selftest       # 用内置好/坏样例自检判据
#       bootstrap 会把它装成 commit-msg 钩子，提交时自动跑
# 退出码：0 通过；1 违规（提交被拒）；2 用法/配置错误
# 可调项（可选，放 workflow/quality/commit-lint.conf，KEY=VALUE 一行一个）：
# TYPES 冻结，不在可调项内；项目配置覆盖会被拒绝（exit 2）。
#   MAX_BULLETS=4        正文分条默认上限；超过需 Split:/Why-many:
#   MAX_BULLETS_HARD=6   正文分条硬上限；超过直接判红
#   MAX_BODY_LINES=10    正文（不含 trailer）总行数上限
#   TRAILERS='验证 Verify ...' 允许的 trailer key（中英文冒号均可）
#   SCOPES='core storage' 允许的 scope 列表；留空 = 不校验 scope
#   CHECK_IDS=1          是否禁内部编号（I-xx / DV-xx / Q14 / C3）；chore(quality) 归档自动豁免
set -uo pipefail
SELF="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$DIR/.." && pwd)"
CONF="$ROOT/workflow/quality/commit-lint.conf"
[ -f "$CONF" ] || CONF="$DIR/commit-lint.conf"

MAX_BULLETS=4
MAX_BULLETS_HARD=6
MAX_BODY_LINES=10
TYPES='feat fix refactor perf test style chore docs merge revert'
CANONICAL_TYPES="$TYPES"
readonly CANONICAL_TYPES
TRAILERS='验证 Verify Fault Run Commit Result Scope Split Why-many Refs Signed-off-by'
SCOPES="${SCOPES:-}"
CHECK_IDS=1

selftest() {
  SELFTEST_TMP="$(mktemp -d)" || { echo "selftest: mktemp 失败" >&2; return 2; }
  trap 'rm -rf "${SELFTEST_TMP:-}"' EXIT
  local tmp="$SELFTEST_TMP"
  export COMMIT_LINT_NO_CONF=1
  export SCOPES='core readme'
  local selftest_fail=0
  expect() {
    local want="$1" file="$2" name="$3" got
    bash "$SELF" "$file" >/dev/null 2>&1; got=$?
    if [ "$got" -eq "$want" ]; then
      if [ "$want" -eq 0 ]; then
        echo "[selftest] ok (接受) $name"
      else
        echo "[selftest] ok (拒绝) $name"
      fi
    else
      echo "[selftest] FAIL $name（期望 $want，实际 $got）"
      selftest_fail=1
    fi
  }
  cat > "$tmp/good-basic.txt" <<'EOF'
feat(core): add a check

1. 改一处行为
2. 补一个用例
EOF
  cat > "$tmp/good-cn-trailer.txt" <<'EOF'
fix(core): 修一个示例

1. 改一处行为

验证：SomeTest（回退则红）
EOF
  cat > "$tmp/good-anthropic.txt" <<'EOF'
docs(readme): 增加 Anthropic 文档索引

1. 索引 Claude Code 与 OpenAI 的公开长文
EOF
  cat > "$tmp/good-five-with-why.txt" <<'EOF'
feat(core): 五条同属一个变更

1. 一
2. 二
3. 三
4. 四
5. 五

Why-many: 五条同属一次行为变更，拆开会留下不可构建的中间态
EOF
  cat > "$tmp/bad-five-no-why.txt" <<'EOF'
feat(core): 五条没有说明

1. 一
2. 二
3. 三
4. 四
5. 五
EOF
  cat > "$tmp/bad-seven.txt" <<'EOF'
feat(core): 七条超过硬上限

1. 一
2. 二
3. 三
4. 四
5. 五
6. 六
7. 七

Why-many: 即使有说明，超过硬上限也应拆
EOF
  cat > "$tmp/bad-ai-signature.txt" <<'EOF'
feat(core): add a check

1. 改一处行为

Co-Authored-By: Claude <noreply@anthropic.com>
EOF
  cat > "$tmp/bad-internal-id.txt" <<'EOF'
feat(core): Q14 add a check

1. 改一处行为
EOF
  cat > "$tmp/good-scope.txt" <<'EOF'
feat(core): add a check

1. 改一处行为

Scope: 不做 z
EOF
  cat > "$tmp/good-s3.txt" <<'EOF'
feat(core): support S3 backend

1. 增加 S3 兼容路径
EOF
  cat > "$tmp/good-perf.txt" <<'EOF'
perf(core): 批量写入

1. 导出改为按批写入
EOF
  cat > "$tmp/good-revert.txt" <<'EOF'
revert(core): 回退批量写入

1. 撤销上一提交的按批写入
EOF
  cat > "$tmp/bad-scope.txt" <<'EOF'
feat(other): add a check

1. 改一处行为
EOF

  expect 0 "$tmp/good-basic.txt" "好消息"
  expect 0 "$tmp/good-cn-trailer.txt" "中文验证 trailer"
  expect 0 "$tmp/good-anthropic.txt" "正文提及 Anthropic / Claude Code"
  expect 0 "$tmp/good-five-with-why.txt" "5 条 + Why-many"
  expect 0 "$tmp/good-scope.txt" "Scope trailer"
  expect 0 "$tmp/good-s3.txt" "S3 产品名"
  expect 0 "$tmp/good-perf.txt" "perf type"
  expect 0 "$tmp/good-revert.txt" "revert type"
  expect 1 "$tmp/bad-five-no-why.txt" "5 条无说明"
  expect 1 "$tmp/bad-seven.txt" "7 条超硬上限"
  expect 1 "$tmp/bad-ai-signature.txt" "AI 署名"
  expect 1 "$tmp/bad-internal-id.txt" "标题内部编号"
  expect 1 "$tmp/bad-scope.txt" "scope 不在允许列表"

  if [ "$selftest_fail" -ne 0 ]; then return 1; fi
  echo "[selftest] 全部通过"
  return 0
}

if [ "${1:-}" = "--selftest" ]; then
  selftest
  exit $?
fi

MSG_FILE="${1:-}"
if ! { [ -n "$MSG_FILE" ] && [ -f "$MSG_FILE" ]; }; then
  echo "用法: bash quality/commit-lint.sh <msg-file> | --selftest" >&2; exit 2
fi

if [ "${COMMIT_LINT_NO_CONF:-0}" != "1" ] && [ -f "$CONF" ]; then
  # shellcheck disable=SC1090
  . "$CONF"
fi
if [ "${TYPES:-}" != "$CANONICAL_TYPES" ]; then
  echo "[拒绝] 项目配置覆盖 TYPES：$TYPES" >&2
  echo "       枚举唯一权威：scaffold/policies/commit-messages.md；删掉项目配置里的 TYPES 行" >&2
  exit 2
fi
TYPES="$CANONICAL_TYPES"
[ "$MAX_BULLETS_HARD" -ge "$MAX_BULLETS" ] || MAX_BULLETS_HARD="$MAX_BULLETS"

# 去掉注释行与空行；保留顺序。git 把填写的正文放在注释块之前。
MSG="$(grep -v '^[[:space:]]*#' "$MSG_FILE" | sed -e :a -e '/^[[:space:]]*$/{$d;N;ba' -e '}')"
SUBJECT="$(printf '%s\n' "$MSG" | head -1)"
BODY="$(printf '%s\n' "$MSG" | tail -n +2)"

fail=0
err() { echo "[拒绝] $*" >&2; fail=1; }
warn() { echo "[警告] $*" >&2; }

# ── 1. 标题 ────────────────────────────────────────────────────────────────
case "$SUBJECT" in
  Merge*|Revert*) : ;;
  *)
    # 字符数而不是字节数：中文标题按可见字数算，72 个汉字已经很长
    n="$(printf '%s' "$SUBJECT" | python3 -c 'import sys; print(len(sys.stdin.read().strip()))' 2>/dev/null || printf '%s' "$SUBJECT" | wc -m)"
    [ "$n" -le 72 ] || err "标题 $n 字符，超过 72"
    type_re="^($(printf '%s' "$TYPES" | tr ' ' '|'))(\([^)]+\))?: [^[:space:]].*"
    printf '%s' "$SUBJECT" | grep -Eq "$type_re" \
      || err "标题不是 <type>(<scope>): <做了什么>；合法 type：$TYPES"
    if [ -n "$SCOPES" ]; then
      scope="$(printf '%s' "$SUBJECT" | sed -n 's/^[A-Za-z]*(\([^)]*\)):.*/\1/p')"
      if [ -z "$scope" ]; then
        err "缺少 scope：标题写成 <type>(<scope>): <做了什么>"
      else
        case " $SCOPES " in
          *" $scope "*) : ;;
          *) err "scope「$scope」不在允许列表：$SCOPES" ;;
        esac
      fi
    fi
    case "$SUBJECT" in
      *.|*。) err "标题句末不加句号：$SUBJECT" ;;
    esac
    ;;
esac

# ── 2. 正文：总述之后必须分条，短句，条数受控 ──────────────────────────────
case "$SUBJECT" in
  Merge*|Revert*) : ;;
  *)
    [ -n "$(printf '%s' "$BODY" | tr -d '[:space:]')" ] \
      || err "正文为空：标题说「做了什么」，正文说「改了哪几处」"

    bullets="$(printf '%s\n' "$BODY" | grep -cE '^[0-9]+\. ' || true)"
    if [ "$bullets" -gt "$MAX_BULLETS_HARD" ]; then
      err "正文 $bullets 条，超过硬上限 $MAX_BULLETS_HARD 条：拆提交"
    elif [ "$bullets" -gt "$MAX_BULLETS" ]; then
      if ! printf '%s\n' "$BODY" | grep -Eq '^(Split|Why-many)[:：][[:space:]]*.+'; then
        err "正文 $bullets 条，超过 $MAX_BULLETS 条：如确属同一变更，加一行 Split: <为什么不能拆> 或 Why-many: <为什么属于同一变更>"
      fi
    fi
    # 非分条、非 trailer 的正文行 = 长句或连带背景，要求改成分条
    trailer_re="^($(printf '%s' "$TRAILERS" | tr ' ' '|'))[:：][[:space:]]*.+"
    wrap="$(printf '%s\n' "$BODY" \
      | grep -vE '^[0-9]+\. ' \
      | grep -vE "$trailer_re" \
      | grep -vE '^[[:space:]]*$' | head -3)"
    [ -z "$wrap" ] || err "正文有非分条行（写成「序号. 一句话」或允许的 trailer：$TRAILERS）：$(printf '%s' "$wrap" | head -1)"

    lines="$(printf '%s\n' "$BODY" | grep -cE '[^[:space:]]' || true)"
    [ "$lines" -le "$MAX_BODY_LINES" ] \
      || err "正文 $lines 行，超过 $MAX_BODY_LINES 行：提交信息不是工作记录"
    ;;
esac

# ── 3. 禁项：署名、生成器、需要解码表的内部编号 ────────────────────────────
# 只匹配署名/生成器形态，不匹配裸词：正文合法提及 Anthropic / Claude Code 不能被拒。
if printf '%s\n' "$MSG" | grep -Eqi '^[[:space:]]*co-authored-by:|^[[:space:]]*generated[[:space:]]+with|🤖'; then
  err "提交信息里出现 AI 署名或生成器标记（本仓禁止）"
fi
# 标题里一律不出现内部代号：标题是给「没有解码表的人」看的第一行。
if printf '%s\n' "$SUBJECT" | grep -Eq '(^|[^A-Za-z0-9])(EP|I|DV|Q|C)-?[0-9]+([^A-Za-z0-9]|$)'; then
  err "标题出现内部编号 / 阶段代号：写成这次改动做了什么，代号留给正文 trailer 或台账"
fi
# S<n> 既可能是阶段代号，也可能是 S3 这类产品名；只警告，不硬拦。
if printf '%s\n' "$SUBJECT" | grep -Eq '(^|[^A-Za-z0-9])S[0-9]+([^A-Za-z0-9]|$)'; then
  warn "标题含 S<n>：若指阶段代号请改写；若指 S3 等产品名可忽略"
fi
if [ "$CHECK_IDS" -eq 1 ]; then
  case "$SUBJECT" in
    chore\(quality\)*|chore\(repo\)*) : ;;   # 归档类提交：正文允许写 run id / commit
    *)
      if printf '%s\n' "$BODY" | grep -Eq '(^|[^A-Za-z0-9])(I|DV|Q|C)-?[0-9]+'; then
        err "正文出现内部编号（I-xx / DV-xx / Q14 / C3）：公共仓库没有解码表，读者只能猜"
      fi
      ;;
  esac
fi

# ── 4. 提示：代码标识与裸指标（warning，不拦；避免误伤公共契约名） ─────────
if printf '%s\n' "$BODY" | grep -Eq '[A-Za-z_][A-Za-z0-9_]*::|[A-Za-z_][A-Za-z0-9_]*\(\)'; then
  warn "正文疑似含代码标识（类名:: / 函数()）；优先写行为，公共契约名可忽略"
fi
if printf '%s\n' "$BODY" | grep -Eq '[0-9]+(\.[0-9]+)?%|全绿|门禁.*绿'; then
  warn "正文含覆盖率/门禁数字；证据请用 Run: <run-id> trailer 指向 run 目录"
fi

# ── 4. 黑话：需要读者额外背景才能解开的词 ──────────────────────────────────
# 隐喻式名词（「收口」「回填」「掉」「假绿」）没法用正则判，只能靠自检：
# 陌生人 30 秒读懂吗？判据写在 policies/commit-messages.md §5，这里不假装能机械判定。

if [ "$fail" -ne 0 ]; then
  echo "---" >&2
  echo "规则：policies/commit-messages.md（格式 / type / 禁项 / 判定三条）" >&2
  exit 1
fi
exit 0
