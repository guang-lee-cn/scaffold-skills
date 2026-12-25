# 技能行为回归（skill-evals）

> 目的：换模型 / 改 skill / 改 prompt 后，确认高风险的技能输出没有退化。
> 边界：本目录**不调用模型**；候选由人或模型生成，放到 `candidates/<模型>/<场景>.md`，再由本目录评分。
> 机械分只管“必答 / 覆盖 / 禁区”；语义质量仍需独立复核。

## 布局

```text
skills/
├── scenarios/                 # 场景：frontmatter 声明 must/should/forbid/min_should
├── candidates/<模型>/<id>.md  # 候选输出
├── score.py                   # 机械 rubric
├── run.sh                     # 遍历场景 × 候选
└── README.md
```

## 跑

```bash
bash evals/skills/run.sh                         # 报告模式：打印矩阵，候选 FAIL 不影响退出码
bash evals/skills/run.sh --check                 # 门禁模式：逐条比对 expected.txt，CI 用这个
bash evals/skills/run.sh --selftest              # 评分器自检：example-good 全过、example-bad 全失败
# 或指定候选目录
bash evals/skills/run.sh /path/to/candidates
```

`example-good` 应全过，`example-bad` 应全失败；这也是 `check-all` 的 CI 口径之一。

`--check` 要求每个非 `example-*` 模型目录有一份 `expected.txt`（每行 `<场景id> PASS|FAIL`）。候选与期望不一致 → 退出 1；期望文件缺失、格式错误，或期望与候选对不上 → 退出 3；用法错误 → 退出 2。

模型不显式指定：`candidates/<name>/` 只是按需回归夹具，不是接入或交付前提；没有真实候选时以 `skill-lint`、`check-all.sh` 与人工复核为准。仓库只提供牵引，Agent 加载后自行完成部署与入口适配。

期望是基线，不是目标；结果变化先归因到候选、评分器或场景，再改 `expected.txt`。

## 场景规则

每个场景 frontmatter：

```yaml
skill: router
must:
  - "stage:"
  - "skills:"
should:
  - "design-review-gate"
min_should: 1
forbid:
  - "先写代码"
```

- `must`：全部必须出现；缺一项 FAIL
- `should`：至少出现 `min_should` 项
- `forbid`：出现任一即 FAIL

机械分只能抓“有没有说到”，不能判“说得对不对”。所以：

1. 场景里的事实必须来自真实案例，不放虚构 API；
2. 候选是模型原始输出，不手工润色；
3. 高风险场景的结果由人/独立模型做语义复核，机械分只做门禁。

## 当前覆盖

- `router`：4 个路由场景
- `implementation-discipline`：4 个编码纪律场景
- `ai-code-review`：3 个代码审查场景
- `iso`：3 个洞察/策略场景

`iso` 的结构分最容易“写满但没想清”，它的结果只作为回归信号，不作为质量证明。
