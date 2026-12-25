---
name: router
description: 派发与路由调度。决定当前阶段该用哪个技能，以及架构师派活时必须把哪几样东西装进派发包——保证角色信息、边界、判据、证据落点不丢。触发词：路由/调度/该用什么skill/派活/派发/分工/接手项目/交接/编排/该谁做。
---

# 派发调度器

两件事：**选技能**，**派任务**。数据源是 `catalog.json`（由 `scaffold/skill-lint.py --write` 生成，不手改）；本文件是决策。

## 0. 最高准则（全文在 `scaffold/policies/top-principles.md`）

| 准则 | 一句话 |
|---|---|
| **P0 Restraint** | 规则只压可观察失效；说不出失效场景的不进；下层只能收紧 |
| **Reuse First** | 能在现有实现上改就别另起一套；偏离留 DV，无记录的绕开＝缺陷 |
| **Global Over Local** | 局部收益放进系统边界称重：调用方清单、契约 diff、受影响门禁 |
| **Falsifiability** | 什么现象算错 / 尺子在基线上给出别的值吗 / 把实现改坏哪个用例会红 |
| **Single Source of Truth** | 一处定义、他处引用；复制即分叉 |
| **Assertions and Attribution** | 每条说法指得回 file:line 或命令输出；症状不等于病灶，归因落到方案/标准/执行三层 |
| **Forward Design** | 先写条件与契约再写实现；不用防御分支、通用抽象和兜底逻辑补设计空白 |

派活时不需要复述全文，但**派发包里出现与准则冲突的要求（另起一套、只测一条路径、两处写同一规则）要被指出来**——冲突是派发方的缺陷。

## 1. 阶段 → 技能

| 判定（用户说了什么） | 技能 |
|---|---|
| 项目启动 / 分析需求 / 做架构 / 拆子系统 / 实现 / 集成 / 准备上线 | `iso` |
| 开始编码实现、修 bug、重构；正向设计、TDD、异常注入、防过度抽象与过度防御、Walking Skeleton 取舍 | `implementation-discipline` |
| 代码审查、finding、评审收口 | `ai-code-review` |
| 类/结构体设计评审（成员聚合、不变式、依赖方向、演进性） | `class-design-review` |
| 公共 API 面评审、接口冻结、ABI 与导出面、API 演化/废弃、配置面契约 | `api-design-review` |
| 子系统边界、模块依赖方向、变更耦合 | `iso`（`references/module-boundaries.md`） |
| 写用例、评审用例命名与结构、测试设计完备性 | `test-naming-and-structure` |
| 注释该留不该留 | `comment-policy` |
| 观测面设计 / 可观测框架 / 日志与计数规范 / 多进程观测 / AI 定界定位 | `observability-design` |
| 返回码 / 错误模型 / 错误分类 | `error-code-classification` |
| 画架构图 / 分层图 / 流程图（SVG） | `notion-diagram` |
| 写报告、方案答辩包 | `report` / `architecture-support-brief` |
| 技术调研、选型评估、深度调研（产出素材，成文交 `report`） | `research` |
| 故障复盘、postmortem | `review/incident-review` |
| 缺工具、需要安装权限 | `essential-tool-install` |
| 写新类前要对样本 | `cpp-exemplars` |
| 写提交信息 / 整理 git log / commit message | `commit-message` |
| 门禁、台账、角色边界、停线 | `scaffold/sop` + `scaffold/policies`（不是技能） |

## 1.1 阶段 → policy / 模板（最容易漏的两项）

| 判定 | 读 |
|---|---|
| 方案评审 / 发卡前 | `scaffold/policies/design-review-gate.md` |
| 写方案 / 设计提案 | `scaffold/templates/design-proposal.tpl` |
| 配质量能力 / C1–C7 工具与阈值 | 项目 `docs/quality-gates.md`；模板 `scaffold/templates/quality-gates.md.tpl` |

其余 policy 索引在项目根 `workflow/delivery/工程流程.md`，本文件不复制。

判据（反写）：**两个技能都能接住同一个请求时，先看谁给的是判据、谁给的是方法**——判据优先。仍分不出来，说明触发词该收窄，改 description，不留双重入口。

## 2. 派发：一包五样，缺项不得开工

**先判该不该派，再判包齐不齐**。只有两种需求买得到角色（判据与成本见 `sop/collaboration-flow.md` §1）：**独立性**（要它推翻某个结论，同时答得出「推翻什么」）与**并行**（去掉它主线会停）。其余请求自己执行、按 §1 选技能——派出去要重述上下文、回来要复核产出，换不到这两样就是净亏。

架构师派活时**不发实现步骤**，发一张派发包——就是 `scaffold/templates/task-card.tpl` 的 §0–§4（角色与必装技能 / 目标 / 边界 / 验收判据 / 证据），落盘到 `workflow/delivery/<日期>/<卡号>/卡.md`（卡目录布局见 `sop/collaboration-flow.md` §9.1）。派发包与任务卡是同一件东西的两种叫法，不另立模板。

**为什么落盘**：对话会被压缩、会被新任务挤出，文件不会。角色信息只存在于对话里，等于没派。

| 槽位 | 内容 | 缺了会怎样 |
|---|---|---|
| 角色与必装技能 | 谁做、谁复核、带哪几个技能进场（按 §3 角色表取） | 执行者扩大范围；规范没进执行现场 |
| 目标 | 做完之后调用方 / 用户能观察到什么变化 | 目标被替换成"跑通测试" |
| 边界 | 不许碰的文件、接口、依赖方向、其他卡范围 | 越界改动，或不敢动该动的 |
| 验收判据 | 可判定条件：阈值 + 测量方法 + 失败长什么样 | 交付"看起来完成了"，无人能否证 |
| 证据落点 | run 目录 / 用例名 / 报告路径 | 结论不可复核，等于口头 |

五样与 `task-card.tpl` 的 §0–§4 一一对应。必装技能的回执分两层：**可判层**——装载后回执写明装了哪几个，缺回执或漏项即派发缺陷；**抽查层**——抽查交付物是否真的用到所装技能的判据（判定表行号 / policy 条款 + file:line），**不要求逐条落盘**，能用负例证明的优先用负例。回执在任务卡里另起一行，属本槽位的验收项，不另算一样；痕迹可伪造，只作威慑，不作通过依据。

判据（反写）：**收到派发包的人如果还要回头问「我该做什么、做到什么算完、证据放哪」，说明包缺项**——缺项是派发方的缺陷，不是执行方的问题。

## 3. 角色 → 必备技能

| 角色 | 必装 | 派发时必须交代 |
|---|---|---|
| 架构师（常驻） | `router` + `iso` + `observability-design` + 全部 policies；亲自实现时另装 `implementation-discipline`、`cpp-exemplars`、`comment-policy`、`test-naming-and-structure`（编码样本、实现纪律与注释纪律不在 policies 里） | 裁决权、唯一写状态文件、自己实现的卡不得自行充当独立评审 |
| Dev | `iso`（`operations/implementation.md` + `operations/lang/<语言>.md`）、`implementation-discipline`、`observability-design`、`comment-policy`、`test-naming-and-structure`、`error-code-classification` | 文件范围、契约、禁止项、门禁命令、提交格式。**上下文已在架构师手里时不派** |
| QA | `ai-code-review`；按评审对象加 `class-design-review` / `api-design-review` / `observability-design` | 评审对象的 commit、独立用例、finding schema、不许复用 Dev 的断言当唯一证据。这是「独立性」的主承担者，不可省 |
| 复盘 owner | `review/incident-review` | 证据包路径、三层根因要求 |

**并行工作树**：技能装在 `<项目>/.claude/skills` 不会随 worktree 生成。用 `install-skills.sh --worktrees` 或 `--user`，否则执行现场没有规范，派发包里的"必装技能"是空话。

**准则自检（按角色，各一条）**：架构师 → Reuse First；Dev → Falsifiability；QA → Falsifiability 的「基线」那条；复盘 / 测试 owner → Single Source of Truth。问句原文在 `top-principles.md` 各条「自检」，派发时不复制。

## 4. 规则冲突

同一条规则出现在两处 → 以更具体的为准（项目 > 脚手架，判据 > 方法），并把冲突记一行偏离。

**不允许两处都留着**——留着就是让下一个人靠猜。
