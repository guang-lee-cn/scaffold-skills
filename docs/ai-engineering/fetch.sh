#!/usr/bin/env bash
# 下载 AI 工程方法论文档到本地缓存（不入库）。
# 用法：bash docs/ai-engineering/fetch.sh
# 说明：只下载官方文档/博客/PDF；访谈与 X 不缓存（平台与版权限制）。
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CACHE="${ROOT}/_cache"
mkdir -p "${CACHE}"

while IFS='|' read -r name url ext; do
  case "${name}" in ''|'#'*) continue ;; esac
  out="${CACHE}/${name}.${ext}"
  printf -- '-> %s\n' "${out}"
  if ! curl -fsSL --max-time 45 -A 'Mozilla/5.0' "${url}" -o "${out}"; then
    printf '[失败] %s\n' "${url}" >&2
    rm -f "${out}"
    continue
  fi
  if [ ! -s "${out}" ]; then
    printf '[空文件] %s\n' "${url}" >&2
    rm -f "${out}"
  fi
done <<'LIST'
cc-best-practices|https://code.claude.com/docs/en/best-practices.md|md
anthropic-writing-tools|https://www.anthropic.com/engineering/writing-tools-for-agents|html
anthropic-context-engineering|https://www.anthropic.com/engineering/effective-context-engineering-for-ai-agents|html
anthropic-harness-design|https://www.anthropic.com/engineering/harness-design-long-running-apps|html
anthropic-building-agents|https://www.anthropic.com/engineering/building-effective-agents|html
openai-harness-engineering|https://openai.com/index/harness-engineering/|html
openai-how-codex|https://openai.com/business/learn/how-openai-uses-codex/|html
openai-ai-native-team|https://cdn.openai.com/business-guides-and-resources/building-an-ai-native-engineering-team.pdf|pdf
LIST

printf '完成：%s\n' "${CACHE}"
