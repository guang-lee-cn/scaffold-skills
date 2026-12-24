#!/bin/bash
# 模板资产自检：清单 coverage + 部署可复现
# 用法：bash check-assets.sh
#       bash check-assets.sh --selftest   # 在临时项目真跑一次 bootstrap，逐条断言目标文件存在
# 判据：模板目录下每个 *.tpl 都登记在 templates.manifest，源存在、目标不重复；
#       --selftest 还要所有目标文件在新项目里真的落盘，且部署后的引用可解析、占位已替换。
# 退出码：0 无错误；2 有错误；1 参数错误
#
# 为什么需要：手写 put 列表漏过两个模板，而 skill-lint 的零引用检查抓不到——
# 两个模板已被策略引用，所以「零引用」是干净的；漏的是「引用 ≠ 部署」。
set -uo pipefail
SCAFFOLD="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$SCAFFOLD/.." && pwd)"
MANIFEST="$SCAFFOLD/templates/templates.manifest"
SELFTEST=0
case "${1:-}" in
  --selftest) SELFTEST=1 ;;
  -h|--help) sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
  '') ;;
  *) echo "未知参数: $1" >&2; exit 1 ;;
esac

errs=0; n=0
bad() { echo "[错误] $*"; errs=$((errs+1)); }

[ -f "$MANIFEST" ] || { echo "[错误] 缺 templates/templates.manifest" >&2; exit 2; }

declared=""; declared_dsts=""
while IFS='|' read -r src dst mode || [ -n "$src" ]; do
  src="$(printf '%s' "$src" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
  dst="$(printf '%s' "$dst" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
  mode="$(printf '%s' "$mode" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
  case "$src" in ''|'#'*) continue ;; esac
  n=$((n+1))
  declared="$declared$src"$'\n'
  [ -f "$SCAFFOLD/templates/$src" ] || bad "清单源不存在：$src"
  case "$dst" in ''|/*) bad "目标路径必须是非空相对路径：$src -> [$dst]" ;; esac
  case "$mode" in put|gen:project|gen:claude|gen:full) ;; *) bad "模式非法：$src -> [$mode]" ;; esac
  # 目标重复：两行写同一个文件，后一行会静默覆盖前一行
  if printf '%s\n' "$declared_dsts" | grep -qxF "$dst"; then
    bad "目标路径重复：$dst"
  fi
  declared_dsts="$declared_dsts$dst"$'\n'
done < "$MANIFEST"

# 反向覆盖：templates 下的每个 *.tpl 都必须被清单认领
while IFS= read -r f; do
  rel="$(basename "$f")"
  if ! printf '%s' "$declared" | grep -qxF "$rel"; then
    bad "模板未登记：templates/$rel（新增模板必须写进 templates.manifest）"
  fi
done < <(find "$SCAFFOLD/templates" -maxdepth 1 -type f -name '*.tpl' | sort)

echo "清单: $n 条；模板目录: $(find "$SCAFFOLD/templates" -maxdepth 1 -type f -name '*.tpl' | wc -l) 个"

# 模板源约束：凡是看起来像脚手架源码路径的 backtick 引用，必须带 __SCAFFOLD_ROOT__。
# 部署后再查只能发现“当前项目恰好没这个路径”，源约束要在模板阶段拦住同类写法。
if ! python3 - "$SCAFFOLD/templates" <<'PY'
import glob, os, re, sys
tdir = sys.argv[1]
issues = []
bt = re.compile(r"`([^`\n]+)`")
src_pref = re.compile(r"^(?:policies|sop|templates|scaffold)/|^skills/[A-Za-z0-9_.-]+/")
bare_tpl = re.compile(r"^[A-Za-z0-9_.-]+\.tpl$")
for p in sorted(glob.glob(os.path.join(tdir, "*.tpl"))):
    rel = os.path.relpath(p, tdir)
    txt = open(p, encoding="utf-8").read()
    for m in bt.finditer(txt):
        t = m.group(1).strip()
        if not t or "<" in t or "*" in t or " " in t or ":" in t:
            continue
        if bare_tpl.match(t) or src_pref.match(t):
            issues.append(f"模板引用缺少 __SCAFFOLD_ROOT__ 前缀: {rel}: `{t}`")
for x in issues:
    print("[错误] " + x)
sys.exit(2 if issues else 0)
PY
then
  bad "模板源存在未带 __SCAFFOLD_ROOT__ 的脚手架引用（见上方）"
fi

if [ "$SELFTEST" -eq 1 ] && [ "$errs" -eq 0 ]; then
  T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
  bash "$SCAFFOLD/bootstrap.sh" SelftestProj "$T/proj" --no-skills --no-git \
    > "$T/bootstrap.log" 2>&1 || { bad "--selftest: bootstrap 失败（日志 $T/bootstrap.log）"; cat "$T/bootstrap.log" >&2; }
  while IFS='|' read -r src dst mode || [ -n "$src" ]; do
    src="$(printf '%s' "$src" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
    dst="$(printf '%s' "$dst" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
    case "$src" in ''|'#'*) continue ;; esac
    [ -f "$T/proj/$dst" ] || bad "--selftest: 新项目缺 $dst（清单要求它落盘）"
  done < "$MANIFEST"
  if ! python3 - "$T/proj" <<'PY'
import os, re, sys
root = sys.argv[1]
issues = []
placeholder = re.compile(r"__[A-Z][A-Z0-9_]+__")
link = re.compile(r"\[[^\]]*\]\(([^)]+)\)")
token = re.compile(r"`([^`\n]+)`")
src_pref = re.compile(r"^(?:policies|sop|templates|scaffold)/|^skills/[A-Za-z0-9_.-]+/")
bare_tpl = re.compile(r"^[A-Za-z0-9_.-]+\.tpl$")
for dp, _, fs in os.walk(root):
    for f in fs:
        if not f.endswith((".md", ".conf")):
            continue
        p = os.path.join(dp, f)
        txt = open(p, encoding="utf-8").read()
        rel = os.path.relpath(p, root)
        if placeholder.search(txt):
            issues.append(f"未替换占位: {rel}")
        for m in link.finditer(txt):
            target = m.group(1).strip()
            if not target or target.startswith(("http://", "https://", "mailto:", "#")) or "<" in target or "*" in target:
                continue
            target = target.split("#", 1)[0]
            if os.path.isabs(target):
                ok = os.path.exists(target)
            else:
                ok = os.path.exists(os.path.normpath(os.path.join(dp, target)))
            if not ok:
                issues.append(f"引用不存在: {rel} -> {target}")
        for m in token.finditer(txt):
            target = m.group(1).strip()
            if not target or target.startswith(("http://", "https://", "mailto:", "#")):
                continue
            if any(c in target for c in "<>*|"):
                continue
            if bare_tpl.match(target) or src_pref.match(target):
                issues.append(f"脚手架引用缺失根前缀: {rel} -> `{target}`")
                continue
            if target.startswith("/"):
                if not os.path.exists(target):
                    issues.append(f"绝对引用不存在: {rel} -> {target}")
                continue
            if "/" not in target or target.endswith("/") or any(c in target for c in " =,;:()[]{}"):
                continue
            if "." not in target.rsplit("/", 1)[-1]:
                continue  # 仅对有文件扩展名的路径做相对解析，跳过 status/exit_code 这类概念表达式
            # 相对路径允许相对项目根或当前文件所在目录
            if not (os.path.exists(os.path.join(root, target)) or os.path.exists(os.path.join(dp, target))):
                issues.append(f"相对引用不存在: {rel} -> `{target}`")
for x in issues:
    print("[错误] " + x)
sys.exit(2 if issues else 0)
PY
  then
    bad "--selftest: 部署后引用检查失败（见上方错误）"
  fi
  [ "$errs" -eq 0 ] && echo "[自检通过] 新项目逐条落盘（$n 个目标）"
fi

echo "---"
echo "错误 $errs"
[ "$errs" -eq 0 ] || exit 2
exit 0
