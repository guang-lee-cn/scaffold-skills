# 本地工作流仓库（历史与边界）

> 适用：项目的脚手架状态需要本地历史，但不能进入产品仓库。
> 原则：产品仓库只放代码与设计文档；工作流状态进本地 git，不推远程。

## 1. 入库边界

**进工作流仓库：**

- `docs/开发交付/`：进度、问题台账、开发状态、卡、角色规范、模板、工程流程索引、开批例外。
- `quality/gates.conf`、`quality/commit-lint.conf`、`quality/deps.conf`：门禁命令、阶段与阈值；改它就是改质量底线，必须有历史。
- `skills/skills.conf` 与 `[project]` 下的项目自有技能。
- `CLAUDE.md`、`pj-config.md`：入口与项目参数；它们是本地状态，不共享。

**不进工作流仓库：**

- `quality/run_gate.sh`、`aggregate_quality.py`、`commit-lint.sh`、`check-flywheel.sh`：由脚手架版本生成；固定 `pj-config.md` 里的脚手架 tag 即可复现。
- `quality/runs/`、`quality/.gates.tmp`：原始运行产物；只在本机保留，必要时把 `summary.json` 摘要归档。
- `.claude/`：绝对路径软链，装一次即可，进库换机器就是断链。
- `docs/design/`、`docs/figures/`、`docs/参考/`：产品仓库的设计文档与依赖，不属于工作流。
- `docs/开发交付/` 以外的项目文档：归产品仓库。

`quality/trend.md` 可选：体积小、可读，进工作流仓库便于看趋势；不想进就只在本地保留。

## 2. 两种落地方式

### A. 嵌套仓库（最小改动）

```text
project/
└── docs/开发交付/
    └── .git/          # 本地仓库，产品仓库忽略整个目录
```

适合：一次只开一个分支，只需要进度/台账/卡的历史。它覆盖不到 `quality/*.conf`。

### B. 平行工作流仓库（一份历史覆盖全部）

```text
parent/
├── project/                 # 产品仓库
│   ├── docs/开发交付 -> ../project-workflow/docs/开发交付
│   ├── quality -> ../project-workflow/quality
│   ├── skills -> ../project-workflow/skills
│   ├── CLAUDE.md -> ../project-workflow/CLAUDE.md
│   └── pj-config.md -> ../project-workflow/pj-config.md
└── project-workflow/        # 本地 git，无远程
```

适合：想把 `quality/*.conf`、项目技能、入口都放进同一份历史。代价是软链。

### C. `workflow/` 根目录（推荐目标，需先做路径抽象）

```text
project/
├── docs/design/             # 产品仓库：方案与依赖
└── workflow/                # 本地 git：脚手架状态
    ├── 交付/                 # 原 docs/开发交付
    ├── quality/             # 只放 *.conf
    ├── skills/
    ├── CLAUDE.md
    └── pj-config.md
```

这个形态最干净：`docs/` 只放可共享文档，`workflow/` 整体被产品 `.gitignore` 忽略，一个本地仓库覆盖全部。  
**不要硬改路径**：`docs/开发交付`、`quality/`、`CLAUDE.md` 被 bootstrap / check-deploy / agent 提示词大量引用，先引入 `WORKFLOW_DIR` 参数并逐处替换，再迁移；否则会断链。

## 3. 分支与 worktree

- 产品分支 `feature/x` 对应工作流分支 `feature/x`；开分支时一起开，关批时在工作流仓库提交。
- 并行产品 worktree 用**一个工作流仓库 + 多个 worktree**，每个产品 worktree 指向自己的 worktree；不要多个分支共用一个工作流工作区。
- 产品 worktree 删除前归档对应工作流 worktree；历史在，当前状态也不能丢。

## 4. 脚手架版本

`pj-config.md` 记 `SCAFFOLD_ROOT` 与脚手架 tag（如 `v0.1.0-rc.2`）。工作流仓库的批次记录里也写这个 tag；换脚手架版本时，先跑 `check-deploy` 再开下一批。

## 5. CI

工作流仓库 local-only，CI 看不到它。三条路，必须选一条并写进项目文档：

1. CI 只跑产品构建/测试，门禁只在本地跑。
2. CI 里 bootstrap 脚手架，并从私有位置取 `gates.conf`。
3. 工作流仓库推私有远程，CI 拉取；这就不再是“只留本地”。

不要让 CI 在缺 `进度.md` 时静默跳过——缺本地状态应直接失败。
