# 本地工作流仓库（历史与边界）

> 适用：项目的脚手架状态需要本地历史，但不能进入产品仓库。
> 原则：产品仓库只放代码与设计文档；工作流状态进本地 git，不推远程。

## 1. 目录边界

```text
project/
├── docs/design/             # 产品仓库：方案与依赖（入库）
├── workflow/                # 本地 git：只放需要历史的状态
│   ├── delivery/                # 进度、台账、开发状态、卡、模板、角色规范、工程流程索引
│   │   └── todo/            # 待办：稳定 ID + 索引，四态（open/doing/blocked/closed）
│   └── quality/             # gates.conf、commit-lint.conf、deps.conf
├── quality/                 # 脚手架脚本 + runs（本地，不入历史）
├── skills/                  # 技能清单与项目技能（本地，不入历史）
├── CLAUDE.md                # 本地入口（不入库）
└── pj-config.md             # 本地参数（不入库）
```

产品 `.gitignore` 必须忽略：

```gitignore
/.claude/
/workflow/
/quality/
/skills/
/CLAUDE.md
/pj-config.md
```

`docs/design/`、`docs/figures/`、`docs/参考/` 留在产品仓库，正常入库。

本地-only 目录（`quality/`、`skills/`、`build/`、`target/`）各带一份 `README.md`：它们没有自己的 `.git`，在该目录里跑 `git log` 会向上显示产品仓库记录，不代表这些文件被跟踪。

## 2. 工作流仓库放什么

**进 `workflow/.git`：**

- `delivery/`：进度、问题台账、开发状态、卡、角色规范、模板、工程流程索引、开批例外。
- `delivery/todo/`：待办条目与索引 `README.md`；只是在跟踪的意图，不是执行单元（分工见 §2.1）。
- `workflow/quality/gates.conf`、`workflow/quality/commit-lint.conf`、`workflow/quality/deps.conf`：门禁命令、阶段、阈值；改它就是改质量底线，必须有历史。

**不进：**

- `quality/` 下的脚本与 `runs/`：由脚手架版本生成或属运行产物；固定 `pj-config.md` 里的脚手架 tag 即可复现。
- `skills/`：用户明确“基本固定、不进历史”；清单与项目技能留在本地即可。
- `CLAUDE.md`、`pj-config.md`：本机路径与参数，换机器就要重写。
- `.claude/`：绝对路径软链，装一次即可。

`workflow/` 是本地仓库，不推远程；需要备份就推到私有位置，或按项目政策单独处理。

### 2.1 待办与卡的分工

- **待办**（`delivery/todo/T-YYYYMMDD-<slug>.md`）：还没成形的意图、缺陷、疑点。只记状态与现象，不写验收判据、不指定执行者。
- **卡**（`delivery/<日期>/<卡号>/卡.md`）：已成形的执行单元。判据、边界、证据、并行文件清单都在卡上。

转化与收口：

1. 开卡时在卡里写 `上游待办: T-YYYYMMDD-<slug>`，待办状态改 `doing`。
2. 卡关闭（评审通过、提交落地）后，待办改 `closed` 并写关联提交；不改状态的待办视为漏收口。
3. 被否的待办不删：状态仍 `closed`，在「备注」写否决理由，避免同一想法被重复提出。

`delivery/todo/README.md` 是唯一入口：索引条目数必须等于 `T-*.md` 文件数。索引缺行等于没登记，文件缺索引等于没人管。

## 3. 分支与 worktree

- 产品分支 `feature/x` 对应 `workflow` 分支 `feature/x`；开分支时一起开，关批时在 `workflow` 提交。
- 并行产品 worktree 用**一个 `workflow` 仓库 + 多个 worktree**，每个产品 worktree 指向自己的 `workflow` worktree；不要多个分支共用一个工作流工作区。
- 产品 worktree 删除前归档对应 worktree；历史在，当前状态也不能丢。

## 4. 脚手架版本

`pj-config.md` 记 `SCAFFOLD_ROOT` 与脚手架 tag（如 `v0.2.0-rc.1`）。工作流仓库的批次记录里也写这个 tag；换脚手架版本时，先跑 `check-deploy` 再开下一批。

## 5. CI

工作流仓库 local-only，CI 看不到它。三条路，必须选一条并写进项目文档：

1. CI 只跑产品构建/测试，门禁只在本地跑。
2. CI 里 bootstrap 脚手架，并从私有位置取 `gates.conf`。
3. 工作流仓库推私有远程，CI 拉取；这就不再是“只留本地”。

不要让 CI 在缺 `workflow/delivery/进度.md` 时静默跳过——缺本地状态应直接失败。
