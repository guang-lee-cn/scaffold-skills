# 问题清单 —— scaffold-skills

> 唯一写者：架构师。每条一行，**先记录后修复**，不静默修。
> 口径取自 `scaffold/templates/issue-ledger.md.tpl`。裁剪三列——负责人 / 修复卡 / 关闭时间：本仓单人维护，无独立卡系统与分支流转，无对象可填。其余字段照模板。
> 来源：2026-12-12 外部评估。实测 `python3 scaffold/skill-lint.py`（16 技能 / 错误 0 / 警告 0）与 `bash scaffold/check-all.sh`（错误 0）均通过；下列问题全部落在现有自检覆盖范围之外，因此「自检全绿」与「存在缺陷」并不矛盾。

## 主表

| 编号 | 定级 | 现象 | 根因类别 | 状态 |
|---|---|---|---|---|
| I-01 | P1 | 仅 `commit-message` 有真实模型样本，其余 15 个技能无产出样本 | 测试缺口 | wontfix |
| I-02 | P1 | commit type 枚举在规范与 lint 各存一份文本，无机械比对 | 工具或门禁缺陷 | closed |
| I-07 | P1 | 枚举的第三处 `skills/commit-message/SKILL.md` 已分叉，`check_commit_type_enum` 不覆盖它 | 工具或门禁缺陷 | closed |
| I-08 | P1 | 评测场景 04、09 声明枚举外 type，当前规范下恒红，自检只跑前 2 个场景故未暴露 | 测试缺口 | closed |
| I-09 | P1 | `--selftest` 遍历全部候选目录，仓库一旦出现真实模型样本即判「未知候选目录」而红 | 工具或门禁缺陷 | closed |
| I-11 | P1 | 根 README 技能清单 15 条 vs catalog 16 技能，缺 `research`；同一清单三处维护 | 工具或门禁缺陷 | closed |
| I-12 | P1 | 评测全量退出码把「候选质量」与「工具健康」混同；`check-all` 只跑 `--selftest` | 工具或门禁缺陷 | closed |
| I-13 | P1 | `docs/` 索引第一条链接指向未入库的本地 PDF；断链检查不含 `docs/` 与根 README | 工具或门禁缺陷 | closed |
| I-14 | P1 | C5 复杂度条款与「数值条款=触发器」冲突；TDD 层级不清；C1–C6 未部署/未检 | 工具或门禁缺陷 | closed |
| I-15 | P1 | QA 权限口径在角色规范、agent prompt、pj-config、ai-code-review、派发模板间不一致，可被派发方收窄为只读并禁止改 src/tests | 需求/规范缺失 | closed |
| I-10 | P2 | 项目 `workflow/quality/commit-lint.conf` 可覆盖 `TYPES`，部署后仍能绕过冻结枚举 | 工具或门禁缺陷 | closed |
| I-03 | P2 | 当前 HEAD 下 bootstrap 的新项目，`check-deploy` 必然出一条无法消除的版本警告 | 工具或门禁缺陷 | wontfix |
| I-04 | P2 | 仓库未声明平台前提，而装载依赖符号链接 | 需求/规范缺失 | closed |
| I-05 | P3 | 技能组目录 `review/` 与仓库根 `review/` 同名异层 | 契约歧义 | wontfix |
| I-06 | P3 | 根 README 与 `scaffold/README.md` 目录清单重复（roadmap P2 已在册） | 需求/规范缺失 | wontfix |

> `closed` / `wontfix` 详情见 [archive/issues-closed-2026-12-12.md](archive/issues-closed-2026-12-12.md)；当前无 `open`，I-10、I-15 已闭合。

## I-10 项目配置可覆盖枚举

- **现象**：`commit-lint.sh` 从项目 `workflow/quality/commit-lint.conf` 读取 `TYPES` 覆盖内置枚举；项目侧改一行即可让 `perf`/`revert` 或任意自造 type 重新被判合法/非法，冻结枚举在部署后仍有第二个写入口。
- **证据定位**：`scaffold/quality/commit-lint.sh` 的 `TYPES` 默认值与 source conf 段；`scaffold/quality/commit-lint.conf.example`（原 `TYPES` 示例行）；`scaffold/check-deploy.sh` 的 commit-lint 自检只跑 `--selftest`，而 selftest 设 `COMMIT_LINT_NO_CONF=1`，覆盖值不参与。
- **影响面**：所有部署了 `quality/commit-lint.sh` 的项目；项目可在本地悄悄增删 type，`check-all` 与 `check-deploy` 都看不见。
- **分类**：工具或门禁缺陷。
- **验证方式**：临时项目写入 `TYPES='feat fix'` 后，`commit-lint.sh` 必须拒绝并退出 2；配置写同值或无 `TYPES` 时正常通过；`check-deploy` 必须在提交前报同一分叉。
- **本可被哪道门禁发现**：无——`check-deploy` 的 commit-lint 自检绕过了项目配置。
- **修复**：`CANONICAL_TYPES` 在 source 前冻结为只读；项目配置的 `TYPES` 与内置列表不等时 `commit-lint.sh` 直接退出 2；`commit-lint.conf.example` 删除 `TYPES` 示例；`check-deploy` 增加提前比对；`check-all` 的 conf 示例比对改为可选。
- **关闭证据**：负例 `TYPES='feat fix'` → 退出 2；同值 / 无 `TYPES` → 0；`check-deploy` 在临时项目报分叉；`check-all` 错误 0。提交 `62885de`。

## I-15 QA 隔离区可写权限口径不一致

- **现象**：QA 相关 prompt/规范把“被测树只读”泛化成“禁止改代码”：`qa.md` 判据要求“只读命令输出”、红线写“功能与测试代码的修改写进报告由派发者做”，`role-qa.tpl` 红线写“修改代码或替 Dev 修”，`pj-config.md.tpl` 允许配置“仅只读”，`ai-code-review` 写“审查阶段不可修改任何内容”，派发模板也未给出 QA 边界固定口径；实际派发因此出现“只读验证、禁止修改 src/ 与 tests/”，阻断变异/故障注入验证。
- **证据定位**：`scaffold/agents/qa.md` 原三红线与判据段；`scaffold/templates/role-qa.tpl` 原 §10 红线与 §6.1；`scaffold/templates/pj-config.md.tpl` 原 QA 字段；`skills/ai-code-review/SKILL.md` 与 `references/review-plan.md` 原只读纪律；`scaffold/agents/arch.md`、`skills/router/SKILL.md`、`scaffold/templates/task-card.tpl` 原派发边界。
- **影响面**：所有部署本脚手架的项目；QA 被限制为静态读码，无法用隔离 worktree 做用例/变异/故障注入取证，`role-qa.tpl` §6.3 测试设计判据无法落地。
- **分类**：需求/规范缺失。
- **验证方式**：`bash scaffold/check-all.sh` 的 `qa boundary consistency` 门禁通过；全仓检索旧口径无残留；`bash scaffold/check-all.sh` 错误 0，`python3 scaffold/skill-lint.py` 错误 0。
- **本可被哪道门禁发现**：无——此前 `check-all.sh` 没有 QA 边界一致性检查，文案漂移只能靠人工发现。
- **修复**：统一口径为「被测树只读，隔离区可写」并在全仓一致落盘：`role-qa.tpl`（职责/边界/§6.1/§8/§10/§11）、`qa.md`、`qa-review-report.tpl`、`pj-config.md.tpl`、`task-card.tpl`、`CLAUDE.md.tpl`、`workflow-index.md.tpl`、`arch.md`、`router/SKILL.md`、`collaboration-flow.md`、`parallel-worktrees-and-dispatch.md`、`scaffold/README.md`、`ai-code-review`（SKILL/review-plan/duel-protocol）、`single-gate-definition.md`；`check-all.sh` 新增 `check_qa_boundary_consistency` 防止再次分叉。
- **关闭证据**：本仓工作区改动；`bash scaffold/check-all.sh` 全部通过（含 `qa boundary consistency`），旧口径扫描无命中。
