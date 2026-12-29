# __PROJECT__ —— AI 入口

> 本文件只做路由，不写规范正文。规范唯一源在脚手架（`__SCAFFOLD_ROOT__`），项目参数唯一源在 `pj-config.md`。
> 由 `bootstrap.sh` 生成；项目特有内容写在下面的「本项目补充」段，不要改上面的路由。

## 一、开工先读（必读 2 项 + 按需查）

**必读**：
1. `pj-config.md` —— 仓库 / 分支 / 账号身份 / `SCAFFOLD_ROOT`
2. `workflow/delivery/工程流程.md` —— 本项目规范索引与特有增删（主线/角色/门禁细则见 `__SCAFFOLD_ROOT__/scaffold/sop/collaboration-flow.md`）

**按需查（不涉及对应事项不预读）**：
3. `docs/quality-gates.md` —— 改质量能力/跑门禁前读（C1–C7 声明）
4. `workflow/delivery/进度.md` —— 问「现在做到哪」/领卡/关批前读
5. `workflow/delivery/开发状态.md` —— 做裁决、交接、批次叙事时读
6. `workflow/delivery/问题台账.md` —— 报缺陷、修 bug、关账前读

不确定该用哪个技能时，先读 `__SCAFFOLD_ROOT__/skills/router/SKILL.md`，再按名调用。

> **常驻预算**：开工链按需读取，但链上文件总量仍受预算控制；只放「去哪读」与不可协商项，不放规范正文。链上文件总量受 `check-deploy.sh` 预算检查（默认 60KB，`CHAIN_BUDGET_KB` 可调）；进度与台账按天 + 20KB 上限轮转（`__SCAFFOLD_ROOT__/scaffold/policies/record-rotation.md`），超出的历史拆到 `workflow/delivery/archive/` 或专题文件，链上留指针。新增内容优先加指针，不加正文。
> **装配 ≠ 常驻**：角色与技能的「必装」指盘上可读（`.claude/skills` 软链、policies 落盘），不等于每轮读入上下文——成本只在「读进窗口」那一层产生，按需取节。单人/单 Agent 执行按 `__SCAFFOLD_ROOT__/skills/router/SKILL.md` §3.1 裁剪，不按角色清单全量读入。
> 介质选择、状态单一事实源、交接传指针规则见 `__SCAFFOLD_ROOT__/scaffold/policies/agent-comms-media.md`。
> **同一事实只写一处**：卡片状态进 `进度.md`、缺陷进 `问题台账.md`、决策进 `开发状态.md`；归属表见工程流程「事实归属」一节。

## 二、主线（细则见 `__SCAFFOLD_ROOT__/scaffold/sop/collaboration-flow.md` §2）

方案 → 台账行 → 独立评审 → 架构师裁决 → 派卡 → 小步实现 → commit → QA/架构师验收 → 集成 → 按卡 push

> 派子角色不是默认形态：只在需要**独立性**（评审 / 复核 / 裁定）或**并行**时派，其余自己干 + 调 skill。判据与成本见 `__SCAFFOLD_ROOT__/scaffold/sop/collaboration-flow.md` §1。

## 三、不可协商的五条

- 缺陷先入台账拿编号，再修；终止态只有 `closed` / `wontfix`，没有第三种
- 缺 QA 评审记录的卡不得 push；已误推的，下次 push 前补一次针对**已推 commit** 的评审
- 门禁结果只认 `quality/runs/<日期>/<run-id>/summary.json`，且 `git.dirty == 0` 才是证据级；证据归档进 `quality/` 本地证据仓（`git -C quality ls-files ...`），产品仓不跟踪 `quality/`
- 与规范不一致的做法记一条偏离（`偏离记录.md`），不口头绕过
- 结论先写验证方法；只看一段数据不下根因结论

## 四、命令

```bash
bash quality/run_gate.sh [batch标记] --stage S0   # 采集环，配置在 workflow/quality/gates.conf（有 S1+ 门时必带阶段）
python3 quality/aggregate_quality.py        # 分析环 → quality/trend.md
python3 quality/rotate_records.py --project .  # 进度/台账按天+20KB 轮转归档
bash __SCAFFOLD_ROOT__/scaffold/check-deploy.sh --project .   # 布设自检（断链/占位/技能）
bash __SCAFFOLD_ROOT__/scaffold/install-skills.sh --project . --check   # 技能清单校验
```

> QA 自选技能、文档与验证方式；边界固定为「被测树只读，隔离区可写」：可自建隔离 worktree/副本 + 独立 BUILD_DIR，并在其中改源码与测试（含 src/、tests/）做变异/故障注入/自建用例取证，不提交、不改交付；硬边界：不写被测树、不替代批次门禁；独立验证是交叉验证，不是证据级 run（规则见角色规范 QA）。

执行形态是 git worktree 时（并行 dev / QA 各占一棵树），必须用 `--worktrees` 或 `--user` 装载，否则工作树里没有技能。

## 五、项目结束时

把「换一个项目还能用」的东西写进 `workflow/delivery/回流候选.md`，一条一行，写清落在脚手架哪个文件；不采则写理由。这是脚手架自我迭代的唯一入口。按 SOP §11 填 `workflow/delivery/项目结束复审.md` 并完成交付/发布验收。

## 六、本项目补充

- 架构文档：<路径>
- 术语表：`workflow/delivery/术语表.md`
- 门禁门数与时序：<如 12 门 / S0..S5 分阶段>
- 其他：<无>
