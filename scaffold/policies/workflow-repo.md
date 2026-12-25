# 本地工作流仓库（历史与边界）

原则：产品仓库只放代码与设计文档；工作流状态进本地 git，不推远程。

## 1. 目录边界

产品仓库：`docs/design/`、`docs/figures/`、`docs/参考/` 入库。本地-only：`workflow/`（本地 git：delivery 下进度/台账/状态/卡/模板/角色规范/工程流程索引、todo/；quality 下 gates.conf、commit-lint.conf、deps.conf）、`quality/`（脚手架脚本与 runs，不入历史）、`skills/`（清单与项目技能，不入历史）、`CLAUDE.md`、`pj-config.md`、`.claude/`。产品 `.gitignore` 必须忽略 `/.claude/`、`/workflow/`、`/quality/`、`/skills/`、`/CLAUDE.md`、`/pj-config.md`。本地-only 目录各带 README 说明不在产品 git 中（在其目录跑 git log 会向上显示产品记录）。

## 2. 工作流仓库放什么

进 `workflow/.git`：`delivery/`（进度、台账、状态、卡、角色规范、模板、工程流程索引、开批例外）；`delivery/todo/`（待办条目与索引 README，只是意图非执行单元）；`workflow/quality/{gates,commit-lint,deps}.conf`（改它就是改质量底线，须有历史）。不进：`quality/` 脚本与 runs（由脚手架版本生成/运行产物）；`skills/`；`CLAUDE.md`、`pj-config.md`；`.claude/`。`workflow/` 不推远程，备份推私有位置或按项目政策。

待办与卡分工：待办 `delivery/todo/T-YYYYMMDD-<slug>.md` 记未成形意图/缺陷/疑点，只状态与现象，不写验收判据与执行者；卡 `delivery/<日期>/<卡号>/卡.md` 是成形执行单元（判据/边界/证据/并行文件清单）。转化：开卡写 `上游待办:` 并将待办改 `doing`；卡关闭后待办改 `closed` 写关联提交；被否待办不删，`closed` 备注否决理由。`todo/README.md` 是唯一入口，索引条目数=文件数。

## 3. 分支与 worktree

产品分支 `feature/x` 对应 workflow 分支 `feature/x`，同开同关批。并行产品 worktree 用「一个 workflow 仓库 + 多个 worktree」，每个产品 worktree 指向自己的 workflow worktree，不多分支共用一个工作区。删产品 worktree 前归档对应 worktree。

## 4. 脚手架版本

`pj-config.md` 记 `SCAFFOLD_ROOT` 与脚手架 tag；工作流批次记录也写 tag；换版本先跑 check-deploy 再开下一批。

## 5. CI

工作流仓库 local-only，CI 看不到；三选一并写进项目文档：CI 只跑产品构建测试（门禁只在本地）；CI 里 bootstrap 并从私有位置取 gates.conf；工作流仓库推私有远程供 CI 拉取。缺 `workflow/delivery/进度.md` 时不得静默跳过，应直接失败。