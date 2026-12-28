# scaffold-skills

人机协作开发的公共资产库，由两部分组成：

- **项目脚手架**（[`scaffold/`](scaffold/README.md)）：协作 SOP、质量门禁、文档模板与纪律类 policies，可一条命令布设到新项目。
- **技能库**（[`skills/`](skills/README.md)）：可被 Claude Code 等 Agent 加载的 `SKILL.md` 资产，覆盖任务路由、ISO 流程、编码纪律、设计评审、观测面与事故复盘。

## 核心机制

- **门禁口径唯一**：门禁结果以 `summary.json` 为准，要求 `git.dirty == 0` 且 commit 非空；配置了取数正则却匹配不到输出时记 FAIL，指标消失不视为通过。
- **单一源**：流程、规范与技能正文只在 `scaffold/`、`skills/` 维护；项目侧只保留索引、清单与配置。`quality/` 门禁执行链与 `workflow/quality/` 项目配置按设计复制到项目运行。
- **上下文受控**：常驻阅读链（入口 → 工程流程 → 进度 → 开发状态 → 台账）采用指针引用，不复制规范正文，常驻链总大小按 `scaffold/check-deploy.sh` 的 60KB 预算控制；进度/问题台账按天 + 20KB 切割归档，活跃文件只保留最新窗口。
- **结果可验证**：技能只约定流程、判据与产出格式；每种判据按验证强度分级，测试与动态检查作为证伪证据，高风险不变量、并发协议与安全边界声明验证档位。

## 目录

| 目录 | 作用 |
|---|---|
| [`scaffold/`](scaffold/README.md) | 项目无关的协作基座：SOP、质量门禁、模板、policies、部署与自检脚本 |
| [`skills/`](skills/README.md) | 技能库唯一源；技能清单与计数以 `skills/router/catalog.json` 为准 |
| [`evals/`](evals) | 仓库内提交信息与技能行为回归，不部署到项目 |
| [`3rd/`](3rd/README.md) | 第三方技能库监控与引用，不部署 |
| [`review/`](review) | 仓库内审计记录，只追加，不部署 |
| [`docs/`](docs) | 方法论文档索引、问题与路线图 |

## 目录结构

```text
scaffold-skills/
├── scaffold/
│   ├── bootstrap.sh                # 一键布设项目骨架
│   ├── install-skills.sh           # 按清单装载技能
│   ├── install-agents.sh           # 装载角色定义
│   ├── check-deploy.sh             # 布设自检
│   ├── check-assets.sh             # 模板清单自检
│   ├── check-all.sh                # 仓库级自检总入口
│   ├── skill-lint.py               # 技能库自检与 catalog 生成
│   ├── agents/                     # QA / Dev 角色定义源
│   ├── policies/                   # 最高准则、门禁口径、评审门禁、写作原则等
│   ├── quality/                    # 门禁采集、聚合、提交信息检查
│   ├── sop/                        # 协作流程
│   └── templates/                  # 项目侧文档与配置模板
├── skills/                         # Agent 技能库
├── evals/                          # 仓库内回归
├── 3rd/                            # 第三方技能库监控
├── docs/                           # 文档索引与路线图
└── review/                         # 仓库内审计
```

## 快速开始

平台前提：POSIX shell（bash）与符号链接；Windows 在 WSL 内执行。

**布设项目脚手架**：

```bash
bash scaffold/bootstrap.sh <项目名> [--lang cpp|rust|python]
bash scaffold/check-deploy.sh --project <项目根>
```

`bootstrap.sh` 会落定项目骨架、技能清单、角色定义与提交钩子，并执行自检。首次布设后填写三处项目参数：

1. `pj-config.md`：仓库、分支、环境与产物落点
2. `workflow/quality/gates.conf`：各质量门的实际命令
3. `docs/quality-gates.md`：C1–C7 质量能力所用的工具、命令与阈值

随后运行一次门禁：

```bash
bash quality/run_gate.sh <批次名> --stage S0
```

**布设完成判据**：

1. `bash scaffold/check-deploy.sh --project <根>` 输出「错误 0」并退出 0；
2. `pj-config.md`、`workflow/quality/gates.conf`、`docs/quality-gates.md` 无未填占位；
3. 至少一次门禁运行通过，且对应 `summary.json` 为 PASS、`git.dirty == 0`、commit 非空。

**装载技能**：

技能清单为唯一权威，编辑 `<项目>/skills/skills.conf` 后执行：

```bash
bash scaffold/install-skills.sh --project <项目根>
bash scaffold/install-skills.sh --project <项目根> --check
```

装载、校验与更多选项见 [scaffold/README.md](scaffold/README.md) 与 [skills/README.md](skills/README.md)。默认按 Claude Code 布局（`<项目>/.claude/skills` + `CLAUDE.md`）；其他 Agent 可通过 `--target-dir` 适配技能根。

## 仓库自检

```bash
python3 scaffold/skill-lint.py
bash scaffold/check-all.sh
```

`check-all.sh` 覆盖技能 lint、模板与部署自检、QA 边界口径一致性、提交信息回归、技能行为回归及 shell/python 语法检查。

## 维护约束

- 项目无关的资产放 `scaffold/` 或 `skills/`；仅单项目使用的规则留在项目内。
- 技能与规范只在唯一源修改，项目侧不保留副本；修改后跑仓库自检。
- 门禁口径、先 RUN 再 claim、证据落盘等约束以 `scaffold/policies/` 为准。
- 项目偏离规范时记入项目偏离记录，项目结束复审后再决定是否回流本仓。

## 文档

- [项目脚手架说明](scaffold/README.md)
- [技能库说明](skills/README.md)
- [AI 工程方法论文档索引](docs/ai-engineering/README.md)
- [问题与路线图](docs/roadmap.md)
- [第三方技能库](3rd/README.md)

## 许可

自有内容采用 MIT 协议，见 [LICENSE](LICENSE)。