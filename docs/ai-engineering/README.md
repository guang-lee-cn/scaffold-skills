# AI 工程方法论文档索引

> 用途：索引 Claude / Anthropic 与 OpenAI 工程师公开的、与软件架构、代码方法和 agent harness 相关的原文与长访谈。
> 原则：**索引入库，全文只进本地缓存**。公开博客与 PDF 的全文不提交到本仓，避免把第三方版权内容并进 MIT 仓库。
> 最后核对：2026-12-10。

## 怎么用

- 读：从下面的表进入原始 URL。
- 本地 PDF：表内只列名称，不提供链接；需要时放到 `docs/` 根目录，按文件名读取，不提交。
- 离线：`bash docs/ai-engineering/fetch.sh`，下载到 `docs/ai-engineering/_cache/`（已 gitignore）。
- 引用：引用**原始 URL**，不要引用 `_cache/` 路径。
- X：只作线索源；能核到长访谈或原文才收，标注「转述」。

## 收录标准

- 公开可访问的一手长文、官方文档、公开访谈/播客、公开演讲。
- 主题：agent harness、上下文工程、工具设计、代码评审、架构约束、eval、SDLC。
- 不收：付费墙、私有群、无法核实的 X 截图、纯二手新闻。播客与 X 只索引，不缓存（平台与版权限制）。

## Anthropic / Claude

| 文档 | 作者 / 机构 | 时间 | 关键结论 |
|---|---|---|---|
| AI Native SDLC Playbook（本地 PDF，未入库；不提供链接） | Louis Claxton / Anthropic | 2026-09 | 代码不再是瓶颈；artifact chain；六阶段；skills 建议 + hooks 确定性；分级自治闭环 |
| [Best practices for Claude Code](https://code.claude.com/docs/en/best-practices) | Anthropic | current | 确定性 vs 非确定性指令；给一个会红/绿的检查；CLAUDE.md 只写代码里看不到的；skills/hooks/subagents 分工 |
| [Writing effective tools for agents](https://www.anthropic.com/engineering/writing-tools-for-agents) | Ken A / Anthropic | 2025-09-11 | 工具是给非确定性 agent 的契约，不是 API 包装；少而好；命名空间；高信号返回；token 效率；eval 驱动 |
| [Effective context engineering for AI agents](https://www.anthropic.com/engineering/effective-context-engineering-for-ai-agents) | Anthropic Applied AI | 2025-09-29 | context rot；最小高信号 token；right altitude；just-in-time 检索；compaction / 笔记 / subagent |
| [Harness design for long-running application development](https://www.anthropic.com/engineering/harness-design-long-running-apps) | Prithvi Rajasekaran / Anthropic | n.d. | planner / generator / evaluator；主观质量拆成可评分标准；context reset vs compaction；evaluator 只在能力边缘值回成本 |
| [Building effective agents](https://www.anthropic.com/engineering/building-effective-agents) | Erik S. & Barry Zhang / Anthropic | 2024-12 | 先用最简单方案；workflow 与 agent 的区别；五种 workflow 模式；透明展示计划；ACI 当 HCI 投入 |

## OpenAI

| 文档 | 作者 / 机构 | 时间 | 关键结论 |
|---|---|---|---|
| [Harness engineering: leveraging Codex in an agent-first world](https://openai.com/index/harness-engineering/) | Ryan Lopopolo / OpenAI | 2026-02-11 | Humans steer, agents execute；AGENTS.md 是目录不是手册；repo 是 system of record；agent legibility；结构测试/自定义 linter 强制架构；doc-gardening |
| [How OpenAI uses Codex](https://openai.com/business/learn/how-openai-uses-codex/) | OpenAI | 2026-01-14 | 大改先 Ask mode 再 Code mode；prompt 写成 GitHub issue；AGENTS.md 放持久上下文；任务控制在「人类一小时 / 几百行」；Best-of-N |
| [Run long-horizon tasks with Codex](https://learn.chatgpt.com/blog/run-long-horizon-tasks-with-codex) | OpenAI | n.d. | durable project memory；里程碑计划 + 验收判据；plan → edit → run → observe → repair 回路 |
| [Building an AI-native engineering team](https://cdn.openai.com/business-guides-and-resources/building-an-ai-native-engineering-team.pdf) | OpenAI | n.d. | Delegate / Review / Own：委派规格明确的实现，保留架构与模糊决策的所有权 |

## 访谈与演讲（一手观点，非长文）

| 来源 | 人物 / 机构 | 时间 | 关键结论 |
|---|---|---|---|
| [Building Claude Code with Boris Cherny](https://newsletter.pragmaticengineer.com/p/building-claude-code-with-boris-cherny)（[文字稿](https://github.com/shanraisshan/claude-code-best-practice/blob/0bbb72f00514e9a8bf16bf8a1de04a5695e8f904/videos/claude-boris-pragmatic-engineer-04-mar-26.md)） | Boris Cherny / The Pragmatic Engineer | 2026-03-04 | 一天 20–30 PR、5 个并行实例；plan mode 后一把梭；重复 review 意见写成 lint；Claude Code 用 glob+grep 而非 RAG |
| [We Cut 80% of Claude Code's Prompt](https://www.youtube.com/watch?v=qyPCVqFUyDo) | Boris Cherny / YC | 2026-07-27 | 每 6 个月删 CLAUDE.md / skills / hooks 试一次；新模型发布做 prompt ablation；Opus 5 删了 80%+ system prompt |
| [I have not written a single line of code since November](https://stationf.co/news/boris-cherny) | Boris Cherny / Station F | 2026-03 | 主流代码库已接近「被解决」；并行 session；安全与治理是主要约束 |
| [Office Hours with Boris Cherny](https://claude.com/customers/doordash-boris-office-hours) | Boris Cherny / DoorDash | n.d. | agent-friendly codebase：把架构原则写成 markdown；项目交付 3–5x |
| [Cat Wu — X post](https://x.com/_catwu/status/2117731934340337676) | Cat Wu / 前 Anthropic，现 OpenAI | 2026-11（转述） | 默认信任自动批准；AI-native PM 用可运行原型替代长 PRD |
| [Product management on the AI exponential](https://claude.com/blog/product-management-on-the-ai-exponential) | Cat Wu / Anthropic | n.d. | 原型优先；每个新模型删掉约 20% 的 prompt workaround |

## X 的边界

- X 不是稳定的原文源：登录、JS、API 限制会让抓取拿到摘要或翻译。
- 本索引只把 X 当线索；没有长访谈/原文可核的帖子不收。
- 引用 X 时标「转述」，不把中文翻译当原话。

## 版权与缓存

- 本目录入库的只有：标题、作者、日期、链接、我们自己的摘要。
- 全文由 `fetch.sh` 下载到 `_cache/`，已 `.gitignore`；不入库、不再分发。
- 现有 `docs/AI Native SDLC Playbook_designv2.pdf` 只在本地，未入库；如需版本化，先确认转载授权与仓库体积。
- 需要引用原文时，以原始 URL 为准。

## 维护

- 新增：在表里加一行，并在 `fetch.sh` 的清单加一行；跑一次确认可下载。
- 改版：更新标题/日期/链接；失效链接先试官方站内搜索。
- 最后核对日期写在文件头；超过 6 个月建议重新扫一遍。
