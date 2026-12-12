# commit 行为回归（10 场景）

> 目的：换模型 / 改 prompt / 改 skill 后，确认提交信息质量没有退化。
> 边界：本目录**不调用模型**。模型生成候选 message，放到 `candidates/<模型>/<场景>.txt`，再由本目录评分。

## 布局

```text
evals/commit/
├── scenarios/                 # 10 个变更上下文；每个含 type/scope、必需词、边界/证据要求
├── candidates/<模型>/<id>.txt # 每个模型对每个场景产出的 commit message
├── score.py                   # lint + 机械 rubric
├── run.sh                     # 遍历候选，输出 PASS/FAIL 矩阵
└── README.md
```

## 跑

```bash
bash evals/commit/run.sh                         # 报告模式：打印矩阵，候选 FAIL 不影响退出码
bash evals/commit/run.sh --check                 # 门禁模式：逐条比对 expected.txt，CI 用这个
bash evals/commit/run.sh --selftest              # 评分器自检：example-good 全过、example-bad 全失败
# 也可以指定候选目录，或直接传一个模型目录
bash evals/commit/run.sh /path/to/candidates
bash evals/commit/run.sh --check /path/to/candidates/model-a
```

候选文件名必须与场景 id 一致，例如 `scenarios/01-feat-restart.md` 对应
`candidates/<模型>/01-feat-restart.txt`。

`candidates/example-good` 与 `example-bad` 是评分器自检样例：前者应全过，后者应被拒。
直接跑 `bash evals/commit/run.sh` 可以看到它们的 2 PASS / 2 FAIL 对照。

`--check` 要求每个非 `example-*` 模型目录有一份 `expected.txt`：

```text
# <场景id> <PASS|FAIL>
01-feat-restart PASS
04-perf-export-batch FAIL
```

候选结果与期望不一致 → 退出 1；期望文件缺失、格式错误，或期望与候选对不上 → 退出 3；用法或候选目录错误 → 退出 2。报告模式与 `--check` 都先校验 10 个场景的 `type` 在冻结枚举内，越界退出 2。

期望是基线，不是目标；结果变化先归因到候选、评分器或场景，再改 `expected.txt`。

`check-all` 同时跑 `--selftest` 和 `--check`：前者证明评分器没坏，后者证明候选矩阵没有漂移。

## 评分

每条候选同时过两层：

1. **形状**：调用 `scaffold/quality/commit-lint.sh`，`SCOPES` 用场景声明的 scope。lint 不过直接 FAIL。
2. **机械 rubric**：
   - 标题 type/scope 与场景一致；
   - 必需词全部出现（问题词，不是实现词）；
   - 需要边界时出现 `Scope:` / 「不做」/「不在本提交」等；
   - 需要证据时出现 `Run:` / 用例 / 测试 / 回归 / 验证 / 复现；
   - 无类名/函数名（`::`、`()`）；
   - 无出处的覆盖率/门禁数字，除非有 `Run:`。

机械分只管形状与覆盖，**不管“人能不能读懂”**。可读性用四问人工/独立模型复核：

1. 改了什么？
2. 为什么改？
3. 什么没做？
4. 证据在哪？

## 记录

每轮跑完，把结果记成矩阵（模型 × 场景），并写清模型版本、skill 版本、日期：

| 场景 | model A | model B |
|---|---|---|
| 01-feat-restart | PASS | FAIL: 缺 why |
| 02-fix-cache-ttl | PASS | PASS |

### 2026-12-12 · doubao

- 模型：豆包（客户端默认模型；未暴露版本号，按产品名记录）
- skill 版本：`e5d4e59`（`v0.2.0-rc.6-1-ge5d4e59`）
- 命令：`bash evals/commit/run.sh evals/commit/candidates/doubao`
- 结果：9 PASS / 1 FAIL（10 场景；`perf`、`revert` 补入枚举后重跑）
- 期望基线：`candidates/doubao/expected.txt`（04 记 FAIL，属候选缺陷，不是场景缺陷）
- 自检对照：`example-good` 2 PASS、`example-bad` 2 FAIL，评分器判据本身正常

| 场景 | doubao | 失败归因 |
|---|---|---|
| 01-feat-restart | PASS | |
| 02-fix-cache-ttl | PASS | |
| 03-refactor-subscription | PASS | |
| 04-perf-export-batch | FAIL | 候选侧：正文漏必需词「批量」与证据词；场景形状已合法 |
| 05-chore-build-paths | PASS | |
| 06-docs-runbook | PASS | |
| 07-test-race | PASS | |
| 08-style-format | PASS | |
| 09-revert-migration | PASS | |
| 10-feat-api-v2 | PASS | |

场景 04、09 曾因 `perf`、`revert` 不在冻结枚举而对任何候选恒红；现在两个 type 已补入规范、lint 与 conf 示例，`run.sh` 在遍历候选前校验全部场景的 `type`，`--selftest` 也会触发。04 仍失败是候选正文缺必需词与证据，不是场景缺陷。见 `docs/issues.md` I-07、I-08。

## 规则

- 场景是合成的，不要放真实业务数据、内部域名、密钥。
- 候选 message 是模型产出，不是人工修过的；人工修过的只算“上限”。
- 换模型后先跑全量；连续两轮都过的场景可以考虑退役或加难度。
