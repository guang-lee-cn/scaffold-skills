# Scaffold（项目脚手架）

人机协作开发基座：协作 SOP + 质量门禁 + 数据飞轮 + 文档模板，跨项目通用，一条命令布设。

## 组成

bootstrap.sh 一键布设（幂等，已存在文件保留，`--force` 覆盖，活台账 `--force-ledgers` 才重置）；migrate-project.sh 旧项目安全对齐（刷新 SCAFFOLD_ROOT/版本、补缺模板、补缺 quality 脚本、重链技能/角色并对剩余错误给建议；已分叉的 quality 脚本只报差异行数，`--sync-scripts` 才覆盖且先留 `.bak`）；check-deploy.sh 布设自检（入口/索引/占位/门禁/模板/技能/技能库/角色/工作树技能/提交钩子）；check-assets.sh 模板清单自检并 `--selftest` 真跑断言；check-all.sh 仓库自检总入口（含三语言 deploy smoke、run_gate/commit-lint/flywheel selftest、evals、语法，CI 同口径）；quality/ 含 run_gate.sh.tpl、gates.conf.example、deps.conf.tpl、aggregate_quality.py、rotate_records.py（进度/问题台账按天 + 20KB 轮转）、commit-lint.sh（项目侧脚本留 `quality/`，配置落 `workflow/quality/`）；sop/ 协作流程通用版；templates/ 各类项目模板（`templates.manifest` 是部署清单唯一权威）；policies/ 门禁口径/泄漏归属/git 规范/方案评审/调研先行/token 纪律/约束与判据/技能写作/记录轮转/本地工作流仓库；install-skills.sh 按 `skills.conf` 链技能并 `--worktrees` 覆盖工作树；agents/ 角色定义源（模型按项目登记，规范正文在 `workflow/delivery/roles/`）；install-agents.sh 按 `[agents]` 链角色；skill-lint.py 自检 frontmatter/catalog/断链/重复/零引用/触发词冲突/router，`--project` 查项目路由与卡，`--write` 生成 catalog。

仓库内 `evals/commit/` 与 `review/` 不部署；`review/` append-only，日期是记录身份。项目侧状态在 `workflow/delivery/`，门禁配置在 `workflow/quality/`，`quality/` 放脚本、项目门禁资产与 `runs/`（本地证据仓 `quality/.git`）。

已有项目升级：优先 `bash scaffold/migrate-project.sh --project <根> [--worktrees]`（刷新 `SCAFFOLD_ROOT`/版本标签、补缺失模板、补缺失 `quality/` 脚本、重链技能/角色，并对 `check-deploy` 剩余错误打印建议）。已存在但与本仓分叉的 `quality/` 脚本只报差异行数、不覆盖——项目侧可能带本仓还没有的能力，先回流 `run_gate.sh.tpl` 等再同步；确认要覆盖时加 `--sync-scripts`，脚本会先留 `.bak-<时间戳>`。也可用 bootstrap 默认保留已有项目文件、只刷新 `pj-config.md` 版本/标签；先对照模板或 `git diff`，确认后 `--force` 覆盖，活台账另需 `--force-ledgers`。

## 一条命令布设

> 平台前提：POSIX shell（bash）+ 符号链接；Windows 请在 WSL 内执行。

```bash
bash scaffold/bootstrap.sh <项目名> [目标目录] [--lang cpp|rust|python]
bash scaffold/check-deploy.sh --project <项目根>
```

布设产出：`CLAUDE.md`（AI 入口）、`pj-config.md`（项目参数与脚手架版本）、`workflow/delivery/`（工程流程索引、状态/台账/偏离/回流/术语表、角色规范、模板、外部案例库）、`workflow/quality/`（gates/commit-lint/deps 配置）、`docs/quality-gates.md`（C1–C7 声明）、`quality/`（脚本、项目门禁资产与 runs，本地证据仓）、`skills/skills.conf`。

之后人只需填 `pj-config.md` 占位、`workflow/quality/gates.conf` 命令、`docs/quality-gates.md` 的工具与阈值。首次：填配置使 check-deploy 待办递减（待办不是错误）；替换示例 gates.conf（首跑 5 红 2 跳过是占位提示）；提交需分条正文否则钩子拒绝；`bash quality/run_gate.sh <批次> --stage S0`（示例含 S1+ 门，缺 stage 被拒；runs 由 quality 本地证据仓归档）。

布设完成判据：check-deploy 错误 0 且 check-assets --selftest 退出 0；三个配置文件无 `<占位>`；至少一个 `summary.json` 为 PASS 且 `git.dirty == 0`。

## 记录轮转

`进度.md` 与 `问题台账.md` 是常驻窗口，不是无限日志：按天 + 单文件 20KB 先到先切，旧条目归档到 `workflow/delivery/archive/YYYY-MM-DD/{进度,问题台账}-NN.md`，活跃文件留 `## 归档索引`。问题台账关闭项补齐根因/反例后当日复盘归档，未终止项保留。规则与判据见 `policies/record-rotation.md`；项目侧命令 `python3 quality/rotate_records.py --project .`（`--dry-run` 预览，`--selftest` 自测）。

## 数据飞轮

采集 run_gate.sh → runs 下 summary.json（含 git.commit/branch/dirty）；分析 aggregate_quality.py → trend.md；回流 回流候选.md → 项目结束 → review → 改 scaffold。证据级唯一口径：`git.dirty == 0` 且 commit 非空；配了取数正则匹配不到输出 = FAIL。

## 工具依赖（可选）

`workflow/quality/deps.conf` 一行一个：`名字|验证命令|来源|定位提示|必需性`；来源 system（PATH，给 apt/dnf/brew 安装命令）、project（项目根下定位提示优先，只给重布设提示不猜包名）、any（两者都给）。`bash scaffold/check-deploy.sh --project <根> --deps` 只查依赖。约束：只声明解析上报不安装；`project` 必须解析到项目内路径，落在项目外报来源不符；门禁脚本 `need()` 保留兜底，清单不替代运行时闸门。无 deps.conf 或全注释=跳过。

## 技能装载

`skills.conf` 分组 `[common]`（skills 仓任意含 SKILL.md 目录，项目只登记）与 `[project]`（项目自迭代）。命令：`install-skills.sh --project <根>`（装载/重链），`--check` 校验，`--worktrees` 含并行工作树，`--prune` 清断链，`--user` 装到 `~/.claude/skills`，`--target-dir <目录>` 指向其他 Agent 技能根；`--force` 覆盖同名目录，`--dry-run` 只打印；缺源或冲突返回 2。默认 `<项目>/.claude/skills`。并行工作树 `.claude/` 不随树生成，必须用 `--worktrees` 或 `--user`。本地-only 纪律：`skills/`（含 `skills.conf`）、`.claude/`、`workflow/`、`quality/`、`CLAUDE.md`、`pj-config.md` 均不进产品仓（见 `policies/workflow-repo.md` / `git-rules.md`）；bootstrap 写入 `.git/info/exclude`（或 `.gitignore`）。装载清单以项目侧 `skills.conf` 为权威，换机靠重跑 install，不靠产品 git 传递。

## 角色定义装载

角色定义是派发时提示词（靠 subagent_type 读入），不是技能；技能链目录要 SKILL.md，角色链单文件要 frontmatter，装载器分两支。角色只在需要独立性（评审/复核/裁定）或并行（文件范围不相交的大块工作）时派，其余自己执行+调 skill（判据 `sop/collaboration-flow.md` §1）。命令：`install-agents.sh --project <根>`、`--check`、`--list`；清单在 `skills.conf` 的 `[agents]` 分组，对应 `scaffold/agents/<名>.md`，没有该组合法。角色定义约束：只写身份/红线/工具范围/参考入口/报告模板，规范正文写指针；`tools:` 可选，缺省继承主线程全部工具（含 MCP/扩展），需要限制时才显式列出；QA 不设工具白名单，按需自选工具；结论区只写结论、阻塞项与使用记录，详证进完整报告；模型不钉死在角色定义，按项目登记，同角色稳定、换模型记理由。QA 验证方式自选，被测树只读，隔离区可写（隔离 worktree/副本内可改源码与测试做变异/故障注入取证），隔离与资源约束见角色规范，属交叉验证不替代批次门禁。

## 演进

入口只有 `workflow/delivery/回流候选.md` → review 裁决；判据「换一个项目还能用吗」；能则进 scaffold 并写落点，不能留项目 `skills/`/`docs/`；只增被至少一个项目验证过的资产。机械闸：零引用闸（policies/templates/sop 无引用条目警告，两个项目没用就删）；冲突闸（两技能共享触发词警告）。

## 原则

只装项目无关资产，参数落唯一落点：仓库/分支/环境进 `pj-config.md`，门禁命令进 `gates.conf`，质量能力与阈值进 `docs/quality-gates.md`，计划状态进 `进度.md`；门禁唯一口径、先 RUN 再 claim、实证定级；技能本体只在 `../skills/`，scaffold 只给装载器；布设与装载幂等，清单唯一权威；`bootstrap.sh` 只在项目生成 `工程流程.md` 索引不复制正文，规范正文改了项目无需重跑 bootstrap。