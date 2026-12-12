# 问题清单 —— scaffold-skills

> 唯一写者：架构师。每条一行，**先记录后修复**，不静默修。
> 口径取自 `scaffold/templates/issue-ledger.md.tpl`。裁剪三列——负责人 / 修复卡 / 关闭时间：本仓单人维护，无独立卡系统与分支流转，无对象可填。其余字段照模板。
> 来源：2026-12-12 外部评估。实测 `python3 scaffold/skill-lint.py`（16 技能 / 错误 0 / 警告 0）与 `bash scaffold/check-all.sh`（错误 0）均通过；下列问题全部落在现有自检覆盖范围之外，因此「自检全绿」与「存在缺陷」并不矛盾。

## 主表

| 编号 | 定级 | 现象 | 根因类别 | 状态 |
|---|---|---|---|---|
| I-01 | P1 | 仅 `commit-message` 有真实模型样本，其余 15 个技能无产出样本 | 测试缺口 | verifying |
| I-02 | P1 | commit type 枚举在规范与 lint 各存一份文本，无机械比对 | 工具或门禁缺陷 | closed |
| I-07 | P1 | 枚举的第三处 `skills/commit-message/SKILL.md` 已分叉，`check_commit_type_enum` 不覆盖它 | 工具或门禁缺陷 | closed |
| I-08 | P1 | 评测场景 04、09 声明枚举外 type，当前规范下恒红，自检只跑前 2 个场景故未暴露 | 测试缺口 | closed |
| I-09 | P1 | `--selftest` 遍历全部候选目录，仓库一旦出现真实模型样本即判「未知候选目录」而红 | 工具或门禁缺陷 | closed |
| I-11 | P1 | 根 README 技能清单 15 条 vs catalog 16 技能，缺 `research`；同一清单三处维护 | 工具或门禁缺陷 | closed |
| I-12 | P1 | 评测全量退出码把「候选质量」与「工具健康」混同；`check-all` 只跑 `--selftest` | 工具或门禁缺陷 | closed |
| I-13 | P1 | `docs/` 索引第一条链接指向未入库的本地 PDF；断链检查不含 `docs/` 与根 README | 工具或门禁缺陷 | closed |
| I-14 | P1 | C5 复杂度条款与「数值条款=触发器」冲突；TDD 层级不清；C1–C6 未部署/未检 | 工具或门禁缺陷 | verifying |
| I-10 | P2 | 项目 `workflow/quality/commit-lint.conf` 可覆盖 `TYPES`，部署后仍能绕过冻结枚举 | 工具或门禁缺陷 | open |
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
- **2026-12-12 实证**：`candidates/doubao/` 补齐 commit 10 个场景的真实产出；补齐 `perf`/`revert` 枚举后重跑为 9 PASS / 1 FAIL（矩阵见 `evals/commit/README.md`）。commit-message 维度已有真实样本；`evals/skills/` 三个技能仍只有手写基线，故本条保持 verifying。

## I-02 type 枚举双文本

- **现象**：规范冻结的枚举与 lint 的实现各写一份，取值相等但无断言约束；任一处单独修改即静默分叉。
- **证据定位**：`scaffold/policies/commit-messages.md:34`（8 个 type）；`scaffold/quality/commit-lint.sh:26`（`TYPES='feat fix refactor test style chore docs merge'`）；`scaffold/check-all.sh:40-46` 无一致性检查。
- **影响面**：所有启用 commit-msg 钩子的项目；与 `commit-messages.md:3` 记录的「实测已经分叉过三次」同类。
- **分类**：工具或门禁缺陷。
- **验证方式**：`check-all` 新增断言，逐项比对 md 枚举与 `TYPES`；人为改动一处使其不等，该断言必须失败。
- **本可被哪道门禁发现**：无——需要新增 `enum-consistency`。
- **关闭证据**：`check-all` 的 `commit type enum` 比对通过；临时从 `TYPES` 删除 `docs` 后该检查失败（负例已跑）。
- **补充（2026-12-12）**：原关闭只比对规范与 lint 两份，漏掉 `commit-lint.conf.example`、技能表与评测场景；扫描面已扩到全部声明处，I-07/I-08 由同一断言闭合。精确相等只用于三份枚举副本；技能表按「不得含枚举外 type，除 `merge` 外不得缺骨架」校验，避免把方法表变成第四份枚举。

## I-07 枚举第三处已分叉

- **现象**：技能骨架表把 `perf`、`revert` 当作合法 type 教给模型，冻结枚举与 lint 均无这两个值；新增的比对只取 md 与 lint 两个文件，该分叉在自检里不可见。
- **证据定位**：`skills/commit-message/SKILL.md:19`（`perf`）、`:21`（`revert`）；对照 `scaffold/policies/commit-messages.md:34`（修复前 8 个 type，现 10 个）与 `scaffold/quality/commit-lint.sh:26`；`scaffold/check-all.sh` 的 `check_commit_type_enum` 原只提取规范与 lint 两个文件。
- **影响面**：所有按该技能写提交信息的模型与协作者；实测已产出两条按技能写、被判非法的提交信息（见 I-08）。
- **分类**：工具或门禁缺陷。
- **验证方式**：`check_commit_type_enum` 的扫描面扩到 conf 示例、技能表与评测场景；规范 / lint / conf 示例必须完全相等，技能表不得含枚举外 type 且除 `merge` 外不得缺骨架，场景 type 必须落在枚举内。任一处越界即失败。
- **本可被哪道门禁发现**：无——`enum-consistency` 的扫描面少一个文件。
- **备注**：`commit-messages.md:3` 修复前记「实测已经分叉过三次」，本处为第四次，且发生在断言落地之后；现记为四次。
- **关闭证据**：枚举扩为 10 项，新增 `perf`、`revert`（规范、lint 默认值、`commit-lint.conf.example` 三处同步）；`check_commit_type_enum` 同时校验技能表与评测场景。负例：在 `SKILL.md` 表加 `build` 后 `check-all` 报「含枚举外 type」并失败，恢复后通过。提交 `ae61566`。

## I-08 两个评测场景恒红

- **现象**：场景 04 声明 `type: perf`、场景 09 声明 `type: revert`，均不在冻结枚举内；任何候选都在形状层被拒，这两个场景产生不了 PASS，也就无法区分模型好坏。
- **证据定位**：`evals/commit/scenarios/04-perf-export-batch.md:3`、`09-revert-migration.md:3`；修复前 `bash evals/commit/run.sh evals/commit/candidates/doubao` 对两者均输出 `合法 type：feat fix refactor test style chore docs merge`。
- **影响面**：10 个场景中的 2 个（20%）永久红；`--selftest` 只跑 `01`、`02`，缺陷从未暴露。
- **分类**：测试缺口。
- **验证方式**：二选一并写入场景文件——把 `perf`、`revert` 补进冻结枚举与 lint（同时修 I-07），或把这两个场景的 type 改成枚举内的值；改完后 `run.sh` 全量输出中这两个场景可判 PASS / FAIL。
- **本可被哪道门禁发现**：无——需要 `commit-evals` 增加全量断言：任一声明 type 不在枚举内即失败。
- **关闭证据**：04/09 的 type 已入枚举；`evals/commit/run.sh` 在遍历候选前校验全部场景，越界即退出 2，`--selftest` 同样触发。doubao 全量矩阵从 8 PASS / 2 FAIL 变为 9 PASS / 1 FAIL；04 仍失败是候选正文漏「批量」与证据词，不再是形状恒红。提交 `ae61566`。

## I-09 selftest 与真实候选互斥

- **现象**：`--selftest` 仍遍历 `candidates/` 下全部模型目录，只识别 `example-good`、`example-bad`；放入任何真实模型目录即输出「未知候选目录」并以 1 退出。
- **证据定位**：`evals/commit/run.sh:36-44`（`model_dirs` 构造，selftest 分支未收窄）、`:60`；同型逻辑在 `evals/skills/run.sh:20-23` 与 `:41`。复现：`candidates/doubao/` 存在时 `bash scaffold/check-all.sh` 报 `[FAIL] commit-evals --selftest`。
- **影响面**：补真实样本（I-01 的闭合前提）与「自检全绿」互斥，等于把 I-01 长期卡在 verifying。
- **分类**：工具或门禁缺陷。
- **验证方式**：`candidates/` 同时存在 `example-*` 与真实模型目录时，`--selftest` 只跑两个内置样例并通过；不带参数跑全量时两者都出结果。
- **本可被哪道门禁发现**：无——selftest 自身没有覆盖「存在额外目录」这个输入。
- **关闭证据**：`evals/commit/run.sh` 与 `evals/skills/run.sh` 的 `model_dirs` 构造在 selftest 分支收窄为两个内置样例。`candidates/doubao/` 在位时 `run.sh --selftest` 输出 4 行（2 场景 × 2 样例）并 ok，`check-all` 回到「错误 0」；不带参数的全量仍出 14 行（2 样例 + 10 条 doubao）。负例有效：把 `example-good/01-feat-restart.txt` 改为 `feat: 无正文` 后 selftest 报「example-good 应 PASS 却失败」，恢复后 ok。提交 `ae61566`。

## I-11 根 README 技能清单漂移

- **现象**：根 README 的 `skills/` 段列 15 条，catalog 16 个技能，缺 `research`；同一份清单在根 README、`skills/README.md`、catalog 三处维护。
- **证据定位**：`README.md:40-55`（修复前 15 条）；`skills/README.md` 16 条；`skills/router/catalog.json` 16 条。`scaffold/skill-lint.py:413` 的 `check_skills_readme()` 只打开 `skills/README.md`。
- **影响面**：根 README 是外部读者与 agent 的第一入口；`research` 在入口清单里不可见。与 I-02/I-07 同型：断言已写好，扫描面漏一个文件。
- **分类**：工具或门禁缺陷。
- **验证方式**：删除根 README 的逐技能清单，只留指针；根 README 的 `skills/` 段子项数为 0，`skills/README.md` 与 catalog 仍为 16，`check-all` 错误 0。
- **本可被哪道门禁发现**：无——`check_skills_readme()` 的扫描面不含根 README。
- **备注**：外部评审 P1-1；采用方案 2（指针），不扩解析器。根 README 的 `review/incident-review/` 会让按单段名提取的正则把 `review` 当技能名，已验证该修法会误报。
- **关闭证据**：根 README `skills/` 段改为一行指针（清单见 `skills/README.md`）；子项数为 0，`skills/README.md` 与 catalog 仍为 16，`check-all` 错误 0。提交 `ae61566`。

## I-12 评测退出码混同

- **现象**：修复前 `evals/commit/run.sh` 与 `evals/skills/run.sh` 全量模式的末行是 `[ "$failed" -eq 0 ]`，任一候选 FAIL 即整体退出 1；`check-all` 只能调 `--selftest`，真实候选即使入库也不会在 CI 里复跑。
- **证据定位（修复前）**：两个 `run.sh` 的末行；`scaffold/check-all.sh:103-104` 只调 `--selftest`。
- **影响面**：I-01 的真实样本只能靠一次手工测量；场景、评分器或枚举后续改动不会自动重测；矩阵表与代码可能脱钩。
- **分类**：工具或门禁缺陷。
- **验证方式**：`--check` 与 `candidates/<模型>/expected.txt` 逐条比对；期望不符退出 1，期望文件缺失/格式错误/期望与候选对不上退出 3；报告模式在评分器正常时退出 0，评分器异常退出 3；`--selftest` 仍验证 example-good/bad。负例：把 04 的期望改成 PASS → 1；删掉 `expected.txt` → 3。
- **本可被哪道门禁发现**：无——修复前 `check-all` 只跑 selftest。
- **修复**：两个 `run.sh` 增加 report / `--check` / `--selftest` 三模式；`evals/commit/candidates/doubao/expected.txt` 记录 10 个场景的基线（04 为已知候选 FAIL）；`check-all` 增加两条 `--check` 门禁。报告模式与 `--check` 都不再把候选 FAIL 当作工具故障。
- **关闭证据**：`commit-evals --check` 输出 10 条真实候选一致；`skill-evals --check` 通过；`check-all` 错误 0。提交 `ae61566`。

## I-13 docs 索引死链

- **现象**：`docs/ai-engineering/README.md` 第一条表格链接指向 `../AI Native SDLC Playbook_designv2.pdf`，该文件按设计只留本地、永不入库；克隆本仓点第一条即死链。
- **证据定位**：`docs/ai-engineering/README.md:24`（修复前）；`scaffold/skill-lint.py:180` 的 `check_links()` 修复前只扫 `skills/` 与 `scaffold/`；`.gitignore` 原只忽略 `docs/ai-engineering/_cache/`。
- **影响面**：根 README「延伸阅读」入口的第一条；本地放入 PDF 后 `git add -A` 会把第三方 PDF 带进 MIT 仓库。
- **分类**：工具或门禁缺陷。
- **验证方式**：`skill-lint` 错误 0；临时在 `docs/` 与根 README 各加一条不存在的相对链接，必须报断链。
- **本可被哪道门禁发现**：无——断链检查的扫描面不含 `docs/` 与根 README。
- **修复**：该行改为非链接的本地资料说明；`check_links()` 扫描面加入 `docs/` 与根 README，并跳过本地 `_cache/`；`.gitignore` 加 `docs/*.pdf`。负例：`docs/__tmp_bad_link.md` 与根 README 临时死链均被报出；负例文件已删、README 已恢复。
- **关闭证据**：`skill-lint` 16 技能 / 错误 0；`check-all` 错误 0。提交 `ae61566`。

## I-14 清洁代码判据未接线

- **现象**：`quality-gates.md` 的 C5 写「函数行数、圈复杂度等硬数字未越线」，与 `constraints-and-criteria.md` §2.1「数值条款一律触发器」冲突；`dimensions.md` 把 TDD 写成「禁 code-before-tests」，但最高准则把手段排除在规范外；`docs/quality-gates.md` 没有模板，bootstrap 不部署、check-deploy 不检查 C1–C6。
- **证据定位**：`skills/iso/references/quality-gates.md:24`、`scaffold/policies/constraints-and-criteria.md:70-84`、`skills/ai-code-review/references/dimensions.md:14`；`scaffold/templates/templates.manifest` 原无 `quality-gates`；`scaffold/check-deploy.sh` 原无 C1–C6 检查。
- **影响面**：项目可以全绿却从未声明复杂度、覆盖率、内存检查能力；评审对「参数超 5 / 嵌套超 3 / 是否必须 TDD」得到互相矛盾的指令。
- **分类**：工具或门禁缺陷。
- **验证方式**：C5 改为「低于阈值通过，超线写判断」；TDD 改为项目选择 + 修复红绿证据；新增 `docs/quality-gates.md` 模板与 C1–C6 行检查。负例：删掉 C5 行 → `check-deploy` 报缺能力行；模板占位未填 → 待办。
- **本可被哪道门禁发现**：无——`check-assets` 只查模板登记，`check-deploy` 只查 gates.conf，原先没有任何检查看 C1–C6 声明。
- **修复**：C5/TDD 口径统一；新增 [quality-gates.md.tpl](../scaffold/templates/quality-gates.md.tpl)，登记模板清单；`check-deploy` 检查 C1–C6 行与占位；`CLAUDE.md` 开工链加入质量声明；测试设计、API 演化、配置面、模块边界补为技能 references。
- **关闭证据**：`check-all` 错误 0；`check-assets --selftest` 通过；删 C5 行后 `check-deploy` 报错。待提交，故状态 `verifying`。

## I-10 项目配置可覆盖枚举

- **现象**：`commit-lint.sh` 从项目 `workflow/quality/commit-lint.conf` 读取 `TYPES` 覆盖内置枚举；项目侧改一行即可让 `perf`/`revert` 或任意自造 type 重新被判合法/非法，冻结枚举在部署后仍有第二个写入口。
- **证据定位**：`scaffold/quality/commit-lint.sh:11`（配置项）、`:172-175`（source conf）；`scaffold/quality/commit-lint.conf.example:10-11`；`scaffold/check-deploy.sh:496-500` 只跑 `--selftest`，而 selftest 设 `COMMIT_LINT_NO_CONF=1`，覆盖值不参与。
- **影响面**：所有部署了 `quality/commit-lint.sh` 的项目；项目可在本地悄悄增删 type，`check-all` 与 `check-deploy` 都看不见。
- **分类**：工具或门禁缺陷。
- **验证方式**：临时项目写入 `TYPES='feat fix'` 后，`perf` 消息被拒；实测 `rc=1`，输出 `合法 type：feat fix`。修法二选一：把 `TYPES` 从项目配置项移除并在 source 后恢复冻结值，或让 `check-deploy` 读取项目配置并与 `quality/commit-lint.sh` 默认值比对，不等即报错。
- **本可被哪道门禁发现**：无——`check-deploy` 的 commit-lint 自检绕过了项目配置。
- **备注**：与 I-02/I-07 同源；本批只记录，未修。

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