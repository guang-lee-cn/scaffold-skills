# AI 能力演进审计与处置（2026-12-10）

审计对象：本仓 `scaffold/` 与 `skills/` 中会进入模型上下文的部分——入口、角色提示词、任务卡、SOP、policies、router。
审计问题：哪些写法在约束**可观察的失效**，哪些在指定**实现手段/判断路径**？后者会随模型进化首先过时。

## 0. 尺子

正式最高层是 `policies/top-principles.md` 的五条推理准则（Reuse First / Global Over Local / Falsifiability / Single Source of Truth / Assertions and Attribution），另有 P0 节制管规则自身。
对本题真正管用的是写入时的元准则：`constraints-and-criteria.md`「规范只压错误，不压能力」、三层（约束/判据/手段，手段不进规范）、`skill-writing-principles.md`「skill = 防漏网护栏 + 记忆，不是实现说明书」。

## 1. 发现与处置

| # | 发现 | 性质 | 处置 |
|---|---|---|---|
| 1 | `agents/dev.md`、`agents/qa.md` 写死 `model: opus`；SOP §1「会话内不换模型」 | 当前模型经济学的快照；跨模型独立评审不可用 | 去掉 `model:`；模型按项目登记，跨角色可不同，同角色项目内稳定 |
| 2 | `agents/qa.md` 红线「不跑门禁、不跑构建」 | 把「门禁期间不写被测树」这个不变量写成了手段；QA 无法独立复现，也与 `role-qa.tpl` §6.3 变异检验要求冲突 | 改成不变量：不写被测树、不跑批次门禁；允许独立 worktree + 独立 `BUILD_DIR` 自建自测 |
| 3 | `sop/collaboration-flow.md` §1、`parallel-worktrees-and-dispatch.md` §6：门禁全局互斥、并行上限 | 吞吐天花板，依赖当前硬件与测量可比性 | 保留「被测树在测量期间不写」；把重构建互斥、QA 独立树、域号段降为 `pj-config.md` 参数 |
| 4 | `router/SKILL.md` §2「必装技能命中痕迹」 | 替身指标：可只写一行引用通过；圆规自认「痕迹可伪造」 | 保留可机械检查的装载回执；命中痕迹降为抽查，不要求逐条落盘，能用负例优先用负例 |
| 5 | `agents/qa.md` 报告「≤40 行、不附过程叙事」 | 输出上限可能压缩证据 | 上限只约束结论区；证据放附录或路径引用 |
| 6 | `role-dev.tpl` §4.3「卡住超过 N 分钟」 | 时间型替身指标；模型没有可靠墙钟 | 改为「同一思路连续两次尝试无新证据，或两次复现失败」 |
| 7 | 角色 `tools:` 白名单无只读网络工具 | 当前工具集的快照；研究型任务缺外部证据入口 | 补 `WebFetch` / `WebSearch`；写权限仍由工具集结构性限制 |
| 8 | `skill-writing-principles.md` §3 description 不写步骤摘要 | 自认「行为假设，记验证债」 | 保持 warning 级，不现在动；下个项目用小样本 A/B 再判 |

## 2. dds 实测：独立构建树

环境：`/home/guang/code/dds`（源码快照，无 `.git`；依赖 `/opt/ros/jazzy`）。

```bash
# 独立构建树，源码树只读
cmake -S /home/guang/code/dds -B /tmp/dds-qa-build-probe \
  -DCMAKE_BUILD_TYPE=Debug -DMTCOMM_TESTS=ON -DEPROSIMA_BUILD_TESTS=OFF \
  -DFASTDDS_BUILD_MTCOMM=ON -DFASTDDS_BUILD_OBSERVE=ON \
  -DCMAKE_EXPORT_COMPILE_COMMANDS=ON -DCMAKE_CXX_COMPILER_LAUNCHER=ccache \
  -DCMAKE_PREFIX_PATH=/opt/ros/jazzy
cmake --build /tmp/dds-qa-build-probe --target mtcomm_unit_tests -j 8
/tmp/dds-qa-build-probe/test/mtcomm/mtcomm_unit_tests --gtest_brief=1
```

结果：

- configure 通过，构建产物 835 MB，目标 `mtcomm_unit_tests` 编译成功；
- 221 个用例 / 25 个 suite 全过；
- 构建前后源码树 4246 个文件的路径、大小、mtime 快照 `diff` 为空，顶层无新增文件；构建只写 `/tmp`。

结论：**独立构建树成立**。dds 无 git，所以本次验证的是「独立 `BUILD_DIR` + 源码零写入」；有 git 的项目按 `role-qa.tpl` §6.1 用 `git worktree add --detach`，把源码也隔离。
本次为节省时间用了 `EPROSIMA_BUILD_TESTS=OFF`、`COMPILE_EXAMPLES=OFF`；正式 QA 独立验证必须与批次门禁的 build face 对齐，否则只能作辅助证据。

## 3. 元风险

仓库的抗熵工具（lint、零引用、命中表、机械档场景）都在机械层；最影响模型行为的规则（模型选择、角色禁止项、输出上限、并行/门禁互斥）恰好是行为档，按 `constraints-and-criteria.md` §1.1 不进退役判定。
处置：§1.1 增加「行为档复审」，SOP §11 增加项目结束逐条问「更强的模型/更好的工具在没有它时会不会做得更好」，答案回流本目录。

## 4. 最高准则层：P0 与完整性

- **P0 Restraint** 加进 `top-principles.md` §0：规则只压错误、不压能力；每条规则必须说得出挡住的具体失效；手段不进规范；下层只能收紧。它是规则系统的自指约束，正文仍以 `constraints-and-criteria.md` §1.1 为唯一源。
- **完整性** 加进 Falsifiability：结论基于完整数据；一段数据能支撑多个互斥结论时不得收敛；归因后主动找反例。
- `router/SKILL.md` §0 的路由表补 P0 一行，避免只读 router 的人看不到元准则。

## 5. P4 可逆性实证（临时仓库）

```bash
# 不可逆：reset --hard + reflog expire + gc
git reset --hard <first>
git reflog expire --expire=now --all
git gc --prune=now
git cat-file -t <old-head>        # fatal: could not get object info
cat f.txt                          # 只剩 A，B/C 丢失
rm -rf data                        # 不可恢复

# 可逆：动作前先建 backup ref / 先 mv
git branch backup <old-head>
git reset --hard <first>
git reflog expire --expire=now --all && git gc --prune=now
git cat-file -t <old-head>        # commit：仍可达
git show backup:f.txt             # A B C
mv data data.bak                  # 可恢复
```

结论：**可逆性是一个独立的失效面**，五条准则不覆盖——Falsifiability 问「会不会红」，Global 问「影响谁」，都不问「这一步能不能撤回」。但这是合成实验，不是项目失效；按 `constraints-and-criteria.md` §1.1 仍记**候选**，不升为最高准则。可执行落点已写进 `git-rules.md`「不可逆动作」：动作前先建 backup ref 或副本，不靠事后翻 reflog。要升 P4，需要两个真实项目踩到不可逆动作。

## 6. 验证

```bash
python3 scaffold/skill-lint.py
bash scaffold/check-assets.sh --selftest
bash scaffold/bootstrap.sh demo-probe /tmp/scaffold-probe/demo-probe --no-git
bash scaffold/check-deploy.sh --project /tmp/scaffold-probe/demo-probe
```
