# scaffold-skills

人机协作开发的公共资产库：一套**项目脚手架**（`scaffold/`）+ 一套 **AI Agent 技能库**（`skills/`）。两块都可以单独拿去用，按需部署到具体项目。

| 目录 | 作用 |
|---|---|
| [`scaffold/`](scaffold/README.md) | 项目无关的协作基座：协作 SOP、质量门禁采集与分析、文档模板、纪律类 policies；`bootstrap.sh` 5 分钟部署到新项目 |
| [`skills/`](skills/README.md) | AI 工作流技能库：可被 Claude Code 等 agent 直接加载的 `SKILL.md` 资产（派发路由、提交信息、ISO、代码审查、事故复盘、研究呈现、架构图等） |

## 目标与非目标

让「人 + AI agent」在一个项目里协作时不靠默契，把三件事固化成可机械检查的东西：

- **防假绿**——门禁结果只有一个口径：`summary.json` 里 `git.dirty == 0` 且 commit 非空；配了取数正则却匹配不到算 FAIL，指标消失不等于通过
- **防双源分叉**——规范、技能、流程正文各只有一份。项目侧只存**索引、清单、参数**（`工程流程.md` / `skills.conf` / `pj-config.md` + `gates.conf`），从不存副本
- **防上下文膨胀**——常驻链（入口 → 工程流程 → 进度 → 开发状态 → 台账）每个文件控制在 200 行内，超出就拆专题、链上留指针

**非目标**，明确不做，免得误用：

- **不是包管理器**——不替项目下载或安装工具。缺依赖时产出精确命令交给人执行，不由脚手架动宿主
- **不把规范与技能复制进项目仓库**——policies / sop / templates 与 `skills/` 不进项目，项目侧永远是指针（`SCAFFOLD_ROOT` + 软链 + 清单）。唯一例外是 `quality/` 执行链（run_gate / aggregate_quality / check-flywheel / commit-lint）与 `workflow/quality/` 的项目配置（gates.conf / commit-lint.conf / deps.conf）：门禁要随项目跑、`runs/` 数据落项目，bootstrap 以副本落盘（见 `bootstrap.sh`「质量飞轮」注释）。代价是项目**不能独立搬移**：换机器、换人、进 CI 之前必须重跑 `bootstrap.sh` 与两个装载器
- **不提供实现步骤**——技能只写流程与验收面，具体怎么写代码属于项目自己
- **不提供代码结构度量**——CK/LCOM、include 图、ABI diff 全在项目侧（如 dds 的 `expected_symbols.list` 与 gate），本仓只写纪律与判据，不带度量工具
- **不适合没有证据需求的项目**——一次性脚本、不设门禁的场景，用这套是纯开销

**布设成功的定义**（三条都要满足）：① `bash scaffold/check-deploy.sh --project <根>` 输出「错误 0」并退出 0；② `pj-config.md` 与 `workflow/quality/gates.conf` 没有未填占位；③ 至少一个阶段的门禁真跑通过一次，且那个 run 的 `summary.json.git.dirty == 0`。

## 目录结构

```text
scaffold-skills/
├── scaffold/                       # 项目脚手架（项目无关资产）
│   ├── bootstrap.sh                # 一键部署到新项目（只落骨架，不复制规范正文）
│   ├── install-skills.sh           # 技能装载器（按项目清单软链到 .claude/skills）
│   ├── skill-lint.py               # 技能库自检 + catalog 生成
│   ├── policies/                   # 门禁口径 / 泄漏归属 / git 规范 / 方案评审门禁 / 调研先行 / token 纪律 / 技能写作原则
│   ├── quality/                    # run_gate.sh.tpl 门禁采集 + gates.conf.example + aggregate_quality.py 趋势分析 + commit-lint.sh / commit-lint.conf.example
│   ├── sop/collaboration-flow.md       # 执行形态 + 两层门禁 + 缺陷/偏离 + 项目结束复审
│   └── templates/                  # 开发状态 / 问题台账 / 偏离记录 / 外部案例库 / 术语表 / 设计提案 / QA 报告 / Dev 交接 / 复盘
├── skills/                         # 技能库（唯一源；清单与计数以 `skills/router/catalog.json` 为准，项目按 `skills.conf` 选择性装载）
│   ├── router/                     # 派发调度：阶段→技能、派发包五样、角色→必备技能
│   ├── commit-message/             # 提交信息：场景骨架、好坏对照、四问自检
│   ├── iso/                        # I/S/O 三阶段，重工程与轻原型两轨
│   ├── ai-code-review/             # 多角色代码审查流水线
│   ├── api-design-review/          # 接口/API 设计判定面
│   ├── class-design-review/        # 类设计判定面
│   ├── review/incident-review/     # 事故复盘纪律
│   ├── architecture-support-brief/ # 评审答辩包
│   ├── report/                     # 研究报告呈现层
│   ├── test-naming-and-structure/  # 用例命名与结构
│   ├── comment-policy/             # 注释四分类
│   ├── error-code-classification/  # 错误码两面判定
│   ├── cpp-exemplars/              # C++ 真实代码片段库
│   ├── notion-diagram/             # 文档风格架构图（SVG）
│   └── essential-tool-install/     # 关键工具缺失即上报，不降级
├── evals/commit/                   # 仓库内回归（不部署）：提交信息行为回归
├── evals/skills/                   # 仓库内回归（不部署）：router / iso / ai-code-review
├── 3rd/                            # 第三方技能库监控与引用（不部署）
└── review/                         # 仓库内回流审计（append-only，不部署）
```

## 快速开始

**项目脚手架**（在新项目里）：

> 平台前提：POSIX shell（bash）+ 符号链接；Windows 请在 WSL 内执行。

```bash
bash scaffold/bootstrap.sh <项目名> [--lang cpp|rust|python]  # 骨架 + 装技能 + 装提交钩子 + 自检
```

首次布设四步（顺序别换）：

1. 填 `pj-config.md` 的占位（仓库 / 账号 / 里程碑 / 落点）；
2. 填 `workflow/quality/gates.conf`——**示例是 C++ 口径的占位**，直接跑会 5 红 2 跳过，这是"提醒你换命令"，不是脚手架坏了；
3. 首次提交：`git commit -m 'chore(scaffold): 初始化项目骨架' -m '1. …'`——提交信息**必须带分条正文**，装的 `commit-msg` 钩子会拦没有正文的；
4. 试跑首轮门禁：`bash quality/run_gate.sh <批次名> --stage S0`（示例配置含 S1+ 门，不给阶段会被拒）。

**布设成功的三条判据**：`check-deploy.sh` 报「错误 0」；`pj-config.md` 与 `workflow/quality/gates.conf` 没有未填占位；至少一个 run 的 `summary.json` 是 PASS 且 `git.dirty == 0`。完整步骤见 [scaffold/README.md](scaffold/README.md)。

**技能库**：标准 skill 目录 `<组>/<skill-name>/SKILL.md`。装载走清单，不手工 symlink：

```bash
bash scaffold/install-skills.sh --project <项目根>            # 按 <项目根>/skills/skills.conf 装载
bash scaffold/install-skills.sh --project <项目根> --check    # 校验（清单 vs 实际链接）
bash scaffold/check-all.sh                                   # 仓库级自检（CI 同口径）
python3 scaffold/skill-lint.py                               # 技能库自检（frontmatter / catalog / 断链 / 重复 / router 默认清单）
python3 scaffold/skill-lint.py --write                       # 重新生成 router/catalog.json
```

技能清单、入口路由与自检见 [skills/README.md](skills/README.md)。

## 演进原则

- **单一源**：技能本体只有 `skills/` 一份，流程规范只有 `scaffold/` 一份。项目里不放副本，只放清单与索引（`bootstrap.sh` 生成的 `workflow/交付/工程流程.md` 就是索引，指向本仓路径；quality 门禁执行链是声明过的复制例外，见「目标与非目标」）
- `scaffold/` 只装**项目无关**资产；项目特定参数（命令、仓库、里程碑）一律进 `pj-config.md` + `gates.conf`
- 门禁口径唯一、先 RUN 再 claim、实证定级（见 `scaffold/policies/`）
- 换一个项目还能用的 → 回流本仓库；只有本项目用的 → 留在项目内
- 与规范不一致但决定照做的 → 记进项目的偏离记录，项目结束复审时逐条裁决

## 延伸阅读

- [AI 工程方法论文档索引](docs/ai-engineering/README.md)：Claude / OpenAI 公开原文与访谈；全文只进本地缓存，不入库。
- [外部评审（2026-12-12）](docs/2026-12-12-external-review.md)：只读取证与分级缺陷，含与 2026-10-31 评审的对照。
- [硬化路线图](docs/roadmap.md)：pre-1.0 的待办与优先级。
- [第三方技能库](3rd/README.md)：superpowers / pstack 等外部技能的监控、pin 与选摘边界。

## 许可

自有内容采用 MIT 协议，见 [LICENSE](LICENSE)。

第三方技能包 `agent-skills`（Addy Osmani，MIT）曾以 `ad-` 前缀镜像在此，2026-10-26 移除：它按开发生命周期给实现步骤，与本仓「技能只写流程与验收面」的原则相斥。需要时按 git 历史取回（`git log -- skills/agent-skills`）。

原独立技能仓库 `guang-lee-cn/skills` 已于 2026-10-25 并入本仓 `skills/`，此后只维护本仓一份。
