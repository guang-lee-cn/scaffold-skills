# scaffold-skills 外部评审（2026-12-12）

> 归档说明（2026-12-12）：外部评审原始意见，未全部采纳；处置状态以 `docs/issues.md` 为准。

- 评审对象：本仓 `c1000c1`（`v0.2.0-rc.7-2-gc1000c1`，114 commits，2026-10-23 → 12-12）
- 评审方式：只读。评审期间未修改仓库文件，未执行 `git add` / `commit` / `push`。
- 评审时工作树：含未提交的修复（I-07 / I-08 / I-09 与 `evals/commit/candidates/doubao/` 10 条真实样本）。下文凡涉及这些文件标注「工作树」；结论以已提交代码为基线，工作树内容只作为背景。
- 编号约定：本报告用 `P<级别>-<序号>`（外部评审口径）。与 `docs/issues.md` 的 `I-nn` 无既有映射，并入时建议编号见 §4。

## 0 结论

自检全绿（`skill-lint` 16 技能 / 错误 0 / 警告 0；`check-all` 错误 0），但**自检的扫描面有三处缺口**，缺口形状与仓库已记录的 I-02、I-07 同型：断言写对了，覆盖清单靠手写，手写必漏一处。

| 级别 | 编号 | 问题 | 一句话 |
|---|---|---|---|
| P1 | P1-1 | 根 README 技能清单已漂移（15 条 vs 16 技能） | `check_skills_readme` 已存在，就差根 README 一个文件 |
| P1 | P1-2 | 评测退出码把「候选质量」与「工具健康」混同 | 真实样本永久进不了 CI，I-01 的度量不可持续 |
| P1 | P1-3 | `docs/` 索引有一条指向不存在文件的死链 | 断链检查范围不含 `docs/` 与根 README |
| P2 | P2-1 | 2026-10-31 评审的三项遗留没有并入 issue 台账 | 台账声称「唯一」，实际只收了一轮外部评估 |
| P2 | P2-2 | `check-all` 的 `bash -n` 列表缺 `evals/skills/run.sh` | 同类扫描面不对称 |
| P2 | P2-3 | I-06 定级偏低：漂移已实际发生 | 台账写「易漂移」，事实是「已漂移」 |
| P3 | P3-1 | 台账 `closed` 与代码未提交脱钩 | I-07/08/09 已记 closed，修复仍在工作树 |
| P3 | P3-2 | 机械打分可被关键词堆砌 gaming | 缺「机械分不得单独作为技能有效性证据」的声明 |
| P3 | P3-3 | 三个版本体系无映射（tag / catalog / 技能） | `research` 独有 `1.1.0`，其余 15 个无 |

---

## P1-1 根 README 技能清单已漂移，而断言只覆盖了另一个 README

**现象**：`README.md` 目录树的 `skills/` 段列 **15** 条，实际技能 **16** 个——缺 `research`。

**证据**：

```
$ awk '/技能库（唯一源/,/^├── evals/' README.md | grep -cE '^│   [├└]── '   → 15
$ python3 -c "import json;print(len(json.load(open('skills/router/catalog.json'))['catalog']))"  → 16
$ awk '/^## 现有技能/,/^路由数据源/' skills/README.md | grep -c '^| \['  → 16
```

三处清单，两处一致，根 README 少一条。逐项列出后缺的正是 `research/`（其余 15 个均在）。

**为什么门禁没拦住**：仓库**已经实现了这个断言**，只是扫描面差一个文件。

```python
# scaffold/skill-lint.py:413
def check_skills_readme():
    """skills/README.md 的技能表必须与 catalog 路径一致。
    它只是人类索引；不一致 = 第二个数据源，迟早给出错误答案。"""
```

这段 docstring 精确预言了本次失效——根 README 现在就是一个不一致的第二个数据源，已经在给出错误答案。`check_skills_readme()` 只打开 `SKILLS/README.md`，根 `README.md` 从未进入任何断言：

| 检查 | 覆盖 | 漏 |
|---|---|---|
| `check_skills_readme()`（`skill-lint.py:413`） | `skills/README.md` 表 ↔ catalog `路径` | 根 `README.md` 目录树 |
| `check_router_coverage()`（`:243`） | catalog ↔ `router/SKILL.md` §1 | 根 `README.md` |
| `check-assets.sh` | `templates/*.tpl` ↔ `templates.manifest` | 只认 templates |

同型第三次：I-02（比对两份枚举，漏第三份）→ I-07（扫描面扩到五处，仍漏技能表与场景）→ 本次（断言已写好，漏一个文件）。

**影响面**：根 README 是外部读者与 agent 的第一入口。`research` 是 `policies/research-first.md` 的唯一权威实现，在入口清单里不可见。

**判据**：`top-principles.md` 的 Single Source of Truth。DRY 在此处的正确形态不是「删掉 README 清单」，而是「让重复项由机器保证相等」——仓库对 `skills/README.md` 已经这么做。

**修法（二选一，取 1）**：
1. `check_skills_readme()` 扩成「所有人类索引 ↔ catalog」：加读根 `README.md`，用 `^│   [├└]── <name>/` 提取技能名，与 catalog `name` 集合比对；
2. 根 README 的 `skills/` 段删掉逐个技能行，只留一句指针。

**验证方式**：新增一个技能目录（带 SKILL.md）且只更新 `skills/README.md`、不动根 README，`skill-lint` 必须报错；补上后通过。

---

## P1-2 评测退出码混同，真实样本进不了 CI

**现象**：`evals/commit/run.sh` 全量模式的最后一条语句是 `[ "$failed" -eq 0 ]`——任一候选 FAIL 即整体退出 1。因此 `check-all` 只能调 `--selftest`（2 个内置样例），工作树里备好的 10 条真实样本（doubao）即使入库，也永远不会在 CI 里跑第二次。

**证据**：

```
evals/commit/run.sh        :  [ "$failed" -eq 0 ]        ← 退出码 = 候选质量
evals/skills/run.sh        :  [ "$failed" -eq 0 ]        ← 同型
scaffold/check-all.sh      :  run "commit-evals --selftest" bash "$REPO/evals/commit/run.sh" --selftest
                              run "skill-evals --selftest"  bash "$REPO/evals/skills/run.sh" --selftest
```

关键事实：候选是静态 `.txt` / `.md` 文件，评分是纯机械正则（`score.py` 不调用模型，`evals/commit/README.md:4` 已声明）。全量回归零成本、零外部依赖、完全确定——却被排除在门禁之外，唯一原因是退出码语义不分层。

**影响面**：
- I-01 的闭合证据是「doubao 9 PASS / 1 FAIL」的一次手工测量。没有回归，样本不会因场景、评分器、枚举的任何后续改动而重测；
- `evals/commit/README.md` 的矩阵表是一次快照，无机制保证它与代码同步；
- 新样本入库后，`check-all` 仍只跑 selftest，样本不产生门禁价值。

**判据**：
- **pytest 退出码约定**：`0` 全部通过 / `1` 有测试失败 / `2` 中断 / `3` 内部错误 / `4` 用法错误 / `5` 未收集到测试。「测试失败」与「框架坏掉」是两个通道，正是为了让 CI 区分「被测物不合格」与「测量工具故障」。当前 `run.sh` 把前者写进了后者。
- **Beyoncé Rule**（Google Testing Blog）：没有进门禁的样本，在工程意义上等于不存在。

**修法**：退出码分三层——
- `0`：评分器健康（场景合法、内置 example-good 全过 / example-bad 全红）；
- `1`：评分器自身故障（场景无法解析、内置样例判错、评分器崩溃）；
- `2`：用法 / 参数错误。

候选 PASS / FAIL 只进 stdout 与报告文件，不进退出码。`check-all` 改调全量，并加一条阈值断言：真实候选 PASS 数低于当前基线（如 doubao 9/10）即失败——模型或评分器退化会被抓住，单条 FAIL 不会误伤。

**验证方式**：把 doubao 的 04 场景改到必过，全量 `run.sh` 退出码应为 0；再人为破坏 `score.py` 的 `TYPE_SCOPE_RE`，退出码应为 1。两者必须可区分。

---

## P1-3 `docs/` 索引有死链，且断链检查不含 `docs/`

**现象**：`docs/ai-engineering/README.md` 第一条表格链接指向 `../AI Native SDLC Playbook_designv2.pdf`，该文件不存在。

**证据**：

```
$ ls docs/*.pdf                                  → No such file or directory
$ python3 -c "import os;print(os.path.exists('docs/AI Native SDLC Playbook_designv2.pdf'))"  → False
$ grep -n 'def check_links' -A 3 scaffold/skill-lint.py
    172:    for path in md_files(SKILLS, SCAFFOLD):     ← 只扫 skills/ 与 scaffold/
```

**这不只是笔误，是设计矛盾**。同一文件向上三行写着：

> 原则：**索引入库，全文只进本地缓存**。公开博客与 PDF 的全文不提交到本仓，避免把第三方版权内容并进 MIT 仓库。

然后第一条表格就链接了一个**只能存在于本地缓存、按设计永不入库**的 PDF。后果：任何克隆本仓的人点开即死链；`.gitignore` 的 `_cache/` 只覆盖 `docs/ai-engineering/_cache/`，`docs/` 根目录下的 PDF 不在忽略范围内——一旦放入，`git add -A` 会把 7.8 MB 第三方 PDF 提交进 MIT 仓库，与上一条原则直接冲突。

**影响面**：索引是根 `README.md`「延伸阅读」的入口，死链在第一条。

**判据**：文档站点的链接完整性属可机械检查项，行业默认做法是 CI 跑 link check（`lychee`、`markdown-link-check`）。仓库已有 `check_links()`，范围划在 `skills/` 与 `scaffold/`——`docs/` 与根 `README.md` 同样承载对外链接，无豁免理由。

**修法**：
1. 该行改为链接原始 URL（若有公开地址），或删除该行并在「收录标准」注明「内部 PDF 只本地留存，不作索引条目」；
2. `check_links()` 的扫描面加入 `docs/` 与根 `README.md`；
3. `.gitignore` 加 `docs/*.pdf` 兜底。

**验证方式**：修复后 `skill-lint` 错误 0；再把某条本地链接改成不存在的路径，必须报断链。

---

## P2-1 2026-10-31 评审的三项遗留未并入台账

**现象**：`docs/issues.md` 的 10 条（I-01~I-10）来源标注为「2026-12-12 外部评估」，不含 2026-10-31 评审的三项未修项。三项经复核全部仍在。

| 2026-10-31 编号 | 内容 | 2026-12-12 复核 |
|---|---|---|
| P2-4 | 技能版本元数据三种格式并存 | 演化为「只有 `research` 有 `version: 1.1.0`，其余 15 个无」——孤儿而非统一 |
| P3-1 | 日期口径 UTC / 本地混用 | **仍在**：`bootstrap.sh:297` 本地 `date +%F` vs `run_gate.sh.tpl:74,210,212` UTC `date -u +%F` |
| P3-2 | `bootstrap.sh` 尾部 `\|\| true` 吞掉自检失败 | **仍在**：`bash "$SCAFFOLD/check-deploy.sh" --project "$DEST" \|\| true` |

**证据**：

```
$ grep -n 'date -u\|date +%F' scaffold/*.sh scaffold/quality/*
  scaffold/bootstrap.sh:297:BATCH_DATE="$(date +%F)"
  scaffold/quality/run_gate.sh.tpl:74:[ -n "$BATCH" ] || BATCH="$(date -u +%F)"
  scaffold/quality/run_gate.sh.tpl:212:  run_date="$(date -u +%F)"
$ tail -20 scaffold/bootstrap.sh | grep check-deploy
  bash "$SCAFFOLD/check-deploy.sh" --project "$DEST" || true
$ grep -c '^## I-' docs/issues.md   → 10（无版本 / 日期 / 退出码条目）
```

**为什么是 P2**：台账头部写着「**唯一写者：架构师**。每条一行，先记录后修复，不静默修」。它现在不是唯一源——上一轮外部评审结论在仓库里没有任何落点。这正是 Single Source of Truth 的失效形态：不是「有两份台账」，而是「有一份台账，它不完整，且没人知道它不完整」。

**日期混用的具体危害**：`bootstrap.sh` 用本地日期命名 `BATCH_DATE`，`run_gate.sh` 用 UTC 决定 `run_date` 与 `run_ts`，同一次部署加首跑可能相差一天（东八区 08:00 前 / 16:00 后）。表现是 `runs/` 目录名与 `summary.json` 的 `run_date` 不一致，`aggregate_quality.py` 按日期聚合时把同一批次劈成两天。

**判据**：Google SRE「时间戳只有一个权威来源」；POSIX `date(1)` 的 `-u` 语义——时区依赖是显式选择项，不该由各调用点自行决定。`constraints-and-criteria.md` §1.1：时区口径属基准，不属各脚本的自由裁量。

**修法**：① 台账补三条继承项，状态 `open`；② 日期口径统一为 UTC（`run_ts` 已带 `Z` 后缀，本地时间在跨时区协作里不可解析）；③ `bootstrap.sh` 尾部改为捕获 `check-deploy` 退出码，非零时打印「布设自检未通过」并**以非零退出**。

**验证方式**：`TZ=Asia/Shanghai date` 与 `TZ=UTC date +%F` 在 08:00 前不一致时，`bootstrap` 产出的 `BATCH_DATE` 与首跑 `run_date` 必须相同；`bootstrap` 在故意坏的 `gates.conf` 下必须非零退出。

---

## P2-2 `check-all` 的语法检查扫描面不对称

**现象**：`scaffold/check-all.sh` 的 `shells` 数组 10 项，含 `evals/commit/run.sh`，不含 `evals/skills/run.sh`；而 `python_files` 数组含 `evals/skills/score.py`。

**证据**：

```
$ grep -n 'evals/' scaffold/check-all.sh
  shells:        "$REPO/evals/commit/run.sh"        ← 只有 commit
  python_files:  "$REPO/evals/skills/score.py"      ← skills 有 python 无 shell
```

**影响面**：`evals/skills/run.sh` 是唯一没有被任何检查解析过的 shell 脚本；工作树下它正在被修改。语法错误会直到运行时才暴露，而 CI 是它第一次真实执行环境。

**判据**：与 I-02 / I-07 同形状——断言存在，扫描面漏一项。`check-assets.sh` 头注自陈「手写 put 列表漏过两个模板」：手写清单必然漏。

**修法**：`shells` 改为 `find scaffold evals -name '*.sh'` 自动收集（外加 `run_gate.sh.tpl`），新增脚本自动纳入。至少先补 `evals/skills/run.sh`。

**验证方式**：在 `evals/skills/run.sh` 末行注入语法错误，`check-all` 必须报 `[FAIL] bash -n`。

---

## P2-3 I-06 定级偏低（漂移已发生）

**台账原文**（I-06，P3）：

> **现象**：同一份目录结构在根 README 与 `scaffold/README.md` 各维护一份。
> **影响面**：新增文件时两处需同步，易漂移。

**事实**：漂移已经发生（P1-1），且发生在台账写明「来源 2026-12-12 外部评估」的同一天——记录当天，它描述的风险已经兑现，却被写成将来时。

**建议**：I-06 升 P2，与 P1-1 合并处置。理由不是「问题变大了」，而是「问题已被证明不是假设」——`check_skills_readme()` 的 docstring 写着「不一致 = 第二个数据源，迟早给出错误答案」，而根 README 此刻正在给出错误答案。`constraints-and-criteria.md` §1.1 要求每条规则说得出它挡住的**具体失效**；P1-1 就是这条的具体失效，可直接作为关闭证据的反例。

---

## P3-1 台账 `closed` 与代码未提交脱钩

**现象**：`docs/issues.md` 的 I-07 / I-08 / I-09 状态已写 `closed`，各带「关闭证据」（含负例实测）。但三条修复全在未提交工作树里：

```
 M scaffold/check-all.sh
 M scaffold/policies/commit-messages.md
 M scaffold/quality/commit-lint.sh / .conf.example
 M evals/commit/run.sh / README.md
 M evals/skills/run.sh
?? evals/commit/candidates/doubao/
```

**影响面**：台账是「唯一写者」的权威状态。若工作树被丢弃（`git checkout -- .`、切分支、误 restore），台账会声称三条已修，代码回到修复前；下一个读者按台账判断「枚举已扩到 10 项」，实际只有 8 项。单人跨会话维护时工作树长存是常态。

**判据**：SemVer 与多数缺陷跟踪的共同约定——`closed` 是可验证事实，必须有可复现引用（commit hash / tag / 发布版本）。现有「关闭证据」证明了「修复正确」，未证明「修复已存在」。

**修法（取 1）**：① `closed` 只在 commit 落地后写，工作树阶段写 `fixing`；② 关闭证据行强制带 commit 短 hash，`check-all` 加断言：台账里每个 `closed` 行都必须出现一个能 `git cat-file -t` 解析的 hash。

---

## P3-2 机械打分可被关键词堆砌 gaming

**现象**：`evals/commit/score.py` 的覆盖判据是正则词表——`EVIDENCE_RE = (Run[:：]|用例|测试|回归|验证|复现)`、`BOUNDARY_RE`、`GENERIC_RE` 禁泛词。场景要求「必须含某词」，命中即计分。

**证据**：`score.py:27-31`（四个正则）；`evals/commit/README.md:47`「机械分只管形状与覆盖，**不管人能不能读懂**」——声明到位，但只说了「机械分管什么」，没说「机械分不能单独证明技能有效」。

**风险**：一份正文堆齐「验证 / 回归 / 批量 / 范围外」的提交信息可拿满分，与是否真正表达改动无关。doubao 的 9/10 只证明「措辞覆盖了词表」，不证明「学会了这套提交规范」。这不否定评测价值（形状层确实被约束），但 I-01 的闭合证据被当作技能有效性证明，超出了它能证明的范围。

**判据**：**Goodhart's Law**——「当一个度量成为目标，它就不再是好度量」。防御手段是双轨：机械门（可自动化、可 gaming）+ 抽样人工 / 异模型复核（不可自动化、抗 gaming）。第二轨的设计已在 `README` 的四问复核里，缺的是把它写成 I-01 的必要条件。

**修法**：`evals/commit/README.md` 与 `docs/issues.md` I-01 各加一句：机械 PASS 率只作形状层指标；技能有效性需 ≥N 条候选经异模型或人工四问复核，复核记录随样本入库。可选：`score.py` 加「同一候选词汇多样性」惩罚项。

---

## P3-3 三个版本体系无映射

| 版本 | 载体 | 值 |
|---|---|---|
| 仓库 release | git tag | `v0.2.0-rc.7`（HEAD 在其后 2 个 commit） |
| 技能索引 | `catalog.json` 顶层 `version` | `0.3` |
| 单个技能 | `skills/research/SKILL.md` frontmatter | `1.1.0`（16 个里唯一） |

三者无声明式映射。`catalog.json` 的 `0.3` 与 tag `v0.2.0-rc.7` 是两套不相关计数；`research` 的 `1.1.0` 是 2026-10-31 拆分时带入的孤儿。

**影响**：无法回答「某项目装的是哪个版本的某个技能」。`install-skills.sh` 靠软链指向 `SCAFFOLD_ROOT`，项目侧 `pj-config.md` 记 `git describe` 值——若 tag 与 catalog 版本不同步，同一项目在不同时间重装会得到行为不同的技能而无提示。

**判据**：**SemVer 2.0.0 §1**——版本号必须唯一对应一次发布，不得复用。三套并存且无映射，等于三套都不满足。

**修法（取 1，写进 `skill-writing-principles.md`）**：
1. **仓库级版本**：`catalog.json` 的 `version` 由 tag 生成（`git describe --tags` 写入），技能不单独版本化，删除 `research` 的 `1.1.0`；
2. **技能级版本**：16 个技能全部加 `version:`，`skill-lint` 断言「有 version 的必须全部有」，`catalog.json` 每条目带 `version`。

---

## §4 编号映射（并入台账时使用）

`docs/issues.md` 现有 I-01~I-10。本报告 9 条建议按下表并入，不复用已有编号：

| 本报告 | 建议台账编号 | 定级 | 与既有条目关系 |
|---|---|---|---|
| P1-1 | I-11 | P1 | 新 |
| P1-2 | I-12 | P1 | 与 I-01 闭合标准相关（I-01 需补回归要求） |
| P1-3 | I-13 | P1 | 新 |
| P2-1 | I-14 | P2 | 继承 2026-10-31 报告 P2-4 / P3-1 / P3-2 |
| P2-2 | I-15 | P2 | 与 I-02 / I-07 同型 |
| P2-3 | —（并入 I-06） | P3 → P2 | 升级既有条目，不新增 |
| P3-1 | I-16 | P3 | 新 |
| P3-2 | I-17 | P3 | 补充 I-01 的证明边界 |
| P3-3 | I-18 | P3 | 继承 2026-10-31 报告 P2-4 |

未写入 `docs/issues.md` 的原因：评审时该文件处于未提交修改状态，写入会与进行中的工作混在同一 diff 内，无法单独提交。建议在工作树落地后按本表并入。

## §5 与 2026-10-31 评审对照

| 上轮 | 内容 | 当前 |
|---|---|---|
| P1-1 | 维度计数四重分叉 | 已修（`eb7835a`），`dimensions.md` 表格成唯一载体 |
| P1-2 | research 游离资产 | 已修（`7c6d8ee`），立第 13 技能 + 4 个 references |
| P1-3 | README 与 bootstrap 复制例外冲突 | 已修（`e173c88`） |
| P2-1 | `.gitignore` 注释损坏 | 已修（`82a951c`），现为 ASCII/LF |
| P2-2 | YAML 引号标量 | 已修（`42dfed4`） |
| P2-3 | 零引用扫描面 | 已修，扩到 `agents`，并注明 `review/` 豁免理由（`skill-lint.py:207`） |
| P2-4 | 版本元数据三种格式 | 未收敛，演化为孤儿（→ P3-3） |
| P3-1 | UTC / 本地日期 | 仍在（→ P2-1） |
| P3-2 | bootstrap `\|\| true` | 仍在（→ P2-1） |
| P3-5 | eval 信任模型 | 部分（README 声明「不调用模型」），未声明机械分证明边界（→ P3-2） |

七项已修、一项部分、两项未动；未动两项均未进新台账。

## §6 正面清单

| 机制 | 位置 | 对标 |
|---|---|---|
| `check-all.sh` 十项检查 + CI 单入口 | `scaffold/check-all.sh`、`.github/workflows/check.yml` | Google presubmit 单入口；本地与 CI 共用同一脚本 |
| `check-assets.sh` 双向覆盖 + `--selftest` 真跑 bootstrap | `scaffold/check-assets.sh` | 「配置即代码」的可执行断言；失效写进头注 |
| 「引用 ≠ 部署」判据 | 同上 | 比 zero-ref 更精确：被引用不代表会被部署 |
| `check_commit_type_enum` 五处扫描 + 技能表按「消费方」校验 | `check-all.sh` | 区分权威源与消费方，而非复制一份再比对 |
| 第三方目录六条规则（不 vendor / pin / 许可证门 / 不执行脚本 / 不重复权威 / 看验证密度） | `3rd/README.md` | 供应链最小化；`pinned` + `last_checked` 符合 pin 语义 |
| AI 能力审计（手段 → 不变量，8 条全部给出改写） | `review/2026-12-10-ai-capability-audit.md` | 「给判据不给步骤」；「模型没有可靠墙钟 → 时间型指标改证据型」 |
| 不可逆动作前置 backup ref | `git-rules.md` | 对照 Git 官方对 `reflog expire + gc` 的警告；合成实验后才升格 |
| `docs/ai-engineering` 索引（第三方全文不入库） | `docs/ai-engineering/README.md` | 版权边界处理正确；唯一缺陷是第一条链接（P1-3） |

## §7 修复优先级

1. P1-1（半小时，收益最高：同类漂移永久闭合）
2. P1-2（决定 I-01 是否真的闭合）
3. P1-3（死链 + 扫描面）
4. P2-1 / P2-2 / P2-3
5. P3-1 / P3-2 / P3-3

## 附 复现命令

```bash
# 基线
git describe --tags --always; git log --oneline | wc -l; git status -sb
python3 scaffold/skill-lint.py; bash scaffold/check-all.sh

# P1-1
awk '/技能库（唯一源/,/^├── evals/' README.md | grep -cE '^│   [├└]── '
awk '/^## 现有技能/,/^路由数据源/' skills/README.md | grep -c '^| \['
python3 -c "import json;print(len(json.load(open('skills/router/catalog.json'))['catalog']))"

# P1-2
tail -5 evals/commit/run.sh; tail -5 evals/skills/run.sh
grep -n 'evals/' scaffold/check-all.sh

# P1-3
ls docs/*.pdf; python3 -c "import os;print(os.path.exists('docs/AI Native SDLC Playbook_designv2.pdf'))"
grep -n 'def check_links' -A 3 scaffold/skill-lint.py

# P2-1
grep -n 'date -u\|date +%F' scaffold/*.sh scaffold/quality/*
tail -20 scaffold/bootstrap.sh | grep -n 'check-deploy'
grep -c '^## I-' docs/issues.md

# P2-2 / P3-3
grep -n 'shells=\|python_files=' -A 12 scaffold/check-all.sh
grep -rn '^version:' skills/*/SKILL.md skills/*/*/SKILL.md
```
