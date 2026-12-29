---
name: router
description: 派发与路由调度。决定当前阶段该用哪个技能、单人执行如何按需裁剪加载，以及架构师派活时必须把哪几样东西装进派发包——保证角色信息、边界、判据、证据落点不丢。触发词：路由/调度/该用什么skill/派活/派发/分工/接手项目/交接/编排/该谁做/单人/单agent/自己执行。
---

# 派发调度器

选技能 + 派任务。数据源 `catalog.json` 由 `skill-lint.py --write` 生成，不手改。最高准则全文 `scaffold/policies/top-principles.md`（Restraint / Reuse First / Global Over Local / Falsifiability / Single Source of Truth / Assertions and Attribution / Forward Design）；派发包出现冲突要求（另起一套、只测一条路径、两处写同一规则）要指出，属派发方缺陷。

## 1. 阶段 → 技能

| 判定 | 技能 |
|---|---|
| 项目启动/需求/架构/拆子系统/集成 | `iso` |
| 交付/发布验收（版本、发布说明、回滚） | `iso`（`operations/deliver.md`） |
| 轻原型/原型/小工具 | `iso`（`light/CLAUDE.md`） |
| 集成验收/只测契约 | `iso`（`operations/integration.md`） |
| 子系统边界/依赖/变更耦合 | `iso`（`references/module-boundaries.md`） |
| 编码实现、修 bug、重构、正向设计/TDD/异常注入/防过度抽象与过度防御/Walking Skeleton 取舍 | `implementation-discipline` |
| 多 AI 交叉评审/对弈复核/审查收口 | `ai-code-review` |
| 单人代码评审/独立 QA 验收 | 角色 QA + 对应维度技能（不强制多 AI 流水线） |
| 类/结构体设计评审 | `class-design-review` |
| 公共 API/接口冻结/ABI/演化/配置面 | `api-design-review` |
| 评审答辩包/支持性说明 | `architecture-support-brief` |
| 用例/测试命名/测试设计 | `test-naming-and-structure` |
| 注释取舍 | `comment-policy` |
| 观测面/日志计数/多进程观测/AI 定界 | `observability-design` |
| 错误码/返回码/错误分类（契约面 vs 观测面） | `error-code-classification` |
| 架构图/分层/流程图 SVG | `notion-diagram` |
| 研究报告/调研报告呈现 | `report` |
| 技术调研/选型/深度调研 | `research` |
| 故障根因/性能诊断（非正式复盘） | `research`（快研；正式复盘先 `review/incident-review`） |
| 故障复盘/postmortem | `review/incident-review` |
| 缺工具装权限 | `essential-tool-install` |
| 写新类前对照样本 | `cpp-exemplars` |
| 提交信息 | `commit-message` |
| 门禁/台账/角色边界/停线 | `scaffold/sop` + `scaffold/policies`（非技能） |
| 项目结束复审/规则退役/回流裁决 | `scaffold/sop` §11 + `scaffold/policies/constraints-and-criteria.md` §1.1（非技能） |

policy/模板：方案评审/发卡前读 `design-review-gate.md`；写方案读 `design-proposal.tpl`；质量能力 C1–C7 与阈值读项目 `docs/quality-gates.md` 与 `quality-gates.md.tpl`。其余 policy 索引在项目根 `workflow/delivery/工程流程.md`。两个技能都能接时，给判据者优先；分不出说明触发词该收窄，不留双入口。

## 2. 派发：一包五样，缺项不得开工

仅适用于派发子角色（多角色/并行/独立评审）；单人/单 Agent 执行按 §3.1 裁剪，不生成派发包与装载回执。

先判该不该派：只有独立性（要推翻某结论且答得出推翻什么）与并行（去掉主线会停）买得到角色，其余自己执行、按 §1 选技能。派包 = `task-card.tpl` §0–§4（角色与技能边界 / 目标 / 边界 / 验收判据 / 证据落点），落盘 `workflow/delivery/<日期>/<卡号>/卡.md`，不另立模板；不落盘则对话压缩后角色信息丢失。

角色与技能边界（谁做、谁复核；QA 自选技能/文档/验证方式，不指定）：缺则越界或规范未进场。目标（调用方可观察变化）：缺则目标被换成跑通测试。边界（不许碰的文件/接口/依赖方向/其他卡）：缺则越界或不敢动。验收判据（结果可证伪+测量口径+失败样，不规定验证手段）：缺则无人能否证。证据落点（报告路径/用例名/run 目录）：缺则不可复核。必装技能只对 Dev：可判层——回执写清装了哪几个，缺回执或漏项即派发缺陷（回执写在卡面）；抽查层——抽查交付物是否真用到所装技能判据（policy 条款/判定表行号 + file:line），能用负例证明的优先用负例，不要求逐条落盘；痕迹可伪造，只作威慑，不作通过依据。QA 不点名技能，报告记录实际使用的技能与读过的文档供复盘。判据：执行者还需回头问「做什么、做到什么算完、证据放哪」即包缺项；QA 还需知道用哪个技能、读哪份文档、跑哪条命令，属派发收窄，应删。QA 边界固定为「被测树只读，隔离区可写」：隔离 worktree/副本内可改源码与测试做变异/故障注入取证，不写被测树、不提交；派发包不得写成只读验证或禁止改 `src/`、`tests/`。

## 3. 角色 → 技能集合（按 §3.1 取用，不整目录预加载）

以下为角色可依赖的技能/规范集合（盘上可读，不是每轮全读）：按当前阶段与产物面读取对应 `SKILL.md`，references/policies 按节取相关条款，未命中不预读。

架构师（常驻）：`router` + `iso` + `observability-design`；policies 按阶段按需取相关条款；亲自实现另装 `implementation-discipline`、`cpp-exemplars`、`comment-policy`、`test-naming-and-structure`；权限为裁决、唯一写状态文件、自己实现的卡不得自行充当独立评审。Dev：`iso`（operations/implementation + operations/lang/<语言>）、`implementation-discipline`、`observability-design`、`comment-policy`、`test-naming-and-structure`、`error-code-classification`；交代文件范围、契约、禁止项、门禁命令、提交格式；上下文已在架构师手里时不派。QA：技能自选（技能库可读，常用入口 `ai-code-review`，按对象可加 `class-design-review`/`api-design-review`/`observability-design` 等，不强制）；只交代验收对象 commit/范围、判据源、边界（被测树只读，隔离区可写：自建隔离 worktree/副本可改源码/测试做变异/故障注入取证；重构建互斥）与报告落点；不指定文档清单、验证方式或命令；报告须列实际使用的技能、读过的文档与验证方式；不可省。复盘 owner：`review/incident-review`，交代证据包路径、三层根因要求。

并行工作树：技能装 `<项目>/.claude/skills` 不随 worktree 生成，用 `install-skills.sh --worktrees` 或 `--user`，否则工作树技能库为空（Dev 必装技能落空）。准则自检：架构师→Reuse First；Dev→Falsifiability；QA→Falsifiability 基线那条；复盘/测试 owner→Single Source of Truth。

## 3.1 单人 / 单 Agent 执行（裁剪）

适用：一个工程师或一个 Agent 连续承担架构、实现、自检；不是多角色派发。§3 的角色必备技能是多角色派发下限，不是单人全装清单。

- **装载 ≠ 常驻**：`skills.conf` 全量只是盘上可读，不按 §3 角色清单取并集全读。只读当前阶段与产物面对应的 `SKILL.md`，references 按需取节。
- **最小链**：`router`（路由）→ `iso`（需求/架构阶段取对应章节）→ `implementation-discipline`（编码前）→ `test-naming-and-structure`（写测试前）→ `commit-message`（提交前）。
- **触发式加载**（命中才读；不命中不读，不用逐个写未用理由）：

| 产物 / 变更面 | 技能 |
|---|---|
| 计数、日志、快照、Collector、观测面 | `observability-design` |
| 公共 API、ABI、配置面、错误模型一致性 | `api-design-review` |
| 带锁/并发/所有权/生命周期/有成簇不变式的 class 或 struct | `class-design-review` |
| 错误码、返回码模型 | `error-code-classification` |
| C++ 实现对照 | `cpp-exemplars` |
| 注释取舍 | `comment-policy` |
| 技术调研、选型 | `research` |
| 报告、答辩包 | `report`、`architecture-support-brief` |
| 架构图、分层、流程图 SVG | `notion-diagram` |
| 故障复盘 | `review/incident-review` |
| 缺工具、装权限 | `essential-tool-install` |
| 多 AI 交叉评审 | `ai-code-review`（按需） |

- **独立性不取消**：单人可合并架构、Dev、复盘角色，但实现者不能充当该步独立评审；push/交付前仍须独立 QA（可由隔离子 Agent 或第二个实例承担，边界同样是被测树只读，隔离区可写）。确无独立实例时记一条偏离并写补做条件，不得静默跳过。
- **任务卡裁剪**：不派发时不写派发包与装载回执；按项目流程保留目标、边界、验收判据与证据落点即可。

## 4. 规则冲突

同规则两处出现：以更具体者为准（项目 > 脚手架，判据 > 方法），并记一行偏离；不允许两处都留。