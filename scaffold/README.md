# Scaffold（项目脚手架）

人机协作开发基座：**协作 SOP + 质量门禁 + 数据飞轮 + 文档模板**，跨项目通用，一条命令布设。

## 组成
| 块 | 内容 |
|---|---|
| bootstrap.sh | 一键布设（幂等：已存在的项目文件一律保留，`--force` 才覆盖；活台账另有 `--force-ledgers` 才重置） |
| check-deploy.sh | 布设自检：入口文件 / 索引断链 / 占位未填 / 门禁未配 / 模板缺失 / 技能未装 / 技能库自检 / 角色定义未装 / 工作树无技能 / 提交钩子未生效 |
| check-assets.sh | 模板清单自检：templates 下每个 `*.tpl` 都已登记、源存在、目标不重复；`--selftest` 真跑一次 bootstrap 断言逐条落盘 |
| check-all.sh | 仓库级自检总入口：skill-lint / check-assets / commit-lint / check-flywheel / commit-evals / shell+python 语法；CI 同口径 |
| quality/ | run_gate.sh.tpl（采集环，落 git.dirty 判定证据级）+ gates.conf.example + deps.conf.tpl + aggregate_quality.py（分析环 → trend.md）+ commit-lint.sh / commit-lint.conf.example（提交信息检查）；项目侧脚本留 `quality/`，配置落 `workflow/quality/` |
| sop/ | 协作流程通用版（执行形态 + 两层门禁 + push 前置条件 + 缺陷/偏离 + 项目结束复审） |
| templates/ | pj-config / 工程流程 / CLAUDE.md（AI 入口）/ 回流候选 / 开发状态 / 问题台账 / 偏离记录 / 外部案例库 / 术语表 / 周总结 / QA报告 / Dev交接 / 复盘 / 任务卡 / 设计提案 / 方案评审 / 性能测量 / 质量门禁声明 / 角色规范；`templates.manifest` 是部署清单唯一权威 |
| policies/ | 门禁口径唯一（防假绿）/ 泄漏归属判定 / git 规范 / 方案评审门禁 / 调研先行 / token 纪律 / 约束与判据 / 技能写作原则 / 本地工作流仓库 |
| install-skills.sh | 统一装载器：按 `<项目>/skills/skills.conf` 链接公共 / 第三方 / 项目自有技能，`--worktrees` 覆盖并行工作树 |
| agents/ | 角色定义源（`qa.md` / `dev.md`）：身份、红线、工具白名单、开工先读、报告模板；模型按项目登记，不在此钉死；规范正文仍在 `workflow/delivery/roles/` |
| install-agents.sh | 角色定义装载器：按清单 `[agents]` 分组把 `agents/<名>.md` 链进 `<项目>/.claude/agents/` |
| skill-lint.py | 自检（frontmatter / catalog ↔ 目录 / 断链 / 重复 / 零引用 / 触发词冲突 / router ↔ 默认清单）；`--project` 查项目路由与卡.md 技能名；`--write` 生成 catalog |

> 仓库内回归在仓库根 `evals/commit/`（不部署）；它不随 bootstrap 进入项目。
> 仓库内回流审计在仓库根 `review/`（append-only，不部署）；日期是记录身份的一部分。
> **项目侧布局**：本地状态在 `workflow/delivery/`，门禁配置在 `workflow/quality/`；`quality/` 只放脚本与 `runs/`。
> **2026-12 路径迁移**：`scaffold/skills/skill-writing-principles.md` → `scaffold/policies/skill-writing-principles.md`；`scaffold/review/` → 仓库根 `review/`；`scaffold/quality/commit-evals/` → 仓库根 `evals/commit/`。已有项目的 `工程流程.md` 若还指旧路径，改指针或删掉该文件后重跑 bootstrap。

**已有项目升级**：`bootstrap.sh` 默认保留已存在的项目文件，重跑只刷新 `pj-config.md` 的版本/标签行，模板结构升级不会自动覆盖。先对照 `scaffold/templates/` 或看 `git diff`，确认后用 `bootstrap --force` 覆盖；活台账默认仍受保护，只有确需重置时才加 `--force-ledgers`。

## 一条命令布设

> 平台前提：POSIX shell（bash）+ 符号链接；Windows 请在 WSL 内执行。

```bash
bash scaffold/bootstrap.sh <项目名> [目标目录] [--lang cpp|rust|python]  # 骨架 + 装技能 + 自检
bash scaffold/check-deploy.sh --project <项目根>    # 随时随地复查布设是否还成立
```

布设产出（新 AI 从这里开始读）：

```
CLAUDE.md                        ← 入口：读什么、按什么主线走、五条硬约束、命令
pj-config.md                     ← 项目参数唯一落点（含 SCAFFOLD_ROOT / 脚手架版本）
workflow/delivery/
  工程流程.md                   ← 唯一施工口径索引（细则指向 scaffold，不复制）
  开发状态.md / 问题台账.md / 偏离记录.md / 回流候选.md / 术语表.md
  角色规范/{Dev,QA}.md  模板/  外部案例库.md
workflow/quality/                ← gates.conf + commit-lint.conf.example + deps.conf（本地 git 管）
docs/quality-gates.md            ← C1–C7 质量能力声明（工具 / 命令 / 阈值 / 降级）
quality/                         ← run_gate.sh + aggregate_quality.py + commit-lint.sh + check-flywheel.sh + runs/（本地，不入历史）
skills/skills.conf               ← 技能清单（唯一权威，本地）
```

之后只剩三件事要人填：`pj-config.md` 的占位、`workflow/quality/gates.conf` 的命令、`docs/quality-gates.md` 的 C1–C7 工具与阈值。`check-deploy.sh` 会把没填的列成待办，把断了索引列成错误。

### 首次布设的四步与预期现象

| 步 | 命令 | 预期现象 |
|---|---|---|
| 1 | 填 `pj-config.md` 与 `docs/quality-gates.md` | `check-deploy.sh` 的「待办」递减；这些是待办不是错误 |
| 2 | 换掉 `workflow/quality/gates.conf` 的示例命令 | 示例是 C++ 口径（build/test/coverage/valgrind/tsan/lint/compliance），**首跑必然 5 红 2 跳过**——那是占位提示，不是故障 |
| 3 | `git commit -m '<type>(<scope>): …' -m '1. …'` | 没有分条正文会被 `.git/hooks/commit-msg` 拒绝（`policies/commit-messages.md`） |
| 4 | `bash quality/run_gate.sh <批次名> --stage S0` | 示例配置含 S1+ 门，缺 `--stage` 会被直接拒；`quality/runs/` 已在生成的 `.gitignore` 里，跑完树仍然是干净的 |

**成功判据（三条全中才算布设完成）**：

1. `bash scaffold/check-deploy.sh --project <根>` 输出「错误 0」，且 `bash scaffold/check-assets.sh --selftest` 退出 0；
2. `pj-config.md`、`workflow/quality/gates.conf` 与 `docs/quality-gates.md` 没有未填的 `<占位>`；
3. 至少一个 `quality/runs/<日期>/<run-id>/summary.json` 是 `PASS` 且 `git.dirty == 0`。

## 数据飞轮（三环）
```
采集  quality/run_gate.sh → runs/<日期>/<run-id>/summary.json（含 git.commit / branch / dirty）
分析  python3 quality/aggregate_quality.py → trend.md（明细 + 逐门汇总 + 折线）
回流  workflow/delivery/回流候选.md →（项目结束）→ review/<日期>-…md → 改 scaffold
```

**证据级只有一个口径**：`summary.json.git.dirty == 0` 且 commit 非空。脏树上的 run 只能当调试记录。配了取数正则却匹配不到输出 = FAIL（指标消失不等于通过）。

## 工具依赖清单（可选）

`workflow/quality/deps.conf`，一行一个工具：`名字|验证命令|来源|定位提示|必需性`。

| 来源 | 先在哪儿找 | 缺了给什么 |
|---|---|---|
| `system` | 系统 PATH | `sudo apt-get install -y <包>`（支持 apt / dnf / brew） |
| `project` | `<项目根>/<定位提示>` 优先 | 「按项目文档重布设自带工具到 …」——不猜包名 |
| `any` | 自带优先，退回系统 | 两种补法都给 |

```bash
bash scaffold/check-deploy.sh --project <根> --deps    # 只查依赖，其余检查跳过
```

三条设计约束：

1. **只声明、解析、上报，不安装**——缺工具时把精确命令交给人执行，脚手架不动宿主。这条与根 README 的「不是包管理器」是同一条
2. **`project` 必须证明命中的是自带副本**——只判「加了前缀 PATH 后命令能跑通」会把系统上的旧版本算成自带；所以先解析可执行名落到哪个路径，落在项目外就报「来源不符」。版本错配比缺失更难查
3. **项目门禁脚本里的 `need()` 不删**——清单会漂移，闸门不能指望清单。清单把问题提前到布设自检，`need()` 在运行时兜底，两层不是替换

不声明是合法形态：没有 `deps.conf`、或整份都是注释，等于跳过这项检查。

## 技能装载（统一入口）

两类技能，一个清单，一个装载器：

| 分组 | 源 | 管理方式 |
|---|---|---|
| `[common]` | skills 仓库任意一层含 `SKILL.md` 的目录 | 公共迭代，项目只登记 |
| `[project]` | `<项目>/skills/<name>/SKILL.md` | 项目自己迭代，清单登记后统一装载 |

```bash
bash scaffold/install-skills.sh --project <项目根>              # 装载/重链
bash scaffold/install-skills.sh --project <项目根> --check      # 校验清单与链接
bash scaffold/install-skills.sh --project <项目根> --worktrees  # 并行工作树一并装载
bash scaffold/install-skills.sh --project <项目根> --prune      # 清理断链
bash scaffold/install-skills.sh --project <项目根> --user       # 装到 ~/.claude/skills
bash scaffold/install-skills.sh --project <项目根> --target-dir <目录>  # 装到其他 Agent 的技能目录（不与 --user/--worktrees 同用）
```

默认装到 `<项目>/.claude/skills`。`--force` 覆盖同名实体目录；`--dry-run` 只打印。缺失源或冲突返回 2，不静默跳过。非 Claude Agent 用 `--target-dir <目录>` 指向其技能根；项目入口按该 Agent 约定读取同一份项目文件，装载器只负责把技能软链到指定目录。

**并行执行形态必看**：SOP §1 要求 subagent 在隔离工作树里干活，而 `.claude/` 不会随工作树生成。只在主检出装过 = 执行现场没有技能。用 `--worktrees` 或 `--user`。

入库纪律：`skills/skills.conf` 入库，`.claude/skills/` 与 `.claude/agents/` 不入库（装载产物，含绝对路径）。bootstrap 自动写 `/.claude/` 到 `.gitignore`。

## 角色定义装载

角色定义是**派发时的提示词**，不是技能：技能靠触发词按需加载，角色靠 `subagent_type` 在派发那一刻被读入。所以两者源不同、装载目标不同、校验规则也不同（技能链目录、要 `SKILL.md`；角色链单文件、要 frontmatter），装载器分成两支。

**角色是可选形态，不是默认形态**：只有在需要**独立性**（评审 / 复核 / 裁定）或**并行**（文件范围不相交的大块工作）时才派；其余场合自己执行 + 调技能更省——派一个 agent 要付「重述上下文 + 独立读懂代码 + 回收并复核产出」三笔固定成本。判据在 `sop/collaboration-flow.md` §1。

```bash
bash scaffold/install-agents.sh --project <项目根>           # 装载/重链
bash scaffold/install-agents.sh --project <项目根> --check   # 校验清单与链接
bash scaffold/install-agents.sh --project <项目根> --list    # 只列声明与源路径
```

清单仍在 `skills/skills.conf`，分组 `[agents]`，一行一个名字，对应 `scaffold/agents/<名字>.md`。没有这一组是合法形态（不是每个项目都派子角色），`check-deploy.sh` 只在你声明了却装不上时报错。

**写角色定义的四条约束**：

1. 只写身份、红线、工具白名单、开工先读哪几份文件、报告模板；**规范正文不复制**，写指针指向 `workflow/delivery/roles/<角色>.md`——双源必分叉。
2. `tools:` 是结构性约束，不是建议：QA 不给自己写权限，就不存在「顺手改一行」的越界。只读网络工具（`WebFetch` / `WebSearch`）不算写权限。
3. 报告模板给行数上限。角色定义的产出是可合并结论，不是过程叙事；没有上限就会把上下文用光在复述上。上限约束**结论区**，证据放附录或路径引用。
4. **模型不在角色定义里钉死**。各角色用哪个模型按项目在 `pj-config.md` 登记，跨角色可不同；同一角色项目内保持稳定，换模型记一行理由。钉在文件里会让脚手架绑定某一代模型，也让跨模型独立评审不可用。

**QA 的独立验证**：QA 不被允许写被评审树，但可以在独立 worktree + 独立 `BUILD_DIR` 里自建自测（同 configure 旗标、独立域号、全局重构建锁）。这是交叉验证，不是证据级 run，不替代批次门禁；规则见 `templates/role-qa.tpl` §6.1 与 `sop/collaboration-flow.md` §4。

## 演进：谁能进来，谁必须出去

**入口只有一个**：`workflow/delivery/回流候选.md`（项目侧随手记）→ `review/`（项目结束裁决）。
判定只有一句：**换一个项目还能用吗？**

- 能 → 进 scaffold，落点写清（policies / templates / sop / quality / skills）
- 不能 → 留项目 `skills/` 或 `docs/`，不占这张表
- 只增**被至少一个项目验证过**的资产；没跑过的想法留在项目里

**抗熵的两道机械闸**（`skill-lint.py`，零成本，每次都跑）：

1. **零引用闸**：`policies/`、`templates/`、`sop/` 里没有任何文件指向的条目 → 警告。两个项目都没用就删（SOP §11.4 的数据源）
2. **冲突闸**：两个技能共享同一触发词 → 警告。路由歧义要显式，不许悄悄长出来

## 原则
- Scaffold 只装**项目无关**资产；项目特定参数分落到唯一落点：仓库/分支/环境进 `pj-config.md`，门禁命令进 `gates.conf`，质量能力与阈值进 `docs/quality-gates.md`，里程碑计划与状态进 `进度.md`
- 门禁唯一口径、先 RUN 再 claim、实证定级（见 policies/）
- 技能本体只有本仓 `../skills/` 一份；Scaffold 只提供装载器，不在项目里复制技能内容
- 装载与布设都是幂等的：清单是唯一权威，手工 symlink 一律视为待清理的漂移
- 流程与规范同理：`bootstrap.sh` 在项目里只生成 `workflow/delivery/工程流程.md` 索引，不复制 policies / sop 正文
- 规范正文改了，项目不用重跑 bootstrap —— 项目里存的是索引，只有 `check-deploy.sh` 需要复查
