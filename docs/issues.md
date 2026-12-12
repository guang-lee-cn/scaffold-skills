# 问题清单 —— scaffold-skills

> 唯一写者：架构师。每条一行，**先记录后修复**，不静默修。
> 口径取自 `scaffold/templates/issue-ledger.md.tpl`。裁剪三列——负责人 / 修复卡 / 关闭时间：本仓单人维护，无独立卡系统与分支流转，无对象可填。其余字段照模板。
> 来源：2026-12-12 外部评估。实测 `python3 scaffold/skill-lint.py`（16 技能 / 错误 0 / 警告 0）与 `bash scaffold/check-all.sh`（错误 0）均通过；下列问题全部落在现有自检覆盖范围之外，因此「自检全绿」与「存在缺陷」并不矛盾。

## 主表

| 编号 | 定级 | 现象 | 根因类别 | 状态 |
|---|---|---|---|---|
| I-01 | P1 | 16 个技能中只有 `commit-message` 有回归脚手架，且无任何真实模型产出样本 | 测试缺口 | verifying |
| I-02 | P1 | commit type 枚举在规范与 lint 各存一份文本，无机械比对 | 工具或门禁缺陷 | closed |
| I-03 | P2 | 当前 HEAD 下 bootstrap 的新项目，`check-deploy` 必然出一条无法消除的版本警告 | 工具或门禁缺陷 | open |
| I-04 | P2 | 仓库未声明平台前提，而装载依赖符号链接 | 需求/规范缺失 | closed |
| I-05 | P3 | 技能组目录 `review/` 与仓库根 `review/` 同名异层 | 契约歧义 | open |
| I-06 | P3 | 根 README 与 `scaffold/README.md` 目录清单重复（roadmap P2 已在册） | 需求/规范缺失 | open |

## I-01 技能层无生效度量

- **现象**：技能规则只进上下文、不进执行路径；改好改坏无任何可复现判据。
- **证据定位**：`evals/commit/README.md:4` 声明「本目录不调用模型」；`evals/commit/candidates/` 仅 `01-feat-restart`、`02-fix-cache-ttl` 两个自检样例，对应 10 个场景中的 2 个。
- **影响面**：`skills/` 全部 16 个技能；`iso`、`router`、`ai-code-review` 三个决定行为走向的技能风险最高。
- **分类**：测试缺口。
- **验证方式**：新增至少一个技能的回归目录，含 3 个以上真实场景；`example-bad` 候选全部被判红、`example-good` 全部通过。回退判据本身则负样例转绿。
- **本可被哪道门禁发现**：无——需要新增 `skill-evals`。
- **备注**：与 `policies/commit-messages.md:80`「规则没进执行路径，就等于没有规则」为同一判据，本仓自身未对该判据闭合。
- **进展**：新增 `evals/skills/`，覆盖 `router` / `iso` / `ai-code-review` 各 3 个场景；`check-all` 的 `skill-evals --selftest` 通过（example-good 全过、example-bad 全失败）。
- **未闭合**：`example-good` / `example-bad` 是手写基线，仍缺真实模型产出样本；补 `candidates/<模型>/` 后才能改为 closed。

## I-02 type 枚举双文本

- **现象**：规范冻结的枚举与 lint 的实现各写一份，取值相等但无断言约束；任一处单独修改即静默分叉。
- **证据定位**：`scaffold/policies/commit-messages.md:34`（8 个 type）；`scaffold/quality/commit-lint.sh:26`（`TYPES='feat fix refactor test style chore docs merge'`）；`scaffold/check-all.sh:40-46` 无一致性检查。
- **影响面**：所有启用 commit-msg 钩子的项目；与 `commit-messages.md:3` 记录的「实测已经分叉过三次」同类。
- **分类**：工具或门禁缺陷。
- **验证方式**：`check-all` 新增断言，逐项比对 md 枚举与 `TYPES`；人为改动一处使其不等，该断言必须失败。
- **本可被哪道门禁发现**：无——需要新增 `enum-consistency`。
- **关闭证据**：`check-all` 的 `commit type enum` 比对通过；临时从 `TYPES` 删除 `docs` 后该检查失败（负例已跑）。

## I-03 版本警告必现

- **现象**：HEAD 非 tag 点时，bootstrap 把 `git describe` 的原始值写入 `pj-config.md`，`check-deploy` 随即判「不在 tag 点上」。该项目此后每次自检都带这条警告，且不随修复消失。
- **证据定位**：`scaffold/bootstrap.sh:136` 写 `脚手架标签: $SCAFFOLD_TAG`；`scaffold/check-deploy.sh:223-224` 命中 `-g[0-9a-f]` 即 warn；当前 `git describe --tags --always` = `v0.2.0-rc.6-1-ge5d4e59`。
- **影响面**：该状态下新建的全部项目；与 `check-deploy.sh:254` 注释所述「警告被训练成噪声」为同一失效模式。
- **分类**：工具或门禁缺陷。
- **验证方式**：在非 tag 点上 bootstrap 一个项目，`check-deploy` 输出「错误 0 / 警告 0」；或该 warn 的触发条件改为仅在记录值为纯 tag 名时比对。
- **本可被哪道门禁发现**：无——需要新增「新项目零警告」断言。

## I-04 平台前提未声明

- **现象**：文档未出现任何操作系统前提，装载脚本依赖 POSIX 符号链接；在 Windows 原生 shell 下执行会失败，且失败原因不出现在文档里。
- **证据定位**：`README.md`、`scaffold/README.md` 全篇无 Windows / macOS / Linux 字样；`scaffold/install-skills.sh:102` 使用 `ln -sfn`。
- **影响面**：Windows 主机上直接使用的场景；本仓实际使用方式为 Windows 宿主 + WSL。
- **分类**：需求/规范缺失。
- **验证方式**：`README.md` 「快速开始」含一行平台前提（POSIX shell + 符号链接；Windows 在 WSL 内执行），且与 `install-skills.sh` 的实际依赖一致。
- **本可被哪道门禁发现**：无——需要新增 README 必填节检查。
- **关闭证据**：根 `README.md` 与 `scaffold/README.md` 的「平台前提」行；`check-all` 的 `platform note` 检查通过。

## I-05 组目录同名

- **现象**：技能组 `skills/review/` 与仓库根 `review/`（回流审计，append-only）同名不同层，`catalog.json` 中路径写作 `review/incident-review`，首次阅读难以判断指哪一个。
- **证据定位**：`skills/router/catalog.json` 中 `incident-review` 的 `路径` 字段；`review/README.md` 与 `skills/review/incident-review/SKILL.md` 并存。
- **影响面**：装载器按 `<组>/<name>` 拼接路径时的可读性；不影响当前执行。
- **分类**：契约歧义。
- **验证方式**：重命名后 `python3 scaffold/skill-lint.py` 仍为错误 0，且 `catalog.json` 路径与实际目录一致。
- **本可被哪道门禁发现**：无——`skill-lint` 只校验断链，不校验跨层命名冲突。

## I-06 目录清单重复

- **现象**：同一份目录结构在根 README 与 `scaffold/README.md` 各维护一份。
- **证据定位**：`README.md:30-59` 目录结构块；`scaffold/README.md` 对应章节。
- **影响面**：新增文件时两处需同步，易漂移。
- **分类**：需求/规范缺失。
- **验证方式**：一处只保留指针，`check-deploy` 的断链检查仍通过。
- **本可被哪道门禁发现**：无。
- **备注**：`docs/roadmap.md` P2 已在册，本行仅为纳入统一台账，不重复计工作量。