# 工程流程 —— __PROJECT__

> 通用流程与规范不在本项目复制，唯一源见下表。本文件只写本项目特有的增删，差异记进 `偏离记录.md`。
> 脚手架位置以 `pj-config.md` 的 `SCAFFOLD_ROOT` 为准（当前：`__SCAFFOLD_ROOT__`）。下面路径是生成时的快照，移动后跑 `check-deploy.sh` 会报。

| 内容 | 唯一源 |
|---|---|
| 最高准则（约束一切 SOP 与技能） | `__SCAFFOLD_ROOT__/scaffold/policies/top-principles.md` |
| 阶段 → 技能路由与派发 | `__SCAFFOLD_ROOT__/skills/router/SKILL.md` |
| 生命周期（I/S/O、重工程/轻原型） | `__SCAFFOLD_ROOT__/skills/iso/SKILL.md` |
| 协作流程（执行形态 / 角色 / 门禁 / 复审） | `__SCAFFOLD_ROOT__/scaffold/sop/collaboration-flow.md` |
| 方案评审门禁 | `__SCAFFOLD_ROOT__/scaffold/policies/design-review-gate.md` |
| Git 规范（粒度 / 放行 / 历史） | `__SCAFFOLD_ROOT__/scaffold/policies/git-rules.md` |
| 门禁口径（防假绿） | `__SCAFFOLD_ROOT__/scaffold/policies/single-gate-definition.md` |
| 记录轮转与常驻窗口（按天 + 大小切割、归档索引） | `__SCAFFOLD_ROOT__/scaffold/policies/record-rotation.md` |
| 泄漏归属判定 | `__SCAFFOLD_ROOT__/scaffold/policies/leak-attribution.md` |
| Token 纪律 | `__SCAFFOLD_ROOT__/scaffold/policies/token-discipline.md` |
| 调研先行与外部案例库 | `__SCAFFOLD_ROOT__/scaffold/policies/research-first.md` |
| 并行工作树、构建隔离与资源护栏 | `__SCAFFOLD_ROOT__/scaffold/policies/parallel-worktrees-and-dispatch.md` |
| Agent 协作介质与裁剪 | `__SCAFFOLD_ROOT__/scaffold/policies/agent-comms-media.md` |
| 跨环境文件操作与命令执行（wsl2 / 本地 / 远程） | `__SCAFFOLD_ROOT__/scaffold/policies/tool-bridge.md` |
| 规范该写什么（约束/判据/手段）、DoD 四块、规则的准入与退役 | `__SCAFFOLD_ROOT__/scaffold/policies/constraints-and-criteria.md` |
| 本地工作流仓库（历史与边界） | `__SCAFFOLD_ROOT__/scaffold/policies/workflow-repo.md` |
| 角色规范骨架（Dev / QA） | `__SCAFFOLD_ROOT__/scaffold/templates/role-dev.tpl`、`__SCAFFOLD_ROOT__/scaffold/templates/role-qa.tpl` |
| 提交信息格式 | `__SCAFFOLD_ROOT__/scaffold/policies/commit-messages.md` |
| 技能写作原则 | `__SCAFFOLD_ROOT__/scaffold/policies/skill-writing-principles.md` |

## 事实归属（一条事实只有一个落点）

> 同一条事实写两处，两处迟早不一致；读的人不知道信哪一份。下表是硬约束，不靠记性。

| 事实 | 唯一落点 | 禁止复制到 |
|---|---|---|
| 卡片状态与证据 | `进度.md` | 开发状态.md、任务卡正文 |
| 里程碑计划与状态 | `进度.md` | pj-config.md、开发状态.md |
| 缺陷状态、根因、修复提交 | `问题台账.md` | 开发状态.md、进度.md |
| 决策、裁决、批次叙事 | `开发状态.md` | 进度.md、问题台账.md |
| 与规范不一致的做法 | `偏离记录.md` | 开发状态.md |
| 项目 → 脚手架的候选 | `回流候选.md` | 开发状态.md、复盘报告 |
| 门禁命令与阶段 | `workflow/quality/gates.conf` | 工程流程.md、pj-config.md |
| 项目参数（仓库 / 分支 / 环境 / 路径） | `pj-config.md` | 工程流程.md |

判据：删掉一份文档，另一份还能不能回答它本来要回答的问题？不能，就是重复。

## 本项目特有

- 门禁命令：`workflow/quality/gates.conf`
- 仓库 / 分支 / 环境：`pj-config.md`
- 里程碑计划与状态：`进度.md`
- 项目自有技能：`skills/skills.conf` 的 `[project]` 段
- 方案模板：`workflow/delivery/templates/设计提案.md`（章节 + 必答问题；正式方案路径仍由 pj-config 产物落点声明）
- 术语表：`workflow/delivery/术语表.md`（commit / 评审 / 文档共用；术语唯一落点）
- 回流候选：`回流候选.md`（项目 → 脚手架的唯一入口）
- 进度：`进度.md`（卡片状态唯一落点；发卡加行、关卡拉证据）
- 待办：`workflow/delivery/todo/README.md`（唯一入口；待办→卡转化见 `__SCAFFOLD_ROOT__/scaffold/policies/workflow-repo.md`）
- 交付/发布验收：`__SCAFFOLD_ROOT__/skills/iso/operations/deliver.md`
- 项目模板：清单 `__SCAFFOLD_ROOT__/scaffold/templates/templates.manifest`；常用 `workflow/delivery/templates/` 下设计提案.md、任务卡.md、卡线程.md、Dev交接.md、QA评审报告.md、复盘报告.md、复盘评审.md、性能测量.md、架构师周总结.md、待办条目.md
- 项目结束复审：`workflow/delivery/项目结束复审.md`（模板 `__SCAFFOLD_ROOT__/scaffold/templates/closeout-review.md.tpl`）
- 记录轮转：`quality/rotate_records.py --project .`（进度/台账按天 + 20KB 切割，归档 `workflow/delivery/archive/YYYY-MM-DD/`，规则见 `__SCAFFOLD_ROOT__/scaffold/policies/record-rotation.md`）
- 批末飞轮自检：`bash quality/check-flywheel.sh --project .`（复盘 + 规则命中表 + 批次指标 + 回流裁决，非 0 不得关批）
- 批次门禁：`quality/run_gate.sh` 开跑前查 `进度.md` 的批次表，上一批没关闭就拒绝（exit 3）——飞轮靠这条强制转
- QA 验证：技能/文档/验证方式自选；被测树只读，隔离区可写（自建隔离 worktree/副本内可改 src/tests 做变异/故障注入取证，不提交、不改交付）；不替代批次门禁；隔离与共享资源参数见 `pj-config.md`
- 提交信息检查：commit-msg 钩子（按 `core.hooksPath` 落位）→ `quality/commit-lint.sh`（格式 / 分条上限 / 禁代号与署名）